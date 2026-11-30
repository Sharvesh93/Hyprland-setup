#!/usr/bin/env bash
# Print formatted battery status for hyprlock across BAT0/BAT1/etc.

set -euo pipefail

shopt -s nullglob
bats=(/sys/class/power_supply/BAT*)

if (( ${#bats[@]} == 0 )); then
    exit 0
fi

bat="${bats[0]}"
cap="$(cat "$bat/capacity" 2>/dev/null || echo "")"
stat="$(cat "$bat/status" 2>/dev/null || echo "")"

[[ -n "$cap" ]] || exit 0

if [[ "$stat" == "Charging" ]]; then
    icon="󰂄"
elif [[ "$cap" -ge 85 ]]; then
    icon="󰂂"
elif [[ "$cap" -ge 55 ]]; then
    icon="󰁾"
elif [[ "$cap" -ge 25 ]]; then
    icon="󰁼"
else
    icon="󰁺"
fi

printf '%s %s%%\n' "$icon" "$cap"
