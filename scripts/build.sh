#!/usr/bin/env bash
#
# Deterministic command-line build for KeyWipe.
#
# Removes the drift between CLI and the open Xcode session:
#   1. Signing is disabled entirely (a plain build needs none).
#   2. Isolated DerivedData (./.build-cli) -> never fights the Xcode session.
#
# Usage:
#   scripts/build.sh build   # build the app
#   scripts/build.sh clean   # remove the isolated DerivedData
#   scripts/build.sh which   # print the resolved paths
#
set -euo pipefail

PROJECT="KeyWipe.xcodeproj"
SCHEME="KeyWipe"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DERIVED="$ROOT/.build-cli/DerivedData"
LOG_DIR="$ROOT/.build-cli/logs"

COMMON_ARGS=(
  -project "$PROJECT"
  -scheme "$SCHEME"
  -derivedDataPath "$DERIVED"
  -destination "platform=macOS"
  CODE_SIGNING_ALLOWED=NO
  CODE_SIGNING_REQUIRED=NO
  CODE_SIGN_IDENTITY=""
  CODE_SIGN_STYLE=Manual
)

run_xcodebuild() {
  local label="$1"; shift
  mkdir -p "$LOG_DIR"
  local log="$LOG_DIR/$label.log"

  local start=$SECONDS
  set +e
  xcodebuild "$@" > "$log" 2>&1
  local rc=$?
  set -e
  local elapsed=$((SECONDS - start))

  grep -iE "(error:|BUILD FAILED)" "$log" | sed 's/^/  /' || true

  echo "------------------------------------------------------------"
  if [ "$rc" -eq 0 ]; then
    echo "RESULT  ok"
  else
    printf "RESULT  FAIL  (exit %s)\n" "$rc"
  fi
  printf "TIME    %dm%02ds wall\n" $((elapsed / 60)) $((elapsed % 60))
  echo "log     $log"
  return $rc
}

cmd="${1:-build}"
case "$cmd" in
  build)
    echo ">> build $SCHEME for macOS"
    run_xcodebuild build "${COMMON_ARGS[@]}" build
    ;;
  clean)
    rm -rf "$ROOT/.build-cli"
    echo "removed .build-cli"
    ;;
  which)
    echo "project: $ROOT/$PROJECT"
    echo "derived: $DERIVED"
    ;;
  *)
    echo "usage: scripts/build.sh {build|clean|which}" >&2
    exit 2
    ;;
esac
