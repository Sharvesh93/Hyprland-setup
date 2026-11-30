#!/usr/bin/env bash
# Shared logging, OS detection, and safety helpers for Minimal Arch scripts.

set -Eeuo pipefail

MINIMAL_STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/minimal-arch"
INSTALL_LOG_FILE="${INSTALL_LOG_FILE:-$MINIMAL_STATE_DIR/install.log}"

init_logging() {
    mkdir -p "$(dirname "$INSTALL_LOG_FILE")"
    touch "$INSTALL_LOG_FILE"
}

_write_log() {
    local level="$1"
    local msg="$2"
    if [[ -n "${INSTALL_LOG_FILE:-}" && -w "$(dirname "$INSTALL_LOG_FILE")" ]]; then
        printf '[%s] [%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$level" "$msg" >> "$INSTALL_LOG_FILE" 2>/dev/null || true
    fi
}

log() {
    printf '\n\033[1;34m==>\033[0m %s\n' "$1"
    _write_log "INFO" "$1"
}

info() {
    printf '    %s\n' "$1"
    _write_log "INFO" "$1"
}

success() {
    printf '\033[1;32m✓\033[0m %s\n' "$1"
    _write_log "OK" "$1"
}

warn() {
    printf '\033[1;33m!\033[0m %s\n' "$1" >&2
    _write_log "WARN" "$1"
}

error() {
    printf '\033[1;31m✗ Error:\033[0m %s\n' "$1" >&2
    _write_log "ERROR" "$1"
    exit 1
}

is_arch_linux() {
    if [[ -f /etc/arch-release ]]; then
        return 0
    fi
    if [[ -r /etc/os-release ]]; then
        local id="" id_like=""
        id="$(awk -F= '$1=="ID"{gsub(/"/,"",$2); print $2}' /etc/os-release)"
        id_like="$(awk -F= '$1=="ID_LIKE"{gsub(/"/,"",$2); print $2}' /etc/os-release)"
        [[ "$id" == "arch" || " $id_like " == *" arch "* ]] && return 0
    fi
    return 1
}

detect_display_env() {
    if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        printf 'hyprland\n'
    elif [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        printf 'wayland\n'
    elif [[ -n "${DISPLAY:-}" ]]; then
        printf 'x11\n'
    else
        printf 'tty\n'
    fi
}

has_battery() {
    shopt -s nullglob
    local bats=(/sys/class/power_supply/BAT*)
    (( ${#bats[@]} > 0 ))
}

detect_aur_helper() {
    if command -v paru >/dev/null 2>&1; then
        printf 'paru\n'
    elif command -v yay >/dev/null 2>&1; then
        printf 'yay\n'
    else
        printf '\n'
    fi
}

confirm_prompt() {
    local prompt="$1"
    local default="${2:-n}"
    local non_interactive="${3:-false}"

    if [[ "$non_interactive" == true || ! -t 0 ]]; then
        [[ "${default,,}" == "y" ]]
        return
    fi

    local suffix="[y/N]"
    [[ "${default,,}" == "y" ]] && suffix="[Y/n]"

    local ans=""
    read -rp "$prompt $suffix: " ans || ans="$default"
    ans="${ans:-$default}"
    [[ "${ans,,}" == "y" || "${ans,,}" == "yes" ]]
}
