#!/usr/bin/env bash
# Versioned state and ownership manifest manager for Minimal Arch.
# Stores non-sensitive ownership metadata at ~/.local/state/minimal-arch/manifest.json.
#
# Usage:
#   manifest.sh init [--version <v>] [--mode <m>]
#   manifest.sh record-component <id> <mode> [path ...]
#   manifest.sh remove-component <id>
#   manifest.sh list-components [--installed]
#   manifest.sh record-package <pkg> <installed_by_us|preexisting> <component>
#   manifest.sh remove-package <pkg>
#   manifest.sh pkg-status <pkg>
#   manifest.sh list-owned-packages
#   manifest.sh record-backup <backup-dir> [reason]
#   manifest.sh record-update <from-ver> <to-ver> [components-csv]
#   manifest.sh mark-migration <migration-id>
#   manifest.sh has-migration <migration-id>
#   manifest.sh summary

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/minimal-arch"
MANIFEST_PATH="$STATE_DIR/manifest.json"
REGISTRY_PATH="$SCRIPT_DIR/components.json"
CURRENT_SCHEMA=1

require_python() {
    command -v python3 >/dev/null 2>&1 || error "python3 is required for manifest management."
}

repo_version() {
    if command -v git >/dev/null 2>&1 && git -C "$SCRIPT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        git -C "$SCRIPT_DIR" rev-parse --short HEAD 2>/dev/null || printf 'unknown\n'
    else
        printf 'local\n'
    fi
}

cmd_init() {
    local ver="" mode=""
    while (( $# > 0 )); do
        case "$1" in
            --version) ver="$2"; shift 2 ;;
            --mode) mode="$2"; shift 2 ;;
            *) error "Unknown option for manifest init: $1" ;;
        esac
    done
    [[ -n "$ver" ]] || ver="$(repo_version)"

    mkdir -p "$STATE_DIR"
    require_python
    python3 - "$MANIFEST_PATH" "$SCRIPT_DIR" "$CURRENT_SCHEMA" "$ver" "$mode" <<'PY'
import datetime, json, os, sys

mpath, repo_path, schema_ver, ver, mode = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5]
now = datetime.datetime.now().astimezone().isoformat(timespec="seconds")

data = {}
if os.path.isfile(mpath):
    try:
        with open(mpath, "r", encoding="utf-8") as f:
            data = json.load(f)
    except Exception:
        data = {}

# Forward-safe schema migration
old_schema = int(data.get("schema_version", 0) or 0)
if old_schema < schema_ver:
    data.setdefault("components", {})
    data.setdefault("packages", {})
    data.setdefault("backups", [])
    data.setdefault("migrations_applied", [])
    data.setdefault("update_history", [])

data["schema_version"] = schema_ver
data.setdefault("installed_at", now)
data["updated_at"] = now
data["install_version"] = ver or data.get("install_version") or "local"
data["repo_path"] = repo_path
if mode:
    data["mode"] = mode
elif "mode" not in data:
    data["mode"] = "replace"

tmp = f"{mpath}.tmp.{os.getpid()}"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
os.replace(tmp, mpath)
PY
}

ensure_initialized() {
    [[ -f "$MANIFEST_PATH" ]] || cmd_init
}

cmd_record_component() {
    local cid="${1:-}" mode="${2:-replace}"
    shift 2 || true
    [[ -n "$cid" ]] || error "Usage: manifest.sh record-component <id> <mode> [paths...]"
    ensure_initialized
    require_python
    python3 - "$MANIFEST_PATH" "$REGISTRY_PATH" "$cid" "$mode" "$@" <<'PY'
import datetime, json, os, sys

mpath, rpath, cid, mode = sys.argv[1:5]
extra_paths = sys.argv[5:]
now = datetime.datetime.now().astimezone().isoformat(timespec="seconds")

with open(mpath, "r", encoding="utf-8") as f:
    data = json.load(f)

reg_comp = {}
if os.path.isfile(rpath):
    with open(rpath, "r", encoding="utf-8") as rf:
        for item in json.load(rf).get("components", []):
            if item.get("id") == cid:
                reg_comp = item
                break

owned = extra_paths if extra_paths else reg_comp.get("targets", [])
prev = data.setdefault("components", {}).get(cid, {})
data["components"][cid] = {
    "installed": True,
    "name": reg_comp.get("name", cid),
    "mode": mode,
    "installed_at": prev.get("installed_at", now),
    "updated_at": now,
    "owned_paths": owned,
    "marked_blocks": reg_comp.get("marked_blocks", []),
    "services": reg_comp.get("services", []),
}
data["updated_at"] = now

tmp = f"{mpath}.tmp.{os.getpid()}"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
os.replace(tmp, mpath)
PY
}

cmd_remove_component() {
    local cid="${1:-}"
    [[ -n "$cid" ]] || error "Usage: manifest.sh remove-component <id>"
    [[ -f "$MANIFEST_PATH" ]] || return 0
    require_python
    python3 - "$MANIFEST_PATH" "$cid" <<'PY'
import datetime, json, os, sys

mpath, cid = sys.argv[1:3]
with open(mpath, "r", encoding="utf-8") as f:
    data = json.load(f)

data.get("components", {}).pop(cid, None)
data["updated_at"] = datetime.datetime.now().astimezone().isoformat(timespec="seconds")

tmp = f"{mpath}.tmp.{os.getpid()}"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
os.replace(tmp, mpath)
PY
}

cmd_record_package() {
    local pkg="${1:-}" status="${2:-preexisting}" comp="${3:-core}"
    [[ -n "$pkg" ]] || error "Usage: manifest.sh record-package <pkg> <status> <component>"
    ensure_initialized
    require_python
    python3 - "$MANIFEST_PATH" "$pkg" "$status" "$comp" <<'PY'
import datetime, json, os, sys

mpath, pkg, status, comp = sys.argv[1:5]
now = datetime.datetime.now().astimezone().isoformat(timespec="seconds")
with open(mpath, "r", encoding="utf-8") as f:
    data = json.load(f)

pkgs = data.setdefault("packages", {})
existing = pkgs.get(pkg, {})
comps = list(existing.get("components", []))
if comp and comp not in comps:
    comps.append(comp)

# Never upgrade a preexisting user package into installed_by_us.
final_status = existing.get("status")
if final_status not in ("preexisting", "installed_by_us"):
    final_status = status

pkgs[pkg] = {
    "status": final_status,
    "installed_at": existing.get("installed_at", now),
    "components": comps,
}
data["updated_at"] = now

tmp = f"{mpath}.tmp.{os.getpid()}"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
os.replace(tmp, mpath)
PY
}

cmd_remove_package() {
    local pkg="${1:-}"
    [[ -n "$pkg" && -f "$MANIFEST_PATH" ]] || return 0
    require_python
    python3 - "$MANIFEST_PATH" "$pkg" <<'PY'
import json, os, sys
mpath, pkg = sys.argv[1:3]
with open(mpath, "r", encoding="utf-8") as f:
    data = json.load(f)
data.get("packages", {}).pop(pkg, None)
tmp = f"{mpath}.tmp.{os.getpid()}"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
os.replace(tmp, mpath)
PY
}

cmd_record_backup() {
    local bdir="${1:-}" reason="${2:-manual}"
    [[ -n "$bdir" ]] || return 0
    ensure_initialized
    require_python
    python3 - "$MANIFEST_PATH" "$bdir" "$reason" <<'PY'
import datetime, json, os, sys
mpath, bdir, reason = sys.argv[1:4]
now = datetime.datetime.now().astimezone().isoformat(timespec="seconds")
with open(mpath, "r", encoding="utf-8") as f:
    data = json.load(f)
backups = data.setdefault("backups", [])
if not any(b.get("path") == bdir for b in backups):
    backups.append({"path": bdir, "created_at": now, "reason": reason})
data["updated_at"] = now
tmp = f"{mpath}.tmp.{os.getpid()}"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
os.replace(tmp, mpath)
PY
}

cmd_record_update() {
    local from_v="${1:-}" to_v="${2:-}" comps="${3:-}"
    ensure_initialized
    require_python
    python3 - "$MANIFEST_PATH" "$from_v" "$to_v" "$comps" <<'PY'
import datetime, json, os, sys
mpath, from_v, to_v, comps = sys.argv[1:5]
now = datetime.datetime.now().astimezone().isoformat(timespec="seconds")
with open(mpath, "r", encoding="utf-8") as f:
    data = json.load(f)
data["install_version"] = to_v or data.get("install_version")
data["updated_at"] = now
hist = data.setdefault("update_history", [])
hist.append({
    "from_version": from_v,
    "to_version": to_v,
    "updated_at": now,
    "components": [c for c in comps.split(",") if c],
})
data["update_history"] = hist[-20:]
tmp = f"{mpath}.tmp.{os.getpid()}"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
os.replace(tmp, mpath)
PY
}

cmd_query() {
    local kind="$1"
    shift || true
    [[ -f "$MANIFEST_PATH" ]] || return 1
    require_python
    python3 - "$MANIFEST_PATH" "$kind" "$@" <<'PY'
import json, sys
mpath, kind = sys.argv[1:3]
args = sys.argv[3:]
with open(mpath, "r", encoding="utf-8") as f:
    data = json.load(f)

if kind == "version":
    print(data.get("install_version", "unknown"))
elif kind == "mode":
    print(data.get("mode", "replace"))
elif kind == "components":
    for k, v in data.get("components", {}).items():
        if v.get("installed"):
            print(k)
elif kind == "pkg-status":
    pkg = args[0] if args else ""
    print(data.get("packages", {}).get(pkg, {}).get("status", "unknown"))
elif kind == "owned-packages":
    for pkg, info in sorted(data.get("packages", {}).items()):
        if info.get("status") == "installed_by_us":
            print(pkg)
elif kind == "has-migration":
    mid = args[0] if args else ""
    sys.exit(0 if mid in data.get("migrations_applied", []) else 1)
elif kind == "summary":
    comps = [k for k, v in data.get("components", {}).items() if v.get("installed")]
    owned = [k for k, v in data.get("packages", {}).items() if v.get("status") == "installed_by_us"]
    pre = [k for k, v in data.get("packages", {}).items() if v.get("status") == "preexisting"]
    print(f"version={data.get('install_version','unknown')} components={len(comps)} owned_pkgs={len(owned)} preexisting_pkgs={len(pre)}")
PY
}

cmd_mark_migration() {
    local mid="${1:-}"
    [[ -n "$mid" ]] || return 0
    ensure_initialized
    require_python
    python3 - "$MANIFEST_PATH" "$mid" <<'PY'
import datetime, json, os, sys
mpath, mid = sys.argv[1:3]
with open(mpath, "r", encoding="utf-8") as f:
    data = json.load(f)
migs = data.setdefault("migrations_applied", [])
if mid not in migs:
    migs.append(mid)
data["updated_at"] = datetime.datetime.now().astimezone().isoformat(timespec="seconds")
tmp = f"{mpath}.tmp.{os.getpid()}"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
os.replace(tmp, mpath)
PY
}

case "${1:-}" in
    init) shift; cmd_init "$@" ;;
    record-component) shift; cmd_record_component "$@" ;;
    remove-component) shift; cmd_remove_component "$@" ;;
    record-package) shift; cmd_record_package "$@" ;;
    remove-package) shift; cmd_remove_package "$@" ;;
    record-backup) shift; cmd_record_backup "$@" ;;
    record-update) shift; cmd_record_update "$@" ;;
    mark-migration) shift; cmd_mark_migration "$@" ;;
    version|mode|components|pkg-status|owned-packages|has-migration|summary)
        cmd_query "$@"
        ;;
    *)
        error "Unknown manifest command: ${1:-}"
        ;;
esac
