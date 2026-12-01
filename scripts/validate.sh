#!/usr/bin/env bash
# Post-installation validation for Minimal Arch configs and tooling.

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
LOCAL_BIN="$HOME/.local/bin"

FAILURES=0

check_file() {
    local path="$1"
    if [[ -s "$path" ]]; then
        success "Found $path"
    else
        warn "Missing or empty: $path"
        ((FAILURES++)) || true
    fi
}

log "Validating installed files and syntax..."

check_file "$CONFIG_HOME/hypr/hyprland.lua"
check_file "$CONFIG_HOME/hypr/hyprlock.conf"
check_file "$CONFIG_HOME/hypr/hypridle.conf"
check_file "$CONFIG_HOME/hypr/scripts/launch-app.sh"
check_file "$CONFIG_HOME/hypr/scripts/screenshot.sh"
check_file "$CONFIG_HOME/hypr/scripts/battery-status.sh"
check_file "$CONFIG_HOME/quickshell/shell.qml"
check_file "$CONFIG_HOME/quickshell/themes/colors.json"
check_file "$CONFIG_HOME/matugen/config.toml"
check_file "$CONFIG_HOME/rofi/config.rasi"
check_file "$CONFIG_HOME/kitty/kitty.conf"
check_file "$CONFIG_HOME/swaync/config.json"
check_file "$CONFIG_HOME/swaync/style.css"
check_file "$CONFIG_HOME/zsh/zshrc"
check_file "$CONFIG_HOME/themes/presets.json"
check_file "$LOCAL_BIN/theme-ctl"
check_file "$LOCAL_BIN/wallpaper.sh"

MINIMAL_NVIM_ACTIVE=false
if [[ -f "$CONFIG_HOME/nvim/lua/config/theme.lua" ]]; then
    MINIMAL_NVIM_ACTIVE=true
    check_file "$CONFIG_HOME/nvim/init.lua"
    check_file "$CONFIG_HOME/nvim/lua/config/lazy.lua"
    check_file "$CONFIG_HOME/nvim/lua/config/theme.lua"
    check_file "$CONFIG_HOME/nvim/lua/config/options.lua"
    check_file "$CONFIG_HOME/nvim/lua/config/keymaps.lua"
    check_file "$CONFIG_HOME/nvim/lua/config/autocmds.lua"
    check_file "$CONFIG_HOME/nvim/lua/generated/colors.lua"
elif [[ -d "$CONFIG_HOME/nvim" ]]; then
    info "Preserved existing user ~/.config/nvim; skipping Minimal Arch LazyVim file checks."
fi

if [[ -x "$LOCAL_BIN/theme-ctl" ]]; then
    if "$LOCAL_BIN/theme-ctl" list >/dev/null 2>&1; then
        success "theme-ctl list succeeded (active: $("$LOCAL_BIN/theme-ctl" current))"
    else
        warn "theme-ctl list failed"
        ((FAILURES++)) || true
    fi
fi

if command -v jq >/dev/null 2>&1; then
    for jf in "$CONFIG_HOME/quickshell/themes/colors.json" "$CONFIG_HOME/themes/presets.json" "$CONFIG_HOME/themes/wallpapers.json" "$CONFIG_HOME/swaync/config.json"; do
        if jq empty "$jf" >/dev/null 2>&1; then
            success "Valid JSON: $jf"
        else
            warn "Invalid JSON: $jf"
            ((FAILURES++)) || true
        fi
    done
fi

if command -v luac >/dev/null 2>&1; then
    lua_ok=true
    lua_files=(
        "$CONFIG_HOME/hypr/hyprland.lua"
        "$CONFIG_HOME/hypr/colors.lua"
        "$CONFIG_HOME/hypr/modules"/*.lua
    )
    if [[ "$MINIMAL_NVIM_ACTIVE" == true ]]; then
        lua_files+=(
            "$CONFIG_HOME/nvim/init.lua"
            "$CONFIG_HOME/nvim/lua/config"/*.lua
            "$CONFIG_HOME/nvim/lua/generated"/*.lua
            "$CONFIG_HOME/nvim/lua/plugins"/*.lua
        )
    fi
    for lf in "${lua_files[@]}"; do
        [[ -f "$lf" ]] || continue
        if ! luac -p "$lf" >/dev/null 2>&1; then
            warn "Lua syntax error in $lf"
            lua_ok=false
            ((FAILURES++)) || true
        fi
    done
    [[ "$lua_ok" == true ]] && success "Hyprland & Neovim Lua syntax valid."
fi

if [[ "$MINIMAL_NVIM_ACTIVE" == true ]] && command -v nvim >/dev/null 2>&1; then
    if [[ -d "${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy/LazyVim" ]]; then
        if nvim --headless -i NONE "+qall!" >/dev/null 2>&1; then
            success "LazyVim headless startup passed."
        else
            warn "LazyVim headless startup failed."
            ((FAILURES++)) || true
        fi
    else
        if nvim --headless -i NONE -u NONE \
            -c "set rtp+=$CONFIG_HOME/nvim" \
            -c "lua require('config.options'); require('config.theme').apply()" \
            -c "qall!" >/dev/null 2>&1; then
            success "Neovim core options & theme module loaded cleanly."
        else
            warn "Neovim core options/theme load failed."
            ((FAILURES++)) || true
        fi
    fi
fi

if command -v zsh >/dev/null 2>&1; then
    if zsh -n "$CONFIG_HOME/zsh/zshrc" >/dev/null 2>&1; then
        success "Zsh syntax valid."
    else
        warn "Zsh syntax error in $CONFIG_HOME/zsh/zshrc"
        ((FAILURES++)) || true
    fi
fi

QMLLINT=""
for candidate in qmllint /usr/lib/qt6/bin/qmllint; do
    if command -v "$candidate" >/dev/null 2>&1 || [[ -x "$candidate" ]]; then
        QMLLINT="$candidate"
        break
    fi
done

if [[ -n "$QMLLINT" ]]; then
    if "$QMLLINT" -I /usr/lib/qt6/qml "$CONFIG_HOME/quickshell/shell.qml" >/dev/null 2>&1; then
        success "QuickShell QML lint passed."
    else
        warn "QuickShell QML lint reported warnings/errors."
    fi
fi

if (( FAILURES > 0 )); then
    error "Validation completed with $FAILURES error(s)."
fi

success "Post-install validation passed cleanly."
