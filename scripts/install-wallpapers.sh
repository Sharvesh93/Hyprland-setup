#!/usr/bin/env bash
# Idempotent wallpaper installer and initial theme applier for Minimal Arch.

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"

SOURCE_WALLPAPERS="$SCRIPT_DIR/Wallpapers"
TARGET_WALLPAPERS="${WALLPAPER_DIR:-$HOME/Pictures/Wallpapers}"
THEME_CTL="${THEME_CTL_BIN:-$HOME/.local/bin/theme-ctl}"

DRY_RUN=false
FORCE_INIT=false

while (( $# > 0 )); do
    case "$1" in
        --dry-run) DRY_RUN=true; shift ;;
        --force-init) FORCE_INIT=true; shift ;;
        *) error "Unknown option for install-wallpapers.sh: $1" ;;
    esac
done

[[ -d "$SOURCE_WALLPAPERS" ]] || error "Wallpaper directory not found: $SOURCE_WALLPAPERS"

log "Installing wallpapers into $TARGET_WALLPAPERS..."

if [[ "$DRY_RUN" == true ]]; then
    info "[dry-run] Would copy missing/updated wallpapers to $TARGET_WALLPAPERS"
    info "[dry-run] Would initialize theme via $THEME_CTL"
    exit 0
fi

mkdir -p "$TARGET_WALLPAPERS"

# Preserve user-added wallpapers in TARGET_WALLPAPERS while adding repo wallpapers.
copied=0
for src_file in "$SOURCE_WALLPAPERS"/*; do
    [[ -f "$src_file" ]] || continue
    base="$(basename "$src_file")"
    dst_file="$TARGET_WALLPAPERS/$base"
    if [[ ! -f "$dst_file" ]] || ! cmp -s "$src_file" "$dst_file"; then
        cp -a -- "$src_file" "$dst_file"
        ((copied++)) || true
    fi
done

if (( copied > 0 )); then
    success "Installed/updated $copied wallpaper(s) in $TARGET_WALLPAPERS."
else
    info "All bundled wallpapers already present in $TARGET_WALLPAPERS."
fi

# Apply initial or active theme (skip re-applying if already active unless --force-init)
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/minimal-arch"
ACTIVE_FILE="$STATE_DIR/active-theme"
ACTIVE_WALLPAPER_FILE="$STATE_DIR/active-wallpaper"
if [[ -x "$THEME_CTL" ]]; then
    if [[ "$FORCE_INIT" == true || ! -s "$ACTIVE_FILE" || ( ! -s "$ACTIVE_WALLPAPER_FILE" && ! -e "$HOME/.cache/current_wallpaper" ) ]]; then
        log "Initializing active theme and Matugen tokens..."
        if "$THEME_CTL" init; then
            success "Theme initialized."
        else
            warn "Theme initialization returned non-zero; run '$THEME_CTL init' inside your session."
        fi
    else
        info "Active theme already initialized ($(cat "$ACTIVE_FILE")); syncing wallpaper and templates."
        "$THEME_CTL" init >/dev/null 2>&1 || true
    fi
    "$THEME_CTL" wallpapers-json >/dev/null 2>&1 || true
else
    warn "theme-ctl not found at $THEME_CTL; skipping initial theme application."
fi
