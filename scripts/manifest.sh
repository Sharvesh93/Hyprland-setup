#!/usr/bin/env bash
# Schema v2 versioned state and file-level ownership manifest manager for Minimal Arch.
# Stores non-sensitive ownership metadata at ~/.local/state/minimal-arch/manifest.json.
#
# Usage:
#   manifest.sh init [--version <v>] [--mode <m>] [--record-known]
#   manifest.sh migrate-v2
#   manifest.sh record-component <id> <mode> [path ...]
#   manifest.sh record-ownership <id> <mode> <files-list> <dirs-list>
#   manifest.sh record-file <id> <path...>
#   manifest.sh record-known-components [components.json]
#   manifest.sh remove-component <id>
#   manifest.sh record-package <pkg> <installed_by_us|preexisting> <component>
#   manifest.sh remove-package <pkg>
#   manifest.sh record-backup <backup-dir> [reason]
#   manifest.sh record-update <from-ver> <to-ver> [components-csv]
#   manifest.sh mark-migration <migration-id>
#   manifest.sh version | mode | components | pkg-status | owned-packages | has-migration | summary | known-components

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$SCRIPT_DIR/scripts/lib.sh"

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/minimal-arch"
MANIFEST_PATH="$STATE_DIR/manifest.json"
REGISTRY_PATH="$SCRIPT_DIR/components.json"
CURRENT_SCHEMA=2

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

run_py() {
    local subcmd="$1"
    shift
    require_python
    python3 - "$subcmd" "$MANIFEST_PATH" "$REGISTRY_PATH" "$SCRIPT_DIR" "$CURRENT_SCHEMA" "$@" <<'PY'
import datetime
import hashlib
import json
import os
import sys

subcmd, mpath, rpath, repo_root, schema_ver_str = sys.argv[1:6]
schema_ver = int(schema_ver_str)
args = sys.argv[6:]

home_dir = os.path.abspath(os.environ.get("HOME", os.path.expanduser("~")))
config_home = os.path.abspath(os.environ.get("XDG_CONFIG_HOME") or os.path.join(home_dir, ".config"))
now = datetime.datetime.now().astimezone().isoformat(timespec="seconds")

PROTECTED_DIRS = {
    "/", home_dir, config_home, "~/.config", "~",
    os.path.join(home_dir, ".local"), "~/.local",
    os.path.join(home_dir, ".local", "bin"), "~/.local/bin",
    os.path.join(home_dir, ".local", "share"), "~/.local/share",
}

def load_manifest():
    if not os.path.isfile(mpath):
        return {}
    try:
        with open(mpath, "r", encoding="utf-8") as f:
            data = json.load(f)
            return data if isinstance(data, dict) else {}
    except Exception:
        return {}

def save_manifest(data):
    os.makedirs(os.path.dirname(mpath), exist_ok=True)
    tmp = f"{mpath}.tmp.{os.getpid()}"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    os.replace(tmp, mpath)

def load_registry(path=rpath):
    if not os.path.isfile(path):
        return []
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f).get("components", [])

def get_reg_comp(cid):
    for item in load_registry():
        if item.get("id") == cid:
            return item
    return {}

def to_canonical(p):
    if not p:
        return ""
    if p.startswith("~/"):
        return p
    ap = os.path.normpath(p)
    if ap == config_home:
        return "~/.config"
    if ap.startswith(config_home + os.sep):
        return "~/.config/" + os.path.relpath(ap, config_home)
    if ap == home_dir:
        return "~"
    if ap.startswith(home_dir + os.sep):
        return "~/" + os.path.relpath(ap, home_dir)
    return ap

def from_canonical(p):
    if p == "~/.config":
        return config_home
    if p.startswith("~/.config/"):
        return os.path.join(config_home, p[len("~/.config/"):])
    if p == "~":
        return home_dir
    if p.startswith("~/"):
        return os.path.join(home_dir, p[len("~/"):])
    return p

def compute_digest(path):
    if not path or not os.path.lexists(path):
        return ""
    if os.path.islink(path):
        return "symlink:" + os.readlink(path)
    if os.path.isfile(path):
        h = hashlib.sha256()
        with open(path, "rb") as f:
            while True:
                chunk = f.read(65536)
                if not chunk:
                    break
                h.update(chunk)
        return "sha256:" + h.hexdigest()
    return ""

def map_repo_to_deployed(cid):
    """Map repository files for component cid to (repo_file, deployed_path) pairs for safe migration."""
    reg_comp = get_reg_comp(cid)
    pairs = []
    for rp in reg_comp.get("repo_paths", []):
        src = os.path.join(repo_root, rp)
        if not os.path.lexists(src):
            continue
        if rp.startswith("config/"):
            rel_cfg = rp[len("config/"):]
            dst_base = os.path.join(config_home, rel_cfg)
            if os.path.isdir(src) and not os.path.islink(src):
                for root, dirs, files in os.walk(src, followlinks=False):
                    rel_root = os.path.relpath(root, src)
                    dst_root = dst_base if rel_root == "." else os.path.join(dst_base, rel_root)
                    for fn in sorted(files):
                        pairs.append((os.path.join(root, fn), os.path.join(dst_root, fn)))
            else:
                pairs.append((src, dst_base))
        elif rp == "scripts/theme-ctl.sh":
            pairs.append((src, os.path.join(home_dir, ".local", "bin", "theme-ctl")))
        elif rp == "scripts/wallpaper.sh":
            pairs.append((src, os.path.join(home_dir, ".local", "bin", "wallpaper.sh")))
        elif rp == "scripts/pkg-lib.sh":
            pairs.append((src, os.path.join(home_dir, ".local", "bin", "pkg-lib.sh")))
        elif rp == "scripts/pkg-install.sh":
            pairs.append((src, os.path.join(home_dir, ".local", "bin", "pkg-install")))
        elif rp == "scripts/pkg-remove.sh":
            pairs.append((src, os.path.join(home_dir, ".local", "bin", "pkg-remove")))
    return pairs

def ensure_base_fields(data, ver="", mode=""):
    data.setdefault("components", {})
    data.setdefault("packages", {})
    data.setdefault("backups", [])
    data.setdefault("migrations_applied", [])
    data.setdefault("update_history", [])
    data.setdefault("installed_at", now)
    data["updated_at"] = now
    data["install_version"] = ver or data.get("install_version") or "local"
    data["repo_path"] = repo_root
    if mode:
        data["mode"] = mode
    elif "mode" not in data:
        data["mode"] = "replace"

def migrate_to_v2(data):
    old_schema = int(data.get("schema_version", 0) or 0)
    comps = data.setdefault("components", {})
    changed = old_schema < schema_ver
    for cid, comp in list(comps.items()):
        if not isinstance(comp, dict) or not comp.get("installed"):
            continue
        if int(comp.get("ownership_version", 0) or 0) >= 2 and "owned_files" in comp:
            continue
        reg_comp = get_reg_comp(cid)
        verified_files = []
        seen = set()
        for src_p, dst_p in map_repo_to_deployed(cid):
            if not os.path.lexists(dst_p):
                continue
            src_dig = compute_digest(src_p)
            dst_dig = compute_digest(dst_p)
            if src_dig and dst_dig == src_dig:
                canon = to_canonical(dst_p)
                if canon not in seen:
                    seen.add(canon)
                    verified_files.append({"path": canon, "digest": dst_dig})
        # Verify hypr/themes symlink if created by Minimal Arch
        if cid in ("hyprland", "themes"):
            tlink = os.path.join(config_home, "hypr", "themes")
            expected = os.path.join(config_home, "matugen", "generated")
            if os.path.islink(tlink) and os.readlink(tlink) == expected:
                canon = to_canonical(tlink)
                if canon not in seen:
                    seen.add(canon)
                    verified_files.append({"path": canon, "digest": "symlink:" + expected})

        comp.pop("owned_paths", None)
        comp["ownership_version"] = 2
        comp["owned_files"] = verified_files
        comp.setdefault("owned_dirs", [])
        if reg_comp:
            comp["marked_blocks"] = reg_comp.get("marked_blocks", [])
            comp["services"] = reg_comp.get("services", [])
        changed = True

    if old_schema < schema_ver:
        data["schema_version"] = schema_ver
        data.setdefault("migrated_from_schema", old_schema)
        changed = True
    return changed

def upsert_ownership(data, cid, mode, file_paths, dir_paths):
    reg_comp = get_reg_comp(cid)
    comps = data.setdefault("components", {})
    prev = comps.get(cid, {})
    prev_files = {e["path"]: e["digest"] for e in prev.get("owned_files", []) if isinstance(e, dict) and e.get("path")}
    prev_dirs = list(prev.get("owned_dirs", []))

    for fp in file_paths:
        rp = os.path.normpath(from_canonical(fp))
        dig = compute_digest(rp)
        if dig:
            canon = to_canonical(rp)
            prev_files[canon] = dig

    seen_dirs = set(prev_dirs)
    for dp in dir_paths:
        rp = os.path.normpath(from_canonical(dp))
        canon = to_canonical(rp)
        if rp in PROTECTED_DIRS or canon in PROTECTED_DIRS:
            continue
        if canon and canon not in seen_dirs:
            seen_dirs.add(canon)
            prev_dirs.append(canon)

    comps[cid] = {
        "installed": True,
        "name": reg_comp.get("name", cid),
        "mode": mode,
        "installed_at": prev.get("installed_at", now),
        "updated_at": now,
        "ownership_version": 2,
        "owned_files": [{"path": k, "digest": prev_files[k]} for k in sorted(prev_files)],
        "owned_dirs": sorted(prev_dirs, key=lambda s: (-len(s), s)),
        "marked_blocks": reg_comp.get("marked_blocks", []),
        "services": reg_comp.get("services", []),
    }
    data["updated_at"] = now

if subcmd == "init":
    ver = args[0] if len(args) > 0 else ""
    mode = args[1] if len(args) > 1 else ""
    record_known = (args[2] == "true") if len(args) > 2 else False
    existed = os.path.isfile(mpath)
    data = load_manifest()
    ensure_base_fields(data, ver=ver, mode=mode)
    if existed:
        migrate_to_v2(data)
    data["schema_version"] = schema_ver
    if record_known or (not existed and "known_components" not in data):
        data["known_components"] = [c.get("id") for c in load_registry() if c.get("id")]
    save_manifest(data)

elif subcmd == "migrate-v2":
    if not os.path.isfile(mpath):
        sys.exit(0)
    data = load_manifest()
    if data:
        ensure_base_fields(data)
        migrate_to_v2(data)
        save_manifest(data)

elif subcmd == "record-known-components":
    reg_target = args[0] if args else rpath
    data = load_manifest()
    ensure_base_fields(data)
    data["known_components"] = [c.get("id") for c in load_registry(reg_target) if c.get("id")]
    save_manifest(data)

elif subcmd == "record-ownership":
    cid, mode, flist_path, dlist_path = args[0:4]
    data = load_manifest()
    ensure_base_fields(data)
    migrate_to_v2(data)
    file_paths, dir_paths = [], []
    if flist_path and os.path.isfile(flist_path):
        with open(flist_path, "r", encoding="utf-8") as ff:
            file_paths = [x.rstrip("\n") for x in ff if x.strip()]
    if dlist_path and os.path.isfile(dlist_path):
        with open(dlist_path, "r", encoding="utf-8") as df:
            dir_paths = [x.rstrip("\n") for x in df if x.strip()]
    upsert_ownership(data, cid, mode, file_paths, dir_paths)
    save_manifest(data)

elif subcmd == "record-component":
    cid = args[0]
    mode = args[1] if len(args) > 1 else "replace"
    extra_paths = args[2:]
    data = load_manifest()
    ensure_base_fields(data)
    migrate_to_v2(data)
    resolved_files = []
    resolved_dirs = []
    if extra_paths:
        for p in extra_paths:
            rp = from_canonical(p)
            if os.path.isdir(rp) and not os.path.islink(rp):
                resolved_dirs.append(rp)
                for root, _, files in os.walk(rp, followlinks=False):
                    resolved_dirs.append(root)
                    for fn in files:
                        resolved_files.append(os.path.join(root, fn))
            elif os.path.lexists(rp):
                resolved_files.append(rp)
    else:
        for src_p, dst_p in map_repo_to_deployed(cid):
            if os.path.lexists(dst_p):
                if mode == "preserve" and compute_digest(src_p) != compute_digest(dst_p):
                    continue
                resolved_files.append(dst_p)
    upsert_ownership(data, cid, mode, resolved_files, resolved_dirs)
    save_manifest(data)

elif subcmd == "record-file":
    cid = args[0]
    paths = args[1:]
    if not os.path.isfile(mpath):
        sys.exit(0)
    data = load_manifest()
    comp = data.get("components", {}).get(cid)
    if not comp or not comp.get("installed"):
        sys.exit(0)
    upsert_ownership(data, cid, comp.get("mode", "replace"), paths, [])
    save_manifest(data)

elif subcmd == "remove-component":
    cid = args[0]
    if not os.path.isfile(mpath):
        sys.exit(0)
    data = load_manifest()
    data.get("components", {}).pop(cid, None)
    data["updated_at"] = now
    save_manifest(data)

elif subcmd == "record-package":
    pkg, status, comp = args[0:3]
    data = load_manifest()
    ensure_base_fields(data)
    pkgs = data.setdefault("packages", {})
    existing = pkgs.get(pkg, {})
    comps = list(existing.get("components", []))
    for c in (x.strip() for x in comp.split(",") if x.strip()):
        if c not in comps:
            comps.append(c)
    final_status = existing.get("status")
    if final_status not in ("preexisting", "installed_by_us"):
        final_status = status
    pkgs[pkg] = {
        "status": final_status,
        "installed_at": existing.get("installed_at", now),
        "components": comps,
    }
    data["updated_at"] = now
    save_manifest(data)

elif subcmd == "remove-package":
    pkg = args[0]
    if not os.path.isfile(mpath):
        sys.exit(0)
    data = load_manifest()
    data.get("packages", {}).pop(pkg, None)
    save_manifest(data)

elif subcmd == "record-backup":
    bdir, reason = args[0], args[1] if len(args) > 1 else "manual"
    data = load_manifest()
    ensure_base_fields(data)
    backups = data.setdefault("backups", [])
    if not any(b.get("path") == bdir for b in backups):
        backups.append({"path": bdir, "created_at": now, "reason": reason})
    data["updated_at"] = now
    save_manifest(data)

elif subcmd == "record-update":
    from_v, to_v, comps = args[0], args[1], args[2] if len(args) > 2 else ""
    data = load_manifest()
    ensure_base_fields(data)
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
    save_manifest(data)

elif subcmd == "mark-migration":
    mid = args[0]
    data = load_manifest()
    ensure_base_fields(data)
    migs = data.setdefault("migrations_applied", [])
    if mid not in migs:
        migs.append(mid)
    data["updated_at"] = now
    save_manifest(data)

elif subcmd == "query":
    qkind = args[0]
    qargs = args[1:]
    if not os.path.isfile(mpath):
        sys.exit(1)
    data = load_manifest()
    if qkind == "version":
        print(data.get("install_version", "unknown"))
    elif qkind == "mode":
        print(data.get("mode", "replace"))
    elif qkind == "components":
        for k, v in data.get("components", {}).items():
            if v.get("installed"):
                print(k)
    elif qkind == "known-components":
        for k in data.get("known_components", []):
            print(k)
    elif qkind == "pkg-status":
        pkg = qargs[0] if qargs else ""
        print(data.get("packages", {}).get(pkg, {}).get("status", "unknown"))
    elif qkind == "owned-packages":
        for pkg, info in sorted(data.get("packages", {}).items()):
            if info.get("status") == "installed_by_us":
                print(pkg)
    elif qkind == "has-migration":
        mid = qargs[0] if qargs else ""
        sys.exit(0 if mid in data.get("migrations_applied", []) else 1)
    elif qkind == "summary":
        comps = [k for k, v in data.get("components", {}).items() if v.get("installed")]
        owned = [k for k, v in data.get("packages", {}).items() if v.get("status") == "installed_by_us"]
        pre = [k for k, v in data.get("packages", {}).items() if v.get("status") == "preexisting"]
        print(f"schema=v{data.get('schema_version',1)} version={data.get('install_version','unknown')} components={len(comps)} owned_pkgs={len(owned)} preexisting_pkgs={len(pre)}")
PY
}

cmd_init() {
    local ver="" mode="" rec_known="false"
    while (( $# > 0 )); do
        case "$1" in
            --version) require_arg "$1" "$#" "${2:-}"; ver="$2"; shift 2 ;;
            --mode) require_arg "$1" "$#" "${2:-}"; mode="$2"; shift 2 ;;
            --record-known) rec_known="true"; shift ;;
            *) error "Unknown option for manifest init: $1" ;;
        esac
    done
    [[ -n "$ver" ]] || ver="$(repo_version)"
    mkdir -p "$STATE_DIR"
    run_py "init" "$ver" "$mode" "$rec_known"
}

case "${1:-}" in
    init) shift; cmd_init "$@" ;;
    migrate-v2) shift; run_py "migrate-v2" "$@" ;;
    record-known-components) shift; run_py "record-known-components" "$@" ;;
    record-ownership)
        shift
        (( $# >= 4 )) || error "Usage: manifest.sh record-ownership <id> <mode> <files-list> <dirs-list>"
        [[ -f "$MANIFEST_PATH" ]] || cmd_init
        run_py "record-ownership" "$@"
        ;;
    record-component)
        shift
        [[ -n "${1:-}" ]] || error "Usage: manifest.sh record-component <id> <mode> [paths...]"
        [[ -f "$MANIFEST_PATH" ]] || cmd_init
        run_py "record-component" "$@"
        ;;
    record-file)
        shift
        (( $# >= 2 )) || error "Usage: manifest.sh record-file <id> <path...>"
        [[ -f "$MANIFEST_PATH" ]] || exit 0
        run_py "record-file" "$@"
        ;;
    remove-component)
        shift
        [[ -n "${1:-}" ]] || error "Usage: manifest.sh remove-component <id>"
        run_py "remove-component" "$1"
        ;;
    record-package)
        shift
        [[ -n "${1:-}" ]] || error "Usage: manifest.sh record-package <pkg> <status> <component>"
        [[ -f "$MANIFEST_PATH" ]] || cmd_init
        run_py "record-package" "$1" "${2:-preexisting}" "${3:-core}"
        ;;
    remove-package)
        shift
        [[ -n "${1:-}" ]] && run_py "remove-package" "$1"
        ;;
    record-backup)
        shift
        [[ -n "${1:-}" ]] || exit 0
        [[ -f "$MANIFEST_PATH" ]] || cmd_init
        run_py "record-backup" "$1" "${2:-manual}"
        ;;
    record-update)
        shift
        [[ -f "$MANIFEST_PATH" ]] || cmd_init
        run_py "record-update" "${1:-}" "${2:-}" "${3:-}"
        ;;
    mark-migration)
        shift
        [[ -n "${1:-}" ]] || exit 0
        [[ -f "$MANIFEST_PATH" ]] || cmd_init
        run_py "mark-migration" "$1"
        ;;
    version|mode|components|known-components|pkg-status|owned-packages|has-migration|summary)
        run_py "query" "$@"
        ;;
    *)
        error "Unknown manifest command: ${1:-}"
        ;;
esac
