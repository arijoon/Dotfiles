#!@bash@
set -euo pipefail
PATH=@coreutils@/bin

pkg=@out@
unit=/etc/systemd/system/mouse-dpid.service
gcroot=/nix/var/nix/gcroots/mouse-dpid
systemctl=/usr/bin/systemctl

if [ "$(id -u)" -ne 0 ]; then
  echo "must run as root" >&2
  exit 1
fi

case "${1:-install}" in
install)
  install -m 0644 -o root -g root "$pkg/lib/systemd/system/mouse-dpid.service" "$unit"
  ln -sfn "$pkg" "$gcroot"
  "$systemctl" daemon-reload
  "$systemctl" enable mouse-dpid.service
  "$systemctl" restart mouse-dpid.service
  echo "installed $pkg"
  for _ in $(seq 1 30); do
    [ -e /run/mouse-dpid/state ] && break
    sleep 0.1
  done
  if [ -e /run/mouse-dpid/state ]; then
    cat /run/mouse-dpid/state
  else
    echo "no state yet, check: journalctl -u mouse-dpid" >&2
  fi
  ;;
uninstall)
  "$systemctl" disable --now mouse-dpid.service || true
  rm -f "$unit" "$gcroot"
  "$systemctl" daemon-reload
  echo "uninstalled"
  ;;
*)
  echo "usage: $0 [install|uninstall]" >&2
  exit 2
  ;;
esac
