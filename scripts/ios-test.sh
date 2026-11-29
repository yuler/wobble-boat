#!/usr/bin/env bash
# Run WobbleBoatCore SwiftPM unit tests and build iOS + watchOS targets for Simulator.
# Requires macOS with Xcode; generates the Xcode project first.

set -euo pipefail

source "$(dirname "$0")/lib.sh"

echo "=== Running WobbleBoatCore SwiftPM tests ==="
(cd "$ROOT/ios/Packages/WobbleBoatCore" && swift test)

echo "=== Generating Xcode project (version: ${WOBBLE_BOAT_VERSION:-auto}) ==="
generate_xcode_project

echo "=== Building $IOS_SCHEME for iOS Simulator ==="
xcodebuild \
  -project "$IOS_PROJECT" \
  -scheme "$IOS_SCHEME" \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  COMPILER_INDEX_STORE_ENABLE=NO \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  build

echo "=== Building $WATCH_SCHEME for watchOS Simulator ==="
xcodebuild \
  -project "$IOS_PROJECT" \
  -scheme "$WATCH_SCHEME" \
  -configuration Debug \
  -destination 'generic/platform=watchOS Simulator' \
  COMPILER_INDEX_STORE_ENABLE=NO \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  build
