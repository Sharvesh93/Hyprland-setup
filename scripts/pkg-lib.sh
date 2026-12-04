#!/usr/bin/env bash
# Shared helpers for Minimal Arch floating fuzzy package management (pkg-install / pkg-remove).

# Enforce strict error handling when sourced cleanly.
set -Eeuo pipefail

MINIMAL_PKG_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/minimal-arch"
MINIMAL_PKG_CACHE_FILE="${MINIMAL_PKG_CACHE_DIR}/pkg-install-catalog.tsv"
MINIMAL_PKG_CACHE_TTL="${MINIMAL_PKG_CACHE_TTL:-21600}"

# Protected essential packages that pkg-remove excludes and refuses to remove.
readonly -a MINIMAL_PROTECTED_BASE_PKGS=(
    base
    base-devel
    linux
    linux-lts
    linux-zen
    linux-hardened
    linux-firmware
    amd-ucode
    intel-ucode
    glibc
    gcc-libs
    filesystem
    pacman
    pacman-contrib
    archlinux-keyring
    systemd
    systemd-libs
    systemd-sysvcompat
    bash
    coreutils
    util-linux
    findutils
    gawk
    grep
    sed
    tar
    shadow
    sudo
    dbus
    dbus-broker
    mkinitcpio
    grub
    systemd-boot
    efibootmgr
    ca-certificates
    openssl
    gnupg
    networkmanager
    wpa_supplicant
    iwd
    hyprland
    kitty
    fish
    fzf
    pipewire
    wireplumber
)

pkg_info_msg() {
    printf '\033[1;34m==>\033[0m %s\n' "$1"
}

pkg_ok_msg() {
    printf '\033[1;32m✓\033[0m %s\n' "$1"
}

pkg_warn_msg() {
    printf '\033[1;33m!\033[0m %s\n' "$1" >&2
}

pkg_err_msg() {
    printf '\033[1;31m✗\033[0m %s\n' "$1" >&2
}

# Hold floating terminal open on failure so the user can inspect diagnostics.
hold_on_error() {
    local code="${1:-1}"
    local msg="${2:-}"
    [[ -n "$msg" ]] && pkg_err_msg "$msg"
    if [[ -t 0 && -t 1 && "${MINIMAL_PKG_NON_INTERACTIVE:-0}" != "1" ]]; then
        printf '\n\033[2mPress Enter or Esc to close...\033[0m ' >&2
        local key=""
        IFS= read -rsn1 key || true
        if [[ "$key" == $'\x1b' ]]; then
            # Drain trailing CSI sequence bytes if an arrow/function key was pressed.
            IFS= read -rsn4 -t 0.05 _ || true
        fi
        printf '\n' >&2
    fi
    exit "$code"
}

ensure_not_root() {
    if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
        hold_on_error 1 "Do not run pkg-install or pkg-remove as root; pacman/sudo elevates only when needed."
    fi
}

require_cmd_fzf() {
    local fzf_bin="${MINIMAL_FZF_BIN:-fzf}"
    if ! command -v "$fzf_bin" >/dev/null 2>&1; then
        hold_on_error 1 "fzf is not installed. Install it first with: sudo pacman -S fzf"
    fi
}

require_cmd_pacman() {
    local pac_bin="${MINIMAL_PACMAN_BIN:-pacman}"
    if ! command -v "$pac_bin" >/dev/null 2>&1; then
        hold_on_error 1 "pacman is not available on this system."
    fi
}

detect_pkg_aur_helper() {
    if [[ "${MINIMAL_AUR_HELPER+set}" == "set" ]]; then
        if [[ -n "$MINIMAL_AUR_HELPER" ]] && command -v "$MINIMAL_AUR_HELPER" >/dev/null 2>&1; then
            printf '%s\n' "$MINIMAL_AUR_HELPER"
        else
            printf '\n'
        fi
        return 0
    fi
    if command -v paru >/dev/null 2>&1; then
        printf 'paru\n'
    elif command -v yay >/dev/null 2>&1; then
        printf 'yay\n'
    else
        printf '\n'
    fi
}

validate_pkg_name() {
    local name="${1:-}"
    [[ -n "$name" ]] || return 1
    [[ "$name" =~ ^[a-zA-Z0-9@._][a-zA-Z0-9@._+-]*$ ]]
}

# Print newline-separated protected package names (static essentials + base dependencies).
list_protected_pkgs() {
    local pac_bin="${MINIMAL_PACMAN_BIN:-pacman}"
    printf '%s\n' "${MINIMAL_PROTECTED_BASE_PKGS[@]}"
    if command -v "$pac_bin" >/dev/null 2>&1; then
        "$pac_bin" -Qqg base 2>/dev/null || true
        "$pac_bin" -Qi base 2>/dev/null | awk -F: '
            /^Depends On/{
                gsub(/^[ \t]+/, "", $2)
                n = split($2, deps, /[ \t]+/)
                for (i = 1; i <= n; i++) {
                    sub(/[<>=].*$/, "", deps[i])
                    if (deps[i] != "" && deps[i] != "None") print deps[i]
                }
            }
        ' || true
    fi
}

is_protected_pkg() {
    local candidate="${1:-}"
    [[ -n "$candidate" ]] || return 1
    local pkg
    while IFS= read -r pkg; do
        [[ -n "$pkg" ]] || continue
        if [[ "$pkg" == "$candidate" ]]; then
            return 0
        fi
    done < <(list_protected_pkgs)
    return 1
}

check_pkg_network() {
    if [[ "${MINIMAL_OFFLINE_MOCK:-0}" == "1" ]]; then
        return 1
    fi
    if [[ "${MINIMAL_ONLINE_MOCK:-0}" == "1" ]]; then
        return 0
    fi
    if command -v curl >/dev/null 2>&1; then
        curl -fsSLI --max-time 4 https://archlinux.org >/dev/null 2>&1 && return 0
    fi
    if command -v getent >/dev/null 2>&1; then
        getent hosts archlinux.org >/dev/null 2>&1 && return 0
    fi
    return 1
}

detect_pkg_terminal() {
    local candidate
    for candidate in "${TERMINAL:-}" kitty ghostty alacritty foot wezterm; do
        [[ -n "$candidate" ]] || continue
        if command -v "$candidate" >/dev/null 2>&1; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done
    return 1
}

# Re-exec the caller inside a compact floating terminal window with zero lingering wrapper processes.
launch_in_floating_terminal() {
    local title="$1"
    local script_path="$2"
    shift 2

    local term_bin=""
    if ! term_bin="$(detect_pkg_terminal)"; then
        pkg_err_msg "No supported terminal emulator found (tried kitty, ghostty, alacritty, foot, wezterm)."
        if command -v notify-send >/dev/null 2>&1; then
            notify-send -u normal "Package Manager" "No supported terminal emulator found." >/dev/null 2>&1 || true
        fi
        exit 1
    fi

    local term_base
    term_base="$(basename "$term_bin")"
    case "$term_base" in
        kitty)
            exec "$term_bin" \
                --class minimal-pkg-manager \
                --title "$title" \
                -o remember_window_size=no \
                -o initial_window_width=820 \
                -o initial_window_height=480 \
                -o window_padding_width=14 \
                -o background_opacity=0.96 \
                -o confirm_os_window_close=0 \
                "$script_path" --no-terminal "$@"
            ;;
        ghostty)
            exec "$term_bin" --class=minimal-pkg-manager --title="$title" -e "$script_path" --no-terminal "$@"
            ;;
        alacritty)
            exec "$term_bin" --class minimal-pkg-manager --title "$title" -e "$script_path" --no-terminal "$@"
            ;;
        foot)
            exec "$term_bin" --app-id=minimal-pkg-manager --title="$title" "$script_path" --no-terminal "$@"
            ;;
        wezterm)
            exec "$term_bin" start --class minimal-pkg-manager -- "$script_path" --no-terminal "$@"
            ;;
        *)
            exec "$term_bin" -e "$script_path" --no-terminal "$@"
            ;;
    esac
}

# Matte-black fzf visual preset aligned with Minimal Arch aesthetics.
readonly -a MINIMAL_FZF_THEME_OPTS=(
    --height=100%
    --layout=reverse
    --border=rounded
    --info=inline-right
    --no-multi
    --ansi
    --margin=0
    --padding=0,1
    --bind=esc:abort
    --color=bg:#0e0f13,bg+:#181a21,fg:#d8dce4,fg+:#ffffff,hl:#9fc4ff,hl+:#9fc4ff,border:#242730,pointer:#9fc4ff,marker:#59c793,prompt:#9fc4ff,info:#5b6270,header:#6e7685,preview-fg:#cfd5df,preview-bg:#0b0c0f
)

# Update a single package's installed badge inside the cached install catalog in-place.
update_pkg_cache_status() {
    local pkg="$1"
    local installed_flag="${2:-true}"
    [[ -s "$MINIMAL_PKG_CACHE_FILE" ]] || return 0
    command -v python3 >/dev/null 2>&1 || return 0
    python3 - "$MINIMAL_PKG_CACHE_FILE" "$pkg" "$installed_flag" <<'PY' 2>/dev/null || true
import os, sys
cache_path, target, flag = sys.argv[1:4]
is_inst = (flag == "true")
badge = "  \033[38;2;89;199;147minstalled\033[0m"
tmp_path = f"{cache_path}.tmp.{os.getpid()}"
changed = False
with open(cache_path, "r", encoding="utf-8") as fin, open(tmp_path, "w", encoding="utf-8") as fout:
    for line in fin:
        parts = line.rstrip("\n").split("\t")
        if len(parts) >= 3 and parts[2] == target:
            disp = parts[0]
            if is_inst and badge not in disp:
                parts[0] = disp + badge
                changed = True
            elif (not is_inst) and badge in disp:
                parts[0] = disp.replace(badge, "")
                changed = True
            line = "\t".join(parts) + "\n"
        fout.write(line)
if changed:
    os.replace(tmp_path, cache_path)
else:
    os.unlink(tmp_path)
PY
}
