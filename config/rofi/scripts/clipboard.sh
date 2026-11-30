#!/usr/bin/env bash
# Clipboard history picker using cliphist + rofi.

set -euo pipefail

if ! command -v cliphist >/dev/null 2>&1; then
    notify-send "Clipboard" "cliphist is not installed." 2>/dev/null || true
    exit 1
fi

selection="$(cliphist list | rofi -dmenu -i -p "Clipboard")"
[[ -n "$selection" ]] || exit 0
printf '%s\n' "$selection" | cliphist decode | wl-copy
