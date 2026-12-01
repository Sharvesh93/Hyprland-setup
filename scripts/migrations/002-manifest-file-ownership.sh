#!/usr/bin/env bash
# Migrate schema v1 manifests to file-level ownership tracking (schema v2).
set -Eeuo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
"$SCRIPT_DIR/scripts/manifest.sh" migrate-v2 >/dev/null
