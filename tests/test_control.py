#!/usr/bin/env python3
"""Verify Full and Lite control files stay compatible with rootful and rootless builds."""

import os
import re
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHARED_H = os.path.join(REPO_ROOT, "WAImmortal", "WAImmortalShared.h")
CONTROLS = {
    "com.turkbro.waimmortal": {
        "path": os.path.join(REPO_ROOT, "WAImmortal", "control"),
        "peer": "com.turkbro.waimmortal.lite",
    },
    "com.turkbro.waimmortal.lite": {
        "path": os.path.join(REPO_ROOT, "WAImmortal_Lite", "control"),
        "peer": "com.turkbro.waimmortal",
    },
}


def parse_control(path: str) -> dict:
    fields = {}
    with open(path, "r", encoding="utf-8") as f:
        for line in f:
            line = line.rstrip("\r\n")
            if not line or ":" not in line:
                continue
            k, v = line.split(":", 1)
            fields[k.strip()] = v.strip()
    return fields


def read_shared_version() -> str:
    with open(SHARED_H, "r", encoding="utf-8") as f:
        m = re.search(r'^#define\s+WAIMMORTAL_VERSION\s+"([^"]+)"', f.read(), re.M)
    if not m:
        raise AssertionError("Could not find WAIMMORTAL_VERSION in WAImmortalShared.h")
    return m.group(1)


def main() -> int:
    expected_version = read_shared_version()
    errors = []

    for pkg, meta in CONTROLS.items():
        path = meta["path"]
        fields = parse_control(path)
        label = os.path.relpath(path, REPO_ROOT)

        if fields.get("Package") != pkg:
            errors.append(f"{label}: expected Package {pkg}, got {fields.get('Package')!r}")
        if fields.get("Version") != expected_version:
            errors.append(f"{label}: Version {fields.get('Version')!r} != WAIMMORTAL_VERSION {expected_version!r}")
        # Keep source Architecture as iphoneos-arm so ROOTFUL=1 builds iphoneos-arm directly
        # while Theos's rootless scheme rewrites it to iphoneos-arm64 automatically.
        if fields.get("Architecture") != "iphoneos-arm":
            errors.append(f"{label}: expected Architecture 'iphoneos-arm', got {fields.get('Architecture')!r}")

        depends = [d.strip() for d in fields.get("Depends", "").split(",") if d.strip()]
        if "mobilesubstrate" not in depends:
            errors.append(f"{label}: Depends must include 'mobilesubstrate' (got {fields.get('Depends')!r})")
        if any("ellekit" in d.lower() for d in depends):
            errors.append(f"{label}: Depends must not require 'ellekit' directly (breaks rootful iOS 14)")

        if fields.get("Conflicts") != meta["peer"]:
            errors.append(f"{label}: expected Conflicts {meta['peer']}, got {fields.get('Conflicts')!r}")
        if fields.get("Replaces") != meta["peer"]:
            errors.append(f"{label}: expected Replaces {meta['peer']}, got {fields.get('Replaces')!r}")

    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 1

    print(f"PASS control packaging checks ({len(CONTROLS)} packages, version {expected_version})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
