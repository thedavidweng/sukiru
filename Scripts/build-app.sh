#!/usr/bin/env bash
# Generate the Xcode project from project.yml and build a Debug Sukiru.app.
# Prints the path to the built .app on the last line (APP_PATH=<path>).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$REPO_ROOT"

# .build is gitignored, so the generated project and DerivedData never pollute
# the working tree. run-app.sh reads the same DERIVED_DATA location.
DERIVED_DATA="${DERIVED_DATA:-$REPO_ROOT/.build/xcode}"
CAS_PATH="${COMPILATION_CACHE_CAS_PATH:-$HOME/Library/Caches/Xcode/CompilationCache.noindex}"
PREFIX_MAPPINGS="$REPO_ROOT=/^worktree"
case "$DERIVED_DATA" in
  "$REPO_ROOT"/*) ;;
  *) PREFIX_MAPPINGS="$PREFIX_MAPPINGS $DERIVED_DATA=/^dd" ;;
esac

xcodegen generate

xcodebuild \
  -scheme Sukiru \
  -configuration Debug \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath "$DERIVED_DATA" \
  COMPILATION_CACHE_ENABLE_CACHING=YES \
  COMPILATION_CACHE_CAS_PATH="$CAS_PATH" \
  SWIFT_ENABLE_PREFIX_MAPPING=YES \
  SWIFT_ENABLE_PROJECT_PREFIX_MAPPING=YES \
  CLANG_ENABLE_PREFIX_MAPPING=YES \
  CLANG_ENABLE_PROJECT_PREFIX_MAPPING=YES \
  SWIFT_OTHER_PREFIX_MAPPINGS="$PREFIX_MAPPINGS" \
  CLANG_OTHER_PREFIX_MAPPINGS="$PREFIX_MAPPINGS" \
  SWIFT_PACKAGE_NAME=Sukiru \
  build

APP_PATH="$DERIVED_DATA/Build/Products/Debug/Sukiru.app"
if [ ! -d "$APP_PATH" ]; then
  echo "error: build reported success but $APP_PATH is missing" >&2
  exit 1
fi

swift build --product sukiru
cli_bin_dir="$(swift build --show-bin-path)"
# Contents/MacOS would collide with the app executable "Sukiru" on a
# case-insensitive volume, so the CLI ships as a helper tool.
mkdir -p "$APP_PATH/Contents/Helpers"
cp "$cli_bin_dir/sukiru" "$APP_PATH/Contents/Helpers/sukiru"
codesign --force --sign - "$APP_PATH/Contents/Helpers/sukiru"
codesign --force --sign - "$APP_PATH"
echo "APP_PATH=$APP_PATH"
