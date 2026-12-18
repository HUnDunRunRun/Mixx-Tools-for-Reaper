#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d /tmp/reaperprep-runtime-checks.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

# The command-line toolchain has no XCTest. Compile the app model with a small
# CLI runner to exercise group add/delete/rename, REAPER Mix detection,
# automatic re-tagging and persistence.
swiftc -O \
  "$ROOT/Sources/ReaperPrepApp/Models.swift" \
  "$ROOT/Sources/ReaperPrepApp/AudioOutputDevices.swift" \
  "$ROOT/Sources/ReaperPrepApp/SessionModel.swift" \
  "$ROOT/Sources/ReaperPrepApp/AppUIState.swift" \
  "$ROOT/Sources/ReaperPrepApp/SendFaderMath.swift" \
  "$ROOT/Sources/ReaperPrepApp/HelpSearch.swift" \
  "$ROOT/Sources/ReaperPrepApp/TooltipPolicy.swift" \
  "$ROOT/Sources/ReaperPrepApp/StatusMenuContent.swift" \
  "$ROOT/scripts/model-runtime-checks/main.swift" \
  -o "$TMP/model-runtime-checks"
REAPERPREP_APP_SUPPORT_DIR="$TMP/appsupport" REAPERPREP_DISABLE_RECOVERY=0 "$TMP/model-runtime-checks"
