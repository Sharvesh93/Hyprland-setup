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

require_arg() {
    local opt="$1"
    local argc="$2"
    local val="${3:-}"
    if (( argc < 2 )) || [[ -z "$val" || "$val" == -* ]]; then
        error "Option '$opt' requires a valid value (use --help for usage)."
    fi
}

# Deploy files/symlinks from src to dst while logging newly created dirs and written files.
deploy_tracked() {
    local mode="$1" src="$2" dst="$3" files_list="$4" dirs_list="$5"
    command -v python3 >/dev/null 2>&1 || error "python3 is required for tracked deployment."
    python3 - "$mode" "$src" "$dst" "$files_list" "$dirs_list" <<'PY'
import os, shutil, sys

mode, src, dst, files_out, dirs_out = sys.argv[1:6]
written_files = []
created_dirs = []

def ensure_dir(path):
    if not path or os.path.lexists(path):
        return
    parent = os.path.dirname(path)
    if parent and parent != path:
        ensure_dir(parent)
    os.makedirs(path, exist_ok=True)
    created_dirs.append(path)

def copy_entry(s, d):
    if mode == "preserve" and os.path.lexists(d):
        return
    ensure_dir(os.path.dirname(d))
    if os.path.islink(s):
        if os.path.lexists(d):
            os.unlink(d)
        os.symlink(os.readlink(s), d)
    else:
        if os.path.islink(d):
            os.unlink(d)
        shutil.copy2(s, d)
    written_files.append(d)

if os.path.isdir(src) and not os.path.islink(src):
    ensure_dir(dst)
    for root, dirs, files in os.walk(src, followlinks=False):
        dirs.sort()
        files.sort()
        rel_root = os.path.relpath(root, src)
        dst_root = dst if rel_root == "." else os.path.join(dst, rel_root)
        ensure_dir(dst_root)
        for dn in dirs:
            s_sub = os.path.join(root, dn)
            d_sub = os.path.join(dst_root, dn)
            if os.path.islink(s_sub):
                copy_entry(s_sub, d_sub)
            else:
                ensure_dir(d_sub)
        for fn in files:
            copy_entry(os.path.join(root, fn), os.path.join(dst_root, fn))
else:
    copy_entry(src, dst)

if written_files:
    with open(files_out, "a", encoding="utf-8") as f:
        for p in written_files:
            f.write(p + "\n")
if created_dirs:
    with open(dirs_out, "a", encoding="utf-8") as f:
        for d in created_dirs:
            f.write(d + "\n")
PY
}
