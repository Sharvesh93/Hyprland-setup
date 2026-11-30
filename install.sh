#!/usr/bin/env bash
# Minimal Arch Desktop Environment Installer
# Supports fresh Arch installs, existing Hyprland installs, customized setups,
# and idempotent re-runs with backup & rollback support.

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"

NON_INTERACTIVE=false
MODE="auto"         # auto | replace | preserve
NVIM_MODE="auto"    # auto | replace | preserve | skip
SKIP_PACKAGES=false
ONLY_CONFIGS=false
WITH_NVIM=false
SYNC_NVIM_PLUGINS=false
DRY_RUN=false
NO_REBOOT=false
ROLLBACK_DIR=""

usage() {
    cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Options:
  --non-interactive     Run without interactive prompts (safe defaults)
  --mode <mode>         Conflict handling: auto (default), replace, preserve
  --nvim-mode <mode>    Neovim/LazyVim handling: auto, replace, preserve, skip
  --skip-packages       Skip package & service installation
  --only-configs        Only install configs, wallpapers, and validate
  --with-nvim           Replace ~/.config/nvim with Minimal Arch LazyVim (after backup)
  --sync-nvim-plugins   Run headless LazyVim plugin sync after install
  --dry-run             Preview all actions without modifying the system
  --no-reboot           Skip final reboot prompt
  --rollback <dir>      Restore a previous backup from ~/.config-backup/<ts>
  -h, --help            Show this help message
EOF
}

while (( $# > 0 )); do
    case "$1" in
        --non-interactive) NON_INTERACTIVE=true; shift ;;
        --mode) MODE="$2"; shift 2 ;;
        --nvim-mode) NVIM_MODE="$2"; shift 2 ;;
        --skip-packages) SKIP_PACKAGES=true; shift ;;
        --only-configs) ONLY_CONFIGS=true; SKIP_PACKAGES=true; shift ;;
        --with-nvim) WITH_NVIM=true; NVIM_MODE="replace"; shift ;;
        --sync-nvim-plugins) SYNC_NVIM_PLUGINS=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        --no-reboot) NO_REBOOT=true; shift ;;
        --rollback) ROLLBACK_DIR="$2"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) error "Unknown option: $1 (use --help for usage)" ;;
    esac
done

[[ "$EUID" -ne 0 ]] || error "Do not run this installer as root (it invokes sudo only when needed)."
is_arch_linux || error "Minimal Arch installer requires Arch Linux or an Arch-based distribution."

cd "$SCRIPT_DIR"
chmod +x scripts/*.sh
init_logging

# Handle rollback requests immediately
if [[ -n "$ROLLBACK_DIR" ]]; then
    ARGS=(--restore "$ROLLBACK_DIR")
    [[ "$DRY_RUN" == true ]] && ARGS+=(--dry-run)
    ./scripts/backup.sh "${ARGS[@]}"
    exit 0
fi

# Verify required scripts exist
for req in lib.sh install-packages.sh backup.sh install-configs.sh install-nvim.sh install-wallpapers.sh validate.sh theme-ctl.sh wallpaper.sh; do
    [[ -f "scripts/$req" ]] || error "Missing required script: scripts/$req"
done

# ---------------------------------------------------------------------
# Environment & Scenario Detection
# ---------------------------------------------------------------------
DISPLAY_ENV="$(detect_display_env)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"

EXISTING_ITEMS=()
for d in hypr quickshell matugen rofi kitty swaync zsh themes; do
    [[ -d "$CONFIG_HOME/$d" ]] && EXISTING_ITEMS+=("$d")
done

if (( ${#EXISTING_ITEMS[@]} == 0 )); then
    SCENARIO="fresh"
elif command -v hyprland >/dev/null 2>&1; then
    SCENARIO="existing-hyprland"
else
    SCENARIO="existing-custom"
fi

log "Minimal Arch Installer"
info "Scenario detected : $SCENARIO"
info "Display session   : $DISPLAY_ENV"
info "Target config dir : $CONFIG_HOME"
info "Install log       : $INSTALL_LOG_FILE"
[[ "$DRY_RUN" == true ]] && warn "DRY-RUN mode enabled: no changes will be written."

if [[ "$MODE" == "auto" ]]; then
    if (( ${#EXISTING_ITEMS[@]} > 0 )) && [[ "$NON_INTERACTIVE" == false && -t 0 ]]; then
        printf '\nExisting configurations detected: %s\n' "${EXISTING_ITEMS[*]}"
        printf 'Choose how to handle existing configurations:\n'
        printf '  [1] Back up & replace desktop configs with Minimal Arch (recommended)\n'
        printf '  [2] Preserve existing files (only add missing files + append Zsh block)\n'
        printf '  [3] Abort\n'
        read -rp "Selection [1/2/3] (default 1): " choice || choice="1"
        case "${choice:-1}" in
            1) MODE="replace" ;;
            2) MODE="preserve" ;;
            *) error "Installation aborted by user." ;;
        esac
    else
        MODE="replace"
    fi
fi

# ---------------------------------------------------------------------
# Stage 1: Packages & Services
# ---------------------------------------------------------------------
if [[ "$SKIP_PACKAGES" == false ]]; then
    PKG_ARGS=()
    [[ "$NON_INTERACTIVE" == true ]] && PKG_ARGS+=(--non-interactive)
    [[ "$DRY_RUN" == true ]] && PKG_ARGS+=(--dry-run)
    ./scripts/install-packages.sh "${PKG_ARGS[@]}"
else
    info "Skipping package installation (--skip-packages / --only-configs)."
fi

# ---------------------------------------------------------------------
# Stage 2: Safe Backup
# ---------------------------------------------------------------------
BACKUP_ARGS=()
[[ "$WITH_NVIM" == true ]] && BACKUP_ARGS+=(--with-nvim)
[[ "$DRY_RUN" == true ]] && BACKUP_ARGS+=(--dry-run)
./scripts/backup.sh "${BACKUP_ARGS[@]}"

# ---------------------------------------------------------------------
# Stage 3: Configurations & LazyVim
# ---------------------------------------------------------------------
CFG_ARGS=(--mode "$MODE")
[[ "$DRY_RUN" == true ]] && CFG_ARGS+=(--dry-run)
./scripts/install-configs.sh "${CFG_ARGS[@]}"

NVIM_ARGS=(--mode "$NVIM_MODE")
[[ "$NON_INTERACTIVE" == true ]] && NVIM_ARGS+=(--non-interactive)
[[ "$DRY_RUN" == true ]] && NVIM_ARGS+=(--dry-run)
[[ "$SYNC_NVIM_PLUGINS" == true ]] && NVIM_ARGS+=(--sync-plugins)
./scripts/install-nvim.sh "${NVIM_ARGS[@]}"

# ---------------------------------------------------------------------
# Stage 4: Wallpapers & Theme Initialization
# ---------------------------------------------------------------------
WP_ARGS=()
[[ "$DRY_RUN" == true ]] && WP_ARGS+=(--dry-run)
./scripts/install-wallpapers.sh "${WP_ARGS[@]}"

# ---------------------------------------------------------------------
# Stage 5: Validation
# ---------------------------------------------------------------------
if [[ "$DRY_RUN" == false ]]; then
    ./scripts/validate.sh
else
    info "[dry-run] Skipping post-install validation."
fi

printf '\n%s\n' "----------------------------------------------------------"
success "Minimal Arch installation finished successfully."
printf '%s\n' "----------------------------------------------------------"
printf '  • Active theme CLI : ~/.local/bin/theme-ctl list\n'
printf '  • Start Hyprland   : start-hyprland (or log into Hyprland)\n'
printf '  • Rollback backups : ./install.sh --rollback <backup-dir>\n'
printf '  • Install log      : %s\n\n' "$INSTALL_LOG_FILE"

if [[ "$DRY_RUN" == false && "$NO_REBOOT" == false && "$NON_INTERACTIVE" == false && -t 0 && "$ONLY_CONFIGS" == false ]]; then
    if confirm_prompt "Reboot now?" "n" "$NON_INTERACTIVE"; then
        sudo reboot
    fi
fi
