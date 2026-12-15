#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d /tmp/reaperprep-checks.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

# The installed toolchain has no XCTest, so the pure model logic is checked by
# compiling Models.swift together with a small assertion runner.
swiftc -O "$ROOT/Sources/ReaperPrepApp/Models.swift" "$ROOT/scripts/model-checks/main.swift" -o "$TMP/model-checks"
"$TMP/model-checks"
