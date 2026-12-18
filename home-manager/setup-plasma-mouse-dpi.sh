#!/usr/bin/env bash
set -euo pipefail

read -r -d '' JS <<'EOF' || true
var ps = panels();
var p = null;
for (var i = 0; i < ps.length; i++) {
    if (ps[i].location === "top") { p = ps[i]; break; }
}
if (p === null && ps.length > 0) { p = ps[0]; }
if (p === null) { throw "no panel found"; }

var w = null;
var ex = p.widgets("com.github.zren.commandoutput");
for (var j = 0; j < ex.length; j++) {
    ex[j].currentConfigGroup = ["General"];
    if (ex[j].readConfig("command") === "mouse-dpi") { w = ex[j]; break; }
}
if (w === null) { w = p.addWidget("com.github.zren.commandoutput"); }

w.currentConfigGroup = ["General"];
w.writeConfig("command", "mouse-dpi");
w.writeConfig("interval", 30000);
w.writeConfig("showBackground", false);
w.writeConfig("textColor", "#f9e2af");
w.writeConfig("fontSize", 10);
w.reloadConfig();

var sys = "";
var mons = p.widgets("org.kde.plasma.systemmonitor");
for (var k = 0; k < mons.length; k++) {
    mons[k].currentConfigGroup = ["Appearance"];
    if (mons[k].readConfig("title") === "System") { sys = mons[k].id; break; }
}

print("PANEL=" + p.id + " NEW=" + w.id + " SYS=" + sys);
EOF

OUT="$(qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$JS")"
PANEL="$(grep -o 'PANEL=[0-9]*' <<<"$OUT" | head -1 | cut -d= -f2)"
NEWID="$(grep -o 'NEW=[0-9]*' <<<"$OUT" | head -1 | cut -d= -f2)"
SYSID="$(grep -o 'SYS=[0-9]*' <<<"$OUT" | head -1 | cut -d= -f2)"
[ -n "$PANEL" ] && [ -n "$NEWID" ] || { echo "failed to add widget: $OUT" >&2; exit 1; }
echo "panel $PANEL, mouse-dpi widget $NEWID, system monitor ${SYSID:-<none>}"

systemctl --user stop plasma-plasmashell.service

ORDER="$(kreadconfig6 --file plasma-org.kde.plasma.desktop-appletsrc \
    --group Containments --group "$PANEL" --group General --key AppletOrder)"

out=()
placed=
IFS=';' read -ra arr <<<"$ORDER"
for x in "${arr[@]}"; do
    [ "$x" = "$NEWID" ] && continue
    if [ -n "$SYSID" ] && [ "$x" = "$SYSID" ]; then out+=("$NEWID"); placed=1; fi
    out+=("$x")
done
[ -n "$placed" ] || out+=("$NEWID")
NEWORDER="$(IFS=';'; echo "${out[*]}")"

kwriteconfig6 --file plasma-org.kde.plasma.desktop-appletsrc \
    --group Containments --group "$PANEL" --group General \
    --key AppletOrder "$NEWORDER"

systemctl --user start plasma-ksystemstats.service
systemctl --user start plasma-plasmashell.service

echo "panel $PANEL order: $NEWORDER"
