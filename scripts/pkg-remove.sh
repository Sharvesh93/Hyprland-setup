#!/usr/bin/env bash
# Minimal Arch — Omarchy-style fuzzy package remover (pacman).
# Usage: pkg-remove [--terminal | --no-terminal] [--query <text>]

set -Eeuo pipefail

SELF_PATH="$(readlink -f -- "${BASH_SOURCE[0]}")"
SELF_DIR="$(dirname "$SELF_PATH")"
# shellcheck source=scripts/pkg-lib.sh
source "$SELF_DIR/pkg-lib.sh"

USE_TERMINAL=false
INITIAL_QUERY=""

while (( $# > 0 )); do
    case "$1" in
        --terminal) USE_TERMINAL=true; shift ;;
        --no-terminal) USE_TERMINAL=false; shift ;;
        --query)
            [[ $# -ge 2 ]] || hold_on_error 1 "Missing argument for --query"
            INITIAL_QUERY="$2"
            shift 2
            ;;
        -h|--help)
            printf 'Usage: pkg-remove [--terminal | --no-terminal] [--query <text>]\n'
            exit 0
            ;;
        *)
            hold_on_error 1 "Unknown option: $1"
            ;;
    esac
done

ensure_not_root

if [[ "$USE_TERMINAL" == true ]]; then
    exec_args=()
    [[ -n "$INITIAL_QUERY" ]] && exec_args+=(--query "$INITIAL_QUERY")
    launch_in_floating_terminal "Remove Package" "$SELF_PATH" "${exec_args[@]}"
fi

require_cmd_pacman
require_cmd_fzf

PACMAN_BIN="${MINIMAL_PACMAN_BIN:-pacman}"
FZF_BIN="${MINIMAL_FZF_BIN:-fzf}"

TMP_DIR="$(mktemp -d)"
cleanup_remove() {
    if [[ -n "${TMP_DIR:-}" && -d "$TMP_DIR" ]]; then
        rm -rf -- "$TMP_DIR"
    fi
}
trap cleanup_remove EXIT INT TERM

PROTECTED_LIST_FILE="$TMP_DIR/protected.txt"
list_protected_pkgs > "$PROTECTED_LIST_FILE"

INSTALLED_LIST_FILE="$TMP_DIR/installed.tsv"
python3 - "$PACMAN_BIN" "$PROTECTED_LIST_FILE" "$INSTALLED_LIST_FILE" <<'PY'
import subprocess
import sys

pacman_bin, protected_file, out_file = sys.argv[1:4]

with open(protected_file, "r", encoding="utf-8") as f:
    protected = {line.strip() for line in f if line.strip()}

explicit = set()
r_e = subprocess.run([pacman_bin, "-Qqe"], capture_output=True, text=True, check=False)
if r_e.returncode == 0:
    explicit = {line.strip() for line in r_e.stdout.splitlines() if line.strip()}

foreign = set()
r_m = subprocess.run([pacman_bin, "-Qqm"], capture_output=True, text=True, check=False)
if r_m.returncode == 0:
    foreign = {line.strip() for line in r_m.stdout.splitlines() if line.strip()}

r_q = subprocess.run([pacman_bin, "-Q"], capture_output=True, text=True, check=False)
if r_q.returncode != 0:
    sys.exit(r_q.returncode)

exp_rows = []
dep_rows = []

dim = "\033[38;2;108;116;132m"
tag_repo = "\033[38;2;126;166;224m"
tag_aur = "\033[38;2;196;154;92m"
reset = "\033[0m"

for line in r_q.stdout.splitlines():
    parts = line.split(None, 1)
    if len(parts) < 2:
        continue
    pkg, ver = parts[0], parts[1]
    if pkg in protected:
        continue
    is_exp = pkg in explicit
    is_aur = pkg in foreign
    reason = "explicit" if is_exp else "dep"
    origin = "aur" if is_aur else "repo"
    tag_color = tag_aur if is_aur else tag_repo
    tag = f"{reason} · {origin}"
    pad = " " * max(1, 16 - len(tag) - 2)
    disp = f"{pkg:<34} {tag_color}[{tag}]{reset}{pad}{dim}{ver}{reset}"
    row = f"{disp}\t{origin}\t{pkg}"
    if is_exp:
        exp_rows.append(row)
    else:
        dep_rows.append(row)

with open(out_file, "w", encoding="utf-8") as out:
    for row in exp_rows + dep_rows:
        out.write(row + "\n")
PY

if [[ ! -s "$INSTALLED_LIST_FILE" ]]; then
    hold_on_error 1 "No removable installed packages found."
fi

PREVIEW_SCRIPT="$TMP_DIR/preview.sh"
cat > "$PREVIEW_SCRIPT" <<EOF
#!/usr/bin/env bash
pkg="\${1:-}"
[[ "\$pkg" =~ ^[a-zA-Z0-9@._][a-zA-Z0-9@._+-]*$ ]] || exit 0
"$PACMAN_BIN" -Qi -- "\$pkg" 2>/dev/null | grep -E '^(Name|Version|Description|Installed Size|Required By|Install Reason)\s*:' || true
EOF
chmod 755 "$PREVIEW_SCRIPT"

SELECTED=""
FZF_RC=0
FZF_ARGS=(
    "${MINIMAL_FZF_THEME_OPTS[@]}"
    --delimiter=$'\t'
    --with-nth=1
    --tiebreak=begin,length,index
    --prompt="Remove > "
    --header="Installed packages (essential system packages protected)"
    --preview="$PREVIEW_SCRIPT {3}"
    --preview-window="down:6:wrap:border-top"
)
[[ -n "$INITIAL_QUERY" ]] && FZF_ARGS+=(--query="$INITIAL_QUERY")

SELECTED="$("$FZF_BIN" "${FZF_ARGS[@]}" < "$INSTALLED_LIST_FILE")" || FZF_RC=$?

# Safe cancellation (Esc / Ctrl-C): close terminal cleanly.
if (( FZF_RC != 0 )) || [[ -z "$SELECTED" ]]; then
    exit 0
fi

IFS=$'\t' read -r _display _origin pkg_name <<< "$SELECTED"

if ! validate_pkg_name "$pkg_name"; then
    hold_on_error 1 "Invalid package name rejected: '$pkg_name'"
fi

if is_protected_pkg "$pkg_name"; then
    hold_on_error 1 "Refusing to remove protected essential system package: '$pkg_name'"
fi

printf '\n'
"$PACMAN_BIN" -Qi -- "$pkg_name" 2>/dev/null | grep -E '^(Name|Version|Description|Installed Size|Required By)\s*:' || true
printf '\n'

# Confirmation prompt (Esc cancels immediately; Enter/anything other than y/yes cancels safely).
printf 'Remove %s and unused dependencies? [y/N] ' "$pkg_name"
confirm_ans=""
if [[ -t 0 ]]; then
    ch=""
    while IFS= read -rsn1 ch; do
        if [[ "$ch" == $'\x1b' ]]; then
            IFS= read -rsn4 -t 0.05 _ || true
            printf '\nCancelled.\n'
            exit 0
        elif [[ "$ch" == "" || "$ch" == $'\n' || "$ch" == $'\r' ]]; then
            printf '\n'
            break
        elif [[ "$ch" == $'\x7f' || "$ch" == $'\b' ]]; then
            if [[ -n "$confirm_ans" ]]; then
                confirm_ans="${confirm_ans%?}"
                printf '\b \b'
            fi
        else
            confirm_ans+="$ch"
            printf '%s' "$ch"
        fi
    done
else
    if ! IFS= read -r confirm_ans; then
        printf '\nCancelled.\n'
        exit 0
    fi
fi

case "${confirm_ans,,}" in
    y|yes) ;;
    *)
        printf 'Cancelled.\n'
        exit 0
        ;;
esac

pkg_info_msg "Removing $pkg_name..."
REMOVE_RC=0
if [[ "${MINIMAL_PKG_DRY_RUN:-0}" == "1" ]]; then
    printf '[dry-run] sudo %s -Rns --noconfirm -- %s\n' "$PACMAN_BIN" "$pkg_name"
else
    sudo "$PACMAN_BIN" -Rns --noconfirm -- "$pkg_name" || REMOVE_RC=$?
fi

if (( REMOVE_RC != 0 )); then
    hold_on_error "$REMOVE_RC" "Failed to remove '$pkg_name' (exit $REMOVE_RC)."
fi

if [[ -s "$MINIMAL_PKG_CACHE_FILE" ]]; then
    python3 - "$MINIMAL_PKG_CACHE_FILE" "$pkg_name" <<'PY' 2>/dev/null || true
import os, sys
cache_path, target = sys.argv[1:3]
tmp_path = cache_path + ".tmp." + str(os.getpid())
badge = "  \033[38;2;89;199;147minstalled\033[0m"
changed = False
with open(cache_path, "r", encoding="utf-8") as fin, open(tmp_path, "w", encoding="utf-8") as fout:
    for line in fin:
        parts = line.rstrip("\n").split("\t")
        if len(parts) >= 3 and parts[2] == target and badge in parts[0]:
            parts[0] = parts[0].replace(badge, "")
            line = "\t".join(parts) + "\n"
            changed = True
        fout.write(line)
if changed:
    os.replace(tmp_path, cache_path)
else:
    os.unlink(tmp_path)
PY
fi
pkg_ok_msg "Removed $pkg_name"
exit 0
