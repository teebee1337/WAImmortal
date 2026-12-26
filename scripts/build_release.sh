#!/bin/bash
# Build and verify all WAImmortal Full & Lite release packages (.debs + TrollStore dylibs).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
THEOS_DIR="${THEOS:-$HOME/theos}"
export THEOS="$THEOS_DIR"

TOOLCHAIN="$THEOS_DIR/toolchain/linux/iphone/bin"
if [ ! -d "$TOOLCHAIN" ]; then
    TOOLCHAIN="$(dirname "$(ls "$THEOS_DIR"/toolchain/*/iphone/bin/clang 2>/dev/null | head -n 1)")"
fi
OTOOL="$TOOLCHAIN/otool"
LIPO="$TOOLCHAIN/lipo"

VERSION="$(sed -n 's/^#define WAIMMORTAL_VERSION "\([^"]*\)".*/\1/p' "$REPO_ROOT/WAImmortal/WAImmortalShared.h" | tr -d '\r')"
if [ -z "$VERSION" ]; then
    echo "ERROR: could not read WAIMMORTAL_VERSION from WAImmortal/WAImmortalShared.h" >&2
    exit 1
fi

OUT_DIR="$REPO_ROOT/packages/v$VERSION"
STAGE_IPA_DIR=""
SKIP_TESTS=0
CHECK_IPAS=()

while [ "$#" -gt 0 ]; do
    case "$1" in
        --out)
            OUT_DIR="$2"
            shift 2
            ;;
        --stage-ipa-inputs)
            STAGE_IPA_DIR="$2"
            shift 2
            ;;
        --ipa)
            CHECK_IPAS+=("$2")
            shift 2
            ;;
        --skip-tests)
            SKIP_TESTS=1
            shift
            ;;
        -h|--help)
            echo "Usage: ./scripts/build_release.sh [--out DIR] [--stage-ipa-inputs DIR] [--ipa PATH]... [--skip-tests]"
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            exit 1
            ;;
    esac
done

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

if [ "$SKIP_TESTS" -eq 0 ]; then
    echo "=== 1. Host checks ==="
    if [ "${#CHECK_IPAS[@]}" -eq 0 ] && [ -n "${WA_CHECK_IPAS:-}" ]; then
        IFS=':' read -r -a CHECK_IPAS <<< "$WA_CHECK_IPAS"
    fi
    if [ "${#CHECK_IPAS[@]}" -eq 0 ] && [ -d "$REPO_ROOT/../WAImmortal-local" ]; then
        while IFS= read -r -d '' found_ipa; do
            CHECK_IPAS+=("$found_ipa")
        done < <(find "$REPO_ROOT/../WAImmortal-local" -maxdepth 1 -type f -name '*_base.ipa' -print0 | sort -z)
    fi
    if [ "${#CHECK_IPAS[@]}" -gt 0 ]; then
        bash "$REPO_ROOT/tests/run.sh" "${CHECK_IPAS[0]}"
        for ((i = 1; i < ${#CHECK_IPAS[@]}; i++)); do
            echo "=== 1b. check_hooks.py (${CHECK_IPAS[$i]}) ==="
            python3 "$REPO_ROOT/tests/check_hooks.py" "${CHECK_IPAS[$i]}"
        done
    else
        echo "WARNING: no base IPA found (pass --ipa PATH or set WA_CHECK_IPAS); skipping check_hooks.py" >&2
        bash "$REPO_ROOT/tests/run.sh"
    fi
fi

echo "=== 2. Preparing clean build copy (v$VERSION) ==="
cp -r "$REPO_ROOT/WAImmortal" "$TMP_DIR/WAImmortal"
cp -r "$REPO_ROOT/WAImmortal_Lite" "$TMP_DIR/WAImmortal_Lite"
rm -rf "$TMP_DIR/WAImmortal/.theos" "$TMP_DIR/WAImmortal/packages" "$TMP_DIR/WAImmortal/build" \
       "$TMP_DIR/WAImmortal_Lite/.theos" "$TMP_DIR/WAImmortal_Lite/packages" "$TMP_DIR/WAImmortal_Lite/build"
find "$TMP_DIR" -maxdepth 3 -type f \( -name '*.h' -o -name '*.m' -o -name '*.x' -o -name '*.sh' -o -name 'Makefile' -o -name 'control' -o -name '*.plist' \) -exec sed -i 's/\r$//' {} +
chmod +x "$TMP_DIR/WAImmortal/build_standalone.sh" "$TMP_DIR/WAImmortal_Lite/build_standalone.sh"

STAGE_OUT="$TMP_DIR/stage_out"
STAGE_IPA="$TMP_DIR/stage_ipa"
mkdir -p "$STAGE_OUT" "$STAGE_IPA"

echo "=== 3. Building 4 .deb packages ==="
(cd "$TMP_DIR/WAImmortal" && make clean && make package FINALPACKAGE=1)
(cd "$TMP_DIR/WAImmortal" && make clean && make package FINALPACKAGE=1 ROOTFUL=1)
(cd "$TMP_DIR/WAImmortal_Lite" && make clean && make package FINALPACKAGE=1)
(cd "$TMP_DIR/WAImmortal_Lite" && make clean && make package FINALPACKAGE=1 ROOTFUL=1)

FULL_RL="$TMP_DIR/WAImmortal/packages/com.turkbro.waimmortal_${VERSION}_iphoneos-arm64.deb"
FULL_RF="$TMP_DIR/WAImmortal/packages/com.turkbro.waimmortal_${VERSION}_iphoneos-arm.deb"
LITE_RL="$TMP_DIR/WAImmortal_Lite/packages/com.turkbro.waimmortal.lite_${VERSION}_iphoneos-arm64.deb"
LITE_RF="$TMP_DIR/WAImmortal_Lite/packages/com.turkbro.waimmortal.lite_${VERSION}_iphoneos-arm.deb"

for f in "$FULL_RL" "$FULL_RF" "$LITE_RL" "$LITE_RF"; do
    test -f "$f"
    cp -f "$f" "$STAGE_OUT/"
done

echo "=== 4. Building standalone TrollStore dylibs ==="
(cd "$TMP_DIR/WAImmortal" && ./build_standalone.sh)
(cd "$TMP_DIR/WAImmortal_Lite" && ./build_standalone.sh)

cp -f "$TMP_DIR/WAImmortal/build/WAImmortal.dylib" "$STAGE_OUT/WAImmortal_TrollStore.dylib"
cp -f "$TMP_DIR/WAImmortal_Lite/build/WAImmortalLite.dylib" "$STAGE_OUT/WAImmortalLite_TrollStore.dylib"
cp -f "$TMP_DIR/WAImmortal/build/WAImmortal_arm64.dylib" "$STAGE_IPA/WAImmortal_arm64.dylib"
cp -f "$TMP_DIR/WAImmortal_Lite/build/WAImmortalLite_arm64.dylib" "$STAGE_IPA/WAImmortalLite_arm64.dylib"

# Exact slice match: a plain substring check would accept an arm64e-only binary as arm64.
has_arch() {
    printf '%s\n' "$1" | tr ' ' '\n' | grep -qx "$2"
}

require_fat_arm64_arm64e() {
    local archs
    archs="$("$LIPO" -archs "$1" 2>/dev/null || true)"
    if [ -z "$archs" ]; then
        archs="$("$LIPO" -info "$1" | sed -n 's/^Architectures in the fat file: .* are: //p')"
    fi
    if has_arch "$archs" arm64 && has_arch "$archs" arm64e; then
        return 0
    fi
    echo "  slices found in $1: ${archs:-none}" >&2
    return 1
}

verify_deb() {
    local deb="$1"
    local expected_pkg="$2"
    local expected_peer="$3"
    local expected_arch="$4"
    local expected_dylib="$5"
    local expected_scheme="$6" # rootless or rootful

    echo "Verifying $(basename "$deb")..."
    local info contents
    info="$(dpkg-deb -I "$deb")"
    contents="$(dpkg-deb -c "$deb")"

    echo "$info" | grep -q "^ Package: ${expected_pkg}$" || { echo "FAIL: Package mismatch in $deb" >&2; exit 1; }
    echo "$info" | grep -q "^ Version: ${VERSION}$" || { echo "FAIL: Version mismatch in $deb" >&2; exit 1; }
    echo "$info" | grep -q "^ Architecture: ${expected_arch}$" || { echo "FAIL: Architecture mismatch in $deb" >&2; exit 1; }
    echo "$info" | grep -q "^ Depends: .*mobilesubstrate" || { echo "FAIL: Depends missing mobilesubstrate in $deb" >&2; exit 1; }
    if echo "$info" | grep -qi "^ Depends: .*ellekit"; then
        echo "FAIL: Depends must not reference ellekit in $deb" >&2
        exit 1
    fi
    echo "$info" | grep -q "^ Conflicts: ${expected_peer}$" || { echo "FAIL: Conflicts mismatch in $deb" >&2; exit 1; }
    echo "$info" | grep -q "^ Replaces: ${expected_peer}$" || { echo "FAIL: Replaces mismatch in $deb" >&2; exit 1; }

    local prefix expected_minos
    if [ "$expected_scheme" = "rootless" ]; then
        prefix="var/jb/Library/MobileSubstrate/DynamicLibraries"
        expected_minos="15.0"
    else
        prefix="Library/MobileSubstrate/DynamicLibraries"
        expected_minos="14.0"
        if echo "$contents" | grep -q "var/jb"; then
            echo "FAIL: rootful package contains var/jb path: $deb" >&2
            exit 1
        fi
    fi

    echo "$contents" | grep -qE "(^|[[:space:]]|\./)${prefix}/${expected_dylib}\.dylib$" || { echo "FAIL: missing dylib path in $deb" >&2; exit 1; }
    echo "$contents" | grep -qE "(^|[[:space:]]|\./)${prefix}/${expected_dylib}\.plist$" || { echo "FAIL: missing plist path in $deb" >&2; exit 1; }

    local extract_dir="$TMP_DIR/verify_$(basename "$deb" .deb)"
    mkdir -p "$extract_dir"
    dpkg-deb -x "$deb" "$extract_dir"
    local dylib_path="$extract_dir/${prefix}/${expected_dylib}.dylib"
    test -f "$dylib_path"

    local otool_l otool_load
    require_fat_arm64_arm64e "$dylib_path" || { echo "FAIL: missing arm64/arm64e slices in $deb" >&2; exit 1; }

    otool_l="$("$OTOOL" -L "$dylib_path")"
    if [ "$expected_scheme" = "rootful" ]; then
        echo "$otool_l" | grep -q "/Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate" || { echo "FAIL: unexpected substrate linkage in rootful $deb" >&2; exit 1; }
        if echo "$otool_l" | grep -q "/var/jb"; then
            echo "FAIL: rootful dylib links /var/jb in $deb" >&2
            exit 1
        fi
    fi

    otool_load="$("$OTOOL" -l "$dylib_path")"
    echo "$otool_load" | grep -q "minos ${expected_minos}" || { echo "FAIL: expected minos ${expected_minos} in $deb" >&2; exit 1; }
}

verify_standalone() {
    local dylib="$1"
    local thin="$2"
    local expected_name="$3"

    echo "Verifying $(basename "$dylib")..."
    local otool_l thin_out
    require_fat_arm64_arm64e "$dylib" || { echo "FAIL: standalone dylib missing arm64/arm64e" >&2; exit 1; }

    otool_l="$("$OTOOL" -L "$dylib")"
    echo "$otool_l" | grep -q "@rpath/${expected_name}" || { echo "FAIL: wrong install_name in $dylib" >&2; exit 1; }
    if echo "$otool_l" | grep -qiE "CydiaSubstrate|/var/jb"; then
        echo "FAIL: standalone dylib must not link CydiaSubstrate or /var/jb ($dylib)" >&2
        exit 1
    fi

    thin_out="$("$LIPO" -info "$thin")"
    echo "$thin_out" | grep -qE "^Non-fat file:.*is architecture: arm64[[:space:]]*$" || { echo "FAIL: thin arm64 dylib check failed ($thin_out)" >&2; exit 1; }
}

promote_file() {
    local src="$1"
    local dst_dir="$2"
    local name
    name="$(basename "$src")"
    local tmp_dst="$dst_dir/.tmp_${name}.$$"
    cp -f "$src" "$tmp_dst"
    mv -f "$tmp_dst" "$dst_dir/$name"
}

echo "=== 5. Verifying all staged artifacts ==="
verify_deb "$STAGE_OUT/com.turkbro.waimmortal_${VERSION}_iphoneos-arm64.deb" "com.turkbro.waimmortal" "com.turkbro.waimmortal.lite" "iphoneos-arm64" "WAImmortal" "rootless"
verify_deb "$STAGE_OUT/com.turkbro.waimmortal_${VERSION}_iphoneos-arm.deb" "com.turkbro.waimmortal" "com.turkbro.waimmortal.lite" "iphoneos-arm" "WAImmortal" "rootful"
verify_deb "$STAGE_OUT/com.turkbro.waimmortal.lite_${VERSION}_iphoneos-arm64.deb" "com.turkbro.waimmortal.lite" "com.turkbro.waimmortal" "iphoneos-arm64" "WAImmortalLite" "rootless"
verify_deb "$STAGE_OUT/com.turkbro.waimmortal.lite_${VERSION}_iphoneos-arm.deb" "com.turkbro.waimmortal.lite" "com.turkbro.waimmortal" "iphoneos-arm" "WAImmortalLite" "rootful"
verify_standalone "$STAGE_OUT/WAImmortal_TrollStore.dylib" "$STAGE_IPA/WAImmortal_arm64.dylib" "WAImmortal.dylib"
verify_standalone "$STAGE_OUT/WAImmortalLite_TrollStore.dylib" "$STAGE_IPA/WAImmortalLite_arm64.dylib" "WAImmortalLite.dylib"

echo "=== 6. Promoting verified artifacts ==="
mkdir -p "$OUT_DIR"
for f in "$STAGE_OUT"/*.deb "$STAGE_OUT"/*.dylib; do
    promote_file "$f" "$OUT_DIR"
done

if [ -n "$STAGE_IPA_DIR" ]; then
    mkdir -p "$STAGE_IPA_DIR"
    promote_file "$STAGE_IPA/WAImmortal_arm64.dylib" "$STAGE_IPA_DIR"
    promote_file "$STAGE_IPA/WAImmortalLite_arm64.dylib" "$STAGE_IPA_DIR"
fi

echo "=== PASS: All 6 release artifacts verified in $OUT_DIR ==="
ls -lh "$OUT_DIR"
sha256sum "$OUT_DIR"/*.deb "$OUT_DIR"/*.dylib
