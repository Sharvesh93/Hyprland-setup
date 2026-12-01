#!/usr/bin/env bash
# Screenshot helper supporting area selection and fullscreen capture.
# Saves to ~/Pictures/Screenshots, copies to clipboard, and sends a notification.
# Usage: screenshot.sh <area|full>

set -euo pipefail

SAVE_DIR="${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots"
mkdir -p "$SAVE_DIR"
FILE="$SAVE_DIR/$(date '+%Y-%m-%d_%H-%M-%S').png"

notify_err() {
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -u critical "Screenshot" "$1" >/dev/null 2>&1 || true
    fi
    printf 'Error: %s\n' "$1" >&2
    exit 1
}

command -v grim >/dev/null 2>&1 || notify_err "grim is not installed."

case "${1:-area}" in
    area)
        command -v slurp >/dev/null 2>&1 || notify_err "slurp is not installed."
        # Exit cleanly when user cancels selection with Escape
        GEOM="$(slurp -d 2>/dev/null || true)"
        [[ -n "$GEOM" ]] || exit 0
        grim -g "$GEOM" "$FILE"
        ;;
    full)
        grim "$FILE"
        ;;
    *)
        printf 'Usage: screenshot.sh <area|full>\n' >&2
        exit 1
        ;;
esac

[[ -s "$FILE" ]] || notify_err "Screenshot file was not created."

if command -v wl-copy >/dev/null 2>&1; then
    wl-copy < "$FILE" || true
fi

if command -v notify-send >/dev/null 2>&1; then
    notify-send -i "$FILE" "Screenshot saved" "$(basename "$FILE") (copied to clipboard)" >/dev/null 2>&1 || true
fi
