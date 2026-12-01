#!/usr/bin/env bash
# Smart, diff-aware backup and rollback helper for Minimal Arch configs.
#
# Usage:
#   backup.sh [--source-config <dir>] [--with-nvim] [--dry-run]
#   backup.sh --restore <backup-dir> [--dry-run]

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP_ROOT="${BACKUP_ROOT:-$HOME/.config-backup}"
SOURCE_CONFIG="$SCRIPT_DIR/config"
WITH_NVIM=false
DRY_RUN=false
RESTORE_DIR=""
REASON="install"

while (( $# > 0 )); do
    case "$1" in
        --source-config) require_arg "$1" "$#" "${2:-}"; SOURCE_CONFIG="$2"; shift 2 ;;
        --with-nvim) WITH_NVIM=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        --restore) require_arg "$1" "$#" "${2:-}"; RESTORE_DIR="$2"; shift 2 ;;
        --reason) require_arg "$1" "$#" "${2:-}"; REASON="$2"; shift 2 ;;
        *) error "Unknown backup option: $1" ;;
    esac
done

restore_backup() {
    local dir="$1"
    [[ -d "$dir" ]] || error "Backup directory not found: $dir"

    local manifest="$dir/manifest.tsv"
    [[ -f "$manifest" && -s "$manifest" ]] || \
        error "Valid backup manifest not found or empty: $manifest (refusing unsafe unmanifested restore)."

    command -v python3 >/dev/null 2>&1 || error "python3 is required for safe backup validation and restoration."

    # 1. Validate entire manifest & verify every backup source exists BEFORE modifying anything
    local validation_out
    validation_out="$(
        python3 - "$dir" "$manifest" "$HOME" <<'PY'
import os, sys
bdir, mpath, home_dir = [os.path.abspath(x) for x in sys.argv[1:4]]

seen = set()
entries = 0
with open(mpath, "r", encoding="utf-8") as f:
    for lineno, raw in enumerate(f, 1):
        line = raw.rstrip("\r\n")
        if not line.strip():
            continue
        parts = line.split("\t")
        if len(parts) != 2:
            print(f"ERROR: Malformed manifest line {lineno}: {line}", file=sys.stderr)
            sys.exit(1)
        kind, rel = parts
        if kind not in ("dir", "file"):
            print(f"ERROR: Invalid manifest entry type '{kind}' at line {lineno}", file=sys.stderr)
            sys.exit(1)
        if not rel or rel.startswith("/") or rel in (".", "..") or ".." in rel.split("/"):
            print(f"ERROR: Unsafe relative path '{rel}' at line {lineno}", file=sys.stderr)
            sys.exit(1)
        src = os.path.normpath(os.path.join(bdir, rel))
        if not (src.startswith(bdir + os.sep)):
            print(f"ERROR: Manifest source escapes backup root: '{rel}'", file=sys.stderr)
            sys.exit(1)
        if not os.path.lexists(src):
            print(f"ERROR: Backup source missing for manifest entry: {src}", file=sys.stderr)
            sys.exit(1)
        if kind == "dir" and (not os.path.isdir(src) or os.path.islink(src)):
            print(f"ERROR: Manifest expected directory but found non-directory: {src}", file=sys.stderr)
            sys.exit(1)
        if kind == "file" and os.path.isdir(src) and not os.path.islink(src):
            print(f"ERROR: Manifest expected file/symlink but found directory: {src}", file=sys.stderr)
            sys.exit(1)
        if rel not in seen:
            seen.add(rel)
            print(f"{kind}\t{rel}")
        entries += 1

if entries == 0:
    print("ERROR: Backup manifest contains zero restorable entries.", file=sys.stderr)
    sys.exit(1)
PY
    )" || error "Backup manifest validation failed for $dir; current configurations left untouched."

    local -a RESTORE_KINDS=()
    local -a RESTORE_RELS=()
    local kind rel_path
    while IFS=$'\t' read -r kind rel_path; do
        [[ -n "$kind" && -n "$rel_path" ]] || continue
        RESTORE_KINDS+=("$kind")
        RESTORE_RELS+=("$rel_path")
    done <<< "$validation_out"
    (( ${#RESTORE_RELS[@]} > 0 )) || error "No valid restorable entries parsed from $manifest."

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Validated ${#RESTORE_RELS[@]} manifest entry/entries in $dir"
        local i
        for (( i=0; i<${#RESTORE_RELS[@]}; i++ )); do
            info "[dry-run] Would back up & restore ~/${RESTORE_RELS[$i]}"
        done
        return 0
    fi

    # 2. Stage entire restore set into a temporary directory BEFORE touching live configs
    local stage_dir
    stage_dir="$(mktemp -d "${TMPDIR:-/tmp}/minimal-arch-restore.XXXXXX")" || \
        error "Failed to create staging directory for restore."

    local i src staged dst
    for (( i=0; i<${#RESTORE_RELS[@]}; i++ )); do
        kind="${RESTORE_KINDS[$i]}"
        rel_path="${RESTORE_RELS[$i]}"
        src="$dir/$rel_path"
        staged="$stage_dir/$rel_path"
        mkdir -p "$(dirname "$staged")" || { rm -rf -- "$stage_dir"; error "Failed staging parent for $rel_path"; }
        if ! cp -a -- "$src" "$staged"; then
            rm -rf -- "$stage_dir"
            error "Failed copying $src to staging directory; current configurations left untouched."
        fi
    done
    success "Verified and staged ${#RESTORE_RELS[@]} backup entry/entries."

    # 3. Back up any existing live destinations listed in manifest BEFORE overwriting
    local pre_base="$BACKUP_ROOT/pre-restore_$(date +%Y-%m-%d_%H-%M-%S)"
    local pre_dir="$pre_base"
    local pre_seq=1
    while [[ -e "$pre_dir" ]]; do
        pre_dir="${pre_base}_${pre_seq}"
        ((pre_seq++))
    done
    local pre_created=false
    for (( i=0; i<${#RESTORE_RELS[@]}; i++ )); do
        rel_path="${RESTORE_RELS[$i]}"
        dst="$HOME/$rel_path"
        [[ -e "$dst" || -L "$dst" ]] || continue
        if [[ "$pre_created" == false ]]; then
            mkdir -p "$pre_dir" || { rm -rf -- "$stage_dir"; error "Failed creating pre-restore backup directory: $pre_dir"; }
            : > "$pre_dir/manifest.tsv" || { rm -rf -- "$stage_dir"; error "Failed creating pre-restore manifest"; }
            pre_created=true
        fi
        mkdir -p "$(dirname "$pre_dir/$rel_path")" || { rm -rf -- "$stage_dir"; error "Failed pre-restore backup parent for $dst"; }
        if ! cp -a -- "$dst" "$pre_dir/$rel_path"; then
            rm -rf -- "$stage_dir"
            error "Pre-restore backup failed for $dst; aborting restore cleanly."
        fi
        if [[ -d "$dst" && ! -L "$dst" ]]; then
            printf 'dir\t%s\n' "$rel_path" >> "$pre_dir/manifest.tsv"
        else
            printf 'file\t%s\n' "$rel_path" >> "$pre_dir/manifest.tsv"
        fi
    done
    if [[ "$pre_created" == true ]]; then
        success "Pre-restore safety backup saved to: $pre_dir"
        if [[ -x "$SCRIPT_DIR/scripts/manifest.sh" ]]; then
            "$SCRIPT_DIR/scripts/manifest.sh" record-backup "$pre_dir" "pre-restore" >/dev/null 2>&1 || true
        fi
    fi

    # 4. Promote staged entries into live destinations atomically per entry
    log "Restoring validated entries from staging..."
    for (( i=0; i<${#RESTORE_RELS[@]}; i++ )); do
        kind="${RESTORE_KINDS[$i]}"
        rel_path="${RESTORE_RELS[$i]}"
        staged="$stage_dir/$rel_path"
        dst="$HOME/$rel_path"
        local dst_parent swap_old
        dst_parent="$(dirname "$dst")"
        mkdir -p "$dst_parent" || { rm -rf -- "$stage_dir"; error "Failed creating destination directory: $dst_parent"; }

        swap_old=""
        if [[ -e "$dst" || -L "$dst" ]]; then
            swap_old="${dst}.pre-swap.$$"
            rm -rf -- "$swap_old"
            if ! mv -- "$dst" "$swap_old"; then
                rm -rf -- "$stage_dir"
                error "Failed preparing replacement for $dst; live configs preserved."
            fi
        fi

        if cp -a -- "$staged" "$dst"; then
            [[ -n "$swap_old" ]] && rm -rf -- "$swap_old"
            if [[ "$kind" == "dir" ]]; then
                success "Restored directory ~/$rel_path"
            else
                success "Restored file ~/$rel_path"
            fi
        else
            [[ -n "$swap_old" ]] && mv -- "$swap_old" "$dst" 2>/dev/null || true
            rm -rf -- "$stage_dir"
            error "Failed installing staged entry to $dst (rolled back destination)."
        fi
    done

    rm -rf -- "$stage_dir"
}

if [[ -n "$RESTORE_DIR" ]]; then
    restore_backup "$RESTORE_DIR"
    exit 0
fi

TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"
BACKUP_DIR="$BACKUP_ROOT/$TIMESTAMP"
if [[ -e "$BACKUP_DIR" ]]; then
    bak_seq=1
    while [[ -e "${BACKUP_DIR}_${bak_seq}" ]]; do
        ((bak_seq++))
    done
    BACKUP_DIR="${BACKUP_DIR}_${bak_seq}"
fi
MANIFEST_FILE="$BACKUP_DIR/manifest.tsv"
FOUND=false

CONFIG_NAMES=(
    hypr
    quickshell
    matugen
    rofi
    kitty
    swaync
    zsh
    themes
    gtk-3.0
    gtk-4.0
    fontconfig
)
[[ "$WITH_NVIM" == true ]] && CONFIG_NAMES+=(nvim)

ensure_backup_dir() {
    if [[ "$FOUND" == false ]]; then
        if [[ "$DRY_RUN" == false ]]; then
            mkdir -p "$BACKUP_DIR"
            : > "$MANIFEST_FILE"
        fi
        FOUND=true
    fi
}

backup_config_dir() {
    local name="$1"
    local dst="$CONFIG_HOME/$name"
    local src="$SOURCE_CONFIG/$name"

    [[ -e "$dst" || -L "$dst" ]] || return 0

    # Skip backup if directory contents (excluding runtime-generated theme artifacts)
    # are already identical, keeping re-runs idempotent.
    if [[ -d "$dst" && -d "$src" ]] && diff -qr \
        --exclude='themes' \
        --exclude='generated' \
        --exclude='colors.json' \
        --exclude='Colors.qml' \
        --exclude='colors.conf' \
        --exclude='colors.lua' \
        --exclude='colors.css' \
        --exclude='theme.zsh' \
        --exclude='wallpaper-select.rasi' \
        --exclude='lazy-lock.json' \
        "$src" "$dst" >/dev/null 2>&1; then
        info "$name is unchanged; skipping backup."
        return 0
    fi

    ensure_backup_dir
    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would back up ~/.config/$name -> $BACKUP_DIR/.config/$name"
        return 0
    fi

    mkdir -p "$BACKUP_DIR/.config"
    cp -a -- "$dst" "$BACKUP_DIR/.config/$name"
    printf 'dir\t.config/%s\n' "$name" >> "$MANIFEST_FILE"
    success "Backed up ~/.config/$name"
}

backup_home_file() {
    local rel="$1"
    local dst="$HOME/$rel"
    [[ -f "$dst" ]] || return 0

    if [[ "$rel" == ".zshrc" ]] && grep -qF "# >>> minimal-arch-zsh >>>" "$dst"; then
        if [[ "$(wc -l < "$dst")" -le 5 ]]; then
            info "~/.zshrc is already managed and unchanged; skipping backup."
            return 0
        fi
        local last_bak=""
        [[ -r "$MINIMAL_STATE_DIR/last-backup" ]] && last_bak="$(<"$MINIMAL_STATE_DIR/last-backup")"
        if [[ -n "$last_bak" && -f "$last_bak/$rel" ]] && cmp -s "$dst" "$last_bak/$rel"; then
            info "~/.zshrc is unchanged since previous backup; skipping duplicate backup."
            return 0
        fi
    fi

    ensure_backup_dir
    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would back up ~/$rel -> $BACKUP_DIR/$rel"
        return 0
    fi

    mkdir -p "$(dirname "$BACKUP_DIR/$rel")"
    cp -a -- "$dst" "$BACKUP_DIR/$rel"
    printf 'file\t%s\n' "$rel" >> "$MANIFEST_FILE"
    success "Backed up ~/$rel"
}

log "Checking existing configuration for backup..."

for name in "${CONFIG_NAMES[@]}"; do
    backup_config_dir "$name"
done
backup_home_file ".zshrc"

if [[ "$FOUND" == true ]]; then
    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Backup would be stored at: $BACKUP_DIR"
    else
        success "Backup saved to: $BACKUP_DIR"
        mkdir -p "$MINIMAL_STATE_DIR"
        printf '%s\n' "$BACKUP_DIR" > "$MINIMAL_STATE_DIR/last-backup" 2>/dev/null || true
        if [[ -x "$SCRIPT_DIR/scripts/manifest.sh" ]]; then
            "$SCRIPT_DIR/scripts/manifest.sh" record-backup "$BACKUP_DIR" "$REASON" >/dev/null 2>&1 || true
        fi
    fi
else
    info "No conflicting changes detected; no backup required."
fi
