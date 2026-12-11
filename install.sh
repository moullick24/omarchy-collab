#!/bin/bash
# Install Collab on an Omarchy machine. Run it from a terminal: it may ask for your
# sudo password (packages, firewall). Safe to run again to update.
set -euo pipefail

SRC="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
BIN="$HOME/.local/bin"
PLUGIN="$HOME/.config/omarchy/plugins/mm.collab"
HYPR="$HOME/.config/hypr"
UNIT_DIR="$HOME/.config/systemd/user"
PORT=5900

say() { printf '\033[1m==>\033[0m %s\n' "$*"; }
command -v omarchy >/dev/null || { echo "Collab needs Omarchy (Hyprland + the Omarchy shell)." >&2; exit 1; }

say "Packages"
need=()
for p in wayvnc tigervnc sway bubblewrap avahi openssl python; do pacman -Qq "$p" >/dev/null 2>&1 || need+=("$p"); done
if ((${#need[@]})); then
  echo "    Installing ${need[*]} and their dependencies."
  echo "    If sudo asks for your password, type it in this terminal and press Enter. Typing stays hidden."
  omarchy pkg add "${need[@]}"
else
  echo "    all present"
fi
say "Avahi service"
systemctl is-active -q avahi-daemon || sudo systemctl enable --now avahi-daemon

say "Commands -> $BIN"
mkdir -p "$BIN"
for f in share collabd; do chmod +x "$SRC/bin/$f"; ln -sfn "$SRC/bin/$f" "$BIN/$f"; done

say "Bar plugin -> $PLUGIN"
rm -rf "$PLUGIN"; mkdir -p "$(dirname "$PLUGIN")"
cp -r "$SRC/plugin/mm.collab" "$PLUGIN"

say "Hyprland: window rule + keybindings"
cp "$SRC/hypr/collab.lua" "$HYPR/collab.lua"
if ! grep -q 'require("hypr.collab")' "$HYPR/hyprland.lua"; then
  cp "$HYPR/hyprland.lua" "$HYPR/hyprland.lua.bak.$(date +%s)"
  printf '\n-- Collab: share an app by code (see %s)\nrequire("hypr.collab")\n' "$SRC" >>"$HYPR/hyprland.lua"
fi
hyprctl reload >/dev/null 2>&1 || true
errs=$(hyprctl configerrors 2>/dev/null | grep -v '^$' || true)
[[ -z $errs ]] || { echo "Hyprland config errors:"; echo "$errs"; }

say "collabd service"
mkdir -p "$UNIT_DIR"
cp "$SRC/systemd/collabd.service" "$UNIT_DIR/"
systemctl --user daemon-reload
systemctl --user enable collabd.service >/dev/null 2>&1
systemctl --user restart collabd.service

say "Bar"
if ! omarchy-shell shell listPlugins 2>/dev/null | grep -q '"id":"mm.collab"[^}]*"enabled":true'; then
  omarchy bar put mm.collab --after omarchy.agents 2>/dev/null || omarchy bar put mm.collab --section right
fi
omarchy restart shell >/dev/null 2>&1 || true

say "Firewall"
if [[ ${COLLAB_SKIP_FIREWALL:-} == 1 ]]; then
  echo "    skipped (COLLAB_SKIP_FIREWALL=1)"
elif systemctl is-active -q ufw; then
  dev=$(ip -4 route show default | awk '{print $5; exit}')
  net=$(ip -4 route show dev "$dev" scope link proto kernel | awk '{print $1; exit}')
  if [[ -n $net ]]; then
    sudo ufw allow from "$net" to any port "$PORT" proto tcp comment collab
  else
    echo "    could not work out your LAN; allow TCP $PORT from it by hand"
  fi
else
  echo "    ufw not active, nothing to do"
fi

sleep 1
echo
"$BIN/collabd" status
echo
echo "Done. The ship in the bar is Collab: Super+Ctrl+S share, Super+Ctrl+J connect."
