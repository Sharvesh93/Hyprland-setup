#!/usr/bin/env bash
# Wallpaper helper used by Hyprland keybindings and QuickShell.
# Delegates wallpaper + color application to theme-ctl for atomic updates.
#
#   wallpaper.sh init [path]   apply the last/current/default wallpaper or active theme
#   wallpaper.sh set <path>    apply one specific wallpaper
#   wallpaper.sh random        pick a random wallpaper
#   wallpaper.sh rofi          legacy rofi picker

set -Eeuo pipefail

WALL_DIR="${WALLPAPER_DIR:-$HOME/Pictures/Wallpapers}"
CURRENT_LINK="$HOME/.cache/current_wallpaper"
THEME_CTL="${THEME_CTL_BIN:-$HOME/.local/bin/theme-ctl}"

die() {
    printf 'Error: %s\n' "$1" >&2
    if command -v notify-send >/dev/null 2>&1 && [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        notify-send -u critical "Wallpaper" "$1" >/dev/null 2>&1 || true
    fi
    exit 1
}

list_wallpapers() {
    [[ -d "$WALL_DIR" ]] || return 0
    find "$WALL_DIR" -type f \
        \( \
            -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \
            -o -iname '*.webp' -o -iname '*.bmp' \
        \) -print | sort
}

random_wallpaper() {
    local -a candidates=()
    mapfile -t candidates < <(list_wallpapers)
    ((${#candidates[@]})) || die "No wallpapers found in $WALL_DIR"
    printf '%s\n' "${candidates[RANDOM % ${#candidates[@]}]}"
}

apply_via_ctl() {
    local target="$1"
    if [[ -x "$THEME_CTL" ]]; then
        exec "$THEME_CTL" wallpaper "$target"
    elif command -v theme-ctl >/dev/null 2>&1; then
        exec theme-ctl wallpaper "$target"
    else
        die "theme-ctl not found at $THEME_CTL"
    fi
}

case "${1:-init}" in
    init)
        if [[ -n "${2:-}" ]]; then
            apply_via_ctl "$2"
        elif [[ -e "$CURRENT_LINK" ]]; then
            apply_via_ctl "$(readlink -f -- "$CURRENT_LINK")"
        elif [[ -x "$THEME_CTL" ]]; then
            exec "$THEME_CTL" init
        else
            apply_via_ctl "$(random_wallpaper)"
        fi
        ;;
    set|apply)
        [[ $# -ge 2 ]] || die "Usage: wallpaper.sh set <path>"
        apply_via_ctl "$2"
        ;;
    random)
        apply_via_ctl "$(random_wallpaper)"
        ;;
    rofi)
        command -v rofi >/dev/null 2>&1 || die "rofi is not installed."
        selection="$(
            list_wallpapers |
            awk -F/ '{ print $NF "\t" $0 }' |
            rofi -dmenu -i -p "Wallpaper"
        )"
        [[ -n "$selection" ]] || exit 0
        apply_via_ctl "$(printf '%s\n' "$selection" | cut -f2-)"
        ;;
    *)
        die "Usage: wallpaper.sh <init [path]|set <path>|random|rofi>"
        ;;
esac
