#!/usr/bin/env bash
# Baseline manifest schema migration (schema v1).
set -Eeuo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
"$SCRIPT_DIR/scripts/manifest.sh" init >/dev/null
