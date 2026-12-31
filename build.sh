#!/usr/bin/env bash
# One-line release build for FitEG, for a machine with ~4 GB of RAM or more.
#
#   ./build.sh              # arm64 release APK, split per ABI
#   ./build.sh --debug      # a test build that also installs on a locked phone
#
# The build refuses to leave a testOnly manifest behind: that flag makes Android
# reject the package as «الحزمة غير صالحة» when it is installed by hand.
set -euo pipefail
cd "$(dirname "$0")"

MODE=release
[[ "${1:-}" == "--debug" ]] && MODE=debug

flutter pub get
flutter analyze --no-fatal-infos || true

if [[ "$MODE" == "debug" ]]; then
  flutter build apk --debug --target-platform android-arm64
  APK=$(ls -t build/app/outputs/flutter-apk/*.apk | head -1)
else
  flutter build apk --release --target-platform android-arm64 --split-per-abi
  APK=$(ls -t build/app/outputs/flutter-apk/*arm64-v8a*.apk | head -1)
fi

echo "APK: $APK"
BT=$(ls -d "${ANDROID_SDK_ROOT:-$ANDROID_HOME}"/build-tools/* | tail -1)
if "$BT/aapt2" dump xmltree --file AndroidManifest.xml "$APK" | grep -qi testOnly; then
  echo "REFUSING: the APK carries android:testOnly" >&2
  exit 1
fi
sha256sum "$APK"
ls -la "$APK"
