#!/bin/bash
# Remove Collab from this machine. Keeps your ID, keys and access password in
# ~/.local/share/collab and ~/.config/collab unless you pass --purge.
set -euo pipefail

HYPR="$HOME/.config/hypr"
"$HOME/.local/bin/share" stop >/dev/null 2>&1 || true
systemctl --user disable --now collabd.service >/dev/null 2>&1 || true
rm -f "$HOME/.config/systemd/user/collabd.service"
systemctl --user daemon-reload

omarchy plugin disable mm.collab >/dev/null 2>&1 || true
rm -rf "$HOME/.config/omarchy/plugins/mm.collab"

if grep -q 'require("hypr.collab")' "$HYPR/hyprland.lua" 2>/dev/null; then
  cp "$HYPR/hyprland.lua" "$HYPR/hyprland.lua.bak.$(date +%s)"
  sed -i '/^-- Collab: share an app by code/d; /require("hypr.collab")/d' "$HYPR/hyprland.lua"
fi
rm -f "$HYPR/collab.lua"
hyprctl reload >/dev/null 2>&1 || true

for f in share collabd; do [[ -L $HOME/.local/bin/$f ]] && rm "$HOME/.local/bin/$f"; done
[[ ${1:-} == --purge ]] && rm -rf "$HOME/.local/share/collab" "$HOME/.config/collab"

omarchy restart shell >/dev/null 2>&1 || true
echo "Collab removed. The firewall rule stays: 'sudo ufw status numbered' to find and delete it."
