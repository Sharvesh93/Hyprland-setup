#!/usr/bin/env bash
# Smart, idempotent Arch Linux package and service installer for Minimal Arch.

set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"

NON_INTERACTIVE=false
DRY_RUN=false
SKIP_UPDATE=false

while (( $# > 0 )); do
    case "$1" in
        --non-interactive) NON_INTERACTIVE=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        --skip-update) SKIP_UPDATE=true; shift ;;
        *) error "Unknown option for install-packages.sh: $1" ;;
    esac
done

is_arch_linux || error "This installer supports Arch Linux and Arch-based distributions only."
command -v pacman >/dev/null 2>&1 || error "pacman not found."
command -v sudo >/dev/null 2>&1 || error "sudo is required."
command -v git >/dev/null 2>&1 || error "git is required."

BUILD_TMP=""
cleanup() {
    if [[ -n "$BUILD_TMP" && -d "$BUILD_TMP" ]]; then
        rm -rf -- "$BUILD_TMP"
    fi
}
trap cleanup EXIT

check_connection() {
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --max-time 5 https://archlinux.org >/dev/null 2>&1 && return 0
    fi
    if command -v ping >/dev/null 2>&1; then
        ping -c1 -W 3 archlinux.org >/dev/null 2>&1 && return 0
    fi
    getent hosts archlinux.org >/dev/null 2>&1
}

# Desired packages (automatically split between official repos and AUR)
DESIRED_PACKAGES=(
    hyprland
    hyprlock
    hypridle
    hyprpolkitagent
    hyprsunset
    xdg-desktop-portal-hyprland
    xdg-desktop-portal-gtk
    xdg-utils
    quickshell
    matugen
    awww
    rofi
    swaync
    libnotify
    kitty
    zsh
    zsh-autosuggestions
    zsh-syntax-highlighting
    neovim
    ripgrep
    lazygit
    tree-sitter-cli
    nodejs
    npm
    unzip
    curl
    stylua
    shfmt
    shellcheck
    eza
    fzf
    fd
    zoxide
    jq
    python
    nautilus
    nwg-look
    adwaita-icon-theme
    adwaita-cursors
    gnome-themes-extra
    qt5-wayland
    qt6-wayland
    ttf-iosevka-nerd
    ttf-jetbrains-mono-nerd
    noto-fonts
    noto-fonts-emoji
    grim
    slurp
    wl-clipboard
    cliphist
    brightnessctl
    playerctl
    pipewire
    pipewire-pulse
    pipewire-alsa
    wireplumber
    networkmanager
    nm-connection-editor
    bluez
    bluez-utils
    blueman
    power-profiles-daemon
    base-devel
)

# Determine missing packages without reinstalling already-satisfied ones
declare -A INSTALLED_MAP=()
while IFS= read -r pkg; do
    INSTALLED_MAP["$pkg"]=1
done < <(pacman -Qq 2>/dev/null || true)

MISSING_PACKAGES=()
for pkg in "${DESIRED_PACKAGES[@]}"; do
    if [[ -z "${INSTALLED_MAP[$pkg]:-}" ]]; then
        MISSING_PACKAGES+=("$pkg")
    fi
done

if (( ${#MISSING_PACKAGES[@]} == 0 )); then
    success "All required packages are already installed."
else
    log "Detected ${#MISSING_PACKAGES[@]} missing package(s): ${MISSING_PACKAGES[*]}"

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would check internet, classify repo vs AUR packages, and install missing packages."
    else
        log "Checking internet connection..."
        check_connection || error "No internet connection detected."

        if [[ "$SKIP_UPDATE" == false ]]; then
            log "Refreshing package databases..."
            sudo pacman -Sy --noconfirm
        fi

        REPO_PKGS=()
        AUR_PKGS=()
        for pkg in "${MISSING_PACKAGES[@]}"; do
            if pacman -Si "$pkg" >/dev/null 2>&1; then
                REPO_PKGS+=("$pkg")
            else
                AUR_PKGS+=("$pkg")
            fi
        done

        if (( ${#REPO_PKGS[@]} > 0 )); then
            log "Installing official repository packages (${#REPO_PKGS[@]})..."
            sudo pacman -S --needed --noconfirm "${REPO_PKGS[@]}"
            success "Official packages installed."
        fi

        if (( ${#AUR_PKGS[@]} > 0 )); then
            AUR_HELPER="$(detect_aur_helper)"
            if [[ -z "$AUR_HELPER" ]]; then
                log "Installing yay AUR helper..."
                sudo pacman -S --needed --noconfirm git base-devel
                BUILD_TMP="$(mktemp -d)"
                git clone https://aur.archlinux.org/yay.git "$BUILD_TMP/yay"
                (
                    cd "$BUILD_TMP/yay"
                    makepkg -si --noconfirm
                )
                AUR_HELPER="yay"
            fi

            log "Installing AUR packages (${AUR_PKGS[*]}) via $AUR_HELPER..."
            "$AUR_HELPER" -S --needed --noconfirm --answerdiff=None --answeredit=None "${AUR_PKGS[@]}"
            success "AUR packages installed."
        fi
    fi
fi

# ---------------------------------------------------------------------
# Idempotent System Services
# ---------------------------------------------------------------------
enable_service_if_needed() {
    local service="$1"

    if ! systemctl cat "$service" >/dev/null 2>&1; then
        warn "Service $service not found; skipping."
        return 0
    fi

    if systemctl is-enabled "$service" >/dev/null 2>&1 && systemctl is-active "$service" >/dev/null 2>&1; then
        info "$service is already enabled and running."
        return 0
    fi

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would enable and start $service"
        return 0
    fi

    sudo systemctl enable --now "$service"
    success "Enabled and started $service"
}

log "Configuring system services..."
enable_service_if_needed "NetworkManager.service"
enable_service_if_needed "bluetooth.service"

# power-profiles-daemon conflicts with tlp; preserve tlp if the user chose it.
if systemctl is-enabled tlp.service >/dev/null 2>&1; then
    info "tlp.service is already enabled; skipping power-profiles-daemon to avoid conflict."
else
    enable_service_if_needed "power-profiles-daemon.service"
fi

# ---------------------------------------------------------------------
# Default Interactive Shell (Zsh)
# ---------------------------------------------------------------------
if command -v zsh >/dev/null 2>&1; then
    ZSH_BIN="$(command -v zsh)"
    CURRENT_SHELL="$(getent passwd "$USER" | cut -d: -f7 || true)"
    if [[ "$CURRENT_SHELL" == "$ZSH_BIN" ]]; then
        info "Login shell is already set to $ZSH_BIN."
    else
        if [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] Would set login shell to $ZSH_BIN"
        elif confirm_prompt "Set Zsh ($ZSH_BIN) as your default login shell?" "y" "$NON_INTERACTIVE"; then
            if grep -qx "$ZSH_BIN" /etc/shells 2>/dev/null || [[ -x "$ZSH_BIN" ]]; then
                sudo chsh -s "$ZSH_BIN" "$USER"
                success "Default shell changed to $ZSH_BIN."
            fi
        else
            info "Keeping existing login shell ($CURRENT_SHELL)."
        fi
    fi
fi

success "Package and service setup completed."
