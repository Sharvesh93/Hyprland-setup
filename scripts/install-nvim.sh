#!/usr/bin/env bash
# Modular Neovim / LazyVim detection, version check, backup, and installation.
#
# Usage:
#   install-nvim.sh [--mode auto|replace|preserve|skip] [--non-interactive] [--dry-run] [--sync-plugins]

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"

SOURCE_NVIM="$SCRIPT_DIR/config/nvim"
TARGET_NVIM="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
DATA_NVIM="${XDG_DATA_HOME:-$HOME/.local/share}/nvim"
STATE_NVIM="${XDG_STATE_HOME:-$HOME/.local/state}/nvim"

NVIM_MODE="auto" # auto | replace | preserve | skip
NON_INTERACTIVE=false
DRY_RUN=false
SYNC_PLUGINS=false
MIN_NVIM_VERSION="0.11.0"

while (( $# > 0 )); do
    case "$1" in
        --mode) require_arg "$1" "$#" "${2:-}"; NVIM_MODE="$2"; shift 2 ;;
        --non-interactive) NON_INTERACTIVE=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        --sync-plugins) SYNC_PLUGINS=true; shift ;;
        *) error "Unknown option for install-nvim.sh: $1" ;;
    esac
done

case "$NVIM_MODE" in
    auto|replace|preserve|skip) ;;
    *) error "Invalid --mode for install-nvim.sh: '$NVIM_MODE' (expected auto, replace, preserve, or skip)" ;;
esac

[[ -d "$SOURCE_NVIM" ]] || error "Source Neovim config not found: $SOURCE_NVIM"

version_ge() {
    local a="$1" b="$2"
    [[ "$(printf '%s\n%s\n' "$b" "$a" | sort -V | head -n1)" == "$b" ]]
}

detect_nvim_version() {
    if ! command -v nvim >/dev/null 2>&1; then
        printf '\n'
        return 0
    fi
    nvim --version | awk 'NR==1 { gsub(/^v/, "", $2); print $2 }'
}

is_existing_lazyvim() {
    local dir="$1"
    [[ -d "$dir" ]] || return 1
    if [[ -f "$dir/lazyvim.json" ]] || grep -rq "LazyVim/LazyVim" "$dir" 2>/dev/null; then
        return 0
    fi
    return 1
}

is_identical_to_repo() {
    [[ -d "$TARGET_NVIM" ]] || return 1
    diff -qr \
        --exclude='lazy-lock.json' \
        --exclude='colors.lua' \
        --exclude='.git' \
        "$SOURCE_NVIM" "$TARGET_NVIM" >/dev/null 2>&1
}

log "Inspecting Neovim & LazyVim environment..."

NVIM_VER="$(detect_nvim_version)"
if [[ -z "$NVIM_VER" ]]; then
    warn "nvim binary is not currently on PATH (install 'neovim' via pacman)."
elif version_ge "$NVIM_VER" "$MIN_NVIM_VERSION"; then
    success "Detected Neovim v$NVIM_VER (>= $MIN_NVIM_VERSION required for LazyVim)."
else
    warn "Detected Neovim v$NVIM_VER, which is older than $MIN_NVIM_VERSION required by LazyVim."
fi

EXISTING_KIND="none"
if [[ -d "$TARGET_NVIM" || -L "$TARGET_NVIM" ]]; then
    if is_identical_to_repo; then
        EXISTING_KIND="repo-up-to-date"
    elif is_existing_lazyvim "$TARGET_NVIM"; then
        EXISTING_KIND="lazyvim"
    else
        EXISTING_KIND="custom"
    fi
fi

info "Existing ~/.config/nvim state : $EXISTING_KIND"
[[ -d "$DATA_NVIM/lazy" ]] && info "Existing plugin data detected  : $DATA_NVIM/lazy (will be preserved)"
[[ -d "$STATE_NVIM" ]] && info "Existing Neovim state detected : $STATE_NVIM (will be preserved)"

if [[ "$EXISTING_KIND" == "repo-up-to-date" ]]; then
    info "~/.config/nvim is already up to date; nothing to change."
    if [[ "$DRY_RUN" == false && -x "$SCRIPT_DIR/scripts/manifest.sh" ]]; then
        "$SCRIPT_DIR/scripts/manifest.sh" record-component "neovim" "replace" >/dev/null 2>&1 || true
    fi
    exit 0
fi

# Resolve action safely without deleting existing setups unprompted
ACTION="$NVIM_MODE"
if [[ "$ACTION" == "auto" ]]; then
    if [[ "$EXISTING_KIND" == "none" ]]; then
        ACTION="replace"
    elif [[ "$NON_INTERACTIVE" == false && -t 0 ]]; then
        printf '\nExisting Neovim configuration detected (%s) at %s.\n' "$EXISTING_KIND" "$TARGET_NVIM"
        printf '  [1] Keep existing Neovim configuration untouched (recommended)\n'
        printf '  [2] Back up existing config & install Minimal Arch LazyVim (preserves plugin/state data)\n'
        printf '  [3] Merge missing files only (preserve existing files)\n'
        read -rp "Selection [1/2/3] (default 1): " choice || choice="1"
        case "${choice:-1}" in
            2) ACTION="replace" ;;
            3) ACTION="preserve" ;;
            *) ACTION="skip" ;;
        esac
    else
        info "Existing $EXISTING_KIND Neovim setup detected; preserving it in non-interactive mode (pass --with-nvim to replace with backup)."
        ACTION="skip"
    fi
fi

NVIM_TRACK_TMP="$(mktemp -d)"
trap 'rm -rf -- "$NVIM_TRACK_TMP"' EXIT
NVIM_FILES="$NVIM_TRACK_TMP/nvim.files"
NVIM_DIRS="$NVIM_TRACK_TMP/nvim.dirs"
: > "$NVIM_FILES"
: > "$NVIM_DIRS"

case "$ACTION" in
    skip)
        info "Keeping existing ~/.config/nvim untouched."
        exit 0
        ;;
    preserve)
        if [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] Would merge missing files into $TARGET_NVIM"
        else
            deploy_tracked "preserve" "$SOURCE_NVIM" "$TARGET_NVIM" "$NVIM_FILES" "$NVIM_DIRS"
            success "Merged missing LazyVim files into $TARGET_NVIM (existing files preserved)."
        fi
        ;;
    replace)
        if [[ -e "$TARGET_NVIM" || -L "$TARGET_NVIM" ]]; then
            local_backup_args=(--with-nvim)
            [[ "$DRY_RUN" == true ]] && local_backup_args+=(--dry-run)
            "$SCRIPT_DIR/scripts/backup.sh" "${local_backup_args[@]}" || error "Backup of existing Neovim configuration failed; aborting replacement."
        fi

        if [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] Would install Minimal Arch LazyVim to $TARGET_NVIM (preserving $DATA_NVIM)"
        else
            # Remove only obsolete files when replacing with explicit backup already taken,
            # while never touching ~/.local/share/nvim or ~/.local/state/nvim.
            rm -rf -- "$TARGET_NVIM/lua/config/transparency.lua" "$TARGET_NVIM/lua/plugins/git.lua" "$TARGET_NVIM/lazy-lock.json" 2>/dev/null || true
            deploy_tracked "replace" "$SOURCE_NVIM" "$TARGET_NVIM" "$NVIM_FILES" "$NVIM_DIRS"
            success "Installed Minimal Arch LazyVim to $TARGET_NVIM (user data & plugin state preserved)."
        fi
        ;;
    *)
        error "Invalid --mode for install-nvim.sh: $ACTION"
        ;;
esac

if [[ "$DRY_RUN" == false && -x "$SCRIPT_DIR/scripts/manifest.sh" ]]; then
    "$SCRIPT_DIR/scripts/manifest.sh" record-ownership "neovim" "$ACTION" "$NVIM_FILES" "$NVIM_DIRS" >/dev/null
fi

if [[ "$SYNC_PLUGINS" == true && "$DRY_RUN" == false ]] && command -v nvim >/dev/null 2>&1; then
    log "Syncing LazyVim plugins headlessly..."
    if nvim --headless "+Lazy! sync" +qa >/dev/null 2>&1; then
        success "LazyVim plugins synced."
    else
        warn "Headless LazyVim plugin sync failed (will auto-install on next interactive nvim launch)."
    fi
fi
