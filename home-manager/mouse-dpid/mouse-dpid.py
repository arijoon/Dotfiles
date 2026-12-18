import argparse
import glob
import os
import select
import struct
import sys
import time

SW_ID = 0x09
DEVICE_INDEX = 0xFF
SHORT = 0x10
LONG = 0x11
TIMEOUT = 1.0
STATE_DIR = "/run/mouse-dpid"
STATE_FILE = os.path.join(STATE_DIR, "state")

F_ADJUSTABLE_DPI = 0x2201
F_REPORT_RATE = 0x8060
F_EXTENDED_REPORT_RATE = 0x8061
F_ONBOARD_PROFILES = 0x8100

EXTENDED_RATES_HZ = [125, 250, 500, 1000, 2000, 4000, 8000]
ONBOARD_MODES = {1: "onboard", 2: "host"}


class HidppError(Exception):
    pass


def log(msg):
    print(msg, file=sys.stderr, flush=True)


class Device:
    def __init__(self, path, name, fd=None):
        self.path = path
        self.name = name
        self.fd = os.open(path, os.O_RDWR | os.O_CLOEXEC) if fd is None else fd
        self.features = {}

    def close(self):
        os.close(self.fd)

    def _drain(self):
        while select.select([self.fd], [], [], 0)[0]:
            os.read(self.fd, 64)

    def request(self, feature_index, function, params=b""):
        fn = (function << 4) | SW_ID
        if len(params) <= 3:
            report = bytes([SHORT, DEVICE_INDEX, feature_index, fn]) + params.ljust(3, b"\0")
        else:
            report = bytes([LONG, DEVICE_INDEX, feature_index, fn]) + params.ljust(16, b"\0")
        self._drain()
        os.write(self.fd, report)
        deadline = time.monotonic() + TIMEOUT
        while True:
            left = deadline - time.monotonic()
            if left <= 0 or not select.select([self.fd], [], [], left)[0]:
                raise TimeoutError(f"no reply to feature {feature_index:#04x} function {function}")
            data = os.read(self.fd, 64)
            if len(data) < 6 or data[0] not in (SHORT, LONG) or data[1] not in (DEVICE_INDEX, 0x00):
                continue
            if data[2] in (0xFF, 0x8F) and data[3] == feature_index and data[4] == fn:
                raise HidppError(f"feature {feature_index:#04x} function {function} error {data[5]:#04x}")
            if data[2] == feature_index and data[3] == fn:
                return data[4:]

    def feature(self, feature_id):
        if feature_id not in self.features:
            reply = self.request(0x00, 0, struct.pack(">H", feature_id))
            self.features[feature_id] = reply[0] or None
        return self.features[feature_id]


def read_dpi(dev, status):
    idx = dev.feature(F_ADJUSTABLE_DPI)
    if idx:
        reply = dev.request(idx, 2, b"\0")
        current, default = struct.unpack(">HH", reply[1:5])
        status["dpi"] = current or default


def read_report_rate(dev, status):
    idx = dev.feature(F_REPORT_RATE)
    if idx:
        ms = dev.request(idx, 1)[0]
        if ms:
            status["report_rate_hz"] = 1000 // ms
        return
    idx = dev.feature(F_EXTENDED_REPORT_RATE)
    if idx:
        rate = dev.request(idx, 2)[0]
        if rate < len(EXTENDED_RATES_HZ):
            status["report_rate_hz"] = EXTENDED_RATES_HZ[rate]


def read_onboard(dev, status):
    idx = dev.feature(F_ONBOARD_PROFILES)
    if not idx:
        return
    mode = dev.request(idx, 2)[0]
    status["mode"] = ONBOARD_MODES.get(mode, f"unknown-{mode}")
    if mode != 1:
        return
    sector = struct.unpack(">H", dev.request(idx, 4)[0:2])[0]
    status["profile"] = sector & 0xFF
    status["profile_readonly"] = "yes" if sector >> 8 else "no"
    data = dev.request(idx, 5, struct.pack(">HH", sector, 0))
    steps = [v for v in struct.unpack("<5H", data[3:13]) if v not in (0, 0xFFFF)]
    if steps:
        status["dpi_steps"] = ",".join(str(s) for s in steps)
        if status.get("dpi") in steps:
            status["dpi_level"] = steps.index(status["dpi"]) + 1


def read_status(dev):
    status = {"connected": "yes", "name": dev.name}
    for reader in (read_dpi, read_report_rate, read_onboard):
        try:
            reader(dev, status)
        except HidppError as e:
            log(f"{dev.path}: {reader.__name__}: {e}")
    return status


def read_uevent(path):
    values = {}
    try:
        with open(path) as f:
            for line in f:
                key, _, value = line.rstrip("\n").partition("=")
                values[key] = value
    except OSError:
        pass
    return values


def find_device(ids):
    for node in sorted(glob.glob("/sys/class/hidraw/hidraw*")):
        uevent = read_uevent(os.path.join(node, "device", "uevent"))
        parts = uevent.get("HID_ID", "").split(":")
        if len(parts) != 3:
            continue
        if (int(parts[1], 16), int(parts[2], 16)) not in ids:
            continue
        try:
            with open(os.path.join(node, "device", "report_descriptor"), "rb") as f:
                if b"\x85\x11" not in f.read():
                    continue
            dev = Device(os.path.join("/dev", os.path.basename(node)), uevent.get("HID_NAME", ""))
        except OSError:
            continue
        try:
            dev.feature(F_ADJUSTABLE_DPI)
            return dev
        except (OSError, HidppError):
            dev.close()
    return None


def write_state(status):
    status["updated"] = int(time.time())
    text = "".join(f"{k}={v}\n" for k, v in status.items())
    tmp = STATE_FILE + ".tmp"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC | os.O_NOFOLLOW | os.O_CLOEXEC, 0o644)
    try:
        os.write(fd, text.encode())
        os.fchmod(fd, 0o644)
    finally:
        os.close(fd)
    os.replace(tmp, STATE_FILE)


def parse_id(value):
    vid, _, pid = value.partition(":")
    return int(vid, 16), int(pid, 16)


def main():
    parser = argparse.ArgumentParser(prog="mouse-dpid")
    parser.add_argument("--interval", type=float, default=30.0)
    parser.add_argument("ids", nargs="+", metavar="VID:PID")
    args = parser.parse_args()
    ids = {parse_id(i) for i in args.ids}

    dev = None
    connected = None
    while True:
        if dev is None:
            dev = find_device(ids)
        status = {"connected": "no"}
        if dev is not None:
            try:
                status = read_status(dev)
            except OSError as e:
                log(f"{dev.path}: {e}")
                dev.close()
                dev = None
        if status["connected"] != connected:
            connected = status["connected"]
            log(f"connected={connected}" + (f" {dev.path} {dev.name}" if dev else ""))
        write_state(status)
        time.sleep(args.interval)


if __name__ == "__main__":
    main()
