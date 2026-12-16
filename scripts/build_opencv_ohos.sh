#!/usr/bin/env bash
set -euo pipefail

# Backward-compatible entry point. The main script lives beside this wrapper.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec "$SCRIPT_DIR/build_opencv.sh" "$@"
