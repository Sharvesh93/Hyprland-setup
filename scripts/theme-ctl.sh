#!/usr/bin/env bash
# Centralized, atomic theme & Matugen manager for Minimal Arch.
#
# Usage:
#   theme-ctl list [--json]
#   theme-ctl current
#   theme-ctl apply <theme-id> [--no-wallpaper] [--require-matugen]
#   theme-ctl wallpaper <image-path> [--no-matugen] [--require-matugen]
#   theme-ctl init
#   theme-ctl wallpapers-json

set -Eeuo pipefail

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"

SCRIPT_ORIGIN="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_ORIGIN/.." && pwd)"

if [[ -d "$CONFIG_HOME/themes/presets" ]]; then
    THEMES_DIR="$CONFIG_HOME/themes"
elif [[ -d "$REPO_ROOT/config/themes/presets" ]]; then
    THEMES_DIR="$REPO_ROOT/config/themes"
else
    THEMES_DIR="$CONFIG_HOME/themes"
fi

PRESETS_DIR="$THEMES_DIR/presets"
PRESETS_INDEX="$THEMES_DIR/presets.json"
WALLPAPERS_META="$THEMES_DIR/wallpapers.json"
if [[ -d "${WALLPAPER_DIR:-$HOME/Pictures/Wallpapers}" ]]; then
    WALLPAPER_DIR="${WALLPAPER_DIR:-$HOME/Pictures/Wallpapers}"
elif [[ -d "$REPO_ROOT/Wallpapers" ]]; then
    WALLPAPER_DIR="$REPO_ROOT/Wallpapers"
else
    WALLPAPER_DIR="${WALLPAPER_DIR:-$HOME/Pictures/Wallpapers}"
fi

if [[ -d "$CONFIG_HOME/matugen/templates" ]]; then
    MATUGEN_TEMPLATES="$CONFIG_HOME/matugen/templates"
elif [[ -d "$REPO_ROOT/config/matugen/templates" ]]; then
    MATUGEN_TEMPLATES="$REPO_ROOT/config/matugen/templates"
else
    MATUGEN_TEMPLATES="$CONFIG_HOME/matugen/templates"
fi
MATUGEN_GENERATED="$CONFIG_HOME/matugen/generated"

STATE_DIR="$STATE_HOME/minimal-arch"
ACTIVE_THEME_FILE="$STATE_DIR/active-theme"
ACTIVE_WALLPAPER_FILE="$STATE_DIR/active-wallpaper"
ACTIVE_WALLPAPER_LINK="$HOME/.cache/current_wallpaper"
THUMB_CACHE_DIR="$CACHE_HOME/minimal-arch/wallpaper-thumbs"
LOCK_FILE="${XDG_RUNTIME_DIR:-/tmp}/minimal-arch-theme.lock"

STAGE_DIR=""

cleanup() {
    if [[ -n "$STAGE_DIR" && -d "$STAGE_DIR" ]]; then
        rm -rf -- "$STAGE_DIR"
    fi
}
trap cleanup EXIT

log_info() {
    printf '[theme-ctl] %s\n' "$1"
}

log_warn() {
    printf '[theme-ctl] Warning: %s\n' "$1" >&2
}

log_err() {
    printf '[theme-ctl] Error: %s\n' "$1" >&2
}

die() {
    log_err "$1"
    if command -v notify-send >/dev/null 2>&1 && [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        notify-send -u critical "Theme Error" "$1" >/dev/null 2>&1 || true
    fi
    exit 1
}

require_cmd() {
    command -v "$1" >/dev/null 2>&1 || die "Required command not found: $1"
}

acquire_lock() {
    mkdir -p "$(dirname "$LOCK_FILE")"
    exec 9>"$LOCK_FILE"
    if ! flock -w 10 9; then
        die "Another theme operation is already in progress."
    fi
}

write_state_atomic() {
    local target="$1"
    local content="$2"
    local dir tmp
    dir="$(dirname -- "$target")"
    mkdir -p -- "$dir"
    tmp="$(mktemp "$dir/.$(basename -- "$target").XXXXXX")"
    printf '%s\n' "$content" > "$tmp"
    mv -f -- "$tmp" "$target"
}

resolve_abs_path() {
    python3 -c 'import os, sys; print(os.path.abspath(sys.argv[1]))' "$1"
}

is_valid_wallpaper_file() {
    local path="${1:-}"
    [[ -n "$path" && -f "$path" && -r "$path" && -s "$path" ]]
}

read_saved_wallpaper() {
    local saved=""
    if [[ -s "$ACTIVE_WALLPAPER_FILE" ]]; then
        IFS= read -r saved < "$ACTIVE_WALLPAPER_FILE" || true
        printf '%s\n' "$saved"
        return 0
    fi
    if [[ -L "$ACTIVE_WALLPAPER_LINK" || -f "$ACTIVE_WALLPAPER_LINK" ]]; then
        saved="$(readlink -f -- "$ACTIVE_WALLPAPER_LINK" 2>/dev/null || true)"
        if [[ -n "$saved" ]]; then
            printf '%s\n' "$saved"
            return 0
        fi
    fi
    return 1
}

save_active_wallpaper() {
    local wallpaper="$1"
    local abs_path
    abs_path="$(resolve_abs_path "$wallpaper")"
    write_state_atomic "$ACTIVE_WALLPAPER_FILE" "$abs_path"
}

find_fallback_wallpaper() {
    if [[ -d "$WALLPAPER_DIR" ]]; then
        find -L "$WALLPAPER_DIR" -type f ! -name '.*' \
            \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.bmp' -o -iname '*.gif' \) \
            -print0 | LC_ALL=C sort -z | tr '\0' '\n' | head -n1
    fi
}

link_atomic() {
    local target="$1"
    local link_path="$2"
    local dir tmp_link
    dir="$(dirname -- "$link_path")"
    mkdir -p -- "$dir"
    tmp_link="$(mktemp -u "$dir/.$(basename -- "$link_path").XXXXXX")"
    ln -s -- "$target" "$tmp_link"
    mv -Tf -- "$tmp_link" "$link_path"
}

apply_wallpaper_backend() {
    local wallpaper="$1"

    is_valid_wallpaper_file "$wallpaper" || {
        log_err "Wallpaper file does not exist or is unreadable: $wallpaper"
        return 1
    }

    # Only drive Wayland wallpaper backends inside an active Wayland session.
    if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        # Optional Omarchy desktop background synchronization if present
        if [[ "${MINIMAL_SKIP_OMARCHY:-0}" != "1" && -d /usr/share/omarchy ]] && pgrep -f "/usr/share/omarchy/shell" >/dev/null 2>&1 && command -v omarchy-theme-bg-set >/dev/null 2>&1; then
            omarchy-theme-bg-set "$wallpaper" >/dev/null 2>&1 || true
        fi

        if command -v awww >/dev/null 2>&1; then
            if ! awww query >/dev/null 2>&1; then
                if ! pgrep -u "$UID" -x awww-daemon >/dev/null 2>&1; then
                    # Close lock FD 9 so the long-lived daemon never holds the flock open.
                    awww-daemon --no-cache </dev/null >/dev/null 2>&1 9>&- &
                fi
                local tries=0
                while ! awww query >/dev/null 2>&1 && (( tries < 60 )); do
                    sleep 0.05
                    ((tries++))
                done
            fi

            if ! awww img "$wallpaper" \
                --transition-type fade \
                --transition-duration 0.45 \
                --transition-fps 60 >/dev/null 2>&1; then
                log_err "awww failed to set wallpaper: $(basename -- "$wallpaper")"
                return 1
            fi
        fi
    fi

    # Keep derived cache symlink synchronized for lock screen (hyprlock).
    link_atomic "$wallpaper" "$ACTIVE_WALLPAPER_LINK"
    if [[ "$CACHE_HOME" != "$HOME/.cache" ]]; then
        link_atomic "$wallpaper" "$CACHE_HOME/current_wallpaper"
    fi
}

write_staged_matugen_config() {
    local stage_cfg="$1"
    local stage_dir="$2"

    cat > "$stage_cfg" <<EOF
[config]
reload_apps = false

[templates.kitty]
input_path = "$MATUGEN_TEMPLATES/kitty.conf"
output_path = "$stage_dir/kitty.conf"

[templates.nvim]
input_path = "$MATUGEN_TEMPLATES/colors.lua"
output_path = "$stage_dir/nvim-colors.lua"

[templates.quickshell_qml]
input_path = "$MATUGEN_TEMPLATES/Colors.qml"
output_path = "$stage_dir/Colors.qml"

[templates.quickshell_json]
input_path = "$MATUGEN_TEMPLATES/colors.json"
output_path = "$stage_dir/colors.json"

[templates.hyprland_conf]
input_path = "$MATUGEN_TEMPLATES/hyprland-colors.conf"
output_path = "$stage_dir/hypr-colors.conf"

[templates.hyprland_lua]
input_path = "$MATUGEN_TEMPLATES/hyprland-colors.lua"
output_path = "$stage_dir/hypr-colors.lua"

[templates.rofi]
input_path = "$MATUGEN_TEMPLATES/rofi.rasi"
output_path = "$stage_dir/rofi.rasi"

[templates.rofi_wallpaper]
input_path = "$MATUGEN_TEMPLATES/rofi-wallpaper.rasi"
output_path = "$stage_dir/rofi-wallpaper.rasi"

[templates.swaync]
input_path = "$MATUGEN_TEMPLATES/swaync-colors.css"
output_path = "$stage_dir/swaync-colors.css"

[templates.gtk_css]
input_path = "$MATUGEN_TEMPLATES/gtk-colors.css"
output_path = "$stage_dir/gtk-colors.css"

[templates.zsh]
input_path = "$MATUGEN_TEMPLATES/zsh-theme.zsh"
output_path = "$stage_dir/zsh-theme.zsh"
EOF
}

render_fallback_templates() {
    local theme_json="$1"
    local stage_dir="$2"

    require_cmd python3

    python3 - "$theme_json" "$MATUGEN_TEMPLATES" "$stage_dir" <<'PY'
import json
import os
import re
import sys

theme_path, tpl_dir, out_dir = sys.argv[1:4]
with open(theme_path, "r", encoding="utf-8") as f:
    theme = json.load(f)

palette = theme.get("palette", {})

def hex_to_rgb(h):
    h = h.lstrip("#")
    if len(h) != 6:
        return (17, 19, 24)
    return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

mapping = {
    "kitty.conf": "kitty.conf",
    "colors.lua": "nvim-colors.lua",
    "Colors.qml": "Colors.qml",
    "colors.json": "colors.json",
    "hyprland-colors.conf": "hypr-colors.conf",
    "hyprland-colors.lua": "hypr-colors.lua",
    "rofi.rasi": "rofi.rasi",
    "rofi-wallpaper.rasi": "rofi-wallpaper.rasi",
    "swaync-colors.css": "swaync-colors.css",
    "gtk-colors.css": "gtk-colors.css",
    "zsh-theme.zsh": "zsh-theme.zsh",
}

token_re = re.compile(r"\{\{colors\.([a-z0-9_]+)\.default\.(hex|hex_stripped|red|green|blue)\}\}")

def replace_token(match):
    key, fmt = match.group(1), match.group(2)
    hex_val = palette.get(key)
    if not hex_val:
        # Reasonable fallbacks for derived tokens if omitted
        fallback_map = {
            "surface_container_lowest": palette.get("background", "#0d0e11"),
            "surface_container_low": palette.get("surface", "#14161a"),
            "primary_fixed": palette.get("primary", "#a3c9fe"),
            "primary_fixed_dim": palette.get("primary", "#a3c9fe"),
            "secondary_fixed": palette.get("secondary", "#c9b6ff"),
            "secondary_fixed_dim": palette.get("secondary", "#c9b6ff"),
            "on_primary_container": palette.get("on_surface", "#e1e2e8"),
            "error_container": palette.get("surface_container", "#2a1f1f"),
        }
        hex_val = fallback_map.get(key, palette.get("on_surface", "#e1e2e8"))
    if fmt == "hex":
        return hex_val
    if fmt == "hex_stripped":
        return hex_val.lstrip("#")
    r, g, b = hex_to_rgb(hex_val)
    return str({"red": r, "green": g, "blue": b}[fmt])

for src_name, dst_name in mapping.items():
    src = os.path.join(tpl_dir, src_name)
    dst = os.path.join(out_dir, dst_name)
    if not os.path.isfile(src):
        raise FileNotFoundError(f"Missing Matugen template: {src}")
    with open(src, "r", encoding="utf-8") as f:
        content = f.read()
    rendered = token_re.sub(replace_token, content)
    with open(dst, "w", encoding="utf-8") as f:
        f.write(rendered)
PY
}

generate_with_matugen() {
    local mode="$1"      # color | image
    local target="$2"    # hex color or image path
    local scheme="$3"    # e.g. scheme-tonal-spot
    local stage_dir="$4"
    local stage_cfg="$stage_dir/matugen.toml"

    write_staged_matugen_config "$stage_cfg" "$stage_dir"

    local -a args=(-c "$stage_cfg")
    local help_out
    help_out="$(matugen --help 2>&1 || true)"

    if [[ "$mode" == "image" ]]; then
        args+=(image "$target" --mode dark --source-color-index 0)
    else
        args+=(color hex "$target" --mode dark)
    fi

    if [[ -n "$scheme" ]] && grep -q -- "--type" <<<"$help_out"; then
        args+=(--type "$scheme")
    fi
    if grep -q -- "--quiet" <<<"$help_out"; then
        args+=(--quiet)
    fi

    matugen "${args[@]}"
}

validate_staged_outputs() {
    local stage_dir="$1"
    local required=(
        kitty.conf
        nvim-colors.lua
        Colors.qml
        colors.json
        hypr-colors.conf
        hypr-colors.lua
        rofi.rasi
        rofi-wallpaper.rasi
        swaync-colors.css
        gtk-colors.css
        zsh-theme.zsh
    )

    local f
    for f in "${required[@]}"; do
        if [[ ! -s "$stage_dir/$f" ]]; then
            die "Staged theme output missing or empty: $f (previous theme preserved)."
        fi
    done

    if command -v jq >/dev/null 2>&1; then
        jq empty "$stage_dir/colors.json" >/dev/null 2>&1 || \
            die "Generated colors.json is invalid JSON (previous theme preserved)."
    fi
}

commit_staged_outputs() {
    local stage_dir="$1"
    local manifest_json="$STATE_DIR/manifest.json"
    local manifest_ctl=""
    if [[ -x "$REPO_ROOT/scripts/manifest.sh" ]]; then
        manifest_ctl="$REPO_ROOT/scripts/manifest.sh"
    elif [[ -f "$manifest_json" ]] && command -v python3 >/dev/null 2>&1; then
        local recorded_repo
        recorded_repo="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("repo_path",""))' "$manifest_json" 2>/dev/null || true)"
        [[ -n "$recorded_repo" && -x "$recorded_repo/scripts/manifest.sh" ]] && manifest_ctl="$recorded_repo/scripts/manifest.sh"
    fi

    record_gen() {
        local cid="$1" path="$2"
        if [[ -n "$manifest_ctl" && -f "$manifest_json" ]]; then
            "$manifest_ctl" record-file "$cid" "$path" >/dev/null 2>&1 || true
        fi
    }

    mkdir -p "$STATE_DIR"

    if [[ -d "$CONFIG_HOME/matugen" || -d "$MATUGEN_GENERATED" ]]; then
        mkdir -p "$MATUGEN_GENERATED"
        install -m 644 "$stage_dir/kitty.conf" "$MATUGEN_GENERATED/kitty.conf"
        install -m 644 "$stage_dir/rofi.rasi" "$MATUGEN_GENERATED/rofi.rasi"
        record_gen "themes" "$MATUGEN_GENERATED/kitty.conf"
        record_gen "themes" "$MATUGEN_GENERATED/rofi.rasi"
    fi
    if [[ -d "$CONFIG_HOME/nvim" ]]; then
        mkdir -p "$CONFIG_HOME/nvim/lua/generated"
        install -m 644 "$stage_dir/nvim-colors.lua" "$CONFIG_HOME/nvim/lua/generated/colors.lua"
        record_gen "neovim" "$CONFIG_HOME/nvim/lua/generated/colors.lua"
    fi
    if [[ -d "$CONFIG_HOME/quickshell" ]]; then
        mkdir -p "$CONFIG_HOME/quickshell/themes"
        install -m 644 "$stage_dir/Colors.qml" "$CONFIG_HOME/quickshell/themes/Colors.qml"
        install -m 644 "$stage_dir/colors.json" "$CONFIG_HOME/quickshell/themes/colors.json"
        record_gen "quickshell" "$CONFIG_HOME/quickshell/themes/Colors.qml"
        record_gen "quickshell" "$CONFIG_HOME/quickshell/themes/colors.json"
    fi
    if [[ -d "$CONFIG_HOME/hypr" ]]; then
        install -m 644 "$stage_dir/hypr-colors.conf" "$CONFIG_HOME/hypr/colors.conf"
        install -m 644 "$stage_dir/hypr-colors.lua" "$CONFIG_HOME/hypr/colors.lua"
        record_gen "hyprland" "$CONFIG_HOME/hypr/colors.conf"
        record_gen "hyprland" "$CONFIG_HOME/hypr/colors.lua"
    fi
    if [[ -d "$CONFIG_HOME/rofi" ]]; then
        install -m 644 "$stage_dir/rofi-wallpaper.rasi" "$CONFIG_HOME/rofi/wallpaper-select.rasi"
        record_gen "rofi" "$CONFIG_HOME/rofi/wallpaper-select.rasi"
    fi
    if [[ -d "$CONFIG_HOME/swaync" ]]; then
        install -m 644 "$stage_dir/swaync-colors.css" "$CONFIG_HOME/swaync/colors.css"
        record_gen "swaync" "$CONFIG_HOME/swaync/colors.css"
    fi
    if [[ -d "$CONFIG_HOME/gtk-3.0" ]]; then
        install -m 644 "$stage_dir/gtk-colors.css" "$CONFIG_HOME/gtk-3.0/colors.css"
        record_gen "gtk_fonts" "$CONFIG_HOME/gtk-3.0/colors.css"
    fi
    if [[ -d "$CONFIG_HOME/gtk-4.0" ]]; then
        install -m 644 "$stage_dir/gtk-colors.css" "$CONFIG_HOME/gtk-4.0/colors.css"
        record_gen "gtk_fonts" "$CONFIG_HOME/gtk-4.0/colors.css"
    fi
    if [[ -d "$CONFIG_HOME/zsh" ]]; then
        install -m 644 "$stage_dir/zsh-theme.zsh" "$CONFIG_HOME/zsh/theme.zsh"
        record_gen "zsh" "$CONFIG_HOME/zsh/theme.zsh"
    fi
}

reload_components() {
    local gtk_theme="${1:-Adwaita-dark}"
    local icon_theme="${2:-Adwaita}"

    # Kitty live color reload
    pkill -USR1 -x kitty 2>/dev/null || true

    # Neovim live Matugen palette reload (handled via Signal SIGUSR1 autocmd)
    pkill -USR1 -x nvim 2>/dev/null || true

    # SwayNC CSS reload
    if command -v swaync-client >/dev/null 2>&1 && pgrep -x swaync >/dev/null 2>&1; then
        swaync-client -rs >/dev/null 2>&1 || true
    fi

    # GTK appearance hints
    if command -v gsettings >/dev/null 2>&1 && [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
        gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' >/dev/null 2>&1 || true
        gsettings set org.gnome.desktop.interface gtk-theme "$gtk_theme" >/dev/null 2>&1 || true
        gsettings set org.gnome.desktop.interface icon-theme "$icon_theme" >/dev/null 2>&1 || true
    fi

    # Hyprland border/look reload when active
    if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl >/dev/null 2>&1; then
        hyprctl reload >/dev/null 2>&1 || true
    fi

    # QuickShell instant reload nudge (FileView also reacts automatically)
    if [[ -n "${WAYLAND_DISPLAY:-}" ]] && command -v qs >/dev/null 2>&1; then
        qs ipc call island refreshTheme >/dev/null 2>&1 || true
    fi
}

cmd_current() {
    if [[ -s "$ACTIVE_THEME_FILE" ]]; then
        tr -d '[:space:]' < "$ACTIVE_THEME_FILE"
        printf '\n'
    elif [[ -f "$PRESETS_INDEX" ]] && command -v jq >/dev/null 2>&1; then
        jq -r '.default_theme // "graphite"' "$PRESETS_INDEX"
    else
        printf 'graphite\n'
    fi
}

cmd_list() {
    local json_mode=false
    [[ "${1:-}" == "--json" ]] && json_mode=true

    require_cmd jq
    [[ -f "$PRESETS_INDEX" ]] || die "Presets index not found: $PRESETS_INDEX"

    local active
    active="$(cmd_current)"

    if [[ "$json_mode" == true ]]; then
        python3 - "$PRESETS_INDEX" "$PRESETS_DIR" "$active" <<'PY'
import json
import os
import sys

index_path, presets_dir, active = sys.argv[1:4]
with open(index_path, "r", encoding="utf-8") as f:
    ids = json.load(f).get("themes", [])

out = []
for tid in ids:
    p = os.path.join(presets_dir, tid, "theme.json")
    if not os.path.isfile(p):
        continue
    with open(p, "r", encoding="utf-8") as tf:
        t = json.load(tf)
    out.append({
        "id": t.get("id", tid),
        "name": t.get("name", tid),
        "wallpaper": t.get("wallpaper", ""),
        "swatches": t.get("swatches", []),
        "active": t.get("id", tid) == active,
    })

print(json.dumps({"active": active, "themes": out}, indent=2))
PY
    else
        local tid name mark
        while IFS= read -r tid; do
            [[ -f "$PRESETS_DIR/$tid/theme.json" ]] || continue
            name="$(jq -r '.name' "$PRESETS_DIR/$tid/theme.json")"
            mark=" "
            [[ "$tid" == "$active" ]] && mark="*"
            printf '%s %-20s (%s)\n' "$mark" "$tid" "$name"
        done < <(jq -r '.themes[]' "$PRESETS_INDEX")
    fi
}

cmd_wallpapers_json() {
    python3 - "$WALLPAPERS_META" "$WALLPAPER_DIR" "$ACTIVE_WALLPAPER_FILE" "$ACTIVE_WALLPAPER_LINK" "$THUMB_CACHE_DIR" <<'PY'
import concurrent.futures
import hashlib
import json
import os
import shutil
import subprocess
import sys

meta_path, wall_dir, active_file, active_link, thumb_dir = sys.argv[1:6]
exts = {".jpg", ".jpeg", ".png", ".webp", ".bmp", ".gif"}
qt_native_exts = {".jpg", ".jpeg", ".png", ".bmp", ".gif"}
max_sync_thumbs = 24

FFMPEG_BIN = shutil.which("ffmpeg")

meta_by_file = {}
ordered_files = []
if os.path.isfile(meta_path):
    try:
        with open(meta_path, "r", encoding="utf-8") as f:
            data = json.load(f)
        for item in data.get("wallpapers", []):
            fname = item.get("file", "")
            if fname:
                meta_by_file[fname] = item
                ordered_files.append(fname)
    except Exception:
        pass

disk_files = {}
if os.path.isdir(wall_dir):
    abs_wall_dir = os.path.abspath(wall_dir)
    visited_dirs = set()
    for root, dirs, files in os.walk(abs_wall_dir, followlinks=True):
        try:
            rst = os.stat(root)
            dir_id = (rst.st_dev, rst.st_ino)
            if dir_id in visited_dirs:
                dirs[:] = []
                continue
            visited_dirs.add(dir_id)
        except OSError:
            dirs[:] = []
            continue

        kept_dirs = []
        for d in sorted(dirs):
            if d.startswith("."):
                continue
            dp = os.path.join(root, d)
            try:
                dst = os.stat(dp)
                if (dst.st_dev, dst.st_ino) not in visited_dirs:
                    kept_dirs.append(d)
            except OSError:
                continue
        dirs[:] = kept_dirs

        for fn in sorted(files):
            if fn.startswith("."):
                continue
            if os.path.splitext(fn)[1].lower() in exts:
                full = os.path.abspath(os.path.join(root, fn))
                try:
                    if os.path.isfile(full) and os.path.getsize(full) > 0 and os.access(full, os.R_OK):
                        rel = os.path.relpath(full, abs_wall_dir)
                        disk_files[rel] = full
                except OSError:
                    continue

current = ""
if os.path.isfile(active_file):
    try:
        with open(active_file, "r", encoding="utf-8") as f:
            cand = f.readline().strip()
        if cand and os.path.isfile(cand) and os.path.getsize(cand) > 0:
            current = os.path.abspath(cand)
    except OSError:
        pass
elif os.path.exists(active_link):
    cand = os.path.realpath(active_link)
    if cand and os.path.isfile(cand) and os.path.getsize(cand) > 0:
        current = cand

current_real = os.path.realpath(current) if current else ""

ordered_rels = []
seen = set()
for rel in ordered_files + sorted(disk_files.keys()):
    if rel in seen or rel not in disk_files:
        continue
    seen.add(rel)
    ordered_rels.append(rel)

os.makedirs(thumb_dir, exist_ok=True)
thumb_map = {}
expected_thumb_names = set()
missing_items = []

for rel in ordered_rels:
    full = disk_files[rel]
    try:
        st = os.stat(full)
        real = os.path.realpath(full)
    except OSError:
        thumb_map[rel] = ""
        continue
    key_raw = f"{real}\0{st.st_mtime_ns}\0{st.st_size}".encode("utf-8")
    key = hashlib.sha256(key_raw).hexdigest()[:24]
    jpg_name = f"{key}.jpg"
    png_name = f"{key}.png"
    jpg_path = os.path.join(thumb_dir, jpg_name)
    png_path = os.path.join(thumb_dir, png_name)
    expected_thumb_names.add(jpg_name)
    expected_thumb_names.add(png_name)

    if os.path.isfile(jpg_path) and os.path.getsize(jpg_path) > 0:
        thumb_map[rel] = jpg_path
    elif os.path.isfile(png_path) and os.path.getsize(png_path) > 0:
        thumb_map[rel] = png_path
    else:
        thumb_map[rel] = ""
        ext = os.path.splitext(full)[1].lower()
        priority = 0 if ext not in qt_native_exts else 1
        missing_items.append((priority, rel, full, key))

missing_items.sort(key=lambda item: item[0])
batch = missing_items[:max_sync_thumbs]
thumbs_pending = len(missing_items) > max_sync_thumbs

if batch:
    try:
        import gi
        gi.require_version("GdkPixbuf", "2.0")
        from gi.repository import GdkPixbuf
        HAS_PIXBUF = True
    except Exception:
        HAS_PIXBUF = False

    def generate_thumb(item):
        _, rel, full, key = item
        out_jpg = os.path.join(thumb_dir, f"{key}.jpg")
        out_png = os.path.join(thumb_dir, f"{key}.png")
        pid = os.getpid()

        if HAS_PIXBUF:
            try:
                pb = GdkPixbuf.Pixbuf.new_from_file_at_scale(full, 320, 200, True)
                if pb is not None:
                    oriented = pb.apply_embedded_orientation()
                    if oriented is not None:
                        pb = oriented
                    if pb.get_has_alpha():
                        tmp = os.path.join(thumb_dir, f".{key}.{pid}.tmp.png")
                        pb.savev(tmp, "png", [], [])
                        os.replace(tmp, out_png)
                        return (rel, out_png)
                    tmp = os.path.join(thumb_dir, f".{key}.{pid}.tmp.jpg")
                    pb.savev(tmp, "jpeg", ["quality"], ["88"])
                    os.replace(tmp, out_jpg)
                    return (rel, out_jpg)
            except Exception:
                pass

        if FFMPEG_BIN:
            tmp = os.path.join(thumb_dir, f".{key}.{pid}.tmp.jpg")
            try:
                proc = subprocess.run(
                    [
                        FFMPEG_BIN, "-y", "-v", "error", "-i", full,
                        "-vf", "scale=320:200:force_original_aspect_ratio=increase,crop=320:200",
                        "-frames:v", "1", "-q:v", "4", tmp,
                    ],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    timeout=10,
                )
                if proc.returncode == 0 and os.path.isfile(tmp) and os.path.getsize(tmp) > 0:
                    os.replace(tmp, out_jpg)
                    return (rel, out_jpg)
            except Exception:
                pass
            finally:
                if os.path.exists(tmp):
                    try:
                        os.unlink(tmp)
                    except OSError:
                        pass

        return (rel, "")

    workers = min(4, len(batch))
    with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as ex:
        for rel, tpath in ex.map(generate_thumb, batch):
            if tpath:
                thumb_map[rel] = tpath

# Prune obsolete cached thumbnails once all entries are accounted for.
if not thumbs_pending:
    try:
        for fn in os.listdir(thumb_dir):
            if fn.startswith("."):
                continue
            if fn not in expected_thumb_names:
                try:
                    os.unlink(os.path.join(thumb_dir, fn))
                except OSError:
                    pass
    except OSError:
        pass

entries = []
for rel in ordered_rels:
    full = disk_files[rel]
    meta = meta_by_file.get(rel, {})
    title = meta.get("title") or os.path.splitext(os.path.basename(rel))[0].replace("-", " ").replace("_", " ")
    entries.append({
        "file": rel,
        "path": full,
        "thumb": thumb_map.get(rel, ""),
        "title": title,
        "theme": meta.get("theme", ""),
        "active": bool(current_real and os.path.realpath(full) == current_real),
    })

print(json.dumps({
    "current": current,
    "thumbs_pending": thumbs_pending,
    "wallpapers": entries,
}, indent=2))
PY
}

_cmd_apply_locked() {
    local theme_id="${1:-}"
    local no_wallpaper="${2:-false}"
    local require_matugen="${3:-false}"

    local theme_json="$PRESETS_DIR/$theme_id/theme.json"
    [[ -f "$theme_json" ]] || die "Unknown theme '$theme_id' (missing $theme_json)."
    jq empty "$theme_json" >/dev/null 2>&1 || die "Malformed theme JSON: $theme_json"

    local theme_name wallpaper_name matugen_input source_color scheme gtk_theme icon_theme
    theme_name="$(jq -r '.name // .id' "$theme_json")"
    wallpaper_name="$(jq -r '.wallpaper // empty' "$theme_json")"
    matugen_input="$(jq -r '.matugen.input // "color"' "$theme_json")"
    source_color="$(jq -r '.matugen.source_color // .palette.primary // empty' "$theme_json")"
    scheme="$(jq -r '.matugen.scheme // "scheme-tonal-spot"' "$theme_json")"
    gtk_theme="$(jq -r '.gtk_theme // "Adwaita-dark"' "$theme_json")"
    icon_theme="$(jq -r '.icon_theme // "Adwaita"' "$theme_json")"

    local resolved_wallpaper=""
    if [[ -n "$wallpaper_name" ]] && is_valid_wallpaper_file "$WALLPAPER_DIR/$wallpaper_name"; then
        resolved_wallpaper="$WALLPAPER_DIR/$wallpaper_name"
    else
        if [[ -n "$wallpaper_name" ]]; then
            log_warn "Wallpaper '$wallpaper_name' not found in $WALLPAPER_DIR."
        fi
        resolved_wallpaper="$(find_fallback_wallpaper || true)"
        if [[ -n "$resolved_wallpaper" ]]; then
            log_warn "Using fallback wallpaper: $(basename "$resolved_wallpaper")"
        fi
    fi

    if [[ "$matugen_input" == "image" && -z "$resolved_wallpaper" ]]; then
        die "Theme '$theme_id' requires a wallpaper for image color generation, but none were found."
    fi

    STAGE_DIR="$(mktemp -d)"

    if command -v matugen >/dev/null 2>&1; then
        local gen_target="$source_color"
        [[ "$matugen_input" == "image" ]] && gen_target="$resolved_wallpaper"
        if ! generate_with_matugen "$matugen_input" "$gen_target" "$scheme" "$STAGE_DIR"; then
            die "Matugen failed while generating theme '$theme_id'. Previous theme preserved."
        fi
    else
        if [[ "$require_matugen" == true ]]; then
            die "matugen is required (--require-matugen) but not installed."
        fi
        log_warn "matugen not installed; rendering templates from preset palette."
        render_fallback_templates "$theme_json" "$STAGE_DIR" || \
            die "Failed rendering fallback palette for '$theme_id'. Previous theme preserved."
    fi

    validate_staged_outputs "$STAGE_DIR"

    if [[ "$no_wallpaper" == false && -n "$resolved_wallpaper" ]]; then
        apply_wallpaper_backend "$resolved_wallpaper" || \
            die "Failed applying wallpaper '$(basename "$resolved_wallpaper")'. Previous state preserved."
        save_active_wallpaper "$resolved_wallpaper"
    fi

    commit_staged_outputs "$STAGE_DIR"
    write_state_atomic "$ACTIVE_THEME_FILE" "$theme_id"

    reload_components "$gtk_theme" "$icon_theme"

    log_info "Applied theme: $theme_name ($theme_id)"
    if command -v notify-send >/dev/null 2>&1 && [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        notify-send "Theme" "Applied $theme_name" >/dev/null 2>&1 || true
    fi
}

cmd_apply() {
    local theme_id=""
    local no_wallpaper=false
    local require_matugen=false
    while (( $# > 0 )); do
        case "$1" in
            --no-wallpaper) no_wallpaper=true ;;
            --require-matugen) require_matugen=true ;;
            -*) die "Unknown flag for apply: $1" ;;
            *)
                if [[ -z "$theme_id" ]]; then
                    theme_id="$1"
                else
                    die "Unexpected argument for apply: $1"
                fi
                ;;
        esac
        shift
    done

    [[ -n "$theme_id" ]] || die "Usage: theme-ctl apply <theme-id>"
    require_cmd jq
    [[ -f "$PRESETS_DIR/$theme_id/theme.json" ]] || die "Unknown theme '$theme_id' (missing $PRESETS_DIR/$theme_id/theme.json)."

    acquire_lock
    _cmd_apply_locked "$theme_id" "$no_wallpaper" "$require_matugen"
}

_generate_and_commit_for_wallpaper() {
    local wallpaper="$1"
    local require_matugen="${2:-false}"

    if command -v matugen >/dev/null 2>&1; then
        STAGE_DIR="$(mktemp -d)"
        if ! generate_with_matugen "image" "$wallpaper" "scheme-tonal-spot" "$STAGE_DIR"; then
            die "Matugen failed for wallpaper '$(basename "$wallpaper")'. Previous colors preserved."
        fi
        validate_staged_outputs "$STAGE_DIR"
        apply_wallpaper_backend "$wallpaper" || \
            die "Failed applying wallpaper '$(basename "$wallpaper")'. Previous state preserved."
        commit_staged_outputs "$STAGE_DIR"
        save_active_wallpaper "$wallpaper"
        reload_components
    elif [[ "$require_matugen" == true ]]; then
        die "matugen is required (--require-matugen) but not installed."
    else
        log_warn "matugen not installed; applying wallpaper without regenerating colors."
        apply_wallpaper_backend "$wallpaper" || \
            die "Failed applying wallpaper '$(basename "$wallpaper")'. Previous state preserved."
        save_active_wallpaper "$wallpaper"
        if [[ -n "${WAYLAND_DISPLAY:-}" ]] && command -v qs >/dev/null 2>&1; then
            qs ipc call island refreshTheme >/dev/null 2>&1 || true
        fi
    fi
}

cmd_wallpaper() {
    local wallpaper=""
    local no_matugen=false
    local require_matugen=false
    while (( $# > 0 )); do
        case "$1" in
            --no-matugen) no_matugen=true ;;
            --require-matugen) require_matugen=true ;;
            -*) die "Unknown flag for wallpaper: $1" ;;
            *)
                if [[ -z "$wallpaper" ]]; then
                    wallpaper="$1"
                else
                    die "Unexpected argument for wallpaper: $1"
                fi
                ;;
        esac
        shift
    done

    [[ -n "$wallpaper" ]] || die "Usage: theme-ctl wallpaper <path>"
    [[ "$wallpaper" = /* ]] || wallpaper="$WALLPAPER_DIR/$wallpaper"
    wallpaper="$(resolve_abs_path "$wallpaper")"
    is_valid_wallpaper_file "$wallpaper" || die "Wallpaper not found or unreadable: $wallpaper"

    acquire_lock

    if [[ "$no_matugen" == false ]]; then
        _generate_and_commit_for_wallpaper "$wallpaper" "$require_matugen"
    else
        apply_wallpaper_backend "$wallpaper" || \
            die "Failed applying wallpaper '$(basename "$wallpaper")'. Previous state preserved."
        save_active_wallpaper "$wallpaper"
    fi

    log_info "Applied wallpaper: $(basename "$wallpaper")"
}

cmd_random_wallpaper() {
    local -a candidates=()
    if [[ -d "$WALLPAPER_DIR" ]]; then
        mapfile -d '' -t candidates < <(
            find -L "$WALLPAPER_DIR" -type f ! -name '.*' \
                \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.bmp' -o -iname '*.gif' \) \
                -print0 | LC_ALL=C sort -z
        )
    fi
    (( ${#candidates[@]} > 0 )) || die "No wallpapers found in $WALLPAPER_DIR"
    cmd_wallpaper "${candidates[RANDOM % ${#candidates[@]}]}"
}

_generated_outputs_present() {
    [[ -s "$CONFIG_HOME/quickshell/themes/colors.json" ]] && \
    [[ -s "$CONFIG_HOME/hypr/colors.conf" ]]
}

cmd_init() {
    require_cmd jq
    acquire_lock

    local active
    active="$(cmd_current)"
    [[ -f "$PRESETS_DIR/$active/theme.json" ]] || active="graphite"

    local saved_wp=""
    saved_wp="$(read_saved_wallpaper || true)"

    if [[ -n "$saved_wp" ]]; then
        if is_valid_wallpaper_file "$saved_wp"; then
            if apply_wallpaper_backend "$saved_wp"; then
                save_active_wallpaper "$saved_wp"
                if ! _generated_outputs_present; then
                    if command -v matugen >/dev/null 2>&1; then
                        STAGE_DIR="$(mktemp -d)"
                        if generate_with_matugen "image" "$saved_wp" "scheme-tonal-spot" "$STAGE_DIR"; then
                            validate_staged_outputs "$STAGE_DIR"
                            commit_staged_outputs "$STAGE_DIR"
                        fi
                    else
                        STAGE_DIR="$(mktemp -d)"
                        if render_fallback_templates "$PRESETS_DIR/$active/theme.json" "$STAGE_DIR"; then
                            validate_staged_outputs "$STAGE_DIR"
                            commit_staged_outputs "$STAGE_DIR"
                        fi
                    fi
                fi
                log_info "Restored wallpaper: $(basename "$saved_wp")"
                return 0
            fi
            log_warn "Failed restoring saved wallpaper '$saved_wp'; trying fallback."
        else
            log_warn "Saved wallpaper unavailable: $saved_wp"
        fi

        local fallback_wp=""
        local preset_wp=""
        preset_wp="$(jq -r '.wallpaper // empty' "$PRESETS_DIR/$active/theme.json" 2>/dev/null || true)"
        if [[ -n "$preset_wp" ]] && is_valid_wallpaper_file "$WALLPAPER_DIR/$preset_wp"; then
            fallback_wp="$WALLPAPER_DIR/$preset_wp"
        else
            fallback_wp="$(find_fallback_wallpaper || true)"
        fi

        if [[ -n "$fallback_wp" ]] && is_valid_wallpaper_file "$fallback_wp"; then
            log_warn "Using fallback wallpaper: $(basename "$fallback_wp")"
            if apply_wallpaper_backend "$fallback_wp"; then
                save_active_wallpaper "$fallback_wp"
            fi
            if ! _generated_outputs_present; then
                STAGE_DIR="$(mktemp -d)"
                if command -v matugen >/dev/null 2>&1 && generate_with_matugen "image" "$fallback_wp" "scheme-tonal-spot" "$STAGE_DIR"; then
                    validate_staged_outputs "$STAGE_DIR"
                    commit_staged_outputs "$STAGE_DIR"
                elif render_fallback_templates "$PRESETS_DIR/$active/theme.json" "$STAGE_DIR"; then
                    validate_staged_outputs "$STAGE_DIR"
                    commit_staged_outputs "$STAGE_DIR"
                fi
            fi
            return 0
        fi

        log_warn "No fallback wallpapers found in $WALLPAPER_DIR."
        return 0
    fi

    _cmd_apply_locked "$active" false false
}

case "${1:-}" in
    list)
        shift
        cmd_list "$@"
        ;;
    current)
        cmd_current
        ;;
    apply)
        shift
        cmd_apply "$@"
        ;;
    wallpaper)
        shift
        cmd_wallpaper "$@"
        ;;
    random-wallpaper)
        cmd_random_wallpaper
        ;;
    wallpapers-json)
        cmd_wallpapers_json
        ;;
    init)
        cmd_init
        ;;
    *)
        cat <<'EOF'
Usage: theme-ctl <command> [args]

Commands:
  list [--json]                   List available theme presets
  current                         Show active theme ID
  apply <theme-id> [flags]        Atomically apply theme preset + wallpaper + Matugen
  wallpaper <path> [flags]        Apply wallpaper and regenerate Matugen colors
  wallpapers-json                 Output merged wallpaper metadata JSON
  init                            Re-apply persisted active theme (startup)
EOF
        exit 1
        ;;
esac
