#!/usr/bin/env bash
# Scenario-aware, idempotent configuration installer for Minimal Arch.

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"

SOURCE_CONFIG="$SCRIPT_DIR/config"
TARGET_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
LOCAL_BIN="${HOME}/.local/bin"

MODE="replace" # replace | preserve
WITH_NVIM=false
DRY_RUN=false

while (( $# > 0 )); do
    case "$1" in
        --mode) MODE="$2"; shift 2 ;;
        --with-nvim) WITH_NVIM=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        *) error "Unknown option for install-configs.sh: $1" ;;
    esac
done

[[ -d "$SOURCE_CONFIG" ]] || error "Source config directory not found: $SOURCE_CONFIG"
[[ "$MODE" == "replace" || "$MODE" == "preserve" ]] || error "Invalid mode '$MODE' (expected replace or preserve)."

CORE_COMPONENTS=(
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
    fastfetch
)

install_component() {
    local comp="$1"
    local src="$SOURCE_CONFIG/$comp"
    local dst="$TARGET_CONFIG/$comp"

    [[ -d "$src" ]] || return 0

    if [[ -e "$dst" || -L "$dst" ]]; then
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
            "$src" "$dst" >/dev/null 2>&1; then
            info "~/.config/$comp is already up to date."
            return 0
        fi

        if [[ "$MODE" == "preserve" ]]; then
            # Copy only missing files into existing directory, never overwriting user files
            if [[ "$DRY_RUN" == true ]]; then
                info "[dry-run] Would merge missing files into ~/.config/$comp (preserving existing files)"
            else
                mkdir -p "$dst"
                cp -an "$src/." "$dst/"
                success "Merged missing files into ~/.config/$comp (existing customizations preserved)"
            fi
            return 0
        fi
    fi

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would install ~/.config/$comp"
        return 0
    fi

    mkdir -p "$dst"
    cp -a "$src/." "$dst/"
    success "Installed ~/.config/$comp"
}

install_zshrc() {
    local target_zshrc="$HOME/.zshrc"
    local begin_marker="# >>> minimal-arch-zsh >>>"
    local end_marker="# <<< minimal-arch-zsh <<<"
    local source_line='[[ -r "${XDG_CONFIG_HOME:-$HOME/.config}/zsh/zshrc" ]] && source "${XDG_CONFIG_HOME:-$HOME/.config}/zsh/zshrc"'

    if [[ ! -f "$target_zshrc" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] Would install ~/.zshrc"
        else
            cat > "$target_zshrc" <<EOF
$begin_marker
$source_line
$end_marker
EOF
            success "Created ~/.zshrc"
        fi
        return 0
    fi

    if grep -qF "$begin_marker" "$target_zshrc"; then
        info "~/.zshrc already includes the Minimal Arch Zsh block."
        return 0
    fi

    if [[ "$MODE" == "replace" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] Would install ~/.zshrc"
        else
            cat > "$target_zshrc" <<EOF
$begin_marker
$source_line
$end_marker
EOF
            success "Updated ~/.zshrc"
        fi
    else
        if [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] Would append Minimal Arch Zsh source block to existing ~/.zshrc"
        else
            printf '\n%s\n%s\n%s\n' "$begin_marker" "$source_line" "$end_marker" >> "$target_zshrc"
            success "Appended Minimal Arch Zsh block to existing ~/.zshrc"
        fi
    fi
}

log "Installing configurations (mode: $MODE)..."
if [[ "$DRY_RUN" == false ]]; then
    mkdir -p "$TARGET_CONFIG" "$TARGET_CONFIG/matugen/generated" "$LOCAL_BIN" "$MINIMAL_STATE_DIR"
fi

for comp in "${CORE_COMPONENTS[@]}"; do
    install_component "$comp"
done

install_zshrc

# Install CLI helpers to ~/.local/bin
if [[ "$DRY_RUN" == true ]]; then
    info "[dry-run] Would install theme-ctl and wallpaper.sh to $LOCAL_BIN"
else
    install -Dm755 "$SCRIPT_DIR/scripts/theme-ctl.sh" "$LOCAL_BIN/theme-ctl"
    install -Dm755 "$SCRIPT_DIR/scripts/wallpaper.sh" "$LOCAL_BIN/wallpaper.sh"
    success "Installed theme-ctl and wallpaper.sh to $LOCAL_BIN"
fi

# Maintain ~/.config/hypr/themes symlink cleanly
THEME_LINK="$TARGET_CONFIG/hypr/themes"
if [[ "$DRY_RUN" == false ]]; then
    if [[ -L "$THEME_LINK" && "$(readlink -- "$THEME_LINK" || true)" == "$TARGET_CONFIG/matugen/generated" ]]; then
        info "Hyprland themes symlink already configured."
    else
        ln -sfn "$TARGET_CONFIG/matugen/generated" "$THEME_LINK"
        success "Configured Hyprland themes symlink."
    fi

    find "$TARGET_CONFIG/rofi" "$TARGET_CONFIG/hypr" -type f -name '*.sh' \
        -exec chmod +x {} + 2>/dev/null || true

    if command -v fc-cache >/dev/null 2>&1; then
        fc-cache -f >/dev/null 2>&1 || true
    fi
fi

success "Configuration installation completed."
