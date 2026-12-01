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
ACTIVE_WALLPAPER_LINK="$HOME/.cache/current_wallpaper"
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

find_fallback_wallpaper() {
    local current=""
    if [[ -L "$ACTIVE_WALLPAPER_LINK" || -f "$ACTIVE_WALLPAPER_LINK" ]]; then
        current="$(readlink -f -- "$ACTIVE_WALLPAPER_LINK" 2>/dev/null || true)"
        if [[ -n "$current" && -f "$current" ]]; then
            printf '%s\n' "$current"
            return 0
        fi
    fi

    if [[ -d "$WALLPAPER_DIR" ]]; then
        find "$WALLPAPER_DIR" -maxdepth 2 -type f \
            \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.bmp' \) \
            | sort | head -n1
    fi
}

apply_wallpaper_backend() {
    local wallpaper="$1"

    [[ -f "$wallpaper" ]] || die "Wallpaper file does not exist: $wallpaper"

    mkdir -p "$CACHE_HOME" "$HOME/.cache"
    ln -sfn -- "$wallpaper" "$ACTIVE_WALLPAPER_LINK"
    if [[ "$CACHE_HOME" != "$HOME/.cache" ]]; then
        ln -sfn -- "$wallpaper" "$CACHE_HOME/current_wallpaper"
    fi

    # Only drive Wayland wallpaper backends inside an active Wayland session.
    if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        # Optional Omarchy desktop background synchronization if present
        if [[ "${MINIMAL_SKIP_OMARCHY:-0}" != "1" && -d /usr/share/omarchy ]] && pgrep -f "/usr/share/omarchy/shell" >/dev/null 2>&1 && command -v omarchy-theme-bg-set >/dev/null 2>&1; then
            omarchy-theme-bg-set "$wallpaper" >/dev/null 2>&1 || true
        fi

        if command -v awww >/dev/null 2>&1; then
            if ! pgrep -x awww-daemon >/dev/null 2>&1; then
                awww-daemon >/dev/null 2>&1 &
                local tries=0
                while ! pgrep -x awww-daemon >/dev/null 2>&1 && (( tries < 20 )); do
                    sleep 0.05
                    ((tries++))
                done
                sleep 0.15
            fi

            if ! awww img "$wallpaper" \
                --transition-type fade \
                --transition-duration 0.45 \
                --transition-fps 60 >/dev/null 2>&1; then
                log_warn "awww failed to set wallpaper (daemon may not be ready)."
            fi
        fi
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
    python3 - "$WALLPAPERS_META" "$WALLPAPER_DIR" "$ACTIVE_WALLPAPER_LINK" <<'PY'
import json
import os
import sys

meta_path, wall_dir, active_link = sys.argv[1:4]
exts = {".jpg", ".jpeg", ".png", ".webp", ".bmp"}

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
    for root, _, files in os.walk(wall_dir):
        for fn in sorted(files):
            if os.path.splitext(fn)[1].lower() in exts:
                full = os.path.join(root, fn)
                rel = os.path.relpath(full, wall_dir)
                disk_files[rel] = full

current = ""
if os.path.exists(active_link):
    current = os.path.realpath(active_link)

entries = []
seen = set()

for rel in ordered_files + sorted(disk_files.keys()):
    if rel in seen or rel not in disk_files:
        continue
    seen.add(rel)
    full = disk_files[rel]
    meta = meta_by_file.get(rel, {})
    title = meta.get("title") or os.path.splitext(os.path.basename(rel))[0].replace("-", " ").replace("_", " ")
    entries.append({
        "file": rel,
        "path": full,
        "title": title,
        "theme": meta.get("theme", ""),
        "active": os.path.realpath(full) == current,
    })

print(json.dumps({"current": current, "wallpapers": entries}, indent=2))
PY
}

cmd_apply() {
    local theme_id="${1:-}"
    shift || true

    local no_wallpaper=false
    local require_matugen=false
    while (( $# > 0 )); do
        case "$1" in
            --no-wallpaper) no_wallpaper=true ;;
            --require-matugen) require_matugen=true ;;
            *) die "Unknown flag for apply: $1" ;;
        esac
        shift
    done

    [[ -n "$theme_id" ]] || die "Usage: theme-ctl apply <theme-id>"
    require_cmd jq

    local theme_json="$PRESETS_DIR/$theme_id/theme.json"
    [[ -f "$theme_json" ]] || die "Unknown theme '$theme_id' (missing $theme_json)."
    jq empty "$theme_json" >/dev/null 2>&1 || die "Malformed theme JSON: $theme_json"

    acquire_lock

    local theme_name wallpaper_name matugen_input source_color scheme gtk_theme icon_theme
    theme_name="$(jq -r '.name // .id' "$theme_json")"
    wallpaper_name="$(jq -r '.wallpaper // empty' "$theme_json")"
    matugen_input="$(jq -r '.matugen.input // "color"' "$theme_json")"
    source_color="$(jq -r '.matugen.source_color // .palette.primary // empty' "$theme_json")"
    scheme="$(jq -r '.matugen.scheme // "scheme-tonal-spot"' "$theme_json")"
    gtk_theme="$(jq -r '.gtk_theme // "Adwaita-dark"' "$theme_json")"
    icon_theme="$(jq -r '.icon_theme // "Adwaita"' "$theme_json")"

    local resolved_wallpaper=""
    if [[ -n "$wallpaper_name" && -f "$WALLPAPER_DIR/$wallpaper_name" ]]; then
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
        apply_wallpaper_backend "$resolved_wallpaper"
    fi

    commit_staged_outputs "$STAGE_DIR"

    local tmp_state
    tmp_state="$(mktemp "$STATE_DIR/.active-theme.XXXXXX")"
    printf '%s\n' "$theme_id" > "$tmp_state"
    mv -f "$tmp_state" "$ACTIVE_THEME_FILE"

    reload_components "$gtk_theme" "$icon_theme"

    log_info "Applied theme: $theme_name ($theme_id)"
    if command -v notify-send >/dev/null 2>&1 && [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        notify-send "Theme" "Applied $theme_name" >/dev/null 2>&1 || true
    fi
}

cmd_wallpaper() {
    local wallpaper="${1:-}"
    shift || true

    local no_matugen=false
    local require_matugen=false
    while (( $# > 0 )); do
        case "$1" in
            --no-matugen) no_matugen=true ;;
            --require-matugen) require_matugen=true ;;
            *) die "Unknown flag for wallpaper: $1" ;;
        esac
        shift
    done

    [[ -n "$wallpaper" ]] || die "Usage: theme-ctl wallpaper <path>"
    [[ "$wallpaper" = /* ]] || wallpaper="$WALLPAPER_DIR/$wallpaper"
    [[ -f "$wallpaper" ]] || die "Wallpaper not found: $wallpaper"

    acquire_lock

    if [[ "$no_matugen" == false ]]; then
        if command -v matugen >/dev/null 2>&1; then
            STAGE_DIR="$(mktemp -d)"
            if ! generate_with_matugen "image" "$wallpaper" "scheme-tonal-spot" "$STAGE_DIR"; then
                die "Matugen failed for wallpaper '$(basename "$wallpaper")'. Previous colors preserved."
            fi
            validate_staged_outputs "$STAGE_DIR"
            apply_wallpaper_backend "$wallpaper"
            commit_staged_outputs "$STAGE_DIR"
            reload_components
        elif [[ "$require_matugen" == true ]]; then
            die "matugen is required (--require-matugen) but not installed."
        else
            log_warn "matugen not installed; applying wallpaper without regenerating colors."
            apply_wallpaper_backend "$wallpaper"
            if [[ -n "${WAYLAND_DISPLAY:-}" ]] && command -v qs >/dev/null 2>&1; then
                qs ipc call island refreshTheme >/dev/null 2>&1 || true
            fi
        fi
    else
        apply_wallpaper_backend "$wallpaper"
    fi

    log_info "Applied wallpaper: $(basename "$wallpaper")"
}

cmd_random_wallpaper() {
    local -a candidates=()
    if [[ -d "$WALLPAPER_DIR" ]]; then
        mapfile -t candidates < <(
            find "$WALLPAPER_DIR" -type f \
                \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.bmp' \) \
                -print | sort
        )
    fi
    (( ${#candidates[@]} > 0 )) || die "No wallpapers found in $WALLPAPER_DIR"
    cmd_wallpaper "${candidates[RANDOM % ${#candidates[@]}]}"
}

cmd_init() {
    local active
    active="$(cmd_current)"
    if [[ -f "$PRESETS_DIR/$active/theme.json" ]]; then
        cmd_apply "$active"
    else
        cmd_apply "graphite"
    fi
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
