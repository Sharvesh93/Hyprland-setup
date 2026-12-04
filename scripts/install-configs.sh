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
        --mode) require_arg "$1" "$#" "${2:-}"; MODE="$2"; shift 2 ;;
        --with-nvim) WITH_NVIM=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        --components) require_arg "$1" "$#" "${2:-}"; FILTER_COMPONENTS="$2"; shift 2 ;;
        *) error "Unknown option for install-configs.sh: $1" ;;
    esac
done

[[ -d "$SOURCE_CONFIG" ]] || error "Source config directory not found: $SOURCE_CONFIG"
[[ "$MODE" == "replace" || "$MODE" == "preserve" ]] || error "Invalid mode '$MODE' (expected replace or preserve)."

if [[ -n "$FILTER_COMPONENTS" && -f "$REGISTRY_PATH" ]] && command -v python3 >/dev/null 2>&1; then
    python3 - "$REGISTRY_PATH" "$FILTER_COMPONENTS" <<'PY' || error "Invalid component selection in --components: $FILTER_COMPONENTS"
import json, sys
reg_path, flt = sys.argv[1], sys.argv[2]
with open(reg_path, "r", encoding="utf-8") as f:
    valid = {c.get("id") for c in json.load(f).get("components", []) if c.get("id")}
requested = [x.strip() for x in flt.split(",") if x.strip()]
unknown = [x for x in requested if x not in valid]
if not requested:
    print("ERROR: --components list is empty.", file=sys.stderr)
    sys.exit(1)
if unknown:
    print(f"ERROR: Unknown component ID(s): {', '.join(unknown)}. Valid: {', '.join(sorted(valid))}", file=sys.stderr)
    sys.exit(1)
PY
fi

want_component() {
    local cid="$1"
    [[ -z "$FILTER_COMPONENTS" ]] && return 0
    [[ ",$FILTER_COMPONENTS," == *",$cid,"* ]]
}

TRACK_TMP="$(mktemp -d)"
trap 'rm -rf -- "$TRACK_TMP"' EXIT

install_component_dir() {
    local cid="$1"
    local comp="$2"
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
                return 0
            fi
            deploy_tracked "$MODE" "$src" "$dst" "$TRACK_TMP/${cid}.files" "$TRACK_TMP/${cid}.dirs"
            success "Merged missing files into ~/.config/$comp (existing customizations preserved)"
            return 0
        fi
    fi

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would install ~/.config/$comp"
        return 0
    fi

    deploy_tracked "$MODE" "$src" "$dst" "$TRACK_TMP/${cid}.files" "$TRACK_TMP/${cid}.dirs"
    success "Installed ~/.config/$comp"
}

install_lock_idle_files() {
    local cid="lock_idle"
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
            deploy_tracked "$MODE" "$src" "$dst" "$TRACK_TMP/${cid}.files" "$TRACK_TMP/${cid}.dirs"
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

configure_optional_omarchy() {
    # Isolated optional compatibility hook ONLY when Omarchy is installed on the host.
    [[ "${MINIMAL_SKIP_OMARCHY:-0}" == "1" ]] && return 0
    if [[ -d /usr/share/omarchy ]] || command -v omarchy-toggle-bar >/dev/null 2>&1; then
        local toggle_dir="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/toggles"
        if [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] Detected optional Omarchy environment; would hide Omarchy top bar ($toggle_dir/bar-off)"
        else
            mkdir -p "$toggle_dir"
            : > "$toggle_dir/bar-off"
            if command -v omarchy-shell >/dev/null 2>&1; then
                omarchy-shell -q omarchy.bar syncHidden >/dev/null 2>&1 || true
            fi
            success "Applied optional Omarchy top-bar compatibility toggle."
        fi
    fi
}

suppress_duplicate_bars() {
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

    configure_optional_omarchy

    append_marked_block \
        "$TARGET_CONFIG/hypr/autostart.lua" \
        "-- >>> minimal-arch-quickshell >>>" \
        "Minimal Arch QuickShell startup hook" \
'-- >>> minimal-arch-quickshell >>>
hl.on("hyprland.start", function()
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
        : > "$TRACK_TMP/${cid}.files.empty"
        : > "$TRACK_TMP/${cid}.dirs.empty"
        local f_arg="$TRACK_TMP/${cid}.files"
        local d_arg="$TRACK_TMP/${cid}.dirs"
        [[ -f "$f_arg" ]] || f_arg="$TRACK_TMP/${cid}.files.empty"
        [[ -f "$d_arg" ]] || d_arg="$TRACK_TMP/${cid}.dirs.empty"
        "$MANIFEST_CTL" record-ownership "$cid" "$MODE" "$f_arg" "$d_arg" >/dev/null
    fi
}

log "Installing configurations (mode: $MODE)..."
if [[ "$DRY_RUN" == false ]]; then
    mkdir -p "$TARGET_CONFIG" "$LOCAL_BIN" "$MINIMAL_STATE_DIR"
    [[ -x "$MANIFEST_CTL" ]] && "$MANIFEST_CTL" init --mode "$MODE" >/dev/null
fi

if want_component "hyprland"; then
    install_component_dir "hyprland" "hypr"
    install_component_dir "hyprland" "fastfetch"
    if [[ "$DRY_RUN" == false && -d "$TARGET_CONFIG/hypr" ]]; then
        find "$TARGET_CONFIG/hypr" -type f -name '*.sh' -exec chmod +x {} + 2>/dev/null || true
    fi
    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would install pkg-lib.sh, pkg-install, and pkg-remove to $LOCAL_BIN"
    else
        deploy_tracked "$MODE" "$SCRIPT_DIR/scripts/pkg-lib.sh" "$LOCAL_BIN/pkg-lib.sh" "$TRACK_TMP/hyprland.files" "$TRACK_TMP/hyprland.dirs"
        deploy_tracked "$MODE" "$SCRIPT_DIR/scripts/pkg-install.sh" "$LOCAL_BIN/pkg-install" "$TRACK_TMP/hyprland.files" "$TRACK_TMP/hyprland.dirs"
        deploy_tracked "$MODE" "$SCRIPT_DIR/scripts/pkg-remove.sh" "$LOCAL_BIN/pkg-remove" "$TRACK_TMP/hyprland.files" "$TRACK_TMP/hyprland.dirs"
        chmod 755 "$LOCAL_BIN/pkg-lib.sh" "$LOCAL_BIN/pkg-install" "$LOCAL_BIN/pkg-remove" 2>/dev/null || true
        success "Installed pkg-lib.sh, pkg-install, and pkg-remove to $LOCAL_BIN"
    fi
    record_comp "hyprland"
fi

if want_component "lock_idle"; then
    if ! want_component "hyprland"; then
        install_lock_idle_files
    else
        # Lock/idle files are deployed alongside hypr/; claim only lock_idle's two files cleanly if present
        if [[ "$DRY_RUN" == false ]]; then
            for f in hyprlock.conf hypridle.conf; do
                if [[ -f "$TARGET_CONFIG/hypr/$f" ]] && { [[ "$MODE" == "replace" ]] || grep -qx "$TARGET_CONFIG/hypr/$f" "$TRACK_TMP/hyprland.files" 2>/dev/null; }; then
                    printf '%s\n' "$TARGET_CONFIG/hypr/$f" >> "$TRACK_TMP/lock_idle.files"
                fi
            done
        fi
    fi
    record_comp "lock_idle"
fi

if want_component "quickshell"; then
    install_component_dir "quickshell" "quickshell"
    record_comp "quickshell"
fi

if want_component "rofi"; then
    install_component_dir "rofi" "rofi"
    if [[ "$DRY_RUN" == false && -d "$TARGET_CONFIG/rofi" ]]; then
        find "$TARGET_CONFIG/rofi" -type f -name '*.sh' -exec chmod +x {} + 2>/dev/null || true
    fi
    record_comp "rofi"
fi

if want_component "kitty"; then
    install_component_dir "kitty" "kitty"
    record_comp "kitty"
fi

if want_component "swaync"; then
    install_component_dir "swaync" "swaync"
    record_comp "swaync"
fi

if want_component "zsh"; then
    install_component_dir "zsh" "zsh"
    install_zshrc
    record_comp "zsh"
fi

if want_component "gtk_fonts"; then
    install_component_dir "gtk_fonts" "gtk-3.0"
    install_component_dir "gtk_fonts" "gtk-4.0"
    install_component_dir "gtk_fonts" "fontconfig"
    record_comp "gtk_fonts"
fi

if want_component "themes"; then
    install_component_dir "themes" "matugen"
    install_component_dir "themes" "themes"
    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would install theme-ctl and wallpaper.sh to $LOCAL_BIN"
    else
        deploy_tracked "$MODE" "$SCRIPT_DIR/scripts/theme-ctl.sh" "$LOCAL_BIN/theme-ctl" "$TRACK_TMP/themes.files" "$TRACK_TMP/themes.dirs"
        deploy_tracked "$MODE" "$SCRIPT_DIR/scripts/wallpaper.sh" "$LOCAL_BIN/wallpaper.sh" "$TRACK_TMP/themes.files" "$TRACK_TMP/themes.dirs"
        chmod 755 "$LOCAL_BIN/theme-ctl" "$LOCAL_BIN/wallpaper.sh" 2>/dev/null || true
        success "Installed theme-ctl and wallpaper.sh to $LOCAL_BIN"
    fi
    record_comp "themes"
fi

# Dynamically install any newly added components declared in components.json
if [[ -f "$REGISTRY_PATH" ]] && command -v python3 >/dev/null 2>&1; then
    while IFS=$'\t' read -r cid cfg_sub; do
        [[ -n "$cid" && -n "$cfg_sub" ]] || continue
        want_component "$cid" || continue
        install_component_dir "$cid" "$cfg_sub"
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
            mkdir -p "$TARGET_CONFIG/matugen/generated"
            if [[ -L "$THEME_LINK" && "$(readlink -- "$THEME_LINK" || true)" == "$TARGET_CONFIG/matugen/generated" ]]; then
                info "Hyprland themes symlink already configured."
            elif [[ -e "$THEME_LINK" && "$MODE" == "preserve" ]]; then
                info "Preserving existing ~/.config/hypr/themes."
            else
                ln -sfn "$TARGET_CONFIG/matugen/generated" "$THEME_LINK"
                success "Configured Hyprland themes symlink."
                if want_component "hyprland"; then
                    "$MANIFEST_CTL" record-file "hyprland" "$THEME_LINK" >/dev/null || true
                else
                    "$MANIFEST_CTL" record-file "themes" "$THEME_LINK" >/dev/null || true
                fi
            fi
        fi
    fi

    if want_component "gtk_fonts" && command -v fc-cache >/dev/null 2>&1; then
        fc-cache -f >/dev/null 2>&1 || true
    fi
fi

if want_component "quickshell" || want_component "hyprland"; then
    suppress_duplicate_bars
fi

success "Configuration installation completed."
