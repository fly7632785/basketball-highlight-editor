#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FLUTTER="${FLUTTER_BIN:-$ROOT/.tooling/flutter/bin/flutter}"
RUNTIME_OUT="${BHE_RUNTIME_OUT:-$ROOT/dist/macos-runtime}"
APP_DIR="$ROOT/apps/desktop/build/macos/Build/Products/Release"
APP_NAME="${BHE_APP_NAME:-BHE}"
APP="$APP_DIR/$APP_NAME.app"
BUILD_NAME="${BHE_BUILD_NAME:-}"
BUILD_NUMBER="${BHE_BUILD_NUMBER:-}"
ARCH="${BHE_ARCH:-$(uname -m)}"
DMG_OUT="${BHE_DMG_OUT:-}"

if [[ ! -x "$FLUTTER" ]]; then
  echo "Flutter SDK not found: $FLUTTER" >&2
  exit 2
fi

if [[ "${BHE_SKIP_RUNTIME_PREPARE:-0}" != "1" ]]; then
  "$ROOT/scripts/prepare_macos_runtime.sh" "$RUNTIME_OUT"
fi
(
  cd "$ROOT/apps/desktop"
  build_args=(build macos --release)
  if [[ -n "$BUILD_NAME" ]]; then
    # The updater accepts numeric versions plus build metadata. Keep platform
    # hotfix tags traceable without making future version comparisons fail.
    app_version="${BUILD_NAME/-macos./+macos.}"
    build_args+=(--build-name "$BUILD_NAME" --dart-define "BHE_VERSION=$app_version")
  fi
  if [[ -n "$BUILD_NUMBER" ]]; then
    build_args+=(--build-number "$BUILD_NUMBER")
  fi
  "$FLUTTER" "${build_args[@]}"
)

APP_RUNTIME="$APP/Contents/Resources/runtime"
rm -rf "$APP_RUNTIME"
mkdir -p "$APP_RUNTIME"
cp -R "$RUNTIME_OUT"/. "$APP_RUNTIME/"
# A cached runtime can predate shooter support. Validate the copied app before signing.
if [[ ! -f "$APP_RUNTIME/engine/python/basketball_engine/adapters/shooter_grouping.py" ]]; then
  echo "Shooter adapter missing; rebuild the desktop runtime without BHE_SKIP_RUNTIME_PREPARE." >&2
  exit 2
fi
"$APP_RUNTIME/python/bin/python3" "$ROOT/scripts/prepare_shooter_models.py" \
  --verify-only --output "$APP_RUNTIME/models/shooter"

"$RUNTIME_OUT/python/bin/python3" "$APP_RUNTIME/scripts/check_runtime.py" \
  --root "$APP_RUNTIME" \
  --python "$APP_RUNTIME/python/bin/python3" \
  --ffmpeg "$APP_RUNTIME/bin/ffmpeg" \
  --ffprobe "$APP_RUNTIME/bin/ffprobe" \
  --model "$APP_RUNTIME/models/bball_model.pt"

if [[ -n "${BHE_CODESIGN_IDENTITY:-}" ]]; then
  codesign --deep --force --options runtime \
    --sign "$BHE_CODESIGN_IDENTITY" "$APP"
else
  # Re-sign ad hoc after embedding the runtime so Flutter's original seal is
  # not invalidated by the copied Engine/Python/model/FFmpeg files. Do not
  # enable hardened runtime for an ad-hoc build: macOS rejects the embedded
  # media_kit frameworks without a real Developer ID Team ID.
  codesign --deep --force --sign - "$APP"
  echo "Warning: app uses an ad-hoc signature; this package is for local/testing use and is not notarized." >&2
fi

echo "Built macOS app: $APP"

write_sha256() {
  local artifact="$1"
  local artifact_dir
  local artifact_name
  artifact_dir="$(dirname "$artifact")"
  artifact_name="$(basename "$artifact")"
  (
    cd "$artifact_dir"
    shasum -a 256 "$artifact_name"
  ) | tee "${artifact}.sha256"
}

if [[ "${BHE_SKIP_PACKAGE:-0}" != "1" ]]; then
  package_version="${BUILD_NAME:-local}"
  package_kind="adhoc"
  if [[ -n "${BHE_CODESIGN_IDENTITY:-}" ]]; then
    package_kind="signed"
  fi
  if [[ "${BHE_SKIP_DMG:-0}" != "1" ]]; then
    if [[ -z "$DMG_OUT" ]]; then
      DMG_OUT="$ROOT/dist/BHE-macos-${ARCH}-v${package_version}-${package_kind}.dmg"
    fi
    dmg_staging="$(mktemp -d "${TMPDIR:-/tmp}/bhe-dmg.XXXXXX")"
    trap 'rm -rf "$dmg_staging"' EXIT
    ditto "$APP" "$dmg_staging/$APP_NAME.app"
    cp "$ROOT/scripts/macos_dmg/BHE-首次打开修复.command" "$dmg_staging/"
    cp "$ROOT/scripts/macos_dmg/BHE-使用说明.html" "$dmg_staging/"
    chmod +x "$dmg_staging/BHE-首次打开修复.command"
    # Ad Hoc 签名修复脚本：Gatekeeper 仍会提示"无法验证"，但可避免部分
    # macOS 配置直接判定脚本"已损坏"，并让"右键 → 打开"路径保持可用。
    codesign --sign - "$dmg_staging/BHE-首次打开修复.command" >/dev/null 2>&1 || true
    ln -s /Applications "$dmg_staging/Applications"
    rm -f "$DMG_OUT"
    bash "$ROOT/scripts/create_macos_dmg.sh" "$dmg_staging" "$DMG_OUT"
    write_sha256 "$DMG_OUT"
    echo "Packaged macOS installer: $DMG_OUT"
  fi
fi
