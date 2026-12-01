#!/usr/bin/env bash
# Detect and launch the best available terminal, web browser, or file manager.
# Usage: launch-app.sh <terminal|browser|files>

set -euo pipefail

notify_missing() {
    local kind="$1"
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -u normal "Launcher" "No $kind application found on PATH." >/dev/null 2>&1 || true
    fi
    printf 'Error: no %s application found.\n' "$kind" >&2
    exit 1
}

launch_first() {
    local cmd
    for cmd in "$@"; do
        [[ -n "$cmd" ]] || continue
        if command -v "$cmd" >/dev/null 2>&1; then
            exec "$cmd"
        fi
    done
    return 1
}

case "${1:-}" in
    terminal)
        launch_first "${TERMINAL:-}" xdg-terminal-exec kitty ghostty alacritty foot wezterm \
            || notify_missing "terminal"
        ;;
    browser)
        if [[ -n "${BROWSER:-}" ]] && command -v "$BROWSER" >/dev/null 2>&1; then
            exec "$BROWSER"
        fi
        if command -v xdg-settings >/dev/null 2>&1 && command -v gtk-launch >/dev/null 2>&1; then
            default_desktop="$(xdg-settings get default-web-browser 2>/dev/null || true)"
            if [[ -n "$default_desktop" && "$default_desktop" == *.desktop ]]; then
                exec gtk-launch "${default_desktop%.desktop}"
            fi
        fi
        launch_first zen-browser firefox chromium google-chrome-stable brave vivaldi \
            || notify_missing "web browser"
        ;;
    files)
        launch_first "${FILE_MANAGER:-}" nautilus thunar dolphin pcmanfm nemo \
            || notify_missing "file manager"
        ;;
    *)
        printf 'Usage: launch-app.sh <terminal|browser|files>\n' >&2
        exit 1
        ;;
esac
