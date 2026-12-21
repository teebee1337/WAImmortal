#!/usr/bin/env python3
"""Verify WAImmortalSettings descriptor keys and types match Settings.h."""

import os
import re
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SETTINGS_H = os.path.join(REPO_ROOT, "WAImmortal", "Settings.h")
SETTINGS_M = os.path.join(REPO_ROOT, "WAImmortal", "Settings.m")

# Non-descriptor rows rendered explicitly in Settings.m.
SPECIAL_ROWS = {
    2: {3},        # Archived Chats segmented cell
    4: {0, 1, 3},  # Status, Spoof Profile segmented cell, Reset to Defaults
}


def parse_properties(header_text: str) -> dict:
    props = {}
    m = re.search(r"@interface\s+WAImmortalSettings\b(.*?)@end", header_text, re.S)
    if not m:
        raise AssertionError("Could not find @interface WAImmortalSettings in Settings.h")
    for line in m.group(1).splitlines():
        pm = re.match(r"^\s*@property\s*\([^)]*\)\s*(BOOL|NSInteger)\s+([A-Za-z_][A-Za-z0-9_]*)\s*;", line)
        if pm:
            props[pm.group(2)] = pm.group(1)
    return props


def parse_descriptors(impl_text: str) -> list:
    m = re.search(r"kWAIPrefDescriptors\[\]\s*=\s*\{(.*?)\n\};", impl_text, re.S)
    if not m:
        raise AssertionError("Could not find kWAIPrefDescriptors in Settings.m")
    rows = []
    entry_re = re.compile(
        r'\{\s*"([^"]+)"\s*,\s*(WAIPrefKindBool|WAIPrefKindInteger)\s*,\s*(-?\d+)\s*,\s*(-?\d+)\s*,\s*(-?\d+)\s*,\s*(-?\d+)\s*,\s*(-?\d+)'
    )
    for em in entry_re.finditer(m.group(1)):
        key, kind, default_val, max_val, section, row, tag = em.groups()
        rows.append((key, kind, int(default_val), int(max_val), int(section), int(row), int(tag)))
    return rows


def main() -> int:
    with open(SETTINGS_H, "r", encoding="utf-8") as f:
        props = parse_properties(f.read())
    with open(SETTINGS_M, "r", encoding="utf-8") as f:
        descs = parse_descriptors(f.read())

    if not descs:
        print("ERROR: no descriptors parsed", file=sys.stderr)
        return 1

    errors = []
    seen_keys = set()
    seen_tags = set()
    section_rows = {}

    for key, kind, default_val, max_val, section, row, tag in descs:
        if key in seen_keys:
            errors.append(f"duplicate descriptor key: {key}")
        seen_keys.add(key)

        prop_type = props.get(key)
        if prop_type is None:
            errors.append(f"descriptor key missing from WAImmortalSettings: {key}")
        elif kind == "WAIPrefKindBool" and prop_type != "BOOL":
            errors.append(f"key {key} is WAIPrefKindBool but property is {prop_type}")
        elif kind == "WAIPrefKindInteger" and prop_type != "NSInteger":
            errors.append(f"key {key} is WAIPrefKindInteger but property is {prop_type}")

        if default_val < 0 or default_val > max_val:
            errors.append(f"key {key} default {default_val} outside 0..{max_val}")

        if tag != 0:
            if tag in seen_tags:
                errors.append(f"duplicate switch tag: {tag}")
            seen_tags.add(tag)

        if section >= 0:
            section_rows.setdefault(section, set())
            if row in section_rows[section]:
                errors.append(f"duplicate row ({section}, {row}) for key {key}")
            section_rows[section].add(row)

    for sec, special in SPECIAL_ROWS.items():
        rows = section_rows.setdefault(sec, set())
        overlap = rows & special
        if overlap:
            errors.append(f"descriptor overlaps special row(s) in section {sec}: {sorted(overlap)}")
        rows.update(special)

    for sec, rows in sorted(section_rows.items()):
        expected = set(range(len(rows)))
        if rows != expected:
            errors.append(f"section {sec} rows {sorted(rows)} are not contiguous 0..{len(rows) - 1}")

    unused = sorted(set(props) - seen_keys)
    if unused:
        errors.append(f"WAImmortalSettings properties missing from descriptors: {', '.join(unused)}")

    if errors:
        for e in errors:
            print(f"FAIL: {e}", file=sys.stderr)
        return 1

    print(f"PASS: {len(descs)} descriptor keys, types and section rows match Settings.h")
    return 0


if __name__ == "__main__":
    sys.exit(main())
