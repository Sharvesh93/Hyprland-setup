#!/usr/bin/env bash
# Scenario-aware, idempotent, component-tracked configuration installer for Minimal Arch.

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"

SOURCE_CONFIG="$SCRIPT_DIR/config"
TARGET_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
LOCAL_BIN="${HOME}/.local/bin"
REGISTRY_PATH="$SCRIPT_DIR/components.json"
MANIFEST_CTL="$SCRIPT_DIR/scripts/manifest.sh"

MODE="replace" # replace | preserve
WITH_NVIM=false
DRY_RUN=false
FILTER_COMPONENTS=""

while (( $# > 0 )); do
    case "$1" in
        --mode) MODE="$2"; shift 2 ;;
        --with-nvim) WITH_NVIM=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        --components) FILTER_COMPONENTS="$2"; shift 2 ;;
        *) error "Unknown option for install-configs.sh: $1" ;;
    esac
done

[[ -d "$SOURCE_CONFIG" ]] || error "Source config directory not found: $SOURCE_CONFIG"
[[ "$MODE" == "replace" || "$MODE" == "preserve" ]] || error "Invalid mode '$MODE' (expected replace or preserve)."

want_component() {
    local cid="$1"
    [[ -z "$FILTER_COMPONENTS" ]] && return 0
    [[ ",$FILTER_COMPONENTS," == *",$cid,"* ]]
}

install_component_dir() {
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

install_lock_idle_files() {
    mkdir -p "$TARGET_CONFIG/hypr"
    local f
    for f in hyprlock.conf hypridle.conf; do
        local src="$SOURCE_CONFIG/hypr/$f"
        local dst="$TARGET_CONFIG/hypr/$f"
        [[ -f "$src" ]] || continue
        if [[ -f "$dst" && "$MODE" == "preserve" ]]; then
            info "Preserving existing ~/.config/hypr/$f"
        elif [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] Would install ~/.config/hypr/$f"
        else
            cp -a "$src" "$dst"
            success "Installed ~/.config/hypr/$f"
        fi
    done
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

append_marked_block() {
    local target_file="$1"
    local begin_marker="$2"
    local description="$3"
    local block_content="$4"

    if [[ "$MODE" != "preserve" || ! -f "$target_file" ]]; then
        return 0
    fi
    if grep -qF -- "$begin_marker" "$target_file"; then
        info "$(basename "$target_file") already includes $description."
    elif [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would append $description to $target_file"
    else
        printf '\n%s\n' "$block_content" >> "$target_file"
        success "Added $description to $target_file"
    fi
}

suppress_duplicate_bars() {
    if [[ -d /usr/share/omarchy ]] || command -v omarchy-toggle-bar >/dev/null 2>&1; then
        local toggle_dir="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/toggles"
        if [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] Would enable Omarchy bar-off flag ($toggle_dir/bar-off)"
        else
            mkdir -p "$toggle_dir"
            : > "$toggle_dir/bar-off"
            if command -v omarchy-shell >/dev/null 2>&1; then
                omarchy-shell -q omarchy.bar syncHidden >/dev/null 2>&1 || true
            fi
            success "Suppressed Omarchy top bar persistently (bar-off)."
        fi
    fi

    if command -v systemctl >/dev/null 2>&1 && systemctl --user is-enabled waybar.service >/dev/null 2>&1; then
        if [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] Would disable waybar.service user unit"
        else
            systemctl --user disable --now waybar.service >/dev/null 2>&1 || true
            success "Disabled legacy waybar.service."
        fi
    fi
    if [[ "$DRY_RUN" == false ]]; then
        pkill -x waybar >/dev/null 2>&1 || true
    fi

    append_marked_block \
        "$TARGET_CONFIG/hypr/autostart.lua" \
        "-- >>> minimal-arch-quickshell >>>" \
        "Minimal Arch QuickShell startup hook" \
'-- >>> minimal-arch-quickshell >>>
hl.on("hyprland.start", function()
  hl.exec_cmd("mkdir -p ~/.local/state/omarchy/toggles && touch ~/.local/state/omarchy/toggles/bar-off && (omarchy-shell -q omarchy.bar syncHidden >/dev/null 2>&1 || true)")
  hl.exec_cmd("qs -n -p ~/.config/quickshell/shell.qml")
end)
-- <<< minimal-arch-quickshell <<<'

    append_marked_block \
        "$TARGET_CONFIG/hypr/looknfeel.lua" \
        "-- >>> minimal-arch-glass >>>" \
        "minimal-island glass layer rule" \
'-- >>> minimal-arch-glass >>>
hl.layer_rule({
  name = "minimal-island-glass",
  match = { namespace = "^minimal-island$" },
  blur = true,
  ignore_alpha = 0.14,
  no_anim = true,
  animation = "none",
})
-- <<< minimal-arch-glass <<<'
}

record_comp() {
    local cid="$1"
    if [[ "$DRY_RUN" == false && -x "$MANIFEST_CTL" ]]; then
        "$MANIFEST_CTL" record-component "$cid" "$MODE" >/dev/null 2>&1 || true
    fi
}

log "Installing configurations (mode: $MODE)..."
if [[ "$DRY_RUN" == false ]]; then
    mkdir -p "$TARGET_CONFIG" "$TARGET_CONFIG/matugen/generated" "$LOCAL_BIN" "$MINIMAL_STATE_DIR"
    [[ -x "$MANIFEST_CTL" ]] && "$MANIFEST_CTL" init --mode "$MODE" >/dev/null 2>&1 || true
fi

if want_component "hyprland"; then
    install_component_dir "hypr"
    install_component_dir "fastfetch"
    record_comp "hyprland"
fi

if want_component "lock_idle"; then
    if ! want_component "hyprland"; then
        install_lock_idle_files
    fi
    record_comp "lock_idle"
fi

if want_component "quickshell"; then
    install_component_dir "quickshell"
    record_comp "quickshell"
fi

if want_component "rofi"; then
    install_component_dir "rofi"
    record_comp "rofi"
fi

if want_component "kitty"; then
    install_component_dir "kitty"
    record_comp "kitty"
fi

if want_component "swaync"; then
    install_component_dir "swaync"
    record_comp "swaync"
fi

if want_component "zsh"; then
    install_component_dir "zsh"
    install_zshrc
    record_comp "zsh"
fi

if want_component "gtk_fonts"; then
    install_component_dir "gtk-3.0"
    install_component_dir "gtk-4.0"
    install_component_dir "fontconfig"
    record_comp "gtk_fonts"
fi

if want_component "themes"; then
    install_component_dir "matugen"
    install_component_dir "themes"
    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would install theme-ctl and wallpaper.sh to $LOCAL_BIN"
    else
        install -Dm755 "$SCRIPT_DIR/scripts/theme-ctl.sh" "$LOCAL_BIN/theme-ctl"
        install -Dm755 "$SCRIPT_DIR/scripts/wallpaper.sh" "$LOCAL_BIN/wallpaper.sh"
        success "Installed theme-ctl and wallpaper.sh to $LOCAL_BIN"
    fi
    record_comp "themes"
fi

# Dynamically install any newly added components declared in components.json
if [[ -f "$REGISTRY_PATH" ]] && command -v python3 >/dev/null 2>&1; then
    while IFS=$'\t' read -r cid cfg_sub; do
        [[ -n "$cid" && -n "$cfg_sub" ]] || continue
        want_component "$cid" || continue
        install_component_dir "$cfg_sub"
        record_comp "$cid"
    done < <(
        python3 - "$REGISTRY_PATH" <<'PY'
import json, sys
known = {"hyprland","quickshell","rofi","kitty","swaync","zsh","neovim","lock_idle","themes","gtk_fonts"}
with open(sys.argv[1], "r", encoding="utf-8") as f:
    for c in json.load(f).get("components", []):
        cid = c.get("id", "")
        if not cid or cid in known:
            continue
        for rp in c.get("repo_paths", []):
            if rp.startswith("config/"):
                sub = rp.split("/", 2)[1]
                print(f"{cid}\t{sub}")
PY
    )
fi

if [[ "$DRY_RUN" == false ]]; then
    if want_component "hyprland" || want_component "themes"; then
        THEME_LINK="$TARGET_CONFIG/hypr/themes"
        if [[ -d "$TARGET_CONFIG/hypr" ]]; then
            if [[ -L "$THEME_LINK" && "$(readlink -- "$THEME_LINK" || true)" == "$TARGET_CONFIG/matugen/generated" ]]; then
                info "Hyprland themes symlink already configured."
            else
                ln -sfn "$TARGET_CONFIG/matugen/generated" "$THEME_LINK"
                success "Configured Hyprland themes symlink."
            fi
        fi
    fi

    for d in "$TARGET_CONFIG/rofi" "$TARGET_CONFIG/hypr"; do
        [[ -d "$d" ]] && find "$d" -type f -name '*.sh' -exec chmod +x {} + 2>/dev/null || true
    done

    if want_component "gtk_fonts" && command -v fc-cache >/dev/null 2>&1; then
        fc-cache -f >/dev/null 2>&1 || true
    fi
fi

if want_component "quickshell" || want_component "hyprland"; then
    suppress_duplicate_bars
fi

success "Configuration installation completed."
