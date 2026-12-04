#!/usr/bin/env bash
# Minimal Arch — Omarchy-style fuzzy package installer (pacman + AUR).
# Usage: pkg-install [--terminal | --no-terminal] [--refresh-cache] [--query <text>]

set -Eeuo pipefail

SELF_PATH="$(readlink -f -- "${BASH_SOURCE[0]}")"
SELF_DIR="$(dirname "$SELF_PATH")"
# shellcheck source=scripts/pkg-lib.sh
source "$SELF_DIR/pkg-lib.sh"

USE_TERMINAL=false
REFRESH_ONLY=false
FORCE_REFRESH=false
INITIAL_QUERY=""

while (( $# > 0 )); do
    case "$1" in
        --terminal) USE_TERMINAL=true; shift ;;
        --no-terminal) USE_TERMINAL=false; shift ;;
        --refresh-cache|--refresh) FORCE_REFRESH=true; shift ;;
        --refresh-only) REFRESH_ONLY=true; FORCE_REFRESH=true; shift ;;
        --query)
            [[ $# -ge 2 ]] || hold_on_error 1 "Missing argument for --query"
            INITIAL_QUERY="$2"
            shift 2
            ;;
        -h|--help)
            printf 'Usage: pkg-install [--terminal | --no-terminal] [--refresh-cache] [--query <text>]\n'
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
    [[ "$FORCE_REFRESH" == true ]] && exec_args+=(--refresh-cache)
    [[ -n "$INITIAL_QUERY" ]] && exec_args+=(--query "$INITIAL_QUERY")
    launch_in_floating_terminal "Install Package" "$SELF_PATH" "${exec_args[@]}"
fi

require_cmd_pacman
if [[ "$REFRESH_ONLY" == false ]]; then
    require_cmd_fzf
fi

PACMAN_BIN="${MINIMAL_PACMAN_BIN:-pacman}"
FZF_BIN="${MINIMAL_FZF_BIN:-fzf}"
AUR_HELPER="$(detect_pkg_aur_helper)"

TMP_DIR="$(mktemp -d)"
FEEDER_PID=""

cleanup_install() {
    if [[ -n "${FEEDER_PID:-}" ]] && kill -0 "$FEEDER_PID" 2>/dev/null; then
        # Kill child feeder and any spawned yay/pacman subprocess cleanly on cancel.
        pkill -P "$FEEDER_PID" 2>/dev/null || true
        kill "$FEEDER_PID" 2>/dev/null || true
        wait "$FEEDER_PID" 2>/dev/null || true
    fi
    if [[ -n "${TMP_DIR:-}" && -d "$TMP_DIR" ]]; then
        rm -rf -- "$TMP_DIR"
    fi
}
trap cleanup_install EXIT INT TERM

# Curated developer & desktop recommendations verified dynamically against live repo/AUR DBs.
RECOMMENDED_PKGS="btop,lazygit,ripgrep,fd,bat,eza,tmux,yazi,zoxide,jq,git-delta,dust,procs,bottom,fastfetch,neovim,obs-studio,mpv,vlc,gimp,localsend-bin,visual-studio-code-bin,google-chrome,spotify-launcher,obsidian,pavucontrol,hyprpicker,wl-clipboard,cliphist"

# Build tab-delimited package catalog:
#   col 1: human-readable row with restrained ANSI source tag
#   col 2: source ("repo" | "aur")
#   col 3: exact package name (validated before any install/preview call)
#   col 4: repo label or "aur"
emit_catalog_stream() {
    local cache_tmp="$1"
    local write_cache="${2:-false}"

    python3 - "$PACMAN_BIN" "$AUR_HELPER" "$RECOMMENDED_PKGS" "$cache_tmp" "$write_cache" <<'PY'
import os
import subprocess
import sys

pacman_bin, aur_helper, rec_csv, cache_tmp, write_cache = sys.argv[1:6]
save = write_cache == "true" and bool(cache_tmp)
rec_order = [p for p in rec_csv.split(",") if p]
rec_rank = {p: idx for idx, p in enumerate(rec_order)}

installed = set()
try:
    r_q = subprocess.run([pacman_bin, "-Qq"], capture_output=True, text=True, check=False)
    if r_q.returncode == 0:
        for line in r_q.stdout.splitlines():
            p = line.strip()
            if p:
                installed.add(p)
except Exception:
    pass

seen = set()
rec_rows = {}
repo_rows = []
aur_rows = []

def format_row(pkg: str, source: str, label: str, ver: str, is_rec: bool = False) -> str:
    tag_color = "\033[38;2;126;166;224m" if source == "repo" else "\033[38;2;196;154;92m"
    dim = "\033[38;2;108;116;132m"
    inst_color = "\033[38;2;89;199;147m"
    reset = "\033[0m"
    ver_str = "" if ver in ("", "unknown-version") else ver
    inst_badge = f"  {inst_color}installed{reset}" if pkg in installed else ""
    rec_badge = f"{dim}recommended{reset}  " if is_rec else ""
    disp = f"{pkg:<34} {tag_color}[{label}]{reset}"
    pad = " " * max(1, 14 - len(label) - 2)
    disp = f"{disp}{pad}{dim}{ver_str:<18}{reset}{rec_badge}{inst_badge}".rstrip()
    return f"{disp}\t{source}\t{pkg}\t{label}"

def write_and_flush(line: str, out_fh):
    try:
        sys.stdout.write(line + "\n")
    except BrokenPipeError:
        if out_fh:
            out_fh.close()
        raise
    if out_fh:
        out_fh.write(line + "\n")

# Collect official repository packages cleanly first (~0.45s).
r_sl = subprocess.run([pacman_bin, "-Sl"], capture_output=True, text=True, check=False)
if r_sl.returncode == 0:
    for line in r_sl.stdout.splitlines():
        parts = line.split()
        if len(parts) < 3:
            continue
        repo, pkg, ver = parts[0], parts[1], parts[2]
        if pkg in seen:
            continue
        seen.add(pkg)
        if pkg in rec_rank:
            rec_rows[pkg] = format_row(pkg, "repo", repo, ver, is_rec=True)
        else:
            repo_rows.append(format_row(pkg, "repo", repo, ver))

out_fh = open(cache_tmp, "w", encoding="utf-8") if save else None
try:
    # Check recommended AUR entries from a fast single pass only if needed,
    # otherwise emit recommended repo rows first, then repo rows immediately!
    for p in rec_order:
        if p in rec_rows:
            write_and_flush(rec_rows[p], out_fh)
    for row in repo_rows:
        write_and_flush(row, out_fh)
    sys.stdout.flush()

    if aur_helper:
        proc = subprocess.Popen(
            [aur_helper, "-Sla"],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
        )
        assert proc.stdout is not None
        try:
            for line in proc.stdout:
                parts = line.split()
                if len(parts) < 2:
                    continue
                pkg = parts[1]
                ver = parts[2] if len(parts) >= 3 else ""
                if pkg in seen:
                    continue
                seen.add(pkg)
                write_and_flush(format_row(pkg, "aur", "aur", ver), out_fh)
        except BrokenPipeError:
            proc.terminate()
            try:
                proc.wait(timeout=1)
            except Exception:
                proc.kill()
            raise
        proc.wait()
except BrokenPipeError:
    if out_fh:
        out_fh.close()
        try:
            os.unlink(cache_tmp)
        except OSError:
            pass
    sys.exit(0)

if out_fh:
    out_fh.close()
PY
}

cache_is_fresh() {
    [[ "$FORCE_REFRESH" == false ]] || return 1
    [[ -s "$MINIMAL_PKG_CACHE_FILE" ]] || return 1
    local mtime now
    mtime="$(stat -c %Y -- "$MINIMAL_PKG_CACHE_FILE" 2>/dev/null || printf '0')"
    now="$(date +%s)"
    (( now - mtime < MINIMAL_PKG_CACHE_TTL ))
}

mkdir -p "$MINIMAL_PKG_CACHE_DIR"

if [[ "$REFRESH_ONLY" == true ]]; then
    CACHE_TMP="$TMP_DIR/catalog.tsv"
    emit_catalog_stream "$CACHE_TMP" "true" >/dev/null
    if [[ -s "$CACHE_TMP" ]]; then
        mv -f "$CACHE_TMP" "$MINIMAL_PKG_CACHE_FILE"
    fi
    exit 0
fi

# Preview helper invoked safely via fzf --preview with validated source/pkg arguments.
PREVIEW_SCRIPT="$TMP_DIR/preview.sh"
cat > "$PREVIEW_SCRIPT" <<EOF
#!/usr/bin/env bash
source_kind="\${1:-}"
pkg="\${2:-}"
[[ "\$pkg" =~ ^[a-zA-Z0-9@._][a-zA-Z0-9@._+-]*$ ]] || exit 0
if [[ "\$source_kind" == "repo" ]]; then
    "$PACMAN_BIN" -Si -- "\$pkg" 2>/dev/null | grep -E '^(Repository|Name|Version|Description|URL)\s*:' || true
elif [[ "\$source_kind" == "aur" ]]; then
    if [[ -n "$AUR_HELPER" ]]; then
        "$AUR_HELPER" -Si -- "\$pkg" 2>/dev/null | grep -E '^(Repository|Name|Version|Description|URL|Maintainer|Votes)\s*:' || printf 'AUR package: %s\n' "\$pkg"
    else
        printf 'AUR package: %s (no AUR helper installed)\n' "\$pkg"
    fi
fi
EOF
chmod 755 "$PREVIEW_SCRIPT"

HEADER_TEXT="Official repositories (pacman)"
if [[ -n "$AUR_HELPER" ]]; then
    HEADER_TEXT="Official repositories + AUR ($AUR_HELPER)"
else
    HEADER_TEXT="Official repositories (no yay/paru AUR helper found)"
fi

FZF_ARGS=(
    "${MINIMAL_FZF_THEME_OPTS[@]}"
    --delimiter=$'\t'
    --with-nth=1
    --tiebreak=begin,length,index
    --prompt="Install > "
    --header="$HEADER_TEXT"
    --preview="$PREVIEW_SCRIPT {2} {3}"
    --preview-window="down:5:wrap:border-top"
)
[[ -n "$INITIAL_QUERY" ]] && FZF_ARGS+=(--query="$INITIAL_QUERY")

SELECTED=""
FZF_RC=0

if cache_is_fresh; then
    SELECTED="$("$FZF_BIN" "${FZF_ARGS[@]}" < "$MINIMAL_PKG_CACHE_FILE")" || FZF_RC=$?
else
    FIFO_PATH="$TMP_DIR/catalog.fifo"
    CACHE_TMP="$TMP_DIR/catalog.tsv"
    mkfifo "$FIFO_PATH"

    (
        emit_catalog_stream "$CACHE_TMP" "true" > "$FIFO_PATH"
        if [[ -s "$CACHE_TMP" ]]; then
            mv -f "$CACHE_TMP" "$MINIMAL_PKG_CACHE_FILE" 2>/dev/null || true
        fi
    ) &
    FEEDER_PID=$!

    SELECTED="$("$FZF_BIN" "${FZF_ARGS[@]}" < "$FIFO_PATH")" || FZF_RC=$?

    # Stop feeder cleanly if user cancelled or picked an item before AUR list finished streaming.
    if [[ -n "${FEEDER_PID:-}" ]] && kill -0 "$FEEDER_PID" 2>/dev/null; then
        pkill -P "$FEEDER_PID" 2>/dev/null || true
        kill "$FEEDER_PID" 2>/dev/null || true
        wait "$FEEDER_PID" 2>/dev/null || true
    fi
    FEEDER_PID=""
fi

# Safe cancellation (Esc / Ctrl-C / empty): close terminal cleanly.
if (( FZF_RC != 0 )) || [[ -z "$SELECTED" ]]; then
    exit 0
fi

IFS=$'\t' read -r _display pkg_source pkg_name pkg_label <<< "$SELECTED"

if ! validate_pkg_name "$pkg_name"; then
    hold_on_error 1 "Invalid package name rejected: '$pkg_name'"
fi

pkg_info_msg "Installing $pkg_name [$pkg_label]..."

INSTALL_RC=0
if [[ "$pkg_source" == "repo" ]]; then
    if ! check_pkg_network; then
        hold_on_error 1 "Network unavailable: cannot reach Arch Linux package mirrors."
    fi
    if [[ "${MINIMAL_PKG_DRY_RUN:-0}" == "1" ]]; then
        printf '[dry-run] sudo %s -S --needed --noconfirm -- %s\n' "$PACMAN_BIN" "$pkg_name"
    else
        sudo "$PACMAN_BIN" -S --needed --noconfirm -- "$pkg_name" || INSTALL_RC=$?
    fi
elif [[ "$pkg_source" == "aur" ]]; then
    if [[ -z "$AUR_HELPER" ]]; then
        hold_on_error 1 "AUR helper missing: install yay or paru to install '$pkg_name'."
    fi
    if ! check_pkg_network; then
        hold_on_error 1 "Network unavailable: cannot reach AUR for '$pkg_name'."
    fi
    if [[ "${MINIMAL_PKG_DRY_RUN:-0}" == "1" ]]; then
        printf '[dry-run] %s -S --needed --noconfirm -- %s\n' "$AUR_HELPER" "$pkg_name"
    else
        case "$(basename "$AUR_HELPER")" in
            yay)
                "$AUR_HELPER" -S --needed --noconfirm --answerdiff=None --answerclean=None -- "$pkg_name" || INSTALL_RC=$?
                ;;
            paru)
                "$AUR_HELPER" -S --needed --noconfirm --skipreview -- "$pkg_name" || INSTALL_RC=$?
                ;;
            *)
                "$AUR_HELPER" -S --needed --noconfirm -- "$pkg_name" || INSTALL_RC=$?
                ;;
        esac
    fi
else
    hold_on_error 1 "Unsupported package source '$pkg_source' for '$pkg_name'."
fi

if (( INSTALL_RC != 0 )); then
    hold_on_error "$INSTALL_RC" "Failed to install '$pkg_name' (exit $INSTALL_RC)."
fi

update_catalog_installed_badge "$pkg_name" "true"
pkg_ok_msg "Installed $pkg_name"
exit 0
