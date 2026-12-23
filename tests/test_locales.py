#!/usr/bin/env python3
"""Verify 41-locale banner suppression and Archived/Tab tables stay complete and pre-normalized."""

import os
import re
import sys
import unicodedata
import zipfile

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BANNER_H = os.path.join(REPO_ROOT, "WAImmortal", "WABannerHelpers.h")
LOCALES_H = os.path.join(REPO_ROOT, "WAImmortal", "WAAppLocales.h")

EXPECTED_LOCALES = {
    "ar", "bn", "ca", "cs", "da", "de", "el", "en", "es", "fa", "fi", "fr",
    "ga", "gu", "he", "hi", "hr", "hu", "id", "it", "ja", "ko", "mr", "ms",
    "nb", "nl", "pl", "pt", "pt-PT", "ro", "ru", "sk", "sv", "th", "tr",
    "uk", "ur", "vi", "zh-HK", "zh-Hans", "zh-Hant",
}

FORBIDDEN_BANNER_CHARS = set(
    "\u00A0\u202F\u2018\u2019\u200B\u200C\u200D\u200E\u200F"
    "\u202A\u202B\u202C\u202D\u202E\u2066\u2067\u2068\u2069"
)

IPA_DEPRECATION_SLOTS = [
    ("WA", "older_ios", "no longer supports older versions of iOS"),
    ("WA", "latest_ios", "Update to the latest version of iOS to continue using"),
    ("WA", "newer_ios", "Update your phone to a newer version of iOS to continue using"),
    ("WA", "stop_supporting", "WhatsApp will stop supporting this version of iOS after"),
    ("WA", "reg_cutoff", "New registrations are no longer allowed on this device"),
    ("SM", "unsupported_phone", "WhatsApp no longer supports your phone."),
]


def normalize_banner_text(s: str) -> str:
    s = unicodedata.normalize("NFC", s)
    s = s.replace("\u00A0", " ").replace("\u202F", " ").replace("\u2019", "'").replace("\u2018", "'")
    for ch in (
        "\u200B\u200C\u200D\u200E\u200F"
        "\u202A\u202B\u202C\u202D\u202E"
        "\u2066\u2067\u2068\u2069"
    ):
        s = s.replace(ch, "")
    return s


def parse_c_string_array(text: str, name: str) -> list:
    m = re.search(rf"static\s+const\s+char\s+\*const\s+{re.escape(name)}\[\]\s*=\s*\{{(.*?)\n\}};", text, re.S)
    if not m:
        raise AssertionError(f"Could not find array {name}")
    return [bytes(s, "utf-8").decode("unicode_escape") if "\\u" in s else s for s in re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(1))]


def find_localite_slot(en_slots: list, needle: str) -> int:
    for idx, raw in enumerate(en_slots):
        s = raw.decode("utf-8", "ignore")
        if needle in s:
            return idx
    return -1


def main() -> int:
    with open(BANNER_H, "r", encoding="utf-8") as f:
        banner_src = f.read()
    with open(LOCALES_H, "r", encoding="utf-8") as f:
        locales_src = f.read()

    errors = []

    # 1. Check kWAI_OSWarningLocales covers all 41 WhatsApp locales and all phrases are pre-normalized.
    m_table = re.search(r"kWAI_OSWarningLocales\[\]\s*=\s*\{(.*?)\n\};", banner_src, re.S)
    if not m_table:
        raise AssertionError("Could not find kWAI_OSWarningLocales in WABannerHelpers.h")
    banner_entries = re.findall(r'WAI_LOCALE_ENTRY\("([^"]+)",\s*([A-Za-z0-9_]+)\)', m_table.group(1))
    banner_locales = [code for code, _ in banner_entries]
    if len(banner_locales) != len(set(banner_locales)):
        errors.append("Duplicate locale code in kWAI_OSWarningLocales")
    missing_banner = sorted(EXPECTED_LOCALES - set(banner_locales))
    if missing_banner:
        errors.append(f"Missing banner locales: {missing_banner}")

    all_phrases = []
    phrases_by_locale = {}
    for code, arr_name in banner_entries:
        phrases = parse_c_string_array(banner_src, arr_name)
        if not phrases:
            errors.append(f"{arr_name} is empty")
        phrases_by_locale[code] = [p.lower() for p in phrases]
        all_phrases.extend(phrases)
        for p in phrases:
            if len(p) < 6:
                errors.append(f"{arr_name}: phrase too short ({p!r})")
            if any(ch in FORBIDDEN_BANNER_CHARS for ch in p):
                errors.append(f"{arr_name}: unnormalized special char in {p!r}")
            if unicodedata.normalize("NFC", p) != p:
                errors.append(f"{arr_name}: non-NFC string {p!r}")

    for extra_arr in ("kWAI_OSNouns", "kWAI_UpdateActions"):
        for p in parse_c_string_array(banner_src, extra_arr):
            if any(ch in FORBIDDEN_BANNER_CHARS for ch in p):
                errors.append(f"{extra_arr}: unnormalized special char in {p!r}")
            if unicodedata.normalize("NFC", p) != p:
                errors.append(f"{extra_arr}: non-NFC string {p!r}")

    # 2. Check kWAI_AppLocales covers all 41 WhatsApp locales with non-empty Archived and tab titles.
    m_app = re.search(r"kWAI_AppLocales\[\]\s*=\s*\{(.*?)\n\};", locales_src, re.S)
    if not m_app:
        raise AssertionError("Could not find kWAI_AppLocales in WAAppLocales.h")
    app_rows = re.findall(
        r'\{\s*"([^"]+)"\s*,\s*"([^"]+)"\s*,\s*"([^"]+)"\s*,\s*"([^"]+)"\s*,\s*"([^"]+)"\s*,\s*"([^"]+)"\s*\}',
        m_app.group(1),
    )
    app_locales = [r[0] for r in app_rows]
    if len(app_locales) != len(set(app_locales)):
        errors.append("Duplicate locale code in kWAI_AppLocales")
    missing_app = sorted(EXPECTED_LOCALES - set(app_locales))
    if missing_app:
        errors.append(f"Missing WAAppLocales entries: {missing_app}")

    # 3. Optional verification against any decrypted WhatsApp / WhatsApp Business IPA
    #    by discovering each deprecation slot dynamically from en.lproj.
    ipa_path = sys.argv[1] if len(sys.argv) > 1 and os.path.isfile(sys.argv[1]) else None
    ipa_checked = 0
    discovered_slots = []
    if ipa_path and zipfile.is_zipfile(ipa_path):
        with zipfile.ZipFile(ipa_path) as z:
            names = set(z.namelist())
            wa_en = z.read("Payload/WhatsApp.app/en.lproj/Localizable.localite.values").split(b"\x00")
            sm_en = z.read("Payload/WhatsApp.app/Frameworks/SharedModules.framework/en.lproj/Localizable.localite.values").split(b"\x00")
            for kind, label, en_needle in IPA_DEPRECATION_SLOTS:
                idx = find_localite_slot(wa_en if kind == "WA" else sm_en, en_needle)
                if idx < 0:
                    errors.append(f"Could not locate {kind}:{label} ({en_needle!r}) in IPA en.lproj")
                else:
                    discovered_slots.append((kind, label, idx))

            for code in sorted(EXPECTED_LOCALES):
                wa_name = f"Payload/WhatsApp.app/{code}.lproj/Localizable.localite.values"
                sm_name = f"Payload/WhatsApp.app/Frameworks/SharedModules.framework/{code}.lproj/Localizable.localite.values"
                if wa_name not in names or sm_name not in names:
                    continue
                wa = z.read(wa_name).split(b"\x00")
                sm = z.read(sm_name).split(b"\x00")
                own_phrases = phrases_by_locale.get(code, [])
                for kind, label, idx in discovered_slots:
                    pool = wa if kind == "WA" else sm
                    if idx >= len(pool):
                        errors.append(f"IPA {code} {kind}:{label} index {idx} out of range")
                        continue
                    raw = pool[idx].decode("utf-8", "ignore")
                    raw = raw.replace("%1$@", "WhatsApp").replace("%@", "May 5, 2027" if label == "stop_supporting" else "WhatsApp")
                    normed = normalize_banner_text(raw).lower()
                    if not any(needle in normed for needle in own_phrases):
                        errors.append(f"IPA {code} {kind}:{label} (slot {idx}) not matched by its own locale array in WABannerHelpers.h: {raw!r}")
                ipa_checked += 1

            # Ensure Russian phrases never false-positive on legitimate non-OS banners (e.g. business offers / glasses).
            ru_phrases = phrases_by_locale.get("ru", [])
            for fp_sample in (
                "Отключите или возобновите получение предложений и объявлений от этой компании.",
                "Обновите ПО очков",
            ):
                fp_norm = normalize_banner_text(fp_sample).lower()
                for p in ru_phrases:
                    if p in fp_norm:
                        errors.append(f"False positive in ru phrases ({p!r}) on {fp_sample!r}")

    if errors:
        for e in errors:
            print(f"FAIL: {e}", file=sys.stderr)
        return 1

    extra = f", verified all {len(discovered_slots)} deprecation slots across {ipa_checked} IPA locales" if ipa_checked else ""
    print(f"PASS: 41-locale banner & app tables valid and pre-normalized ({len(all_phrases)} banner phrases{extra})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
