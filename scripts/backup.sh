#!/usr/bin/env bash
# Smart, diff-aware backup and rollback helper for Minimal Arch configs.
#
# Usage:
#   backup.sh [--source-config <dir>] [--with-nvim] [--dry-run]
#   backup.sh --restore <backup-dir> [--dry-run]

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP_ROOT="${BACKUP_ROOT:-$HOME/.config-backup}"
SOURCE_CONFIG="$SCRIPT_DIR/config"
WITH_NVIM=false
DRY_RUN=false
RESTORE_DIR=""
REASON="install"

while (( $# > 0 )); do
    case "$1" in
        --source-config) SOURCE_CONFIG="$2"; shift 2 ;;
        --with-nvim) WITH_NVIM=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        --restore) RESTORE_DIR="$2"; shift 2 ;;
        --reason) REASON="$2"; shift 2 ;;
        *) error "Unknown backup option: $1" ;;
    esac
done

restore_backup() {
    local dir="$1"
    [[ -d "$dir" ]] || error "Backup directory not found: $dir"

    local manifest="$dir/manifest.tsv"
    if [[ -f "$manifest" ]]; then
        log "Restoring configuration from manifest in $dir..."
        local kind rel_path
        while IFS=$'\t' read -r kind rel_path; do
            [[ -n "$kind" && -n "$rel_path" ]] || continue
            local src="$dir/$rel_path"
            local dst="$HOME/$rel_path"
            if [[ "$DRY_RUN" == true ]]; then
                info "[dry-run] Would restore $dst from $src"
                continue
            fi
            if [[ "$kind" == "dir" && -d "$src" ]]; then
                mkdir -p "$(dirname "$dst")"
                rm -rf -- "$dst"
                cp -a -- "$src" "$dst"
                success "Restored directory ~/$rel_path"
            elif [[ "$kind" == "file" && -f "$src" ]]; then
                mkdir -p "$(dirname "$dst")"
                cp -a -- "$src" "$dst"
                success "Restored file ~/$rel_path"
            fi
        done < "$manifest"
    else
        warn "No manifest.tsv found in $dir; restoring known entries."
        for entry in "$dir"/*; do
            [[ -e "$entry" ]] || continue
            local base
            base="$(basename "$entry")"
            if [[ "$base" == ".zshrc" || "$base" == ".gtkrc-2.0" ]]; then
                if [[ "$DRY_RUN" == true ]]; then
                    info "[dry-run] Would restore $HOME/$base"
                else
                    cp -a -- "$entry" "$HOME/$base"
                    success "Restored ~/$base"
                fi
            elif [[ -d "$entry" ]]; then
                if [[ "$DRY_RUN" == true ]]; then
                    info "[dry-run] Would restore $CONFIG_HOME/$base"
                else
                    mkdir -p "$CONFIG_HOME"
                    rm -rf -- "$CONFIG_HOME/$base"
                    cp -a -- "$entry" "$CONFIG_HOME/$base"
                    success "Restored ~/.config/$base"
                fi
            fi
        done
    fi
}

if [[ -n "$RESTORE_DIR" ]]; then
    restore_backup "$RESTORE_DIR"
    exit 0
fi

TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"
BACKUP_DIR="$BACKUP_ROOT/$TIMESTAMP"
MANIFEST_FILE="$BACKUP_DIR/manifest.tsv"
FOUND=false

CONFIG_NAMES=(
    hypr
    quickshell
    matugen
    rofi
    kitty
    swaync
    zsh
    themes
    gtk-3.0
    gtk-4.0
    fontconfig
)
[[ "$WITH_NVIM" == true ]] && CONFIG_NAMES+=(nvim)

ensure_backup_dir() {
    if [[ "$FOUND" == false ]]; then
        if [[ "$DRY_RUN" == false ]]; then
            mkdir -p "$BACKUP_DIR"
            : > "$MANIFEST_FILE"
        fi
        FOUND=true
    fi
}

backup_config_dir() {
    local name="$1"
    local dst="$CONFIG_HOME/$name"
    local src="$SOURCE_CONFIG/$name"

    [[ -e "$dst" || -L "$dst" ]] || return 0

    # Skip backup if directory contents (excluding runtime-generated theme artifacts)
    # are already identical, keeping re-runs idempotent.
    if [[ -d "$dst" && -d "$src" ]] && diff -qr \
        --exclude='themes' \
        --exclude='generated' \
        --exclude='colors.json' \
        --exclude='Colors.qml' \
        --exclude='colors.conf' \
        --exclude='colors.lua' \
        --exclude='colors.css' \
        --exclude='theme.zsh' \
        --exclude='wallpaper-select.rasi' \
        --exclude='lazy-lock.json' \
        "$src" "$dst" >/dev/null 2>&1; then
        info "$name is unchanged; skipping backup."
        return 0
    fi

    ensure_backup_dir
    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would back up ~/.config/$name -> $BACKUP_DIR/.config/$name"
        return 0
    fi

    mkdir -p "$BACKUP_DIR/.config"
    cp -a -- "$dst" "$BACKUP_DIR/.config/$name"
    printf 'dir\t.config/%s\n' "$name" >> "$MANIFEST_FILE"
    success "Backed up ~/.config/$name"
}

backup_home_file() {
    local rel="$1"
    local dst="$HOME/$rel"
    [[ -f "$dst" ]] || return 0

    if [[ "$rel" == ".zshrc" ]] && grep -qF "# >>> minimal-arch-zsh >>>" "$dst"; then
        if [[ "$(wc -l < "$dst")" -le 5 ]]; then
            info "~/.zshrc is already managed and unchanged; skipping backup."
            return 0
        fi
        local last_bak=""
        [[ -r "$MINIMAL_STATE_DIR/last-backup" ]] && last_bak="$(<"$MINIMAL_STATE_DIR/last-backup")"
        if [[ -n "$last_bak" && -f "$last_bak/$rel" ]] && cmp -s "$dst" "$last_bak/$rel"; then
            info "~/.zshrc is unchanged since previous backup; skipping duplicate backup."
            return 0
        fi
    fi

    ensure_backup_dir
    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would back up ~/$rel -> $BACKUP_DIR/$rel"
        return 0
    fi

    mkdir -p "$(dirname "$BACKUP_DIR/$rel")"
    cp -a -- "$dst" "$BACKUP_DIR/$rel"
    printf 'file\t%s\n' "$rel" >> "$MANIFEST_FILE"
    success "Backed up ~/$rel"
}

log "Checking existing configuration for backup..."

for name in "${CONFIG_NAMES[@]}"; do
    backup_config_dir "$name"
done
backup_home_file ".zshrc"

if [[ "$FOUND" == true ]]; then
    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Backup would be stored at: $BACKUP_DIR"
    else
        success "Backup saved to: $BACKUP_DIR"
        mkdir -p "$MINIMAL_STATE_DIR"
        printf '%s\n' "$BACKUP_DIR" > "$MINIMAL_STATE_DIR/last-backup" 2>/dev/null || true
        if [[ -x "$SCRIPT_DIR/scripts/manifest.sh" ]]; then
            "$SCRIPT_DIR/scripts/manifest.sh" record-backup "$BACKUP_DIR" "$REASON" >/dev/null 2>&1 || true
        fi
    fi
else
    info "No conflicting changes detected; no backup required."
fi
