#!/usr/bin/env bash
# Modular 5-stage Minimal Arch Desktop Updater.
# Uses components.json + ~/.local/state/minimal-arch/manifest.json to safely
# fast-forward Git updates, preserve user work, apply component updates & migrations,
# and register future components without monolithic hardcoding.

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"
# shellcheck source=scripts/ui.sh
source "$SCRIPT_DIR/scripts/ui.sh"

NON_INTERACTIVE=false
DRY_RUN=false
NO_RESTART=false
SKIP_PACKAGES=false
MODE_OVERRIDE=""
SELECTED_COMPS_CSV=""

usage() {
    cat <<'EOF'
Usage: ./update.sh [OPTIONS]

Checks for Minimal Arch repository updates, previews affected components,
safely fast-forwards, backs up user configs, and applies updates.

Options:
  --non-interactive       Run without interactive prompts
  --yes                   Alias for --non-interactive
  --dry-run               Preview updates without modifying files or git state
  --mode <mode>           Override config update mode (preserve | replace)
  --components <id1,id2>  Explicitly include specific component(s) to update/install
  --skip-packages         Skip installing new dependencies
  --no-restart            Do not prompt to reload Hyprland / restart QuickShell
  -h, --help              Show this help message
EOF
}

while (( $# > 0 )); do
    case "$1" in
        --non-interactive|--yes) NON_INTERACTIVE=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        --mode)
            require_arg "$1" "$#" "${2:-}"
            MODE_OVERRIDE="$2"
            shift 2
            ;;
        --components)
            require_arg "$1" "$#" "${2:-}"
            SELECTED_COMPS_CSV="$2"
            shift 2
            ;;
        --skip-packages) SKIP_PACKAGES=true; shift ;;
        --no-restart) NO_RESTART=true; shift ;;
        -h|--help) usage; exit 0 ;;
        *) error "Unknown option for update.sh: $1 (use --help for usage)" ;;
    esac
done

if [[ -n "$MODE_OVERRIDE" && "$MODE_OVERRIDE" != "preserve" && "$MODE_OVERRIDE" != "replace" ]]; then
    error "Invalid --mode '$MODE_OVERRIDE' for update.sh (expected: preserve or replace)."
fi

[[ "$EUID" -ne 0 ]] || error "Do not run this updater as root."
cd "$SCRIPT_DIR"
init_logging

MANIFEST_CTL="$SCRIPT_DIR/scripts/manifest.sh"
MANIFEST_PATH="$MINIMAL_STATE_DIR/manifest.json"
REGISTRY_PATH="$SCRIPT_DIR/components.json"

ui_header "MINIMAL ARCH — UPDATER" "Checking repository and installed desktop state"
[[ "$DRY_RUN" == true ]] && warn "DRY-RUN mode enabled: no changes will be written."

# ---------------------------------------------------------------------
# Stage 1: Environment Checks
# ---------------------------------------------------------------------
ui_step 1 5 "Environment Checks"

[[ -f "$SCRIPT_DIR/install.sh" && -f "$REGISTRY_PATH" ]] || \
    error "Must be run from the Minimal Arch repository directory."
command -v git >/dev/null 2>&1 || error "git is required but not installed."
command -v python3 >/dev/null 2>&1 || error "python3 is required but not installed."
git -C "$SCRIPT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1 || \
    error "Current directory is not a Git repository ($SCRIPT_DIR)."

BRANCH="$(git -C "$SCRIPT_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
[[ -n "$BRANCH" && "$BRANCH" != "HEAD" ]] || \
    error "Repository is on a detached HEAD. Check out a branch before updating (e.g. 'git checkout main')."

REMOTE="$(git -C "$SCRIPT_DIR" config "branch.$BRANCH.remote" 2>/dev/null || true)"
[[ -n "$REMOTE" ]] || REMOTE="origin"
git -C "$SCRIPT_DIR" remote get-url "$REMOTE" >/dev/null 2>&1 || \
    error "No Git remote '$REMOTE' configured. Add one with: git remote add origin <url>"

STASHED=false
STASH_MSG=""
STASH_SHA=""
STASH_ID=""
STASH_STATE="none" # none | active | restored | preserved | conflict
DIRTY_STATUS="$(git -C "$SCRIPT_DIR" status --porcelain)"
if [[ -n "$DIRTY_STATUS" ]]; then
    warn "Uncommitted local changes detected in the repository:"
    printf '%s\n' "$DIRTY_STATUS" | sed 's/^/      /'

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would prompt to stash or abort due to local changes."
    elif [[ "$NON_INTERACTIVE" == true || ! -t 0 ]]; then
        error "Working tree has uncommitted changes. Commit or run 'git stash' before running update.sh non-interactively."
    else
        dirty_choice="$(ui_menu "How should uncommitted local changes be handled?" \
            "Stash changes safely, apply updates, then pop stash" \
            "Cancel update so I can review/commit manually")" || exit 0
        if [[ "$dirty_choice" == "1" ]]; then
            STASH_MSG="minimal-arch-update-$(date +%Y%m%d-%H%M%S)"
            if ! git -C "$SCRIPT_DIR" stash push -u -m "$STASH_MSG" >/dev/null; then
                error "Failed to create Git stash; working tree left untouched."
            fi
            STASH_SHA="$(git -C "$SCRIPT_DIR" rev-parse --verify stash@{0} 2>/dev/null || true)"
            [[ -n "$STASH_SHA" ]] || error "Git stash could not be verified; aborting cleanly."
            STASH_ID="$STASH_MSG (${STASH_SHA:0:7})"
            STASHED=true
            STASH_STATE="active"
            success "Saved local modifications to Git stash: $STASH_ID"
        else
            info "Update cancelled; local changes preserved untouched."
            exit 0
        fi
    fi
fi

find_stash_ref() {
    [[ -n "$STASH_SHA" ]] || return 1
    git -C "$SCRIPT_DIR" stash list --format='%gd %H' 2>/dev/null \
        | awk -v sha="$STASH_SHA" '$2 == sha { print $1; exit }'
}

restore_stash_note() {
    if [[ "$STASHED" == true ]]; then
        STASH_STATE="preserved"
        local cur_ref
        cur_ref="$(find_stash_ref || true)"
        warn "Git stash preserved (not discarded): ${cur_ref:-stash} — $STASH_ID"
        warn "Recover with: git stash pop ${cur_ref:-}"
    fi
}

pop_stash_safely() {
    [[ "$STASHED" == true ]] || return 0
    local cur_ref
    cur_ref="$(find_stash_ref || true)"
    if [[ -z "$cur_ref" ]]; then
        warn "Stash entry $STASH_ID was not found in git stash list; skipping auto-pop."
        STASH_STATE="preserved"
        return 1
    fi
    if git -C "$SCRIPT_DIR" stash pop "$cur_ref" >/dev/null 2>&1; then
        STASHED=false
        STASH_STATE="restored"
        success "Restored stashed local modifications ($STASH_ID)."
        return 0
    else
        STASH_STATE="conflict"
        warn "Stash pop conflicted or failed for ${cur_ref} — $STASH_ID (stash preserved intentionally)."
        warn "Resolve conflicts, then inspect with: git stash list"
        return 1
    fi
}

LOCAL_SHA="$(git -C "$SCRIPT_DIR" rev-parse HEAD)"
LOCAL_SHORT="$(git -C "$SCRIPT_DIR" rev-parse --short HEAD)"
if [[ -f "$MANIFEST_PATH" ]]; then
    "$MANIFEST_CTL" migrate-v2 >/dev/null 2>&1 || true
fi

INSTALLED_COMPONENTS=()
if [[ -f "$MANIFEST_PATH" ]]; then
    while IFS= read -r c; do
        [[ -n "$c" ]] && INSTALLED_COMPONENTS+=("$c")
    done < <("$MANIFEST_CTL" components 2>/dev/null || true)
fi

PREV_VERSION="$("$MANIFEST_CTL" version 2>/dev/null || echo "$LOCAL_SHORT")"
info "Branch            : $BRANCH -> $REMOTE"
info "Current commit    : $LOCAL_SHORT (manifest version: $PREV_VERSION)"
info "Installed tracked : ${#INSTALLED_COMPONENTS[@]} component(s)"

# ---------------------------------------------------------------------
# Stage 2: Check for Updates
# ---------------------------------------------------------------------
ui_step 2 5 "Checking Remote for Updates"

if ! git -C "$SCRIPT_DIR" fetch --tags "$REMOTE" >/dev/null 2>&1; then
    restore_stash_note
    error "Failed to fetch updates from '$REMOTE'. Check network access and remote URL."
fi

UPSTREAM="$(git -C "$SCRIPT_DIR" rev-parse --abbrev-ref "${BRANCH}@{upstream}" 2>/dev/null || printf '%s/%s' "$REMOTE" "$BRANCH")"
if ! git -C "$SCRIPT_DIR" rev-parse --verify "$UPSTREAM" >/dev/null 2>&1; then
    restore_stash_note
    error "Remote tracking ref '$UPSTREAM' was not found after fetch."
fi

REMOTE_SHA="$(git -C "$SCRIPT_DIR" rev-parse "$UPSTREAM")"
REMOTE_SHORT="$(git -C "$SCRIPT_DIR" rev-parse --short "$UPSTREAM")"

HAS_GIT_UPDATES=false
if [[ "$LOCAL_SHA" != "$REMOTE_SHA" ]]; then
    HAS_GIT_UPDATES=true
fi

LOCAL_REG_JSON="$(mktemp)"
TARGET_REG_JSON="$(mktemp)"
cleanup_tmp() {
    rm -f "$LOCAL_REG_JSON" "$TARGET_REG_JSON"
}
trap cleanup_tmp EXIT

if ! git -C "$SCRIPT_DIR" show "$LOCAL_SHA:components.json" > "$LOCAL_REG_JSON" 2>/dev/null; then
    cp "$REGISTRY_PATH" "$LOCAL_REG_JSON"
fi
if ! git -C "$SCRIPT_DIR" show "$REMOTE_SHA:components.json" > "$TARGET_REG_JSON" 2>/dev/null; then
    cp "$REGISTRY_PATH" "$TARGET_REG_JSON"
fi

# Validate explicit --components selection against target registry before changing state
if [[ -n "$SELECTED_COMPS_CSV" ]]; then
    if ! python3 - "$TARGET_REG_JSON" "$SELECTED_COMPS_CSV" <<'PY'
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as f:
    valid = {c.get("id") for c in json.load(f).get("components", []) if c.get("id")}
req = [x.strip() for x in sys.argv[2].split(",") if x.strip()]
if not req:
    print("ERROR: --components requires at least one component ID.", file=sys.stderr)
    sys.exit(1)
unknown = [x for x in req if x not in valid]
if unknown:
    print(f"ERROR: Unknown component ID(s): {', '.join(unknown)}. Valid: {', '.join(sorted(valid))}", file=sys.stderr)
    sys.exit(1)
PY
    then
        restore_stash_note
        error "Invalid --components specification: $SELECTED_COMPS_CSV"
    fi
fi

# Detect ONLY newly introduced components (never previously present) & pending migrations
PENDING_CHECK="$(
    python3 - "$LOCAL_REG_JSON" "$TARGET_REG_JSON" "$MANIFEST_PATH" "$SCRIPT_DIR/scripts/migrations" "$HAS_GIT_UPDATES" <<'PY'
import glob, json, os, sys
lreg_path, treg_path, man_path, mig_dir, has_git = sys.argv[1:6]
has_git = has_git == "true"

man = {}
if os.path.isfile(man_path):
    with open(man_path, "r", encoding="utf-8") as f:
        man = json.load(f)

inst = man.get("components", {})
known_set = set(man.get("known_components", []))
if has_git and os.path.isfile(lreg_path):
    with open(lreg_path, "r", encoding="utf-8") as lf:
        known_set |= {c.get("id") for c in json.load(lf).get("components", []) if c.get("id")}
migs_done = set(man.get("migrations_applied", []))

new_comps = []
if os.path.isfile(treg_path):
    with open(treg_path, "r", encoding="utf-8") as tf:
        for c in json.load(tf).get("components", []):
            cid = c.get("id", "")
            if not cid:
                continue
            # Only treat as addition if newly introduced in registry AND default_enabled
            if known_set:
                is_newly_introduced = cid not in known_set
            else:
                is_newly_introduced = False
            if is_newly_introduced and c.get("default_enabled", True) and not inst.get(cid, {}).get("installed"):
                new_comps.append(cid)

pending_migs = []
if os.path.isdir(mig_dir):
    for p in sorted(glob.glob(os.path.join(mig_dir, "*.sh"))):
        b = os.path.basename(p)
        if b not in migs_done:
            pending_migs.append(b)

print(f"new_comps={','.join(new_comps)}")
print(f"pending_migs={','.join(pending_migs)}")
PY
)"
NEW_LOCAL_COMPS="$(awk -F= '/^new_comps=/{print $2}' <<< "$PENDING_CHECK")"
PENDING_MIGS="$(awk -F= '/^pending_migs=/{print $2}' <<< "$PENDING_CHECK")"

if [[ "$HAS_GIT_UPDATES" == false && -z "$NEW_LOCAL_COMPS" && -z "$PENDING_MIGS" && -z "$SELECTED_COMPS_CSV" ]]; then
    success "Already up to date ($LOCAL_SHORT)."
    pop_stash_safely || true
    exit 0
fi

if [[ "$HAS_GIT_UPDATES" == true ]]; then
    BEHIND_COUNT="$(git -C "$SCRIPT_DIR" rev-list --count "$LOCAL_SHA..$REMOTE_SHA")"
    AHEAD_COUNT="$(git -C "$SCRIPT_DIR" rev-list --count "$REMOTE_SHA..$LOCAL_SHA")"
    if (( AHEAD_COUNT > 0 )); then
        restore_stash_note
        error "Local branch ($AHEAD_COUNT commit(s) ahead) has diverged from '$UPSTREAM'. Fast-forward update stopped safely; reconcile manually with 'git rebase' or 'git merge'."
    fi
    success "$BEHIND_COUNT incoming commit(s): $LOCAL_SHORT -> $REMOTE_SHORT"
    git -C "$SCRIPT_DIR" log --oneline -n 10 "$LOCAL_SHA..$REMOTE_SHA" | sed 's/^/      • /'
else
    info "Repository already at $LOCAL_SHORT; applying requested component updates/migrations."
fi

# ---------------------------------------------------------------------
# Stage 3: Update Preview
# ---------------------------------------------------------------------
ui_step 3 5 "Update Preview"

CHANGED_FILES=""
if [[ "$HAS_GIT_UPDATES" == true ]]; then
    CHANGED_FILES="$(git -C "$SCRIPT_DIR" diff --name-only "$LOCAL_SHA..$REMOTE_SHA")"
fi

PREVIEW_DATA="$(
    python3 - "$LOCAL_REG_JSON" "$TARGET_REG_JSON" "$MANIFEST_PATH" "$CHANGED_FILES" "$HAS_GIT_UPDATES" "$SELECTED_COMPS_CSV" <<'PY'
import json, os, sys
lreg_path, treg_path, man_path, changed_raw, has_git, sel_csv = sys.argv[1:7]
has_git = has_git == "true"
changed = [line.strip() for line in changed_raw.splitlines() if line.strip()]
selected = {x.strip() for x in sel_csv.split(",") if x.strip()} if sel_csv else set()

with open(treg_path, "r", encoding="utf-8") as f:
    treg = json.load(f)

man = {}
if os.path.isfile(man_path):
    with open(man_path, "r", encoding="utf-8") as f:
        man = json.load(f)
inst_map = man.get("components", {})

known_set = set(man.get("known_components", []))
if has_git and os.path.isfile(lreg_path):
    with open(lreg_path, "r", encoding="utf-8") as lf:
        known_set |= {c.get("id") for c in json.load(lf).get("components", []) if c.get("id")}

updated = []
added = []
names = {}

for c in treg.get("components", []):
    cid = c.get("id", "")
    if not cid:
        continue
    names[cid] = c.get("name", cid)
    is_installed = bool(inst_map.get(cid, {}).get("installed"))

    if cid in selected:
        if is_installed:
            updated.append(cid)
        else:
            added.append(cid)
        continue

    if not is_installed:
        # Only add if newly introduced in the updated registry & default_enabled;
        # preserve user opt-outs for pre-existing optional or previously skipped components.
        if known_set and cid not in known_set and c.get("default_enabled", True):
            added.append(cid)
        continue

    for rp in c.get("repo_paths", []):
        rp_norm = rp.rstrip("/")
        if any(cf == rp_norm or cf.startswith(rp_norm + "/") for cf in changed):
            if cid not in updated:
                updated.append(cid)
            break

scripts_changed = any(cf in ("install.sh", "update.sh", "uninstall.sh", "components.json") or cf.startswith("scripts/") for cf in changed)
print(f"updated={','.join(updated)}")
print(f"added={','.join(added)}")
print(f"scripts_changed={int(scripts_changed)}")
for cid in updated:
    print(f"LABEL\tupdated\t{cid}\t{names[cid]}")
for cid in added:
    print(f"LABEL\tnew\t{cid}\t{names[cid]}")
PY
)"

UPDATED_CSV="$(awk -F= '/^updated=/{print $2}' <<< "$PREVIEW_DATA")"
ADDED_CSV="$(awk -F= '/^added=/{print $2}' <<< "$PREVIEW_DATA")"
SCRIPTS_CHANGED="$(awk -F= '/^scripts_changed=/{print $2}' <<< "$PREVIEW_DATA")"

ANY_COMPONENT=false
while IFS=$'\t' read -r tag kind cid cname; do
    [[ "$tag" == "LABEL" ]] || continue
    ANY_COMPONENT=true
    if [[ "$kind" == "new" ]]; then
        info "New component      : $cname ($cid)"
    else
        info "Updated component  : $cname ($cid)"
    fi
done <<< "$PREVIEW_DATA"

[[ "$SCRIPTS_CHANGED" == "1" ]] && info "Updated scripts    : installer / updater / tooling scripts"
[[ -n "$PENDING_MIGS" ]] && info "Pending migrations : $PENDING_MIGS"
if [[ "$ANY_COMPONENT" == false && "$SCRIPTS_CHANGED" == "0" && -z "$PENDING_MIGS" ]]; then
    info "Repository metadata / documentation update only."
fi

if [[ "$DRY_RUN" == true ]]; then
    info "[dry-run] Preview complete; no changes were applied."
    exit 0
fi

if [[ "$NON_INTERACTIVE" == false && -t 0 ]]; then
    if ! ui_confirm "Apply update ($LOCAL_SHORT -> $REMOTE_SHORT)?" "y" "$NON_INTERACTIVE"; then
        info "Update cancelled."
        pop_stash_safely || true
        exit 0
    fi
fi

# ---------------------------------------------------------------------
# Stage 4: Apply Updates
# ---------------------------------------------------------------------
ui_step 4 5 "Applying Updates"

FAILED_OPS=()
BEFORE_OWNED_FILE="$(mktemp)"
AFTER_OWNED_FILE="$(mktemp)"
trap 'rm -f "$LOCAL_REG_JSON" "$TARGET_REG_JSON" "$BEFORE_OWNED_FILE" "$AFTER_OWNED_FILE"' EXIT
"$MANIFEST_CTL" owned-packages 2>/dev/null | sort > "$BEFORE_OWNED_FILE" || true

if [[ "$HAS_GIT_UPDATES" == true ]]; then
    if ! git -C "$SCRIPT_DIR" merge --ff-only "$UPSTREAM" >/dev/null 2>&1; then
        restore_stash_note
        error "Fast-forward merge failed cleanly. No files were altered."
    fi
    chmod +x "$SCRIPT_DIR"/*.sh "$SCRIPT_DIR"/scripts/*.sh "$SCRIPT_DIR"/scripts/migrations/*.sh 2>/dev/null || true
    success "Fast-forwarded repository to $REMOTE_SHORT."
fi

UPDATE_MODE="$MODE_OVERRIDE"
if [[ -z "$UPDATE_MODE" ]]; then
    UPDATE_MODE="$("$MANIFEST_CTL" mode 2>/dev/null || echo "replace")"
fi
"$MANIFEST_CTL" init --version "$REMOTE_SHORT" --mode "$UPDATE_MODE"

# Merge updated + newly introduced components
TARGET_COMPS_CSV="$UPDATED_CSV"
if [[ -n "$ADDED_CSV" ]]; then
    TARGET_COMPS_CSV="${TARGET_COMPS_CSV:+$TARGET_COMPS_CSV,}$ADDED_CSV"
fi

# Take backup of existing configurations BEFORE overwriting anything
BACKUP_ARGS=(--reason update)
if [[ ",$TARGET_COMPS_CSV," == *",neovim,"* ]]; then
    BACKUP_ARGS+=(--with-nvim)
fi
if ! ./scripts/backup.sh "${BACKUP_ARGS[@]}" >> "$INSTALL_LOG_FILE" 2>&1; then
    restore_stash_note
    error "Configuration backup failed; aborting update before modifying any user files (see $INSTALL_LOG_FILE)."
fi
success "Existing configuration backup verified."

# Install newly needed dependencies ONLY for affected/new components
if [[ "$SKIP_PACKAGES" == false && -n "$TARGET_COMPS_CSV" ]]; then
    PKG_ARGS=(--components "$TARGET_COMPS_CSV")
    [[ "$NON_INTERACTIVE" == true ]] && PKG_ARGS+=(--non-interactive)
    if ! ./scripts/install-packages.sh "${PKG_ARGS[@]}"; then
        FAILED_OPS+=("packages")
        warn "Dependency update reported an error."
    fi
fi

# Deploy non-Neovim configs cleanly
CFG_COMPS=()
IFS=',' read -ra _all_targets <<< "$TARGET_COMPS_CSV"
HAS_NVIM_UPDATE=false
HAS_THEME_UPDATE=false
for cid in "${_all_targets[@]}"; do
    [[ -n "$cid" ]] || continue
    if [[ "$cid" == "neovim" ]]; then
        HAS_NVIM_UPDATE=true
    else
        CFG_COMPS+=("$cid")
    fi
    [[ "$cid" == "themes" ]] && HAS_THEME_UPDATE=true
done

if (( ${#CFG_COMPS[@]} > 0 )); then
    CFG_CSV="$(IFS=','; echo "${CFG_COMPS[*]}")"
    if ! ./scripts/install-configs.sh --mode "$UPDATE_MODE" --components "$CFG_CSV"; then
        FAILED_OPS+=("configs:$CFG_CSV")
        warn "Configuration update failed for: $CFG_CSV"
    fi
fi

if [[ "$HAS_NVIM_UPDATE" == true ]]; then
    NVIM_ARGS=(--mode "$UPDATE_MODE")
    [[ "$NON_INTERACTIVE" == true ]] && NVIM_ARGS+=(--non-interactive)
    if ! ./scripts/install-nvim.sh "${NVIM_ARGS[@]}"; then
        FAILED_OPS+=("neovim")
        warn "Neovim update failed."
    fi
fi

if [[ "$HAS_THEME_UPDATE" == true ]] || [[ ",$ADDED_CSV," == *",themes,"* ]]; then
    ./scripts/install-wallpapers.sh || {
        FAILED_OPS+=("themes")
        warn "Wallpaper/theme resource update failed."
    }
fi

# Run any unapplied migration scripts safely (each runs at most once)
APPLIED_MIGS=()
if [[ -d "$SCRIPT_DIR/scripts/migrations" ]]; then
    for mig in "$SCRIPT_DIR"/scripts/migrations/*.sh; do
        [[ -f "$mig" ]] || continue
        mname="$(basename "$mig")"
        if ! "$MANIFEST_CTL" has-migration "$mname" 2>/dev/null; then
            info "Running migration: $mname"
            if bash "$mig"; then
                "$MANIFEST_CTL" mark-migration "$mname"
                APPLIED_MIGS+=("$mname")
                success "Migration $mname applied."
            else
                FAILED_OPS+=("migration:$mname")
                warn "Migration $mname failed."
            fi
        fi
    done
fi

"$MANIFEST_CTL" record-update "$PREV_VERSION" "$REMOTE_SHORT" "$TARGET_COMPS_CSV"
"$MANIFEST_CTL" record-known-components "$REGISTRY_PATH" >/dev/null 2>&1 || true

if [[ -x "$SCRIPT_DIR/scripts/validate.sh" ]]; then
    if ! ./scripts/validate.sh >> "$INSTALL_LOG_FILE" 2>&1; then
        FAILED_OPS+=("validation")
        warn "Post-update validation reported issues (see $INSTALL_LOG_FILE)."
    fi
fi

# Handle stashed local edits: preserve if Stage 4 errors occurred, otherwise restore cleanly
if [[ "$STASHED" == true ]]; then
    if (( ${#FAILED_OPS[@]} > 0 )); then
        restore_stash_note
    else
        pop_stash_safely || FAILED_OPS+=("git-stash-pop")
    fi
fi

"$MANIFEST_CTL" owned-packages 2>/dev/null | sort > "$AFTER_OWNED_FILE" || true
NEW_DEPS="$(comm -13 "$BEFORE_OWNED_FILE" "$AFTER_OWNED_FILE" | tr '\n' ' ' | sed 's/ *$//')"

# ---------------------------------------------------------------------
# Stage 5: Completion Report
# ---------------------------------------------------------------------
ui_step 5 5 "Update Summary"

if (( ${#FAILED_OPS[@]} > 0 )); then
    ui_header "UPDATE COMPLETED WITH ERRORS" "$PREV_VERSION -> $REMOTE_SHORT"
else
    ui_header "UPDATE COMPLETE" "$PREV_VERSION -> $REMOTE_SHORT"
fi
info "Previous version     : $PREV_VERSION"
info "New version          : $REMOTE_SHORT"
info "Updated components   : ${UPDATED_CSV:-none}"
info "Added components     : ${ADDED_CSV:-none}"
info "New dependencies     : ${NEW_DEPS:-none}"
info "Migrations applied   : ${APPLIED_MIGS[*]:-none}"
if [[ "$STASH_STATE" != "none" ]]; then
    info "Git stash            : ${STASH_STATE} — ${STASH_ID}"
fi
if (( ${#FAILED_OPS[@]} > 0 )); then
    warn "Failed operations    : ${FAILED_OPS[*]}"
    LAST_BACKUP="$(cat "$MINIMAL_STATE_DIR/last-backup" 2>/dev/null || true)"
    [[ -n "$LAST_BACKUP" ]] && info "Recovery rollback    : ./install.sh --rollback $LAST_BACKUP"
else
    success "Failed operations    : none"
fi

NEED_LOGOUT=false
[[ ",$TARGET_COMPS_CSV," == *",zsh,"* || ",$TARGET_COMPS_CSV," == *",gtk_fonts,"* || ",$TARGET_COMPS_CSV," == *",lock_idle,"* ]] && NEED_LOGOUT=true
info "Session advice       : $([[ "$NEED_LOGOUT" == true ]] && echo "Log out and back in recommended for shell/font/idle updates." || echo "No reboot required.")"

# Ask before reloading running desktop services (never reboot automatically)
if [[ "$NO_RESTART" == false && "$NON_INTERACTIVE" == false && -t 0 && -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    if [[ ",$TARGET_COMPS_CSV," == *",hyprland,"* ]] && command -v hyprctl >/dev/null 2>&1; then
        if ui_confirm "Reload Hyprland configuration now?" "y" "$NON_INTERACTIVE"; then
            hyprctl reload >/dev/null 2>&1 && success "Hyprland reloaded."
        fi
    fi
    if [[ ",$TARGET_COMPS_CSV," == *",quickshell,"* ]] && command -v qs >/dev/null 2>&1; then
        if ui_confirm "Restart QuickShell bar to apply UI changes?" "y" "$NON_INTERACTIVE"; then
            pkill -f "quickshell/shell.qml" >/dev/null 2>&1 || true
            nohup qs -n -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/shell.qml" >/dev/null 2>&1 &
            success "QuickShell restarted."
        fi
    fi
fi

if (( ${#FAILED_OPS[@]} > 0 )); then
    exit 1
fi
exit 0
