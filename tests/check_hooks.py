#!/usr/bin/env python3
"""Offline ObjC & C runtime hook compatibility checker for WAImmortal.

Parses %hook blocks, kChecks[], dynamic runtime ObjC hooks, and C symbol
rebindings from WAImmortal source files and checks them (including ObjC type
encodings and @dynamic GPBMessage properties) against a decrypted WhatsApp .ipa
(app binary + embedded frameworks) or Mach-O.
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
LC_SYMTAB = 0x2
LC_SEGMENT_64 = 0x19
LC_DYLD_CHAINED_FIXUPS = 0x80000034

SYSTEM_CLASSES = {
    "NSObject", "NSDictionary", "NSMutableDictionary", "NSArray", "NSMutableArray",
    "NSData", "NSMutableData", "NSString", "NSMutableString", "NSBundle", "NSURL",
    "NSFileManager", "NSUserDefaults",
    "UIView", "UIViewController", "UITabBarController", "UINavigationController",
    "UINavigationItem", "UIWindow", "UIAction", "UIAlertController", "UITableView",
    "UITableViewCell", "UIApplication", "UIScene", "UILabel", "UIButton",
}

SYSTEM_C_SYMBOLS = {
    "sysctlbyname", "sysctl", "fopen", "fopen$DARWIN_EXTSN", "CFReadStreamCreateWithFile",
    "SecItemAdd", "SecItemCopyMatching", "SecItemUpdate", "SecItemDelete",
    "SecKeyCreateRandomKey", "SecKeyGeneratePair",
}

LEGACY_ALLOWED_C_SYMBOLS = {
    "WAAppExpirationDate",
}

# Known legacy fallback selectors kept for older WhatsApp / WhatsApp Business builds.
# Any missing class or selector outside this set fails the check by default.
LEGACY_ALLOWED_SELECTORS = {
    "XMPPConnectionMain.-sendPresenceWithNickname:",
    "XMPPConnectionMain.-presenceController:presenceDidChangeTo:",
    "XMPPConnectionMain.-presenceController:sendStanza:",
    "WAChatManager.-changeOutgoingChatState:forJID:",
    "WAChatManager.-sendMessage:",
    "WAMessageContainerView.-updateContainerViewWithCellData:bindingProps:",
    "WAChatStorage.-revokeIncomingMessage:updatedStanzaID:outOfOrder:revokeDate:deferAction:",
    "WAChatStorage.-canPinChatSession:",
    "WAMessage.-setViewOnceOpened:",
    "WAMessage.-canSaveMedia",
    "WAMessage.-canForwardMedia",
    "WAStatusViewerViewController.-addButtonsToActionSheet:forIncomingStatusMessage:",
    "WAChatSession.-canPinLocally",
    "WAChatSession.-canPin",
    "WAForwardPickerViewController.-forwardLimit",
    "WAForwardPickerViewController.-areMessagesWithinForwardLimit:",
    "WACallManager.-internalAttemptOutgoingVoiceCallWithJIDs:callUISource:withVideo:groupJID:",
}

BOOL_TYPES = {"B", "c"}
SCALAR_INT_TYPES = {"B", "c", "C", "s", "S", "i", "I", "l", "L", "q", "Q"}
OBJ_OR_SCALAR_TYPES = {"@"} | SCALAR_INT_TYPES


def parse_objc_type_tokens(enc: str) -> list:
    """Parse an ObjC method type encoding into simplified per-slot tokens: [ret, self, _cmd, arg0, ...]."""
    if not enc:
        return []
    tokens = []
    i = 0
    n = len(enc)
    while i < n:
        c = enc[i]
        if c.isdigit():
            i += 1
            continue
        if c in "rnNoORV":
            i += 1
            continue
        if c == "@":
            if i + 1 < n and enc[i + 1] == "?":
                tokens.append("@")
                i += 2
            elif i + 1 < n and enc[i + 1] == '"':
                end_q = enc.find('"', i + 2)
                tokens.append("@")
                i = (end_q + 1) if end_q != -1 else n
            else:
                tokens.append("@")
                i += 1
            continue
        if c in "{([":
            close = {"{": "}", "(": ")", "[": "]"}[c]
            depth = 0
            while i < n:
                if enc[i] == c:
                    depth += 1
                elif enc[i] == close:
                    depth -= 1
                    if depth == 0:
                        i += 1
                        break
                i += 1
            tokens.append(c)
            continue
        if c == "^":
            i += 1
            if i < n and enc[i] in "{([":
                close = {"{": "}", "(": ")", "[": "]"}[enc[i]]
                depth = 0
                while i < n:
                    if enc[i] == enc[i - 1 if depth == 0 else i]:
                        pass
                    if enc[i] in "{([":
                        depth += 1
                    elif enc[i] in "})]":
                        depth -= 1
                        if depth == 0:
                            i += 1
                            break
                    i += 1
            elif i < n:
                i += 1
            tokens.append("^")
            continue
        tokens.append(c)
        i += 1
    return tokens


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
    """Return list of (class_name, [(is_class_method, selector, raw_signature), ...])."""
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
                    header = sig.split("{", 1)[0].split(";", 1)[0].strip()
                    cur_methods.append((sig.startswith("+"), sel, header))
            brace_depth += sig.count("{") - sig.count("}")
            if brace_depth < hook_brace_depth:
                brace_depth = hook_brace_depth
            continue

        brace_depth += line.count("{") - line.count("}")
        if brace_depth < hook_brace_depth:
            brace_depth = hook_brace_depth

    return hooks


def ctype_to_encoding_set(c_type: str):
    """Map an Objective-C method declaration type to allowed Mach-O type-encoding tokens."""
    if not c_type:
        return None
    t = re.sub(r"\b(const|__nullable|_Nullable|__nonnull|_Nonnull|__kindof|nullable|nonnull|oneway)\b", "", c_type).strip()
    if "^" in t:
        return {"@"}
    if t.endswith("*") or t in ("id", "instancetype", "Class"):
        return {"@", "#"}
    if t == "void":
        return {"v"}
    if t in ("BOOL", "bool"):
        return {"B", "c"}
    if t in ("int", "int32_t"):
        return {"i"}
    if t in ("unsigned int", "uint32_t"):
        return {"I"}
    if t in ("long long", "NSInteger", "int64_t", "long"):
        return {"q", "l"}
    if t in ("unsigned long long", "NSUInteger", "uint64_t", "unsigned long"):
        return {"Q", "L"}
    if t in ("double", "CGFloat", "NSTimeInterval"):
        return {"d"}
    if t == "float":
        return {"f"}
    return None


def parse_objc_decl_types(sig: str):
    """Extract (return_type, [arg_type, ...]) from a Logos/ObjC method header."""
    m = re.match(r"^[+-]\s*\(([^)]+)\)\s*(.*)$", sig)
    if not m:
        return None, []
    ret = m.group(1).strip()
    rest = m.group(2).strip()
    if ":" not in rest:
        return ret, []
    args = []
    pos = 0
    while pos < len(rest):
        km = re.search(r"[A-Za-z_][A-Za-z0-9_]*\s*:\s*\(", rest[pos:])
        if not km:
            break
        start = pos + km.end() - 1
        depth = 0
        j = start
        while j < len(rest):
            if rest[j] == "(":
                depth += 1
            elif rest[j] == ")":
                depth -= 1
                if depth == 0:
                    break
            j += 1
        args.append(rest[start + 1:j].strip())
        pos = j + 1
    return ret, args


def check_hook_abi(enc: str, decl_sig: str):
    """Return error description if declared Logos signature conflicts with Mach-O encoding, else None."""
    if not enc or not decl_sig:
        return None
    ret, args = parse_objc_decl_types(decl_sig)
    tokens = parse_objc_type_tokens(enc)
    if len(tokens) != 3 + len(args):
        return f"arg count mismatch (declared {len(args)}, encoding {enc!r})"
    ret_set = ctype_to_encoding_set(ret)
    if ret_set and tokens[0] not in ret_set:
        return f"return type mismatch (declared {ret!r}, encoding {enc!r})"
    for idx, arg_type in enumerate(args):
        arg_set = ctype_to_encoding_set(arg_type)
        if arg_set and tokens[3 + idx] not in arg_set:
            return f"arg {idx} type mismatch (declared {arg_type!r}, encoding {enc!r})"
    return None


def parse_kchecks(tweak_path: str):
    """Parse kChecks[] entries from WAImmortal/Tweak.x."""
    with open(tweak_path, "r", encoding="utf-8") as f:
        text = strip_comments_and_strings(f.read())
    m = re.search(r"kChecks\[\]\s*=\s*\{(.*?)\};", text, re.S)
    if not m:
        return []
    return [
        (cls_name, sel, is_cm == "YES")
        for cls_name, sel, is_cm in re.findall(r'\{\s*"([^"]+)"\s*,\s*"([^"]+)"\s*,\s*(YES|NO)\s*\}', m.group(1))
    ]


def parse_rebindings(runtime_header_path: str):
    """Parse C symbol names from struct waimmortal_rebinding rebindings[] in WAVersionRuntime.h."""
    with open(runtime_header_path, "r", encoding="utf-8") as f:
        text = strip_comments_and_strings(f.read())
    m = re.search(r"waimmortal_rebinding\s+rebindings\[\]\s*=\s*\{(.*?)\};", text, re.S)
    if not m:
        return []
    return re.findall(r'\{\s*"([^"]+)"\s*,', m.group(1))


def extract_objc_selector(sig: str):
    """Extract selector string from an ObjC method header line."""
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
    sel_parts = []
    pos = 0
    while pos < len(rest):
        while pos < len(rest) and rest[pos].isspace():
            pos += 1
        km = re.match(r"([A-Za-z_][A-Za-z0-9_]*)\s*:", rest[pos:])
        if not km:
            break
        sel_parts.append(km.group(1) + ":")
        pos += km.end()
        while pos < len(rest) and rest[pos].isspace():
            pos += 1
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
        self.segments = []          # (vmaddr, vmsize, fileoff, filesize)
        self.sections = {}          # (segname, sectname) -> (addr, size, offset)
        self.vm_min = None
        self.vm_max = 0
        self.classes = {}           # name -> (inst_methods dict, cls_methods dict, super_name, props dict)
        self.external_cats = {}     # class_name -> (inst_methods dict, cls_methods dict, props dict)
        self.defined_symbols = set()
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

    def _parse_defined_symbols(self, symoff: int, nsyms: int, stroff: int, strsize: int):
        if not nsyms or symoff + nsyms * 16 > len(self.data) or stroff + strsize > len(self.data):
            return
        strtab = self.data[stroff:stroff + strsize]
        pos = symoff
        for _ in range(nsyms):
            n_strx, n_type, n_sect = struct.unpack_from("<IBB", self.data, pos)
            pos += 16
            # N_SECT (0x0e) and not stab debug entry (0xe0)
            if (n_type & 0xE0) != 0 or (n_type & 0x0E) != 0x0E or n_sect == 0:
                continue
            if n_strx == 0 or n_strx >= strsize:
                continue
            end = strtab.find(b"\x00", n_strx)
            if end <= n_strx:
                continue
            sym = strtab[n_strx:end]
            if sym.startswith(b"_") and len(sym) > 1:
                try:
                    self.defined_symbols.add(sym[1:].decode("utf-8", "ignore"))
                except Exception:
                    pass

    def _parse(self):
        magic, cputype, _sub, _ft, ncmds, _scmds, _flags, _res = struct.unpack_from("<IIIIIIII", self.data, 0)
        if magic != MH_MAGIC_64 or cputype != CPU_TYPE_ARM64:
            return
        pos = 32
        symtab_info = None
        for _ in range(ncmds):
            if pos + 8 > len(self.data):
                break
            cmd, cmdsize = struct.unpack_from("<II", self.data, pos)
            if cmd == LC_SYMTAB and pos + 24 <= len(self.data):
                symtab_info = struct.unpack_from("<IIII", self.data, pos + 8)
            elif cmd == LC_SEGMENT_64 and pos + 72 <= len(self.data):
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

        if symtab_info:
            self._parse_defined_symbols(*symtab_info)

        if not self.segments:
            return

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
                if ro_off is None or ro_off + 72 > len(self.data):
                    continue
                name_ptr = struct.unpack_from("<Q", self.data, ro_off + 24)[0]
                name = self.read_cstr(name_ptr)
                if not name:
                    continue
                ptr_to_name[self._decode_ptr(cls_ptr)] = name
                inst_methods = self._read_method_list(struct.unpack_from("<Q", self.data, ro_off + 32)[0])
                props = self._read_property_list(struct.unpack_from("<Q", self.data, ro_off + 64)[0])
                cls_methods = {}
                meta_off = self.vm_to_off(isa_ptr)
                if meta_off is not None and meta_off + 40 <= len(self.data):
                    meta_ro_ptr = struct.unpack_from("<Q", self.data, meta_off + 32)[0] & ~0x7
                    meta_ro_off = self.vm_to_off(meta_ro_ptr)
                    if meta_ro_off is not None and meta_ro_off + 48 <= len(self.data):
                        cls_methods = self._read_method_list(struct.unpack_from("<Q", self.data, meta_ro_off + 32)[0])
                raw_classes.append((name, inst_methods, cls_methods, self._decode_ptr(super_ptr), props))

        ordinals = self._parse_bind_ordinals()
        catlist_sects = [v for (seg, sect), v in self.sections.items() if sect == "__objc_catlist"]
        cat_inst = {}
        cat_cls = {}
        cat_props = {}
        for _addr, size, off in catlist_sects:
            for p in range(off, off + size - 7, 8):
                cat_ptr = struct.unpack_from("<Q", self.data, p)[0]
                cat_off = self.vm_to_off(cat_ptr)
                if cat_off is None or cat_off + 48 > len(self.data):
                    continue
                _cat_name, cls_ref, inst_ptr, cls_ptr, _protos_ptr, props_ptr = struct.unpack_from("<QQQQQQ", self.data, cat_off)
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
                im = self._read_method_list(inst_ptr) if inst_ptr else {}
                cm = self._read_method_list(cls_ptr) if cls_ptr else {}
                pr = self._read_property_list(props_ptr) if props_ptr else {}
                if is_external:
                    ei, ec, ep = self.external_cats.setdefault(cname, ({}, {}, {}))
                    ei.update(im)
                    ec.update(cm)
                    ep.update(pr)
                else:
                    if im:
                        cat_inst.setdefault(cname, {}).update(im)
                    if cm:
                        cat_cls.setdefault(cname, {}).update(cm)
                    if pr:
                        cat_props.setdefault(cname, {}).update(pr)

        for name, inst_methods, cls_methods, super_addr, props in raw_classes:
            inst_methods.update(cat_inst.get(name, {}))
            cls_methods.update(cat_cls.get(name, {}))
            props.update(cat_props.get(name, {}))
            super_name = ptr_to_name.get(super_addr)
            self.classes[name] = (inst_methods, cls_methods, super_name, props)

        self.valid = bool(self.classes)

    def _read_property_list(self, list_ptr: int) -> dict:
        props = {}
        off = self.vm_to_off(list_ptr)
        if off is None or off + 8 > len(self.data):
            return props
        entsize, count = struct.unpack_from("<II", self.data, off)
        if count == 0 or count > 20000 or entsize < 16:
            return props
        p = off + 8
        for _ in range(count):
            if p + entsize > len(self.data):
                break
            name_ptr, attrs_ptr = struct.unpack_from("<QQ", self.data, p)
            pname = self.read_cstr(name_ptr)
            pattrs = self.read_cstr(attrs_ptr) or ""
            if pname:
                props[pname] = pattrs
            p += entsize
        return props

    def _read_method_list(self, list_ptr: int) -> dict:
        methods = {}
        off = self.vm_to_off(list_ptr)
        if off is None or off + 8 > len(self.data):
            return methods
        entsize_and_flags, count = struct.unpack_from("<II", self.data, off)
        is_small = bool(entsize_and_flags & 0x80000000)
        entsize = entsize_and_flags & 0xFFFC
        if count == 0 or count > 20000 or entsize < 12:
            return methods
        base_vm = 0
        for vmaddr, vmsize, fileoff, filesize in self.segments:
            if fileoff <= off < fileoff + filesize:
                base_vm = vmaddr + (off - fileoff)
                break
        if not base_vm:
            return methods

        p = off + 8
        entry_vm = base_vm + 8
        for _ in range(count):
            if p + entsize > len(self.data):
                break
            if is_small:
                name_rel, types_rel = struct.unpack_from("<ii", self.data, p)
                selref_addr = entry_vm + name_rel
                selref_off = self.vm_to_off(selref_addr)
                if selref_off is not None and selref_off + 8 <= len(self.data):
                    sel_ptr = struct.unpack_from("<Q", self.data, selref_off)[0]
                    s = self.read_cstr(sel_ptr)
                    t = self.read_cstr(entry_vm + 4 + types_rel) or ""
                    if s:
                        methods[s] = t
            else:
                name_ptr, types_ptr = struct.unpack_from("<QQ", self.data, p)
                s = self.read_cstr(name_ptr)
                t = self.read_cstr(types_ptr) or ""
                if s:
                    methods[s] = t
            p += entsize
            entry_vm += entsize
        return methods


def load_ipa_objc_index(path: str, include_symbols: bool = False):
    classes = {}  # name -> (inst_methods dict, cls_methods dict, super_name, props dict)
    defined_symbols = set()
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
                    defined_symbols.update(m.defined_symbols)
                    for cname, (im, cm, sup, pr) in m.classes.items():
                        if cname in classes:
                            ei, ec, es, ep = classes[cname]
                            ei.update(im)
                            ec.update(cm)
                            ep.update(pr)
                            if not es and sup:
                                classes[cname] = (ei, ec, sup, ep)
                        else:
                            classes[cname] = (dict(im), dict(cm), sup, dict(pr))
                    if m.external_cats:
                        pending_cats.append(m.external_cats)
    else:
        with open(path, "rb") as f:
            raw = f.read()
        m = MachOObjC(raw)
        if m.valid:
            parsed_bins = 1
            defined_symbols.update(m.defined_symbols)
            classes = m.classes
            if m.external_cats:
                pending_cats.append(m.external_cats)
    for ext_cats in pending_cats:
        for cname, (im, cm, pr) in ext_cats.items():
            if cname in classes:
                classes[cname][0].update(im)
                classes[cname][1].update(cm)
                classes[cname][3].update(pr)
            else:
                classes[cname] = (dict(im), dict(cm), None, dict(pr))
    if include_symbols:
        return classes, parsed_bins, defined_symbols
    return classes, parsed_bins


def method_encoding(classes, cls_name: str, is_cls_method: bool, sel: str):
    seen = set()
    cur = cls_name
    while cur and cur not in seen:
        seen.add(cur)
        entry = classes.get(cur)
        if not entry:
            return None
        inst_m, cls_m, sup, _props = entry
        table = cls_m if is_cls_method else inst_m
        if sel in table:
            return table[sel]
        cur = sup
    return None


def method_exists(classes, cls_name: str, is_cls_method: bool, sel: str) -> bool:
    return method_encoding(classes, cls_name, is_cls_method, sel) is not None


def property_attributes(classes, cls_name: str, prop_name: str):
    seen = set()
    cur = cls_name
    while cur and cur not in seen:
        seen.add(cur)
        entry = classes.get(cur)
        if not entry:
            return None
        _im, _cm, sup, props = entry
        if prop_name in props:
            return props[prop_name]
        cur = sup
    return None


def is_gpb_dynamic_selector(classes, cls_name: str, is_cls_method: bool, sel: str) -> bool:
    if is_cls_method or ":" in sel:
        return False
    seen = set()
    cur = cls_name
    is_gpb = False
    while cur and cur not in seen:
        seen.add(cur)
        entry = classes.get(cur)
        if not entry:
            break
        sup = entry[2]
        if sup == "GPBMessage" or cur == "GPBMessage":
            is_gpb = True
            break
        cur = sup
    if not is_gpb:
        return False
    return property_attributes(classes, cls_name, sel) is not None


def check_sig_tokens(enc: str, expected_ret: set, expected_args: list) -> bool:
    """Verify ObjC encoding has ret in expected_ret and args (after self,_cmd) matching expected_args sets."""
    tokens = parse_objc_type_tokens(enc)
    if len(tokens) != 3 + len(expected_args):
        return False
    if tokens[0] not in expected_ret:
        return False
    for idx, allowed in enumerate(expected_args):
        if tokens[3 + idx] not in allowed:
            return False
    return True


def verify_runtime_and_kchecks(classes, defined_symbols, repo_root: str):
    """Check dynamic ObjC runtime hooks (with type encodings), kChecks[], and C symbols."""
    errors = []
    warnings = []
    checked = 0

    # 1. Verify kChecks[] from WAImmortal/Tweak.x
    tweak_path = os.path.join(repo_root, "WAImmortal", "Tweak.x")
    kchecks = parse_kchecks(tweak_path)
    for cls_name, sel, is_cm in kchecks:
        checked += 1
        if not method_exists(classes, cls_name, is_cm, sel) and not is_gpb_dynamic_selector(classes, cls_name, is_cm, sel):
            errors.append(f"kChecks missing: {cls_name}.{'+' if is_cm else '-'}{sel}")

    # 2. Verify WAPBClientPayload_UserAgent @dynamic NSString properties (hooked by waimmortal_installClientPayloadHooks)
    for prop in ("osVersion", "osBuildNumber"):
        checked += 1
        attrs = property_attributes(classes, "WAPBClientPayload_UserAgent", prop)
        if not attrs or 'T@"NSString"' not in attrs:
            errors.append(f"dynamic property missing/wrong type: WAPBClientPayload_UserAgent.{prop} ({attrs!r})")

    # 3. Verify exact dynamic ObjC hooks & type encodings from WAVersionRuntime.h and Tweak.x
    # Format: (cls_name, is_cls_method, sel, expected_ret_set, [expected_arg_sets...], optional)
    dynamic_specs = [
        ("WAABProperties", False, "enable_calling_optic_camera_ios", BOOL_TYPES, [], False),
        ("WAABProperties", False, "ios_key_attestation_at_reg_rollout", SCALAR_INT_TYPES, [], False),
        ("WAABProperties", False, "ios_attestation_enabled", BOOL_TYPES, [], False),
        ("WAABProperties", False, "ban_appeals_app_attest_collection", BOOL_TYPES, [], False),
        ("WAABProperties", False, "ban_appeals_app_attest_collection_online", BOOL_TYPES, [], True),
        ("WAABProperties", False, "prevent_profile_photo_screenshot", BOOL_TYPES, [], False),
        ("WAABProperties", False, "ios_prevent_contact_info_profile_photo_screenshot", BOOL_TYPES, [], False),
        ("_TtC13WAAttestation34RegistrationAttestationManagerImpl", False, "clearCache", {"v"}, [], False),
        ("_TtC13WAAttestation34RegistrationAttestationManagerImpl", False, "attestationPayloadForRegistrationFor:", {"@"}, [{"@"}], False),
        ("_TtC13WAAttestation34RegistrationAttestationManagerImpl", False, "assertionFor:path:", {"@"}, [{"@"}, {"@"}], False),
        ("WAAttestationManager", False, "observeConnectionStateChanges", {"v"}, [], False),
        ("WAAttestationManager", False, "clear", {"v"}, [], False),
        ("WAFOASessionStatelessAdapterImpl", False, "httpLoggedOutUserAgent", {"@"}, [], False),
        ("WAFOASessionStatelessAdapterImpl", False, "httpUserAgentForABProperties:", {"@"}, [{"@"}], False),
        ("WAGraphQLHelpers", True, "facebookStyleUserAgent:", {"@"}, [{"@"}], False),
        ("WAGraphQLHelpers", True, "facebookStyleUserAgentWithUnprocessedLanguage:", {"@"}, [{"@"}], False),
        ("WAGraphQLHelpers", True, "waffleStyleUserAgent:", {"@"}, [{"@"}], False),
        ("WAGraphQLHelpers", True, "inAppSupportStyleUserAgent:", {"@"}, [{"@"}], False),
        ("WAGraphQLHelpers", True, "pitaStyleUserAgent:", {"@"}, [{"@"}], False),
        ("WAGraphQLHTTPUserAgent", True, "facebookStyleUserAgentWithAbProperties:", {"@"}, [{"@"}], False),
        ("WAGraphQLHTTPUserAgent", True, "facebookStyleUserAgentWithUnprocessedLanguageWithAbProperties:", {"@"}, [{"@"}], False),
        ("WAGraphQLHTTPUserAgent", True, "waffleStyleUserAgentWithAbProperties:", {"@"}, [{"@"}], False),
        ("WAGraphQLHTTPUserAgent", True, "inAppSupportStyleUserAgentWithAbProperties:", {"@"}, [{"@"}], False),
        ("WAGraphQLHTTPUserAgent", True, "pitaStyleUserAgentWithAbProperties:", {"@"}, [{"@"}], False),
        ("WAGraphQLHTTPUserAgent", True, "wamoSubStyleUserAgentWithAbProperties:", {"@"}, [{"@"}], False),
        ("WALogUploaderContextDependencies", False, "isDeviceJailbroken", BOOL_TYPES, [], False),
        ("WASafeModeLogUploaderDependencies", False, "isDeviceJailbroken", BOOL_TYPES, [], False),
        ("WASafeModeLogUploaderDependencies", False, "setDeviceJailbroken:", {"v"}, [BOOL_TYPES], False),
        ("WASafeModeLogUploaderDependencies", False,
         "initWithPreferences:currentProcessPreferences:notificationCenter:userLibraryDirectoryURL:primaryAccount:multiAccountEnabled:deviceJailbroken:",
         {"@"}, [{"@"}, {"@"}, {"@"}, {"@"}, BOOL_TYPES, BOOL_TYPES, BOOL_TYPES], False),
        ("METATerminationReporterTerminationReportMetricData", False, "osVersion", {"@"}, [], False),
        ("METATerminationReporterTerminationReportMetricData", False, "nextOSVersion", {"@"}, [], False),
        ("METATerminationReporterTerminationReportMetricData", False, "setNextOSVersion:", {"v"}, [{"@"}], False),
        ("WAMessage", False, "viewOnceCount", OBJ_OR_SCALAR_TYPES, [], False),
        ("WAMessage", False, "setViewOnceCount:", {"v"}, [OBJ_OR_SCALAR_TYPES], False),
        ("UITabBarController", False, "wa_setViewControllers:selectedIndex:", {"v"}, [{"@"}, {"Q", "q"}], False),
    ]
    for cls_name, is_cm, sel, ret_set, arg_sets, optional in dynamic_specs:
        checked += 1
        enc = method_encoding(classes, cls_name, is_cm, sel)
        label = f"{cls_name}.{'+' if is_cm else '-'}{sel}"
        if enc is None:
            if optional:
                warnings.append(f"optional dynamic hook absent: {label}")
            else:
                errors.append(f"dynamic hook missing: {label}")
        elif not check_sig_tokens(enc, ret_set, arg_sets):
            errors.append(f"dynamic hook type mismatch: {label} got encoding {enc!r}")

    # 4. RegistrationAttestationManagerImpl must expose prepare or prepareWithCompletion:
    checked += 1
    prep0 = method_encoding(classes, "_TtC13WAAttestation34RegistrationAttestationManagerImpl", False, "prepare")
    prep1 = method_encoding(classes, "_TtC13WAAttestation34RegistrationAttestationManagerImpl", False, "prepareWithCompletion:")
    prep0_ok = prep0 is not None and check_sig_tokens(prep0, {"v"}, [])
    prep1_ok = prep1 is not None and check_sig_tokens(prep1, {"v"}, [{"@"}])
    if not (prep0_ok or prep1_ok):
        errors.append("dynamic hook missing/mismatch: _TtC13WAAttestation34RegistrationAttestationManagerImpl.-prepare[WithCompletion:]")

    # 5. WARegistrationURLBuilder verificationCodeRequestURLWithBaseURL:method:jailbroken:*
    checked += 1
    reg_matched = False
    for reg_cls in ("_TtC14WARegistration24WARegistrationURLBuilder", "WARegistrationURLBuilder"):
        entry = classes.get(reg_cls)
        if not entry:
            continue
        for sel, enc in entry[0].items():
            if not sel.startswith("verificationCodeRequestURLWithBaseURL:method:jailbroken:"):
                continue
            tokens = parse_objc_type_tokens(enc)
            # tokens = [ret, self, _cmd, baseURL, method, jailbroken, ...] -> nArgs = len(tokens) - 1
            n_args = len(tokens) - 1
            if 10 <= n_args <= 16 and tokens[0] == "@" and tokens[5] in BOOL_TYPES:
                other_ok = all(tokens[idx] == "@" for idx in range(3, len(tokens)) if idx != 5)
                if other_ok:
                    reg_matched = True
                    break
        if reg_matched:
            break
    if not reg_matched:
        errors.append("dynamic hook missing/mismatch: WARegistrationURLBuilder.-verificationCodeRequestURLWithBaseURL:method:jailbroken:* (expected 10..16 args, '@' ret, bool jailbroken, '@' rest)")

    # 6. C symbols from WAVersionRuntime.h rebindings[]
    runtime_h = os.path.join(repo_root, "WAImmortal", "WAVersionRuntime.h")
    c_syms = parse_rebindings(runtime_h)
    for sym in c_syms:
        if sym in SYSTEM_C_SYMBOLS:
            continue
        checked += 1
        if sym not in defined_symbols:
            if sym in LEGACY_ALLOWED_C_SYMBOLS:
                warnings.append(f"allowlisted legacy C symbol absent: {sym}")
            else:
                errors.append(f"C symbol not defined in IPA: {sym}")

    return checked, errors, warnings


def main():
    parser = argparse.ArgumentParser(description="Check WAImmortal %hook and dynamic runtime targets against a decrypted IPA or Mach-O.")
    parser.add_argument("target", help="Path to decrypted .ipa or Mach-O binary")
    parser.add_argument("--tweak", action="append", default=[], help="Path to .x file (repeatable)")
    parser.add_argument("--strict", action="store_true", help="Also fail if any allowlisted legacy fallback selector or C symbol is missing")
    args = parser.parse_args()

    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    tweaks = args.tweak or [
        os.path.join(repo_root, "WAImmortal", "Tweak.x"),
        os.path.join(repo_root, "WAImmortal", "CoreHooks.x"),
        os.path.join(repo_root, "WAImmortal_Lite", "Tweak.x"),
    ]

    classes, bins, defined_symbols = load_ipa_objc_index(args.target, include_symbols=True)
    if not classes:
        print(f"ERROR: no ObjC classes parsed from {args.target}", file=sys.stderr)
        return 2

    print(f"Loaded {len(classes)} ObjC classes and {len(defined_symbols)} defined symbols from {bins} Mach-O image(s) in {os.path.basename(args.target)}")
    unexpected_total = 0
    legacy_total = 0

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
        checked_abi = 0
        missing_cls = []
        unexpected_sel = []
        abi_mismatches = []
        legacy_sel = []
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
            for is_cm, sel, decl_sig in methods:
                checked_sel += 1
                enc = method_encoding(classes, cls_name, is_cm, sel)
                key = f"{cls_name}.{'+' if is_cm else '-'}{sel}"
                if enc is None:
                    if sel in EXTERNAL_OVERRIDES:
                        inherited_external.append(key)
                    elif key in LEGACY_ALLOWED_SELECTORS:
                        legacy_sel.append(key)
                    else:
                        unexpected_sel.append(key)
                else:
                    checked_abi += 1
                    abi_err = check_hook_abi(enc, decl_sig)
                    if abi_err:
                        abi_mismatches.append(f"{key}: {abi_err}")
        print(f"\n[{rel}] {checked_cls} app classes, {checked_sel} selectors checked ({checked_abi} ABI encodings verified)")
        if missing_cls:
            print(f"  Unexpected missing classes ({len(missing_cls)}): {', '.join(missing_cls)}")
        if unexpected_sel:
            print(f"  Unexpected missing selectors ({len(unexpected_sel)}):")
            for s in unexpected_sel:
                print(f"    - {s}")
        if abi_mismatches:
            print(f"  ABI type mismatches ({len(abi_mismatches)}):")
            for s in abi_mismatches:
                print(f"    - {s}")
        if legacy_sel:
            print(f"  Allowlisted legacy selectors not in this IPA ({len(legacy_sel)}):")
            for s in legacy_sel:
                print(f"    - {s}")
        if inherited_external:
            print(f"  External UIKit/Foundation overrides not overridden directly ({len(inherited_external)}): {', '.join(inherited_external)}")
        if not missing_cls and not unexpected_sel and not abi_mismatches:
            print("  All non-legacy app classes, selectors and ABI encodings matched.")
        unexpected_total += len(missing_cls) + len(unexpected_sel) + len(abi_mismatches)
        legacy_total += len(legacy_sel)

    if not args.tweak:
        rt_checked, rt_errors, rt_warnings = verify_runtime_and_kchecks(classes, defined_symbols, repo_root)
        print(f"\n[Runtime ObjC hooks, kChecks & C symbols] {rt_checked} checks")
        if rt_errors:
            print(f"  Failures ({len(rt_errors)}):")
            for err in rt_errors:
                print(f"    - {err}")
        if rt_warnings:
            print(f"  Allowlisted/optional notes ({len(rt_warnings)}):")
            for w in rt_warnings:
                print(f"    - {w}")
        if not rt_errors:
            print("  All runtime ObjC hooks (including type encodings), kChecks and C symbols matched.")
        unexpected_total += len(rt_errors)
        legacy_total += len(rt_warnings)

    if unexpected_total > 0:
        print(f"\nFAIL: {unexpected_total} unexpected missing/mismatched hook(s)", file=sys.stderr)
        return 1
    if args.strict and legacy_total > 0:
        print(f"\nFAIL (--strict): {legacy_total} legacy/optional hook(s) missing", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
