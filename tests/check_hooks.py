#!/usr/bin/env python3
"""Offline ObjC hook compatibility checker for WAImmortal.

Parses %hook blocks and method selectors from Logos .x files and checks them
against ObjC metadata (__objc_classlist / relative or classic method lists)
inside a decrypted WhatsApp .ipa (app binary + embedded frameworks) or Mach-O.
"""

import argparse
import os
import re
import struct
import sys
import zipfile

MH_MAGIC_64 = 0xFEEDFACF
FAT_MAGIC = 0xCAFEBABE
FAT_CIGAM = 0xBEBAFECA
FAT_MAGIC_64 = 0xCAFEBABF
FAT_CIGAM_64 = 0xBFBABECA
CPU_TYPE_ARM64 = 0x0100000C
LC_SEGMENT_64 = 0x19
LC_DYLD_CHAINED_FIXUPS = 0x80000034

SYSTEM_CLASSES = {
    "NSObject", "NSDictionary", "NSMutableDictionary", "NSArray", "NSMutableArray",
    "NSData", "NSMutableData", "NSString", "NSMutableString", "NSBundle", "NSURL",
    "UIView", "UIViewController", "UITabBarController", "UINavigationController",
    "UINavigationItem", "UIWindow", "UIAction", "UIAlertController", "UITableView",
    "UITableViewCell", "UIApplication", "UIScene", "UILabel", "UIButton",
}


def strip_comments_and_strings(src: str) -> str:
    out = []
    i = 0
    n = len(src)
    while i < n:
        c = src[i]
        if c == "/" and i + 1 < n and src[i + 1] == "/":
            nl = src.find("\n", i)
            i = n if nl == -1 else nl
            continue
        if c == "/" and i + 1 < n and src[i + 1] == "*":
            end = src.find("*/", i + 2)
            if end == -1:
                break
            out.append("\n" * src[i:end + 2].count("\n"))
            i = end + 2
            continue
        out.append(c)
        i += 1
    return "".join(out)


def parse_logos_hooks(path: str):
    """Return list of (class_name, [(is_class_method, selector), ...])."""
    with open(path, "r", encoding="utf-8") as f:
        text = strip_comments_and_strings(f.read())

    hooks = []
    cur_class = None
    cur_methods = []
    skip_next_new = False
    brace_depth = 0
    hook_brace_depth = 0
    lines = text.splitlines()
    idx = 0

    while idx < len(lines):
        line = lines[idx].strip()
        idx += 1
        if cur_class is None:
            m = re.match(r"^%hook\s+([A-Za-z_][A-Za-z0-9_]*)\b", line)
            if m:
                cur_class = m.group(1)
                cur_methods = []
                skip_next_new = False
                hook_brace_depth = brace_depth
            else:
                brace_depth += line.count("{") - line.count("}")
            continue

        if re.match(r"^%end\b", line):
            hooks.append((cur_class, cur_methods))
            cur_class = None
            cur_methods = []
            skip_next_new = False
            continue

        if re.match(r"^%new\b", line):
            skip_next_new = True
            line = re.sub(r"^%new(?:\s*\([^)]*\))?\s*", "", line).strip()
            if not line:
                continue

        if brace_depth == hook_brace_depth and (line.startswith("-") or line.startswith("+")):
            sig = line
            while "{" not in sig and ";" not in sig and idx < len(lines):
                nxt = lines[idx].strip()
                sig += " " + nxt
                idx += 1
            if skip_next_new:
                skip_next_new = False
            else:
                sel = extract_objc_selector(sig)
                if sel:
                    cur_methods.append((sig.startswith("+"), sel))
            brace_depth += sig.count("{") - sig.count("}")
            if brace_depth < hook_brace_depth:
                brace_depth = hook_brace_depth
            continue

        brace_depth += line.count("{") - line.count("}")
        if brace_depth < hook_brace_depth:
            brace_depth = hook_brace_depth

    return hooks


def extract_objc_selector(sig: str):
    """Extract selector string from an ObjC method header line."""
    # Remove leading +/- and return type (...)
    m = re.match(r"^[+-]\s*\([^)]*\)\s*", sig)
    if not m:
        return None
    rest = sig[m.end():].split("{", 1)[0].split(";", 1)[0].strip()
    if not rest:
        return None
    if ":" not in rest:
        m2 = re.match(r"^([A-Za-z_][A-Za-z0-9_]*)", rest)
        return m2.group(1) if m2 else None
    parts = re.findall(r"([A-Za-z_][A-Za-z0-9_]*)\s*:", rest)
    # Strip parameter types/names between `:` and the next selector part by matching carefully.
    sel_parts = []
    pos = 0
    while pos < len(rest):
        # Skip whitespace
        while pos < len(rest) and rest[pos].isspace():
            pos += 1
        km = re.match(r"([A-Za-z_][A-Za-z0-9_]*)\s*:", rest[pos:])
        if not km:
            break
        sel_parts.append(km.group(1) + ":")
        pos += km.end()
        while pos < len(rest) and rest[pos].isspace():
            pos += 1
        # Optional parameter type in parens (supports nested parens e.g. blocks)
        if pos < len(rest) and rest[pos] == "(":
            depth = 0
            while pos < len(rest):
                if rest[pos] == "(":
                    depth += 1
                elif rest[pos] == ")":
                    depth -= 1
                    if depth == 0:
                        pos += 1
                        break
                pos += 1
        while pos < len(rest) and rest[pos].isspace():
            pos += 1
        # Parameter name
        nm = re.match(r"[A-Za-z_][A-Za-z0-9_]*", rest[pos:])
        if nm:
            pos += nm.end()
    if sel_parts:
        return "".join(sel_parts)
    return "".join(p + ":" for p in parts) if parts else None


def slice_arm64(data: bytes) -> bytes:
    if len(data) < 8:
        return b""
    magic = struct.unpack_from("<I", data, 0)[0]
    if magic == MH_MAGIC_64:
        return data
    be_magic = struct.unpack_from(">I", data, 0)[0]
    if be_magic in (FAT_MAGIC, FAT_MAGIC_64):
        nfat = struct.unpack_from(">I", data, 4)[0]
        off = 8
        for _ in range(nfat):
            if be_magic == FAT_MAGIC:
                cputype, _cpusub, offset, size, _align = struct.unpack_from(">IIIII", data, off)
                off += 20
            else:
                cputype, _cpusub, offset, size, _align, _res = struct.unpack_from(">IIQQII", data, off)
                off += 32
            if cputype == CPU_TYPE_ARM64:
                return data[offset:offset + size]
    return b""


class MachOObjC:
    def __init__(self, raw: bytes):
        self.data = slice_arm64(raw)
        self.segments = []  # (vmaddr, vmsize, fileoff, filesize)
        self.sections = {}  # (segname, sectname) -> (addr, size, offset)
        self.vm_min = None
        self.vm_max = 0
        self.classes = {}       # name -> (instance_methods set, class_methods set, super_ptr_or_name)
        self.external_cats = {} # class_name -> (inst_methods set, cls_methods set)
        self.valid = False
        if len(self.data) >= 32:
            self._parse()

    def _parse_bind_ordinals(self):
        magic, cputype, _sub, _ft, ncmds, _scmds, _flags, _res = struct.unpack_from("<IIIIIIII", self.data, 0)
        if magic != MH_MAGIC_64 or cputype != CPU_TYPE_ARM64:
            return []
        pos = 32
        fix_off = 0
        for _ in range(ncmds):
            if pos + 8 > len(self.data):
                break
            cmd, cmdsize = struct.unpack_from("<II", self.data, pos)
            if cmd == LC_DYLD_CHAINED_FIXUPS and pos + 16 <= len(self.data):
                fix_off, _fix_sz = struct.unpack_from("<II", self.data, pos + 8)
                break
            pos += cmdsize
        if not fix_off or fix_off + 28 > len(self.data):
            return []
        _ver, _starts_off, imports_off, symbols_off, imports_count, imports_format, _sym_fmt = struct.unpack_from("<IIIIIII", self.data, fix_off)
        sym_base = fix_off + symbols_off
        imp_base = fix_off + imports_off
        names = []
        if imports_format == 1:
            for i in range(imports_count):
                if imp_base + (i + 1) * 4 > len(self.data):
                    break
                val = struct.unpack_from("<I", self.data, imp_base + i * 4)[0]
                s0 = sym_base + ((val >> 9) & 0x7FFFFF)
                s1 = self.data.find(b"\x00", s0)
                names.append(self.data[s0:s1].decode("utf-8", "ignore") if s1 != -1 else "")
        elif imports_format == 2:
            for i in range(imports_count):
                if imp_base + (i + 1) * 8 > len(self.data):
                    break
                val, _add = struct.unpack_from("<Ii", self.data, imp_base + i * 8)
                s0 = sym_base + ((val >> 9) & 0x7FFFFF)
                s1 = self.data.find(b"\x00", s0)
                names.append(self.data[s0:s1].decode("utf-8", "ignore") if s1 != -1 else "")
        elif imports_format == 3:
            for i in range(imports_count):
                if imp_base + (i + 1) * 16 > len(self.data):
                    break
                val, _add = struct.unpack_from("<QQ", self.data, imp_base + i * 16)
                s0 = sym_base + ((val >> 32) & 0xFFFFFFFF)
                s1 = self.data.find(b"\x00", s0)
                names.append(self.data[s0:s1].decode("utf-8", "ignore") if s1 != -1 else "")
        return names

    def _decode_ptr(self, val: int) -> int:
        if val == 0 or self.vm_min is None:
            return 0
        if self.vm_min <= val < self.vm_max:
            return val
        for mask in ((1 << 36) - 1, (1 << 43) - 1, (1 << 48) - 1):
            low = val & mask
            if self.vm_min <= low < self.vm_max:
                return low
            cand = self.vm_min + low
            if self.vm_min <= cand < self.vm_max:
                return cand
        return 0

    def vm_to_off(self, addr: int):
        addr = self._decode_ptr(addr)
        if not addr:
            return None
        for vmaddr, vmsize, fileoff, filesize in self.segments:
            if vmaddr <= addr < vmaddr + vmsize:
                rel = addr - vmaddr
                if rel < filesize:
                    return fileoff + rel
                return None
        return None

    def read_cstr(self, addr: int):
        off = self.vm_to_off(addr)
        if off is None or off >= len(self.data):
            return None
        end = self.data.find(b"\x00", off, min(len(self.data), off + 512))
        if end == -1:
            return None
        try:
            return self.data[off:end].decode("utf-8", errors="ignore")
        except Exception:
            return None

    def _parse(self):
        magic, cputype, _sub, _ft, ncmds, _scmds, _flags, _res = struct.unpack_from("<IIIIIIII", self.data, 0)
        if magic != MH_MAGIC_64 or cputype != CPU_TYPE_ARM64:
            return
        pos = 32
        for _ in range(ncmds):
            if pos + 8 > len(self.data):
                break
            cmd, cmdsize = struct.unpack_from("<II", self.data, pos)
            if cmd == LC_SEGMENT_64 and pos + 72 <= len(self.data):
                segname = self.data[pos + 8:pos + 24].split(b"\x00", 1)[0].decode("ascii", "ignore")
                vmaddr, vmsize, fileoff, filesize = struct.unpack_from("<QQQQ", self.data, pos + 24)
                nsects = struct.unpack_from("<I", self.data, pos + 64)[0]
                if segname != "__PAGEZERO" and vmsize > 0:
                    self.segments.append((vmaddr, vmsize, fileoff, filesize))
                    if self.vm_min is None or vmaddr < self.vm_min:
                        self.vm_min = vmaddr
                    if vmaddr + vmsize > self.vm_max:
                        self.vm_max = vmaddr + vmsize
                spos = pos + 72
                for _s in range(nsects):
                    if spos + 80 > len(self.data):
                        break
                    sectname = self.data[spos:spos + 16].split(b"\x00", 1)[0].decode("ascii", "ignore")
                    s_seg = self.data[spos + 16:spos + 32].split(b"\x00", 1)[0].decode("ascii", "ignore")
                    s_addr, s_size, s_off = struct.unpack_from("<QQI", self.data, spos + 32)
                    self.sections[(s_seg, sectname)] = (s_addr, s_size, s_off)
                    spos += 80
            pos += cmdsize

        if not self.segments:
            return

        # Find __objc_classlist (may live in __DATA, __DATA_CONST or __AUTH_CONST).
        classlist_sects = [v for (seg, sect), v in self.sections.items() if sect == "__objc_classlist"]
        if not classlist_sects:
            return

        ptr_to_name = {}
        raw_classes = []
        for _addr, size, off in classlist_sects:
            for p in range(off, off + size - 7, 8):
                cls_ptr = struct.unpack_from("<Q", self.data, p)[0]
                cls_off = self.vm_to_off(cls_ptr)
                if cls_off is None or cls_off + 40 > len(self.data):
                    continue
                isa_ptr, super_ptr, _cache1, _cache2, data_bits = struct.unpack_from("<QQQQQ", self.data, cls_off)
                ro_ptr = data_bits & ~0x7
                ro_off = self.vm_to_off(ro_ptr)
                if ro_off is None or ro_off + 48 > len(self.data):
                    continue
                name_ptr = struct.unpack_from("<Q", self.data, ro_off + 24)[0]
                name = self.read_cstr(name_ptr)
                if not name:
                    continue
                ptr_to_name[self._decode_ptr(cls_ptr)] = name
                inst_methods = self._read_method_list(struct.unpack_from("<Q", self.data, ro_off + 32)[0])
                cls_methods = set()
                meta_off = self.vm_to_off(isa_ptr)
                if meta_off is not None and meta_off + 40 <= len(self.data):
                    meta_ro_ptr = struct.unpack_from("<Q", self.data, meta_off + 32)[0] & ~0x7
                    meta_ro_off = self.vm_to_off(meta_ro_ptr)
                    if meta_ro_off is not None and meta_ro_off + 48 <= len(self.data):
                        cls_methods = self._read_method_list(struct.unpack_from("<Q", self.data, meta_ro_off + 32)[0])
                raw_classes.append((name, inst_methods, cls_methods, self._decode_ptr(super_ptr)))

        # Also merge categories (__objc_catlist), resolving chained-fixup bind ordinals for cross-image categories.
        ordinals = self._parse_bind_ordinals()
        catlist_sects = [v for (seg, sect), v in self.sections.items() if sect == "__objc_catlist"]
        cat_inst = {}
        cat_cls = {}
        for _addr, size, off in catlist_sects:
            for p in range(off, off + size - 7, 8):
                cat_ptr = struct.unpack_from("<Q", self.data, p)[0]
                cat_off = self.vm_to_off(cat_ptr)
                if cat_off is None or cat_off + 32 > len(self.data):
                    continue
                _cat_name, cls_ref, inst_ptr, cls_ptr = struct.unpack_from("<QQQQ", self.data, cat_off)
                is_external = False
                cname = None
                if (cls_ref & (1 << 63)) and ordinals:
                    ord_idx = cls_ref & 0xFFFFFF
                    if ord_idx < len(ordinals):
                        sym = ordinals[ord_idx]
                        if sym.startswith("_OBJC_CLASS_$_"):
                            cname = sym[len("_OBJC_CLASS_$_"):]
                            is_external = True
                if not cname:
                    cname = ptr_to_name.get(self._decode_ptr(cls_ref))
                if not cname:
                    continue
                im = self._read_method_list(inst_ptr) if inst_ptr else set()
                cm = self._read_method_list(cls_ptr) if cls_ptr else set()
                if is_external:
                    ei, ec = self.external_cats.setdefault(cname, (set(), set()))
                    ei.update(im)
                    ec.update(cm)
                else:
                    if im:
                        cat_inst.setdefault(cname, set()).update(im)
                    if cm:
                        cat_cls.setdefault(cname, set()).update(cm)

        for name, inst_methods, cls_methods, super_addr in raw_classes:
            inst_methods.update(cat_inst.get(name, ()))
            cls_methods.update(cat_cls.get(name, ()))
            super_name = ptr_to_name.get(super_addr)
            self.classes[name] = (inst_methods, cls_methods, super_name)

        self.valid = bool(self.classes)

    def _read_method_list(self, list_ptr: int):
        names = set()
        off = self.vm_to_off(list_ptr)
        if off is None or off + 8 > len(self.data):
            return names
        entsize_and_flags, count = struct.unpack_from("<II", self.data, off)
        is_small = bool(entsize_and_flags & 0x80000000)
        entsize = entsize_and_flags & 0xFFFC
        if count == 0 or count > 20000 or entsize < 12:
            return names
        base_vm = 0
        for vmaddr, vmsize, fileoff, filesize in self.segments:
            if fileoff <= off < fileoff + filesize:
                base_vm = vmaddr + (off - fileoff)
                break
        if not base_vm:
            return names

        p = off + 8
        entry_vm = base_vm + 8
        for _ in range(count):
            if p + entsize > len(self.data):
                break
            if is_small:
                name_rel = struct.unpack_from("<i", self.data, p)[0]
                selref_addr = entry_vm + name_rel
                selref_off = self.vm_to_off(selref_addr)
                if selref_off is not None and selref_off + 8 <= len(self.data):
                    sel_ptr = struct.unpack_from("<Q", self.data, selref_off)[0]
                    s = self.read_cstr(sel_ptr)
                    if s:
                        names.add(s)
            else:
                name_ptr = struct.unpack_from("<Q", self.data, p)[0]
                s = self.read_cstr(name_ptr)
                if s:
                    names.add(s)
            p += entsize
            entry_vm += entsize
        return names


def load_ipa_objc_index(path: str):
    classes = {}  # name -> (inst_methods, cls_methods, super_name)
    pending_cats = []
    parsed_bins = 0
    if zipfile.is_zipfile(path):
        with zipfile.ZipFile(path) as z:
            candidates = []
            for n in z.namelist():
                m_app = re.match(r"^Payload/([^/]+)\.app/([^/]+)$", n)
                if m_app and m_app.group(1) == m_app.group(2):
                    candidates.append(n)
                elif re.match(r"^Payload/[^/]+\.app/Frameworks/([^/]+)\.framework/\1$", n):
                    candidates.append(n)
            for n in sorted(candidates):
                raw = z.read(n)
                if len(raw) < 1024:
                    continue
                m = MachOObjC(raw)
                if m.valid:
                    parsed_bins += 1
                    for cname, (im, cm, sup) in m.classes.items():
                        if cname in classes:
                            ei, ec, es = classes[cname]
                            ei.update(im)
                            ec.update(cm)
                            if not es and sup:
                                classes[cname] = (ei, ec, sup)
                        else:
                            classes[cname] = (set(im), set(cm), sup)
                    if m.external_cats:
                        pending_cats.append(m.external_cats)
    else:
        with open(path, "rb") as f:
            raw = f.read()
        m = MachOObjC(raw)
        if m.valid:
            parsed_bins = 1
            classes = m.classes
            if m.external_cats:
                pending_cats.append(m.external_cats)
    for ext_cats in pending_cats:
        for cname, (im, cm) in ext_cats.items():
            if cname in classes:
                classes[cname][0].update(im)
                classes[cname][1].update(cm)
            else:
                classes[cname] = (set(im), set(cm), None)
    return classes, parsed_bins


def method_exists(classes, cls_name: str, is_cls_method: bool, sel: str) -> bool:
    seen = set()
    cur = cls_name
    while cur and cur not in seen:
        seen.add(cur)
        entry = classes.get(cur)
        if not entry:
            return False
        inst_m, cls_m, sup = entry
        if sel in (cls_m if is_cls_method else inst_m):
            return True
        cur = sup
    return False


def main():
    parser = argparse.ArgumentParser(description="Check WAImmortal %hook targets against a decrypted IPA or Mach-O.")
    parser.add_argument("target", help="Path to decrypted .ipa or Mach-O binary")
    parser.add_argument("--tweak", action="append", default=[], help="Path to .x file (repeatable)")
    parser.add_argument("--strict", action="store_true", help="Exit non-zero if any non-system class or selector is missing")
    args = parser.parse_args()

    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    tweaks = args.tweak or [
        os.path.join(repo_root, "WAImmortal", "Tweak.x"),
        os.path.join(repo_root, "WAImmortal", "CoreHooks.x"),
        os.path.join(repo_root, "WAImmortal_Lite", "Tweak.x"),
    ]

    classes, bins = load_ipa_objc_index(args.target)
    if not classes:
        print(f"ERROR: no ObjC classes parsed from {args.target}", file=sys.stderr)
        return 2

    print(f"Loaded {len(classes)} ObjC classes from {bins} Mach-O image(s) in {os.path.basename(args.target)}")
    missing_total = 0

    for tw in tweaks:
        hooks = parse_logos_hooks(tw)
        rel = os.path.relpath(tw, repo_root)
        merged_hooks = {}
        for cls_name, methods in hooks:
            if cls_name in SYSTEM_CLASSES:
                continue
            merged_hooks.setdefault(cls_name, []).extend(methods)
        checked_cls = 0
        checked_sel = 0
        missing_cls = []
        missing_sel = []
        inherited_external = []
        EXTERNAL_OVERRIDES = {
            "layoutSubviews", "didMoveToWindow", "viewDidLoad", "viewWillAppear:",
            "viewDidAppear:", "viewWillDisappear:", "viewDidDisappear:",
            "inputAccessoryView", "setFrame:", "setHidden:", "setAlpha:",
        }
        for cls_name, methods in merged_hooks.items():
            checked_cls += 1
            if cls_name not in classes:
                missing_cls.append(cls_name)
                continue
            for is_cm, sel in methods:
                checked_sel += 1
                if not method_exists(classes, cls_name, is_cm, sel):
                    if sel in EXTERNAL_OVERRIDES:
                        inherited_external.append(f"{cls_name}.{'+' if is_cm else '-'}{sel}")
                    else:
                        missing_sel.append(f"{cls_name}.{'+' if is_cm else '-'}{sel}")
        print(f"\n[{rel}] {checked_cls} app classes, {checked_sel} selectors checked")
        if missing_cls:
            print(f"  Missing classes ({len(missing_cls)}): {', '.join(missing_cls)}")
        if missing_sel:
            print(f"  Missing selectors ({len(missing_sel)}):")
            for s in missing_sel:
                print(f"    - {s}")
        if inherited_external:
            print(f"  External UIKit/Foundation overrides not overridden directly ({len(inherited_external)}): {', '.join(inherited_external)}")
        if not missing_cls and not missing_sel:
            print("  All checked app classes and selectors matched.")
        missing_total += len(missing_cls) + len(missing_sel)

    return 1 if (args.strict and missing_total > 0) else 0


if __name__ == "__main__":
    sys.exit(main())
