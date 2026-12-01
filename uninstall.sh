#!/usr/bin/env bash
# Safe, ownership-aware uninstaller & backup restorer for Minimal Arch.
# Strictly removes only configs and packages recorded as managed/installed by this project.

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"
# shellcheck source=scripts/ui.sh
source "$SCRIPT_DIR/scripts/ui.sh"

DRY_RUN=false
NON_INTERACTIVE=false
CLI_ACTION=""          # configs | packages | component | restore
CLI_COMPONENTS=""
CLI_RESTORE_DIR=""

usage() {
    cat <<'EOF'
Usage: ./uninstall.sh [OPTIONS]

Run without options in a terminal for the interactive Minimal Arch Uninstaller.

Options:
  --configs-only          Remove Minimal Arch configurations only (keeps packages)
  --with-packages         Remove configurations and eligible project-owned packages
  --component <id1,id2>   Remove only specified component(s)
  --restore <dir>         Restore a backup from ~/.config-backup/<timestamp>
  --non-interactive       Run without interactive prompts
  --yes                   Alias for --non-interactive
  --dry-run               Preview all actions without deleting anything
  -h, --help              Show this help message
EOF
}

set_cli_action() {
    local next="$1"
    if [[ -n "$CLI_ACTION" && "$CLI_ACTION" != "$next" ]]; then
        error "Conflicting uninstall options: cannot combine --configs-only, --with-packages, --component, and --restore."
    fi
    CLI_ACTION="$next"
}

while (( $# > 0 )); do
    case "$1" in
        --configs-only) set_cli_action "configs"; shift ;;
        --with-packages) set_cli_action "packages"; shift ;;
        --component) require_arg "$1" "$#" "${2:-}"; set_cli_action "component"; CLI_COMPONENTS="$2"; shift 2 ;;
        --restore) require_arg "$1" "$#" "${2:-}"; set_cli_action "restore"; CLI_RESTORE_DIR="$2"; shift 2 ;;
        --non-interactive|--yes) NON_INTERACTIVE=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        -h|--help) usage; exit 0 ;;
        *) error "Unknown option for uninstall.sh: $1 (use --help for usage)" ;;
    esac
done

[[ "$EUID" -ne 0 ]] || error "Do not run this uninstaller as root."
cd "$SCRIPT_DIR"
init_logging

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
LOCAL_BIN="${HOME}/.local/bin"
BACKUP_ROOT="${BACKUP_ROOT:-$HOME/.config-backup}"
MANIFEST_CTL="$SCRIPT_DIR/scripts/manifest.sh"
MANIFEST_PATH="$MINIMAL_STATE_DIR/manifest.json"
REGISTRY_PATH="$SCRIPT_DIR/components.json"
PACMAN_BIN="${MINIMAL_PACMAN_CMD:-pacman}"

ui_header "MINIMAL ARCH — UNINSTALLER" "Safe removal with package ownership & backup protection"
[[ "$DRY_RUN" == true ]] && warn "DRY-RUN mode enabled: nothing will be removed or modified."

expand_target_path() {
    local p="$1"
    if [[ "$p" == "~/.config/"* ]]; then
        printf '%s/%s\n' "$CONFIG_HOME" "${p#"~/.config/"}"
    elif [[ "$p" == "~/.config" ]]; then
        printf '%s\n' "$CONFIG_HOME"
    elif [[ "$p" == "~/"* ]]; then
        printf '%s/%s\n' "$HOME" "${p#"~/"}"
    else
        printf '%s\n' "$p"
    fi
}

is_safe_path() {
    local p="$1"
    [[ -n "$p" && "$p" != "/" && "$p" != "$HOME" && "$p" != "$CONFIG_HOME" && "$p" != "${WALLPAPER_DIR:-$HOME/Pictures/Wallpapers}" ]]
}

strip_marked_block() {
    local file="$1" begin="$2" end="$3" backup_dir="$4"
    [[ -f "$file" ]] || return 0
    grep -qF -- "$begin" "$file" || return 0

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would remove managed hook ($begin) from $file"
        return 0
    fi

    # Snapshot original before stripping if Pass 1 did not already capture it
    local rel
    if [[ "$file" == "$HOME/"* ]]; then
        rel="${file#"$HOME/"}"
    else
        rel="_external/${file#/}"
    fi
    if [[ ! -e "$backup_dir/$rel" ]]; then
        mkdir -p "$(dirname "$backup_dir/$rel")" || error "Failed to create backup directory for $file"
        cp -a -- "$file" "$backup_dir/$rel" || error "Failed to back up $file before stripping hook"
        [[ "$file" == "$HOME/"* ]] && printf 'file\t%s\n' "$rel" >> "$backup_dir/manifest.tsv"
    fi

    python3 - "$file" "$begin" "$end" <<'PY'
import sys
path, begin, end = sys.argv[1:4]
with open(path, "r", encoding="utf-8") as f:
    lines = f.readlines()
out = []
skip = False
for line in lines:
    if begin in line:
        skip = True
        continue
    if skip and end in line:
        skip = False
        continue
    if not skip:
        out.append(line)
# Trim leading/trailing blank lines caused by hook removal
while out and out[-1].strip() == "":
    out.pop()
with open(path, "w", encoding="utf-8") as f:
    f.writelines(out)
    if out and not out[-1].endswith("\n"):
        f.write("\n")
PY
    success "Cleaned managed block from $file"
}

restore_omarchy_bar_if_needed() {
    # Optional Omarchy-only cleanup: never creates or requires Omarchy directories on vanilla Arch.
    [[ "${MINIMAL_SKIP_OMARCHY:-0}" == "1" ]] && return 0
    if [[ ! -d /usr/share/omarchy ]] && ! command -v omarchy-shell >/dev/null 2>&1 && ! command -v omarchy-toggle-bar >/dev/null 2>&1; then
        return 0
    fi
    local toggle_file="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/toggles/bar-off"
    if [[ -f "$toggle_file" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] Would remove optional Omarchy bar-off toggle ($toggle_file)"
        else
            rm -f -- "$toggle_file"
            if command -v omarchy-shell >/dev/null 2>&1; then
                omarchy-shell -q omarchy.bar syncHidden >/dev/null 2>&1 || true
            fi
            success "Restored optional Omarchy bar visibility toggle."
        fi
    fi
}

component_is_installed() {
    local cid="$1"
    [[ -f "$MANIFEST_PATH" ]] || return 1
    python3 - "$MANIFEST_PATH" "$cid" <<'PY' 2>/dev/null
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as f:
    d = json.load(f)
sys.exit(0 if d.get("components", {}).get(sys.argv[2], {}).get("installed") else 1)
PY
}

verify_file_digest() {
    local path="$1" expected="$2"
    python3 - "$path" "$expected" <<'PY'
import hashlib, os, sys
path, expected = sys.argv[1:3]
if not expected or not os.path.lexists(path):
    sys.exit(1)
if os.path.islink(path):
    actual = "symlink:" + os.readlink(path)
elif os.path.isfile(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            chunk = f.read(65536)
            if not chunk:
                break
            h.update(chunk)
    actual = "sha256:" + h.hexdigest()
else:
    sys.exit(1)
sys.exit(0 if actual == expected else 1)
PY
}

remove_components() {
    local comps=("$@")
    (( ${#comps[@]} > 0 )) || { info "No components selected."; return 0; }

    if [[ ! -f "$MANIFEST_PATH" ]]; then
        warn "No installation manifest ($MANIFEST_PATH) found. Ownership cannot be verified; skipping configuration removal."
        REMOVED_CONFIG_COUNT=0
        return 0
    fi

    # Migrate legacy schema v1 manifests conservatively before verifying ownership
    if [[ -x "$MANIFEST_CTL" ]]; then
        "$MANIFEST_CTL" migrate-v2 >/dev/null 2>&1 || true
    fi

    local backup_base="$BACKUP_ROOT/pre-uninstall_$(date +%Y-%m-%d_%H-%M-%S)"
    local backup_dir="$backup_base"
    local bak_seq=1
    while [[ -e "$backup_dir" ]]; do
        backup_dir="${backup_base}_${bak_seq}"
        ((bak_seq++))
    done

    local removing_lock_idle=false
    local cid
    for cid in "${comps[@]}"; do
        [[ "$cid" == "lock_idle" ]] && removing_lock_idle=true
    done

    # Build verified file list, owned empty-dir list, & marked blocks strictly from manifest.json
    local files_to_remove=()
    local owned_dirs_to_check=()
    local blocks_to_strip=()
    local skipped_modified=()
    for cid in "${comps[@]}"; do
        while IFS=$'\t' read -r kind val extra1 extra2; do
            if [[ "$kind" == "unverified" ]]; then
                warn "Skipping '$cid': file-level ownership could not be verified in manifest."
                continue
            elif [[ "$kind" == "file" ]]; then
                local real_p
                real_p="$(expand_target_path "$val")"
                is_safe_path "$real_p" || continue
                # Preserve lock_idle files if hyprland is removed alone while lock_idle stays
                if [[ "$cid" == "hyprland" && "$removing_lock_idle" == false ]]; then
                    if [[ "$real_p" == "$CONFIG_HOME/hypr/hyprlock.conf" || "$real_p" == "$CONFIG_HOME/hypr/hypridle.conf" ]]; then
                        continue
                    fi
                fi
                [[ -e "$real_p" || -L "$real_p" ]] || continue
                if verify_file_digest "$real_p" "$extra1"; then
                    files_to_remove+=("$real_p")
                else
                    skipped_modified+=("$real_p")
                fi
            elif [[ "$kind" == "dir" ]]; then
                local real_d
                real_d="$(expand_target_path "$val")"
                is_safe_path "$real_d" || continue
                owned_dirs_to_check+=("$real_d")
            elif [[ "$kind" == "block" ]]; then
                local real_f
                real_f="$(expand_target_path "$val")"
                if [[ -f "$real_f" ]] && grep -qF -- "$extra1" "$real_f"; then
                    blocks_to_strip+=("$real_f"$'\t'"$extra1"$'\t'"$extra2")
                fi
            fi
        done < <(
            python3 - "$MANIFEST_PATH" "$cid" <<'PY'
import json, sys
man_path, cid = sys.argv[1:3]
try:
    with open(man_path, "r", encoding="utf-8") as f:
        mc = json.load(f).get("components", {}).get(cid, {})
except Exception:
    mc = {}
if not mc or not mc.get("installed"):
    sys.exit(0)
if int(mc.get("ownership_version", 0) or 0) < 2:
    print(f"unverified\t{cid}\t\t")
    sys.exit(0)
for fe in mc.get("owned_files", []):
    if isinstance(fe, dict) and fe.get("path") and fe.get("digest"):
        print(f"file\t{fe['path']}\t{fe['digest']}\t")
for d in mc.get("owned_dirs", []):
    if d:
        print(f"dir\t{d}\t\t")
for b in mc.get("marked_blocks", []):
    print(f"block\t{b.get('file','')}\t{b.get('begin','')}\t{b.get('end','')}")
PY
        )
    done

    # Deduplicate verified file paths & owned directories cleanly
    local -A seen_p=()
    local unique_files=()
    local p
    for p in "${files_to_remove[@]}"; do
        if [[ -z "${seen_p[$p]:-}" ]]; then
            seen_p["$p"]=1
            unique_files+=("$p")
        fi
    done

    local -A seen_d=()
    local unique_dirs=()
    for p in "${owned_dirs_to_check[@]}"; do
        if [[ -z "${seen_d[$p]:-}" ]]; then
            seen_d["$p"]=1
            unique_dirs+=("$p")
        fi
    done

    ui_section "Paths Scheduled for Removal"
    if (( ${#unique_files[@]} == 0 )) && (( ${#blocks_to_strip[@]} == 0 )); then
        info "No verified unmodified Minimal Arch files found for selected component(s)."
    else
        for p in "${unique_files[@]}"; do
            info "Remove : $p"
        done
        local blk
        for blk in "${blocks_to_strip[@]}"; do
            IFS=$'\t' read -r bf _ _ <<< "$blk"
            [[ -f "$bf" ]] && info "Clean  : $bf (remove Minimal Arch section only)"
        done
    fi
    if (( ${#skipped_modified[@]} > 0 )); then
        for p in "${skipped_modified[@]}"; do
            warn "Keep (user-modified): $p"
        done
    fi
    info "Protected (kept): pre-existing/unrelated files, user edits, wallpapers, ~/.local/share/nvim"

    local confirm_default="n"
    [[ "$NON_INTERACTIVE" == true ]] && confirm_default="y"
    if ! ui_confirm "Back up and remove verified Minimal Arch files?" "$confirm_default" "$NON_INTERACTIVE"; then
        info "Removal cancelled."
        return 1
    fi

    if [[ "$DRY_RUN" == false ]] && (( ${#unique_files[@]} > 0 || ${#blocks_to_strip[@]} > 0 )); then
        mkdir -p "$backup_dir" || error "Failed to create pre-uninstall backup directory: $backup_dir"
        : > "$backup_dir/manifest.tsv" || error "Failed to initialize backup manifest: $backup_dir/manifest.tsv"

        # Pass 1: Back up EVERY verified file and marked-block file before deleting or modifying anything
        for p in "${unique_files[@]}"; do
            local rel
            if [[ "$p" == "$HOME/"* ]]; then
                rel="${p#"$HOME/"}"
            else
                rel="_external/${p#/}"
            fi
            mkdir -p "$(dirname "$backup_dir/$rel")" || error "Failed to create backup parent for $p"
            rm -rf -- "$backup_dir/$rel"
            cp -a -- "$p" "$backup_dir/$rel" || error "Failed to back up $p; aborting uninstall before deleting any files."
            if [[ "$p" == "$HOME/"* ]]; then
                printf 'file\t%s\n' "$rel" >> "$backup_dir/manifest.tsv"
            fi
        done

        local blk bf bb _be rel_blk
        for blk in "${blocks_to_strip[@]}"; do
            IFS=$'\t' read -r bf bb _be <<< "$blk"
            [[ -f "$bf" ]] || continue
            grep -qF -- "$bb" "$bf" || continue
            if [[ "$bf" == "$HOME/"* ]]; then
                rel_blk="${bf#"$HOME/"}"
            else
                rel_blk="_external/${bf#/}"
            fi
            if [[ ! -e "$backup_dir/$rel_blk" ]]; then
                mkdir -p "$(dirname "$backup_dir/$rel_blk")" || error "Failed to create backup parent for $bf"
                cp -a -- "$bf" "$backup_dir/$rel_blk" || error "Failed to back up $bf; aborting uninstall before modifying any files."
                [[ "$bf" == "$HOME/"* ]] && printf 'file\t%s\n' "$rel_blk" >> "$backup_dir/manifest.tsv"
            fi
        done
    fi

    # Pass 2: Safe to delete ONLY verified files now that all pre-uninstall backups succeeded
    local removed_count=0
    for p in "${unique_files[@]}"; do
        if [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] Would back up & remove verified file $p"
            ((removed_count++)) || true
            continue
        fi

        rm -f -- "$p"
        success "Removed $p"
        ((removed_count++)) || true
    done

    for blk in "${blocks_to_strip[@]}"; do
        IFS=$'\t' read -r bf bb be <<< "$blk"
        strip_marked_block "$bf" "$bb" "$be" "$backup_dir"
    done

    # Pass 3: Remove owned directories ONLY if they are verified as created by Minimal Arch AND completely empty
    if (( ${#unique_dirs[@]} > 0 )); then
        while IFS= read -r p; do
            [[ -n "$p" ]] || continue
            is_safe_path "$p" || continue
            if [[ "$DRY_RUN" == true ]]; then
                info "[dry-run] Would remove directory $p if empty"
                continue
            fi
            if [[ -d "$p" && ! -L "$p" ]] && [[ -z "$(ls -A -- "$p" 2>/dev/null || true)" ]]; then
                rmdir -- "$p" && success "Removed empty directory $p"
            fi
        done < <(printf '%s\n' "${unique_dirs[@]}" | awk '{ print length($0) "\t" $0 }' | sort -rn | cut -f2-)
    fi

    if [[ "$DRY_RUN" == false ]]; then
        for cid in "${comps[@]}"; do
            [[ "$cid" == "quickshell" ]] && restore_omarchy_bar_if_needed
            [[ -x "$MANIFEST_CTL" ]] && "$MANIFEST_CTL" remove-component "$cid"
        done
        if [[ -d "$backup_dir" && -s "$backup_dir/manifest.tsv" ]]; then
            success "Pre-uninstall safety snapshot saved to: $backup_dir"
            "$MANIFEST_CTL" record-backup "$backup_dir" "uninstall" >/dev/null 2>&1 || true
        elif [[ -d "$backup_dir" ]]; then
            rm -rf -- "$backup_dir"
        fi
    fi

    REMOVED_CONFIG_COUNT="$removed_count"
}

compute_and_remove_packages() {
    local comp_filter="${1:-}" # optional comma-separated components being removed

    if [[ ! -f "$MANIFEST_PATH" ]]; then
        warn "No installation manifest ($MANIFEST_PATH) found. Cannot verify package ownership safely; skipping package removal."
        return 0
    fi

    local analysis
    analysis="$(
        python3 - "$MANIFEST_PATH" "$REGISTRY_PATH" "$PACMAN_BIN" "$comp_filter" <<'PY'
import json, os, subprocess, sys

man_path, reg_path, pacman_bin, comp_filter = sys.argv[1:5]
filter_set = {c.strip() for c in comp_filter.split(",") if c.strip()} if comp_filter else None

PROTECTED = {
    "base", "base-devel", "linux", "linux-lts", "linux-zen", "linux-hardened",
    "systemd", "glibc", "bash", "zsh", "git", "sudo", "pacman", "yay", "paru",
    "networkmanager", "pipewire", "pipewire-pulse", "pipewire-alsa", "wireplumber",
    "bluez", "bluez-utils", "noto-fonts", "noto-fonts-emoji", "curl", "unzip",
    "python", "jq", "xdg-utils", "nautilus", "gum", "openssh", "vim", "mesa",
    "wayland", "seatd"
}

with open(man_path, "r", encoding="utf-8") as f:
    man = json.load(f)

installed_raw = subprocess.run([pacman_bin, "-Qq"], capture_output=True, text=True)
if installed_raw.returncode != 0:
    print("ERROR\tFailed querying installed packages via " + pacman_bin)
    sys.exit(0)
system_installed = {x.strip() for x in installed_raw.stdout.splitlines() if x.strip()}

# Identify remaining installed components if filtering by component
remaining_comps = {
    cid for cid, info in man.get("components", {}).items()
    if info.get("installed") and (filter_set is not None and cid not in filter_set)
}

reg_pkgs_by_comp = {}
if os.path.isfile(reg_path):
    with open(reg_path, "r", encoding="utf-8") as rf:
        for c in json.load(rf).get("components", []):
            reg_pkgs_by_comp[c.get("id", "")] = set(c.get("packages", []))

pkgs_needed_by_remaining = set()
for rcid in remaining_comps:
    pkgs_needed_by_remaining |= reg_pkgs_by_comp.get(rcid, set())

candidates = {}
kept = []

for pkg, info in sorted(man.get("packages", {}).items()):
    if pkg not in system_installed:
        continue
    status = info.get("status", "unknown")
    pkg_comps = set(info.get("components", []))
    if filter_set is not None and not (pkg_comps & filter_set):
        continue
    if status != "installed_by_us":
        kept.append((pkg, "preexisting prior to Minimal Arch"))
        continue
    if pkg in PROTECTED:
        kept.append((pkg, "protected essential system package"))
        continue
    if pkg in pkgs_needed_by_remaining:
        kept.append((pkg, "still used by remaining component"))
        continue
    candidates[pkg] = True

def required_by(pkg):
    res = subprocess.run([pacman_bin, "-Qi", pkg], capture_output=True, text=True)
    if res.returncode != 0:
        return {"UNKNOWN"}
    reqs = set()
    for line in res.stdout.splitlines():
        if line.startswith("Required By"):
            _, _, rhs = line.partition(":")
            for tok in rhs.strip().split():
                if tok != "None":
                    reqs.add(tok)
    return reqs

# Fixed-point pruning: keep any package required by another installed package NOT in eligible set
changed = True
eligible = set(candidates.keys())
while changed:
    changed = False
    for pkg in sorted(list(eligible)):
        reqs = required_by(pkg)
        external = reqs - eligible
        if external:
            eligible.remove(pkg)
            kept.append((pkg, "required by: " + ", ".join(sorted(external))))
            changed = True

for pkg in sorted(eligible):
    print(f"ELIGIBLE\t{pkg}")
for pkg, reason in sorted(kept):
    print(f"KEPT\t{pkg}\t{reason}")
PY
    )"

    local eligible_pkgs=()
    local kept_lines=()
    while IFS=$'\t' read -r tag p reason; do
        if [[ "$tag" == "ERROR" ]]; then
            warn "$p"
            return 1
        elif [[ "$tag" == "ELIGIBLE" && -n "$p" ]]; then
            eligible_pkgs+=("$p")
        elif [[ "$tag" == "KEPT" && -n "$p" ]]; then
            kept_lines+=("$p ($reason)")
        fi
    done <<< "$analysis"

    ui_section "Package Ownership & Dependency Analysis"
    if (( ${#kept_lines[@]} > 0 )); then
        info "Protected / retained packages (will NOT be removed):"
        local kl
        for kl in "${kept_lines[@]}"; do
            info "  • $kl"
        done
    fi

    if (( ${#eligible_pkgs[@]} == 0 )); then
        info "No packages are eligible for safe removal."
        return 0
    fi

    printf '\n'
    warn "Packages eligible for removal (installed by Minimal Arch, unused elsewhere):"
    local ep
    for ep in "${eligible_pkgs[@]}"; do
        info "  - $ep"
    done

    local pkg_confirm_default="n"
    [[ "$NON_INTERACTIVE" == true ]] && pkg_confirm_default="y"
    if ! ui_confirm "Confirm removal of these ${#eligible_pkgs[@]} package(s)?" "$pkg_confirm_default" "$NON_INTERACTIVE"; then
        info "Package removal cancelled; kept all packages."
        return 0
    fi

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would remove: ${eligible_pkgs[*]}"
        REMOVED_PACKAGES=("${eligible_pkgs[@]}")
        return 0
    fi

    local rem_status=0
    if [[ "$PACMAN_BIN" == "pacman" ]]; then
        sudo pacman -R --noconfirm "${eligible_pkgs[@]}" || rem_status=$?
    else
        "$PACMAN_BIN" -R --noconfirm "${eligible_pkgs[@]}" || rem_status=$?
    fi

    if (( rem_status == 0 )); then
        for ep in "${eligible_pkgs[@]}"; do
            "$MANIFEST_CTL" remove-package "$ep"
        done
        REMOVED_PACKAGES=("${eligible_pkgs[@]}")
        success "Removed ${#eligible_pkgs[@]} package(s)."
    else
        warn "Package removal failed cleanly with exit code $rem_status; check package manager output."
    fi
}

action_restore_backup() {
    local target_backup="${1:-}"
    if [[ -z "$target_backup" ]]; then
        if [[ ! -d "$BACKUP_ROOT" ]]; then
            warn "No backup directory found at $BACKUP_ROOT."
            return 0
        fi
        local backups=()
        while IFS= read -r b; do
            [[ -d "$b" ]] && backups+=("$b")
        done < <(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d | sort -r)

        if (( ${#backups[@]} == 0 )); then
            info "No configuration backups available in $BACKUP_ROOT."
            return 0
        fi

        local bchoice
        bchoice="$(ui_menu "Select a backup to restore:" "${backups[@]}" "Cancel")" || return 0
        if (( bchoice > ${#backups[@]} )); then
            info "Restore cancelled."
            return 0
        fi
        target_backup="${backups[$((bchoice - 1))]}"
    fi

    [[ -d "$target_backup" ]] || error "Backup directory not found: $target_backup"
    info "Selected backup: $target_backup"
    local res_confirm_default="n"
    [[ "$NON_INTERACTIVE" == true ]] && res_confirm_default="y"
    if ! ui_confirm "Save current files to a pre-restore backup and restore this backup?" "$res_confirm_default" "$NON_INTERACTIVE"; then
        info "Restore cancelled."
        return 0
    fi

    RESTORE_ARGS=(--restore "$target_backup")
    [[ "$DRY_RUN" == true ]] && RESTORE_ARGS+=(--dry-run)
    ./scripts/backup.sh "${RESTORE_ARGS[@]}" || error "Backup restore failed; existing configurations preserved."
    success "Configuration restore finished."
}

# ---------------------------------------------------------------------
# Dispatch Flow
# ---------------------------------------------------------------------
REMOVED_CONFIG_COUNT=0
REMOVED_PACKAGES=()

ALL_COMPONENT_IDS=()
while IFS= read -r cid; do
    [[ -n "$cid" ]] && ALL_COMPONENT_IDS+=("$cid")
done < <(
    python3 - "$REGISTRY_PATH" <<'PY'
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as f:
    for c in json.load(f).get("components", []):
        print(c.get("id", ""))
PY
)

if [[ -z "$CLI_ACTION" ]]; then
    if [[ "$NON_INTERACTIVE" == true || ! -t 0 ]]; then
        error "Specify an action flag (--configs-only, --with-packages, --component, or --restore) in non-interactive mode."
    fi
    menu_choice="$(ui_menu "Choose an uninstallation action:" \
        "1. Remove Desktop Configurations" \
        "2. Remove Configurations and Installed Packages" \
        "3. Remove Selected Components" \
        "4. Restore Previous Configurations" \
        "5. Exit")" || exit 0
    case "$menu_choice" in
        1) CLI_ACTION="configs" ;;
        2) CLI_ACTION="packages" ;;
        3) CLI_ACTION="component" ;;
        4) CLI_ACTION="restore" ;;
        5) info "Exited without making changes."; exit 0 ;;
    esac
fi

case "$CLI_ACTION" in
    configs)
        remove_components "${ALL_COMPONENT_IDS[@]}" || exit 0
        ;;
    packages)
        pkg_menu=1
        if [[ "$NON_INTERACTIVE" == false && -t 0 ]]; then
            pkg_menu="$(ui_menu "Do you also want to remove packages installed by Minimal Arch?" \
                "1. Yes, remove eligible packages." \
                "2. No, remove configurations only." \
                "3. Cancel.")" || exit 0
        fi
        case "$pkg_menu" in
            1)
                remove_components "${ALL_COMPONENT_IDS[@]}" || exit 0
                compute_and_remove_packages
                ;;
            2)
                remove_components "${ALL_COMPONENT_IDS[@]}" || exit 0
                ;;
            *)
                info "Cancelled."
                exit 0
                ;;
        esac
        ;;
    component)
        SELECTED_COMPS=()
        if [[ -n "$CLI_COMPONENTS" ]]; then
            IFS=',' read -ra _raw_comps <<< "$CLI_COMPONENTS"
            local_cid=""
            for local_cid in "${_raw_comps[@]}"; do
                local_cid="${local_cid//[[:space:]]/}"
                [[ -n "$local_cid" ]] || continue
                valid_cid=false
                for known in "${ALL_COMPONENT_IDS[@]}"; do
                    if [[ "$local_cid" == "$known" ]]; then
                        valid_cid=true
                        break
                    fi
                done
                [[ "$valid_cid" == true ]] || error "Unknown component ID '$local_cid' in --component (valid: ${ALL_COMPONENT_IDS[*]})."
                SELECTED_COMPS+=("$local_cid")
            done
            (( ${#SELECTED_COMPS[@]} > 0 )) || error "--component requires at least one valid component ID."
        else
            # Build interactive checklist with live [installed] badges
            MENU_LABELS=()
            MENU_IDS=()
            for cid in "${ALL_COMPONENT_IDS[@]}"; do
                cname="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(next((c["name"] for c in d["components"] if c["id"]==sys.argv[2]), sys.argv[2]))' "$REGISTRY_PATH" "$cid")"
                if component_is_installed "$cid"; then
                    MENU_LABELS+=("$cname ($cid) [installed]")
                else
                    MENU_LABELS+=("$cname ($cid) [not installed]")
                fi
                MENU_IDS+=("$cid")
            done
            picked="$(ui_checklist "Select component(s) to remove:" "${MENU_LABELS[@]}")" || { info "Cancelled."; exit 0; }
            while IFS= read -r idx; do
                [[ -n "$idx" ]] && SELECTED_COMPS+=("${MENU_IDS[$((idx - 1))]}")
            done <<< "$picked"
        fi
        remove_components "${SELECTED_COMPS[@]}" || exit 0
        if [[ "$NON_INTERACTIVE" == false && -t 0 ]]; then
            if ui_confirm "Check if any exclusive packages from these component(s) can also be removed?" "n" "$NON_INTERACTIVE"; then
                local_csv="$(IFS=','; echo "${SELECTED_COMPS[*]}")"
                compute_and_remove_packages "$local_csv"
            fi
        fi
        ;;
    restore)
        action_restore_backup "$CLI_RESTORE_DIR"
        exit 0
        ;;
    *)
        error "Unsupported action: $CLI_ACTION"
        ;;
esac

ui_header "UNINSTALL COMPLETE" "Minimal Arch cleanup summary"
info "Managed paths processed : $REMOVED_CONFIG_COUNT"
info "Packages removed        : ${#REMOVED_PACKAGES[@]} ${REMOVED_PACKAGES[*]:+(${REMOVED_PACKAGES[*]})}"
info "Unrelated ~/.config/* and user wallpapers were preserved."
