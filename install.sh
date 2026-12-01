#!/usr/bin/env bash
# Minimal Arch Desktop Environment Installer
# Provides a clean interactive installation wizard alongside full CLI automation
# for fresh Arch installs, existing Hyprland setups, customized setups, and repairs.

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"
# shellcheck source=scripts/ui.sh
source "$SCRIPT_DIR/scripts/ui.sh"

NON_INTERACTIVE=false
MODE="auto"         # auto | replace | preserve
NVIM_MODE="auto"    # auto | replace | preserve | skip
SKIP_PACKAGES=false
ONLY_CONFIGS=false
ONLY_DEPS=false
REPAIR_MODE=false
WITH_NVIM=false
SYNC_NVIM_PLUGINS=false
DRY_RUN=false
NO_REBOOT=false
ROLLBACK_DIR=""
ACTION_SET_BY_FLAG=false

usage() {
    cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Run without action flags in a terminal for the interactive Minimal Arch wizard.

Options:
  --non-interactive     Run without interactive prompts (safe defaults)
  --mode <mode>         Conflict handling: auto (default), replace, preserve
  --nvim-mode <mode>    Neovim/LazyVim handling: auto, replace, preserve, skip
  --skip-packages       Skip package & service installation
  --only-configs        Only install configurations, wallpapers, and validate
  --only-deps           Only install missing packages and enable services
  --repair              Repair installed files, symlinks, permissions, and theme state
  --with-nvim           Replace ~/.config/nvim with Minimal Arch LazyVim (after backup)
  --sync-nvim-plugins   Run headless LazyVim plugin sync after install
  --dry-run             Preview actions without modifying the system
  --no-reboot           Skip final reboot prompt
  --rollback <dir>      Restore a backup from ~/.config-backup/<timestamp>
  -h, --help            Show this help message
EOF
}

while (( $# > 0 )); do
    case "$1" in
        --non-interactive) NON_INTERACTIVE=true; shift ;;
        --mode) require_arg "$1" "$#" "${2:-}"; MODE="$2"; ACTION_SET_BY_FLAG=true; shift 2 ;;
        --nvim-mode) require_arg "$1" "$#" "${2:-}"; NVIM_MODE="$2"; shift 2 ;;
        --skip-packages) SKIP_PACKAGES=true; ACTION_SET_BY_FLAG=true; shift ;;
        --only-configs) ONLY_CONFIGS=true; SKIP_PACKAGES=true; ACTION_SET_BY_FLAG=true; shift ;;
        --only-deps) ONLY_DEPS=true; ACTION_SET_BY_FLAG=true; shift ;;
        --repair) REPAIR_MODE=true; ACTION_SET_BY_FLAG=true; shift ;;
        --with-nvim) WITH_NVIM=true; NVIM_MODE="replace"; shift ;;
        --sync-nvim-plugins) SYNC_NVIM_PLUGINS=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        --no-reboot) NO_REBOOT=true; shift ;;
        --rollback) require_arg "$1" "$#" "${2:-}"; ROLLBACK_DIR="$2"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) error "Unknown option: $1 (use --help for usage)" ;;
    esac
done

case "$MODE" in
    auto|replace|preserve) ;;
    *) error "Invalid --mode '$MODE' (expected auto, replace, or preserve)." ;;
esac
case "$NVIM_MODE" in
    auto|replace|preserve|skip) ;;
    *) error "Invalid --nvim-mode '$NVIM_MODE' (expected auto, replace, preserve, or skip)." ;;
esac
if [[ "$ONLY_DEPS" == true && ( "$ONLY_CONFIGS" == true || "$REPAIR_MODE" == true || "$SKIP_PACKAGES" == true ) ]]; then
    error "--only-deps cannot be combined with --only-configs, --repair, or --skip-packages."
fi
if [[ "$REPAIR_MODE" == true && "$ONLY_CONFIGS" == true ]]; then
    error "--repair cannot be combined with --only-configs."
fi
if [[ -n "$ROLLBACK_DIR" && ( "$ONLY_CONFIGS" == true || "$ONLY_DEPS" == true || "$REPAIR_MODE" == true ) ]]; then
    error "--rollback cannot be combined with --only-configs, --only-deps, or --repair."
fi

[[ "$EUID" -ne 0 ]] || error "Do not run this installer as root (sudo is invoked only when needed)."
if [[ -z "${MINIMAL_SKIP_ARCH_CHECK:-}" ]]; then
    is_arch_linux || error "Minimal Arch installer requires Arch Linux or an Arch-based distribution."
fi

cd "$SCRIPT_DIR"
chmod +x scripts/*.sh scripts/migrations/*.sh 2>/dev/null || chmod +x scripts/*.sh
init_logging

for req in lib.sh ui.sh manifest.sh install-packages.sh backup.sh install-configs.sh install-nvim.sh install-wallpapers.sh validate.sh theme-ctl.sh wallpaper.sh; do
    [[ -f "scripts/$req" ]] || error "Missing required script: scripts/$req"
done
[[ -f "$SCRIPT_DIR/components.json" ]] || error "Missing component registry: $SCRIPT_DIR/components.json"

# Handle rollback requests immediately
if [[ -n "$ROLLBACK_DIR" ]]; then
    ARGS=(--restore "$ROLLBACK_DIR")
    [[ "$DRY_RUN" == true ]] && ARGS+=(--dry-run)
    ./scripts/backup.sh "${ARGS[@]}"
    exit 0
fi

# ---------------------------------------------------------------------
# Environment & Scenario Detection
# ---------------------------------------------------------------------
DISPLAY_ENV="$(detect_display_env)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
MANIFEST_PATH="$MINIMAL_STATE_DIR/manifest.json"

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

# Run a subscript concisely on terminal while saving detailed logs to install.log
run_logged() {
    if [[ "${MINIMAL_VERBOSE:-0}" == "1" ]]; then
        "$@"
        return $?
    fi
    "$@" 2>&1 | tee -a "$INSTALL_LOG_FILE" >/dev/null
    return "${PIPESTATUS[0]}"
}

print_dep_summary() {
    local summary_raw total installed missing missing_list=""
    summary_raw="$(./scripts/install-packages.sh --summary-only 2>/dev/null || true)"
    total="$(awk -F= '/^total=/{print $2}' <<< "$summary_raw")"
    installed="$(awk -F= '/^installed=/{print $2}' <<< "$summary_raw")"
    missing="$(awk -F= '/^missing=/{print $2}' <<< "$summary_raw")"
    missing_list="$(awk -F= '/^missing_list=/{print $2}' <<< "$summary_raw")"
    info "Dependencies: ${installed:-0}/${total:-0} installed, ${missing:-0} missing."
    if [[ -n "$missing_list" ]]; then
        info "Missing packages: $missing_list"
    fi
}

ui_header "MINIMAL ARCH" "Scenario: $SCENARIO | Session: $DISPLAY_ENV | Configs: $CONFIG_HOME"
[[ "$DRY_RUN" == true ]] && warn "DRY-RUN mode enabled: no changes will be written."

# Interactive Main Menu when executed cleanly in a terminal
if [[ "$NON_INTERACTIVE" == false && -t 0 && "$ACTION_SET_BY_FLAG" == false ]]; then
    choice="$(ui_menu "Choose an installation action:" \
        "1. Fresh Installation" \
        "2. Install Configurations Only" \
        "3. Install Missing Dependencies" \
        "4. Repair Installation" \
        "5. Exit")" || exit 0

    case "$choice" in
        1)
            SKIP_PACKAGES=false
            ONLY_CONFIGS=false
            ONLY_DEPS=false
            REPAIR_MODE=false
            ;;
        2)
            ONLY_CONFIGS=true
            SKIP_PACKAGES=true
            ;;
        3)
            ONLY_DEPS=true
            SKIP_PACKAGES=false
            ;;
        4)
            REPAIR_MODE=true
            ;;
        5)
            info "Exited without making changes."
            exit 0
            ;;
    esac
fi

# ---------------------------------------------------------------------
# Dependencies-Only Flow
# ---------------------------------------------------------------------
if [[ "$ONLY_DEPS" == true ]]; then
    ui_section "Dependency Check"
    print_dep_summary
    if ! ui_confirm "Install any missing dependencies and configure system services?" "y" "$NON_INTERACTIVE"; then
        info "Cancelled dependency installation."
        exit 0
    fi
    PKG_ARGS=(--include-optional)
    [[ "$NON_INTERACTIVE" == true ]] && PKG_ARGS+=(--non-interactive)
    [[ "$DRY_RUN" == true ]] && PKG_ARGS+=(--dry-run)
    ./scripts/install-packages.sh "${PKG_ARGS[@]}"
    ui_header "DEPENDENCIES UPDATED" "Log: $INSTALL_LOG_FILE"
    exit 0
fi

# ---------------------------------------------------------------------
# Repair Flow
# ---------------------------------------------------------------------
if [[ "$REPAIR_MODE" == true ]]; then
    ui_section "Repairing Minimal Arch Installation"
    if [[ "$DRY_RUN" == false ]]; then
        ./scripts/manifest.sh init
    fi

    if [[ -f "$MANIFEST_PATH" ]]; then
        CURRENT_MODE="$(./scripts/manifest.sh mode 2>/dev/null || echo replace)"
        [[ "$MODE" == "auto" ]] && MODE="$CURRENT_MODE"
    elif [[ "$MODE" == "auto" ]]; then
        MODE="replace"
    fi

    if ! ui_confirm "Repair configs ($MODE mode), check dependencies, fix symlinks, and re-run validation?" "y" "$NON_INTERACTIVE"; then
        info "Repair cancelled."
        exit 0
    fi

    ui_step 1 4 "Checking dependencies & services"
    print_dep_summary
    if [[ "$SKIP_PACKAGES" == false ]]; then
        PKG_ARGS=()
        [[ "$NON_INTERACTIVE" == true ]] && PKG_ARGS+=(--non-interactive)
        [[ "$DRY_RUN" == true ]] && PKG_ARGS+=(--dry-run)
        ./scripts/install-packages.sh "${PKG_ARGS[@]}"
    fi

    ui_step 2 4 "Backing up any locally modified configs"
    BACKUP_ARGS=(--reason repair)
    [[ "$WITH_NVIM" == true ]] && BACKUP_ARGS+=(--with-nvim)
    [[ "$DRY_RUN" == true ]] && BACKUP_ARGS+=(--dry-run)
    run_logged ./scripts/backup.sh "${BACKUP_ARGS[@]}" || error "Backup failed during repair; aborting before overwriting configurations (see $INSTALL_LOG_FILE)"

    ui_step 3 4 "Re-syncing desktop configurations, wallpapers, and theme state"
    CFG_ARGS=(--mode "$MODE")
    [[ "$DRY_RUN" == true ]] && CFG_ARGS+=(--dry-run)
    ./scripts/install-configs.sh "${CFG_ARGS[@]}"

    WP_ARGS=(--force-init)
    [[ "$DRY_RUN" == true ]] && WP_ARGS+=(--dry-run)
    ./scripts/install-wallpapers.sh "${WP_ARGS[@]}"

    ui_step 4 4 "Validating repaired installation"
    if [[ "$DRY_RUN" == false ]]; then
        ./scripts/validate.sh
    fi

    ui_header "REPAIR COMPLETE" "All managed components verified cleanly."
    exit 0
fi

# ---------------------------------------------------------------------
# Conflict Handling Prompt (Existing Hyprland / Custom Systems)
# ---------------------------------------------------------------------
if [[ "$MODE" == "auto" ]]; then
    if (( ${#EXISTING_ITEMS[@]} > 0 )) && [[ "$NON_INTERACTIVE" == false && -t 0 ]]; then
        printf '\nExisting configurations detected: %s\n' "${EXISTING_ITEMS[*]}"
        conflict_choice="$(ui_menu "How should Minimal Arch handle your existing configurations?" \
            "Back up & replace desktop configs with Minimal Arch (recommended)" \
            "Preserve existing files (only add missing files and safe hooks)" \
            "Cancel installation")" || error "Installation aborted by user."
        case "$conflict_choice" in
            1) MODE="replace" ;;
            2) MODE="preserve" ;;
            *) error "Installation aborted by user." ;;
        esac
    else
        MODE="replace"
    fi
fi

# Preview and confirm important operations in interactive sessions
ui_section "Installation Plan"
info "Action            : $([[ "$ONLY_CONFIGS" == true ]] && echo "Configurations only" || echo "Full installation")"
info "Conflict policy   : $MODE"
info "Target directory  : $CONFIG_HOME"
if [[ "$SKIP_PACKAGES" == false ]]; then
    print_dep_summary
fi

if [[ "$NON_INTERACTIVE" == false && -t 0 ]]; then
    if ! ui_confirm "Proceed with Minimal Arch installation?" "y" "$NON_INTERACTIVE"; then
        info "Installation cancelled."
        exit 0
    fi
fi

TOTAL_STEPS=5
[[ "$SKIP_PACKAGES" == true ]] && TOTAL_STEPS=4
CUR_STEP=0

if [[ "$DRY_RUN" == false ]]; then
    ./scripts/manifest.sh init --mode "$MODE"
fi

# ---------------------------------------------------------------------
# Stage 1: Packages & Services
# ---------------------------------------------------------------------
if [[ "$SKIP_PACKAGES" == false ]]; then
    ((CUR_STEP++)) || true
    ui_step "$CUR_STEP" "$TOTAL_STEPS" "Dependencies & System Services"
    PKG_ARGS=()
    [[ "$NON_INTERACTIVE" == true ]] && PKG_ARGS+=(--non-interactive)
    [[ "$DRY_RUN" == true ]] && PKG_ARGS+=(--dry-run)
    ./scripts/install-packages.sh "${PKG_ARGS[@]}"
fi

# ---------------------------------------------------------------------
# Stage 2: Safe Backup
# ---------------------------------------------------------------------
((CUR_STEP++)) || true
ui_step "$CUR_STEP" "$TOTAL_STEPS" "Backing Up Existing Configurations"
BACKUP_ARGS=(--reason install)
[[ "$WITH_NVIM" == true ]] && BACKUP_ARGS+=(--with-nvim)
[[ "$DRY_RUN" == true ]] && BACKUP_ARGS+=(--dry-run)
run_logged ./scripts/backup.sh "${BACKUP_ARGS[@]}" || error "Backup stage failed (see $INSTALL_LOG_FILE)"
success "Backup check completed."

# ---------------------------------------------------------------------
# Stage 3: Configurations & LazyVim
# ---------------------------------------------------------------------
((CUR_STEP++)) || true
ui_step "$CUR_STEP" "$TOTAL_STEPS" "Installing Configurations & Neovim"
CFG_ARGS=(--mode "$MODE")
[[ "$DRY_RUN" == true ]] && CFG_ARGS+=(--dry-run)
run_logged ./scripts/install-configs.sh "${CFG_ARGS[@]}" || error "Config deployment failed (see $INSTALL_LOG_FILE)"
success "Desktop configurations deployed ($MODE mode)."

NVIM_ARGS=(--mode "$NVIM_MODE")
[[ "$NON_INTERACTIVE" == true ]] && NVIM_ARGS+=(--non-interactive)
[[ "$DRY_RUN" == true ]] && NVIM_ARGS+=(--dry-run)
[[ "$SYNC_NVIM_PLUGINS" == true ]] && NVIM_ARGS+=(--sync-plugins)
run_logged ./scripts/install-nvim.sh "${NVIM_ARGS[@]}" || error "Neovim configuration stage failed (see $INSTALL_LOG_FILE)"

# ---------------------------------------------------------------------
# Stage 4: Wallpapers & Theme Initialization
# ---------------------------------------------------------------------
((CUR_STEP++)) || true
ui_step "$CUR_STEP" "$TOTAL_STEPS" "Wallpapers & Theme Setup"
WP_ARGS=()
[[ "$DRY_RUN" == true ]] && WP_ARGS+=(--dry-run)
run_logged ./scripts/install-wallpapers.sh "${WP_ARGS[@]}" || warn "Wallpaper/theme init reported warnings (see $INSTALL_LOG_FILE)"
success "Wallpapers and Graphite theme ready."

# ---------------------------------------------------------------------
# Stage 5: Validation
# ---------------------------------------------------------------------
((CUR_STEP++)) || true
ui_step "$CUR_STEP" "$TOTAL_STEPS" "Verifying Installation"
if [[ "$DRY_RUN" == false ]]; then
    run_logged ./scripts/validate.sh || error "Post-install verification failed (see $INSTALL_LOG_FILE)"
    success "All validation checks passed."
else
    info "[dry-run] Skipping live file validation."
fi

# Summary
ui_header "INSTALLATION COMPLETE" "Minimal Arch is installed and ready."
if [[ -f "$MANIFEST_PATH" ]]; then
    info "Manifest state : $(./scripts/manifest.sh summary 2>/dev/null || echo recorded)"
fi
info "Theme CLI      : ~/.local/bin/theme-ctl list"
info "Rollback       : ./install.sh --rollback <backup-dir>"
info "Full log       : $INSTALL_LOG_FILE"
printf '\n'

if [[ "$DRY_RUN" == false && "$NO_REBOOT" == false && "$NON_INTERACTIVE" == false && -t 0 && "$ONLY_CONFIGS" == false ]]; then
    if ui_confirm "Reboot now so all session changes take effect?" "n" "$NON_INTERACTIVE"; then
        sudo reboot
    fi
fi
