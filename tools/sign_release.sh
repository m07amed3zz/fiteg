#!/usr/bin/env bash
# Sign a CI-built APK with the FitEG release key.
#
# Why this exists: the build workflow signs with the Android debug key whenever
# android/key.properties is absent, and a debug certificate is generated on the
# build machine, so the certificate changes from build to build. Google's
# Android OAuth client matches the app by package name plus the signing
# certificate's SHA-1, so a moving certificate means sign-in works on one build
# and fails on the next.
#
# The keystore and its password are kept outside the repository:
#   FITEG_KEYSTORE            default /workspace/fiteg-keys/release.jks
#   FITEG_KEYSTORE_PASS_FILE  default /workspace/fiteg-keys/storepass.txt
#   FITEG_KEY_ALIAS           default fiteg
#   APKSIGNER                 path to apksigner from Android build-tools
#
# The certificate's SHA-1 is registered in Google Cloud project fiteg-app as the
# client "FitEG Android (release 2)". Register a new one there before shipping a
# build signed with a different key, or Google sign-in fails with a bare error.
set -euo pipefail

APK=${1:?usage: sign_release.sh <apk> [out.apk]}
OUT=${2:-${APK%.apk}-signed.apk}
KS=${FITEG_KEYSTORE:-/workspace/fiteg-keys/release.jks}
PWF=${FITEG_KEYSTORE_PASS_FILE:-/workspace/fiteg-keys/storepass.txt}
ALIAS=${FITEG_KEY_ALIAS:-fiteg}
SIGNER=${APKSIGNER:-/workspace/android-build-tools/android-14/apksigner}

[ -f "$APK" ] || { echo "no such apk: $APK" >&2; exit 1; }
[ -f "$KS" ] || { echo "no keystore at $KS" >&2; exit 1; }
[ -f "$PWF" ] || { echo "no password file at $PWF" >&2; exit 1; }
[ -x "$SIGNER" ] || { echo "no apksigner at $SIGNER" >&2; exit 1; }

"$SIGNER" sign \
  --ks "$KS" \
  --ks-key-alias "$ALIAS" \
  --ks-pass "file:$PWF" \
  --out "$OUT" \
  "$APK"

# The fingerprint is the whole point: print it so the build record shows which
# certificate this APK carries.
"$SIGNER" verify --print-certs "$OUT" | grep -i 'SHA-1 digest' || true
sha256sum "$OUT"
