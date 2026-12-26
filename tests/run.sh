#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_RUNTIME=0
IPA_PATH=""

while [ "$#" -gt 0 ]; do
    case "$1" in
        --build-runtime-checks)
            BUILD_RUNTIME=1
            ;;
        -h|--help)
            echo "Usage: ./tests/run.sh [--build-runtime-checks] [/path/to/WhatsApp_base.ipa]"
            exit 0
            ;;
        *)
            IPA_PATH="$1"
            ;;
    esac
    shift
done

echo "=== 1. test_sysctl.py ==="
python3 "$SCRIPT_DIR/test_sysctl.py"

echo "=== 2. test_settings.py ==="
python3 "$SCRIPT_DIR/test_settings.py"

echo "=== 3. test_control.py ==="
python3 "$SCRIPT_DIR/test_control.py"

echo "=== 4. test_locales.py ==="
if [ -n "$IPA_PATH" ]; then
    python3 "$SCRIPT_DIR/test_locales.py" "$IPA_PATH"
else
    python3 "$SCRIPT_DIR/test_locales.py"
fi

if [ -n "$IPA_PATH" ]; then
    echo "=== 5. check_hooks.py ($IPA_PATH) ==="
    python3 "$SCRIPT_DIR/check_hooks.py" "$IPA_PATH"
fi

if [ "$BUILD_RUNTIME" -eq 1 ]; then
    echo "=== 6. Build runtime_checks (arm64) ==="
    THEOS_DIR="${THEOS:-$HOME/theos}"
    TOOLCHAIN="$THEOS_DIR/toolchain/linux/iphone/bin"
    if [ ! -d "$TOOLCHAIN" ]; then
        TOOLCHAIN="$(dirname "$(ls "$THEOS_DIR"/toolchain/*/iphone/bin/clang 2>/dev/null | head -n 1)")"
    fi
    SDK="${THEOS_SDK:-$(ls -d "$THEOS_DIR"/sdks/iPhoneOS*.sdk | sort -V | tail -n 1)}"
    OUT="$SCRIPT_DIR/waimmortal_runtime_checks"
    "$TOOLCHAIN/clang" -target arm64-apple-ios15.0 -isysroot "$SDK" -fobjc-arc -O2 -Wall -Wno-deprecated-declarations \
        -framework Foundation -framework UIKit -framework LocalAuthentication -framework Photos -framework CoreData -framework CoreGraphics \
        "$SCRIPT_DIR/runtime_checks.m" -o "$OUT"
    ldid -S "$OUT"
    echo "Built $OUT"
    echo "Run on device with: HOME=\$DIR CFFIXED_USER_HOME=\$DIR TMPDIR=\$DIR/tmp $OUT <WAImmortal.dylib|WAImmortalLite.dylib> \$DIR <on|off|corrupt|locked>"
fi

echo "=== DONE ($REPO_ROOT) ==="
