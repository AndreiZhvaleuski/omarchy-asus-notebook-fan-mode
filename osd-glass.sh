#!/bin/bash
# Ensure Hyprland blurs behind the glassy ASUS Notebook Fan Mode OSD.
set -euo pipefail

file="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/toggles/hypr/io-github-andreizhvaleuski-asus-notebook-fan-mode-osd-glassy.lua"

[[ -f $file ]] && exit 0

mkdir -p "$(dirname "$file")"
cat >"$file" <<'LUA'
require("default.hypr.glass")()

hl.layer_rule({
  match = { namespace = "^io-github-andreizhvaleuski-asus-notebook-fan-mode-osd$" },
  blur = true,
  ignore_alpha = 0.3,
})
LUA

omarchy-restart-hyprctl
