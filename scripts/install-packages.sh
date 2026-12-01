#!/usr/bin/env bash
# Smart, idempotent Arch Linux package and service installer with package ownership tracking.
#
# Usage:
#   install-packages.sh [--non-interactive] [--dry-run] [--skip-update]
#                       [--components id1,id2] [--include-optional] [--summary-only]

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"

REGISTRY_PATH="$SCRIPT_DIR/components.json"
MANIFEST_CTL="$SCRIPT_DIR/scripts/manifest.sh"

NON_INTERACTIVE=false
DRY_RUN=false
SKIP_UPDATE=false
INCLUDE_OPTIONAL=false
SUMMARY_ONLY=false
FILTER_COMPONENTS=""

while (( $# > 0 )); do
    case "$1" in
        --non-interactive) NON_INTERACTIVE=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        --skip-update) SKIP_UPDATE=true; shift ;;
        --include-optional) INCLUDE_OPTIONAL=true; shift ;;
        --summary-only) SUMMARY_ONLY=true; shift ;;
        --components) require_arg "$1" "$#" "${2:-}"; FILTER_COMPONENTS="$2"; shift 2 ;;
        *) error "Unknown option for install-packages.sh: $1" ;;
    esac
done

PACMAN_BIN="${MINIMAL_PACMAN_CMD:-pacman}"

if [[ -z "${MINIMAL_SKIP_ARCH_CHECK:-}" ]]; then
    is_arch_linux || error "This installer supports Arch Linux and Arch-based distributions only."
fi
command -v "$PACMAN_BIN" >/dev/null 2>&1 || error "Package manager not found: $PACMAN_BIN"
command -v python3 >/dev/null 2>&1 || error "python3 is required."

BUILD_TMP=""
cleanup() {
    if [[ -n "$BUILD_TMP" && -d "$BUILD_TMP" ]]; then
        rm -rf -- "$BUILD_TMP"
    fi
}
trap cleanup EXIT

check_connection() {
    if [[ "${MINIMAL_OFFLINE_MOCK:-0}" == "1" ]]; then
        return 0
    fi
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --max-time 5 https://archlinux.org >/dev/null 2>&1 && return 0
    fi
    if command -v ping >/dev/null 2>&1; then
        ping -c1 -W 3 archlinux.org >/dev/null 2>&1 && return 0
    fi
    getent hosts archlinux.org >/dev/null 2>&1
}

# Resolve package -> component pairs & services from components.json cleanly.
declare -A PKG_COMPONENT=()
DESIRED_PACKAGES=()
DESIRED_SERVICES=()

load_from_registry() {
    [[ -f "$REGISTRY_PATH" ]] || error "Component registry missing: $REGISTRY_PATH"

    local reg_rows line kind val extra
    reg_rows="$(
        python3 - "$REGISTRY_PATH" "$FILTER_COMPONENTS" "$INCLUDE_OPTIONAL" <<'PY'
import json, sys
reg_path, flt, inc_opt = sys.argv[1], sys.argv[2], sys.argv[3] == "true"

with open(reg_path, "r", encoding="utf-8") as f:
    data = json.load(f)

valid_ids = {c.get("id", "") for c in data.get("components", []) if c.get("id")}
wanted = None
if flt:
    req = [x.strip() for x in flt.split(",") if x.strip()]
    if not req:
        print("ERROR: --components list is empty.", file=sys.stderr)
        sys.exit(1)
    unknown = [x for x in req if x not in valid_ids]
    if unknown:
        print(f"ERROR: Unknown component ID(s): {', '.join(unknown)}. Valid: {', '.join(sorted(valid_ids))}", file=sys.stderr)
        sys.exit(1)
    wanted = set(req)

seen_svcs = set()
for c in data.get("components", []):
    cid = c.get("id", "")
    if wanted is not None:
        if cid not in wanted:
            continue
    elif not inc_opt and not c.get("default_enabled", True):
        continue
    for p in c.get("packages", []):
        print(f"pkg\t{p}\t{cid}")
    for s in c.get("services", []):
        if s not in seen_svcs:
            seen_svcs.add(s)
            print(f"svc\t{s}\t{cid}")
PY
    )" || error "Failed validating component selection in $REGISTRY_PATH"

    while IFS=$'\t' read -r kind val extra; do
        if [[ "$kind" == "pkg" && -n "$val" ]]; then
            if [[ -z "${PKG_COMPONENT[$val]:-}" ]]; then
                DESIRED_PACKAGES+=("$val")
                PKG_COMPONENT["$val"]="$extra"
            else
                PKG_COMPONENT["$val"]="${PKG_COMPONENT[$val]},$extra"
            fi
        elif [[ "$kind" == "svc" && -n "$val" ]]; then
            DESIRED_SERVICES+=("$val")
        fi
    done <<< "$reg_rows"
}

load_from_registry

declare -A INSTALLED_MAP=()
while IFS= read -r pkg; do
    [[ -n "$pkg" ]] && INSTALLED_MAP["$pkg"]=1
done < <("$PACMAN_BIN" -Qq 2>/dev/null || true)

ALREADY_INSTALLED=()
MISSING_PACKAGES=()
for pkg in "${DESIRED_PACKAGES[@]}"; do
    if [[ -n "${INSTALLED_MAP[$pkg]:-}" ]]; then
        ALREADY_INSTALLED+=("$pkg")
    else
        MISSING_PACKAGES+=("$pkg")
    fi
done

if [[ "$SUMMARY_ONLY" == true ]]; then
    printf 'total=%d installed=%d missing=%d\n' "${#DESIRED_PACKAGES[@]}" "${#ALREADY_INSTALLED[@]}" "${#MISSING_PACKAGES[@]}"
    if (( ${#MISSING_PACKAGES[@]} > 0 )); then
        printf 'missing_list=%s\n' "${MISSING_PACKAGES[*]}"
    fi
    exit 0
fi

# Record preexisting ownership BEFORE installing any missing packages
if [[ "$DRY_RUN" == false && -x "$MANIFEST_CTL" ]]; then
    "$MANIFEST_CTL" init
    for pkg in "${ALREADY_INSTALLED[@]}"; do
        "$MANIFEST_CTL" record-package "$pkg" "preexisting" "${PKG_COMPONENT[$pkg]}"
    done
fi

info "Dependency summary: ${#ALREADY_INSTALLED[@]} installed, ${#MISSING_PACKAGES[@]} missing."

if (( ${#MISSING_PACKAGES[@]} == 0 )); then
    success "All required dependencies are already satisfied."
else
    info "Missing packages: ${MISSING_PACKAGES[*]}"

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would install ${#MISSING_PACKAGES[@]} missing package(s) and record ownership."
    else
        check_connection || error "No internet connection detected."

        # Synchronize databases using a full system upgrade (-Syu) rather than unsafe standalone -Sy
        if [[ "$SKIP_UPDATE" == false ]]; then
            info "Synchronizing package databases with full system upgrade (pacman -Syu)..."
            if [[ "$PACMAN_BIN" == "pacman" ]]; then
                sudo pacman -Syu --noconfirm
            else
                "$PACMAN_BIN" -Syu --noconfirm
            fi
        fi

        REPO_PKGS=()
        AUR_PKGS=()
        for pkg in "${MISSING_PACKAGES[@]}"; do
            if "$PACMAN_BIN" -Si "$pkg" >/dev/null 2>&1; then
                REPO_PKGS+=("$pkg")
            else
                AUR_PKGS+=("$pkg")
            fi
        done

        if (( ${#REPO_PKGS[@]} > 0 )); then
            info "Installing ${#REPO_PKGS[@]} repository package(s)..."
            if [[ "$PACMAN_BIN" == "pacman" ]]; then
                sudo pacman -S --needed --noconfirm "${REPO_PKGS[@]}"
            else
                "$PACMAN_BIN" -S --needed --noconfirm "${REPO_PKGS[@]}"
            fi
            success "Repository packages installed."
        fi

        BOOTSTRAP_TRACKED=()
        for bpkg in git base-devel yay paru; do
            if [[ -n "${INSTALLED_MAP[$bpkg]:-}" ]]; then
                "$MANIFEST_CTL" record-package "$bpkg" "preexisting" "bootstrap"
            fi
        done

        if (( ${#AUR_PKGS[@]} > 0 )); then
            AUR_HELPER="$(detect_aur_helper)"
            if [[ -z "$AUR_HELPER" ]]; then
                info "Installing yay AUR helper..."
                for bpkg in git base-devel; do
                    if [[ -z "${INSTALLED_MAP[$bpkg]:-}" ]]; then
                        BOOTSTRAP_TRACKED+=("$bpkg")
                    fi
                done
                BOOTSTRAP_TRACKED+=("yay")
                if [[ "$PACMAN_BIN" == "pacman" ]]; then
                    sudo pacman -S --needed --noconfirm git base-devel
                else
                    "$PACMAN_BIN" -S --needed --noconfirm git base-devel
                fi
                BUILD_TMP="$(mktemp -d)"
                git clone https://aur.archlinux.org/yay.git "$BUILD_TMP/yay"
                (
                    cd "$BUILD_TMP/yay"
                    makepkg -si --noconfirm
                )
                AUR_HELPER="yay"
            fi

            info "Installing ${#AUR_PKGS[@]} AUR package(s) via $AUR_HELPER..."
            "$AUR_HELPER" -S --needed --noconfirm --answerdiff=None --answeredit=None "${AUR_PKGS[@]}"
            success "AUR packages installed."
        fi

        # Re-query installed packages and record ONLY newly installed packages as ours.
        declare -A AFTER_MAP=()
        while IFS= read -r pkg; do
            [[ -n "$pkg" ]] && AFTER_MAP["$pkg"]=1
        done < <("$PACMAN_BIN" -Qq 2>/dev/null || true)

        for pkg in "${MISSING_PACKAGES[@]}"; do
            if [[ -n "${AFTER_MAP[$pkg]:-}" ]]; then
                "$MANIFEST_CTL" record-package "$pkg" "installed_by_us" "${PKG_COMPONENT[$pkg]}"
            else
                warn "Package '$pkg' did not verify as installed after setup."
            fi
        done

        for bpkg in "${BOOTSTRAP_TRACKED[@]}"; do
            if [[ -n "${AFTER_MAP[$bpkg]:-}" ]]; then
                "$MANIFEST_CTL" record-package "$bpkg" "installed_by_us" "bootstrap"
            fi
        done
    fi
fi

# ---------------------------------------------------------------------
# Idempotent System Services
# ---------------------------------------------------------------------
enable_service_if_needed() {
    local service="$1"
    [[ "${MINIMAL_SKIP_SYSTEMCTL:-0}" == "1" ]] && return 0
    command -v systemctl >/dev/null 2>&1 || return 0

    if ! systemctl cat "$service" >/dev/null 2>&1; then
        warn "Service $service not found; skipping."
        return 0
    fi

    if systemctl is-enabled "$service" >/dev/null 2>&1 && systemctl is-active "$service" >/dev/null 2>&1; then
        info "$service already active."
        return 0
    fi

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would enable and start $service"
        return 0
    fi

    sudo systemctl enable --now "$service" >/dev/null 2>&1 || warn "Could not enable $service"
    success "Enabled $service"
}

if (( ${#DESIRED_SERVICES[@]} > 0 )); then
    for svc in "${DESIRED_SERVICES[@]}"; do
        if [[ "$svc" == "power-profiles-daemon.service" ]] && [[ "${MINIMAL_SKIP_SYSTEMCTL:-0}" != "1" ]] && systemctl is-enabled tlp.service >/dev/null 2>&1; then
            info "tlp.service active; skipping power-profiles-daemon."
            continue
        fi
        enable_service_if_needed "$svc"
    done
fi

# ---------------------------------------------------------------------
# Default Interactive Shell (Zsh)
# ---------------------------------------------------------------------
if [[ "${MINIMAL_SKIP_CHSH:-0}" != "1" ]] && command -v zsh >/dev/null 2>&1; then
    ZSH_BIN="$(command -v zsh)"
    CURRENT_SHELL="$(getent passwd "$USER" | cut -d: -f7 || true)"
    if [[ "$CURRENT_SHELL" != "$ZSH_BIN" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] Would offer setting login shell to $ZSH_BIN"
        elif confirm_prompt "Set Zsh ($ZSH_BIN) as your default login shell?" "y" "$NON_INTERACTIVE"; then
            if grep -qx "$ZSH_BIN" /etc/shells 2>/dev/null || [[ -x "$ZSH_BIN" ]]; then
                sudo chsh -s "$ZSH_BIN" "$USER"
                success "Default shell set to $ZSH_BIN."
            fi
        else
            info "Keeping existing login shell ($CURRENT_SHELL)."
        fi
    fi
fi

success "Dependency check complete."
