#!/bin/bash
# Ensure Hyprland blurs behind the glassy ASUS Notebook Fan Mode OSD.
# Serialize callers with a non-blocking flock and publish the toggle atomically
# via mktemp+mv so Hyprland never reads a partial file and only one creator reloads hyprctl.
set -euo pipefail

file="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/toggles/hypr/io-github-andreizhvaleuski-asus-notebook-fan-mode-osd-glassy.lua"
dir="$(dirname "$file")"
lock="$dir/.io-github-andreizhvaleuski-asus-notebook-fan-mode-osd-glassy.lock"
tmp=""

cleanup() {
  if [[ -n $tmp ]]; then
    rm -f -- "$tmp"
  fi
}
trap cleanup EXIT

mkdir -p -- "$dir"

exec 9>"$lock"
if ! flock -n 9; then
  exit 0
fi

if [[ -f $file ]]; then
  exit 0
fi

tmp="$(mktemp "$dir/.osd-glassy.XXXXXX")"
cat >"$tmp" <<'LUA'
require("default.hypr.glass")()

hl.layer_rule({
  match = { namespace = "^io-github-andreizhvaleuski-asus-notebook-fan-mode-osd$" },
  blur = true,
  ignore_alpha = 0.3,
})
LUA

mv -f -- "$tmp" "$file"
tmp=""

omarchy-restart-hyprctl
