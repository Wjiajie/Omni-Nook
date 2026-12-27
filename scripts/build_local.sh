#!/usr/bin/env bash
set -euo pipefail

# Omni-Nook 本地一键测试与 Android / iOS 双端打包脚本
# 优先复用外置硬盘 (/Volumes/ext/dev) 工具链与缓存，保护内置硬盘空间。

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
APP_DIR="${ROOT_DIR}/app"
DIST_DIR="${ROOT_DIR}/dist"

# 自动加载外置盘工具链路径（若存在）
[[ -d "/Volumes/ext/dev/flutter" ]] && export FLUTTER_ROOT="/Volumes/ext/dev/flutter"
[[ -d "/Volumes/ext/dev/pub-cache" ]] && export PUB_CACHE="/Volumes/ext/dev/pub-cache"
if [[ -d "/Volumes/ext/dev/jdks/temurin-21/Contents/Home" ]]; then
  export JAVA_HOME="/Volumes/ext/dev/jdks/temurin-21/Contents/Home"
elif [[ -d "/Volumes/ext/dev/jdks/temurin-17/Contents/Home" ]]; then
  export JAVA_HOME="/Volumes/ext/dev/jdks/temurin-17/Contents/Home"
fi
[[ -d "/Volumes/ext/dev/android-sdk" ]] && export ANDROID_HOME="/Volumes/ext/dev/android-sdk"
[[ -n "${ANDROID_HOME:-}" ]] && export ANDROID_SDK_ROOT="${ANDROID_HOME}"
[[ -d "/Volumes/ext/dev/android-user" ]] && export ANDROID_USER_HOME="/Volumes/ext/dev/android-user"
[[ -d "/Volumes/ext/dev/gradle" ]] && export GRADLE_USER_HOME="/Volumes/ext/dev/gradle"
[[ -d "/Volumes/ext/dev/cache/cocoapods" ]] && export CP_HOME_DIR="/Volumes/ext/dev/cache/cocoapods"

export PATH="${FLUTTER_ROOT:-/Volumes/ext/dev/flutter}/bin:${PUB_CACHE:-/Volumes/ext/dev/pub-cache}/bin:${JAVA_HOME:-}/bin:${ANDROID_HOME:-}/platform-tools:${ANDROID_HOME:-}/cmdline-tools/latest/bin:/opt/homebrew/bin:${PATH}"

BUILD_ANDROID=true
BUILD_IOS=true
RUN_TESTS=true

for arg in "$@"; do
  case "$arg" in
    --android-only)
      BUILD_ANDROID=true
      BUILD_IOS=false
      ;;
    --ios-only)
      BUILD_ANDROID=false
      BUILD_IOS=true
      ;;
    --skip-tests)
      RUN_TESTS=false
      ;;
    *)
      echo "用法: $0 [--android-only | --ios-only | --skip-tests]"
      exit 1
      ;;
  esac
done

echo "==> [1/4] 工具链检查"
flutter --version
mkdir -p "${DIST_DIR}"

cd "${APP_DIR}"

echo "==> [2/4] 依赖拉取与代码质量验证"
flutter pub get
if [[ "${RUN_TESTS}" == "true" ]]; then
  dart format --output=none --set-exit-if-changed lib test
  flutter analyze
  flutter test --reporter expanded
fi

if [[ "${BUILD_ANDROID}" == "true" ]]; then
  echo "==> [3/4] 构建 Android Release APK & AAB"
  mkdir -p "${DIST_DIR}/android"
  flutter build apk --release
  flutter build appbundle --release
  cp -f "${APP_DIR}/build/app/outputs/flutter-apk/app-release.apk" "${DIST_DIR}/android/Omni-Nook-android-release.apk"
  cp -f "${APP_DIR}/build/app/outputs/bundle/release/app-release.aab" "${DIST_DIR}/android/Omni-Nook-android-release.aab"
  ls -lh "${DIST_DIR}/android/"
fi

if [[ "${BUILD_IOS}" == "true" ]]; then
  echo "==> [4/4] 构建 iOS Release 无签名 IPA"
  if ! xcodebuild -version >/dev/null 2>&1; then
    echo "⚠️  未检测到完整 Xcode.app（当前 xcode-select 仅指向 CommandLineTools）。"
    echo "   请先安装 Xcode（例如终端执行: mas install 497799835 或在 App Store 安装 Xcode），"
    echo "   然后运行: sudo xcode-select -s /Applications/Xcode.app/Contents/Developer && sudo xcodebuild -license accept"
    echo "   完成后重新执行: ./scripts/build_local.sh --ios-only"
    exit 2
  fi
  mkdir -p "${DIST_DIR}/ios"
  flutter build ios --release --no-codesign
  rm -rf "${DIST_DIR}/ios/Payload" "${DIST_DIR}/ios/Omni-Nook-ios-unsigned.ipa"
  mkdir -p "${DIST_DIR}/ios/Payload"
  cp -R "${APP_DIR}/build/ios/iphoneos/Runner.app" "${DIST_DIR}/ios/Payload/Runner.app"
  (cd "${DIST_DIR}/ios" && zip -qry "Omni-Nook-ios-unsigned.ipa" Payload && rm -rf Payload)
  ls -lh "${DIST_DIR}/ios/Omni-Nook-ios-unsigned.ipa"
fi

echo "✅ 构建流程执行完毕！产物目录: ${DIST_DIR}"
