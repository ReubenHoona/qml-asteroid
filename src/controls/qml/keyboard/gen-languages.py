#!/usr/bin/env python3
# Copyright (C) 2026 eos
# SPDX-License-Identifier: BSD-3-Clause
#
# Generates qml/keyboard/LanguageKeyboards.js: the keyboard languages of
# WearKeyboard, as Gboard for Wear OS (stock CP3A,
# com.google.android.inputmethod.latin) defines them in its res/xml:
#   wear_ime_<x>.xml            a language: its tag, auto capitals, the space
#                               label, the prime / digit keyboards
#   wear_keyboard_*.xml         a keyboard: the body layout, the key mapping
#                               and the soft key lists it reads
#   wear_keymapping_body_*.xml  soft key id -> key place (key_pos_<row>_<col>),
#                               a second map for SHIFT
#   wear_softkeys_*.xml         a soft key: what it types, its long press set
#   res/layout/keyboard_*_input_area.xml  the key places of each row
#   res/layout/*_body.xml       the input area and the bottom row (with shift,
#                               with a symbol key, or space and delete only)
#   wear_keyboard_digit.xml, wear_keymapping_body_digit.xml
#                               the ?123 page: its punctuation row, by language
#                               (<if language>: Arabic, Persian, Urdu)
#   wear_keyboard_symbol2.xml   the =\< page of Arabic, Persian, Hebrew and Urdu
#                               (7/7/5 keys, keyboard_7_7_5_symbol_input_area;
#                               wear_keymapping_symbol_currency by language)
# Only what a key types and where it sits is kept.
#
# Usage: gen-languages.py <decomp>/resources/res > LanguageKeyboards.js
#        gen-languages.py --table <res>   one line per language (for notes)
#
# Left out: the transliteration keyboards (Latin keys and a model that turns
# them into another script), Japanese (12 key kana and conversion), Chinese
# (Pinyin, Cangjie, Zhuyin: conversion), the 9 key and Switchboard variants,
# and the number and password keyboards (WearKeyboard has its own).
import json
import os
import re
import sys
import unicodedata
import xml.etree.ElementTree as ET

A = "{http://schemas.android.com/apk/res/android}"
SKIP_IMES = re.compile(r"(transliteration|^ja$|^zh_|9key|switchboard|^number$|^password$)")

def ref(v):
    # "@xml/name" or "@+id/name" -> name
    return v.split("/", 1)[1] if v and "/" in v else v

class Res:
    def __init__(self, root):
        self.root = root
        self.cache = {}

    def xml(self, name):
        if name not in self.cache:
            self.cache[name] = ET.parse(os.path.join(self.root, "xml", name + ".xml")).getroot()
        return self.cache[name]

    def layout(self, name):
        return ET.parse(os.path.join(self.root, "layout", name + ".xml")).getroot()

def collect(res, name, out, seen=None):
    """Walk a keyboard definition and what it includes and merges: the body
    layout, the key mappings and the soft key lists of its views."""
    seen = seen if seen is not None else set()
    if name in seen:
        return
    seen.add(name)
    root = res.xml(name)
    for el in root.iter():
        tag = el.tag
        if tag == "include":
            href = ref(el.get("href"))
            if href.startswith("wear_keymapping_body") or href.startswith("wear_keymapping_symbol"):
                out["maps"].append(href)
            elif href.startswith("wear_keyboard") or href.startswith("wear_softkey"):
                if href == "wear_keyboard_base" or href == "wear_softkey_template":
                    continue
                collect(res, href, out, seen)
        elif tag == "merge":
            collect(res, ref(el.get("def")), out, seen)
        elif tag == "view":
            lay = el.get("layout")
            if lay and lay.endswith("_body") and el.get("type") not in ("header", "sweep"):
                out["body"] = ref(lay)
        elif tag == "softkeys":
            href = ref(el.get("href"))
            if href not in ("wear_softkeys_function", "wear_softkeys_shift"):
                out["softkeys"].append(href)
        elif tag == "key_mapping":
            out["inline_maps"].append(el)

def softkeys(res, names):
    keys = {}
    for n in names:
        for sk in res.xml(n).iter("softkey"):
            sid = ref(sk.get("id"))
            keys[sid] = sk
    return keys

def mapping(res, names, inline):
    plain, shifted = {}, {}
    def take(km):
        st = km.get("state") or ""
        target = shifted if "SHIFT" in st.split(",") else plain
        if st and "SHIFT" not in st.split(","):
            return
        for m in km.iter("mapping"):
            target[ref(m.get("view_id"))] = ref(m.get("key_id"))
    for n in names:
        root = res.xml(n)
        for inc in root.iter("include"):
            sub = ref(inc.get("href"))
            for km in res.xml(sub).iter("key_mapping"):
                take(km)
        for km in root.iter("key_mapping"):
            take(km)
    for km in inline:
        take(km)
    return plain, shifted

def body_rows(res, body):
    """The key places of each row of the body's input area, and its bottom row kind."""
    root = res.layout(body)
    rows = []
    bottom = None
    for inc in root.iter("include"):
        lay = ref(inc.get("layout"))
        if "input_area" in lay:
            area = res.layout(lay)
            for row in area:
                ids = [ref(k.get(A + "id")) for k in row if k.get(A + "id")]
                ids = [i for i in ids if i and i.startswith("key_pos_")]
                if ids:
                    rows.append(ids)
        elif "bottom_row" in lay:
            if lay.endswith("with_shift"):
                bottom = "shift"
            elif lay.endswith("with_symbol"):
                bottom = "symbol"
            else:
                bottom = "plain"
    return rows, bottom

def split(sk, attr):
    v = sk.get(attr)
    if v is None:
        return []
    sp = sk.get("splitter") or ","
    # a soft key's own list may say its splitter on the list element; "," by default
    return [x for x in v.split(sp) if x != ""]

def key_of(keys, sid):
    if sid is None or sid not in keys:
        return None
    sk = keys[sid]
    # what it types: press_data, or param_data of a key whose template sends a key code (",", ".", "-", "+", "/")
    data = sk.get("press_data")
    if data is None:
        data = sk.get("param_data")
    if data is None:
        return None
    label = sk.get("press_label") or sk.get("param_label") or data
    alts = split(sk, "long_press_data")
    labels = split(sk, "long_press_label")
    mi = sk.get("merge_index")
    if alts and mi is not None:
        at = int(mi)
        if data not in alts:
            alts = alts[:at] + [data] + alts[at:]
            if labels:
                labels = labels[:at] + [label] + labels[at:]
    if labels and len(labels) != len(alts):
        labels = []
    return {"d": data, "l": label, "a": alts, "al": labels}

def find_splitters(res, names):
    # the splitter of a soft key list applies to its keys
    for n in names:
        for lst in res.xml(n).iter("softkey_list"):
            sp = lst.get("splitter")
            if sp:
                for sk in lst.iter("softkey"):
                    if sk.get("splitter") is None:
                        sk.set("splitter", sp)

def keyboard(res, prime_def, merges):
    out = {"body": None, "maps": [], "softkeys": [], "inline_maps": []}
    collect(res, prime_def, out)
    for m in merges:
        collect(res, m, out)
    find_splitters(res, out["softkeys"])
    keys = softkeys(res, out["softkeys"])
    plain, shifted = mapping(res, out["maps"], out["inline_maps"])
    rows, bottom = body_rows(res, out["body"])
    krows = []
    for r in rows:
        kr = []
        for pos in r:
            lo = key_of(keys, plain.get(pos))
            up = key_of(keys, shifted.get(pos))
            if lo is None:
                kr.append(None)
                continue
            kr.append({"lo": lo, "up": up})
        krows.append(kr)
    sym = None
    if bottom == "symbol":
        lo = key_of(keys, plain.get("key_pos_bottom_symbol"))
        up = key_of(keys, shifted.get("key_pos_bottom_symbol"))
        sym = {"lo": lo, "up": up} if lo else None
    return {"body": out["body"], "maps": out["maps"], "softkeys": out["softkeys"],
            "rows": krows, "bottom": bottom, "symbol": sym}

def digits_of(res, digit_def, merges):
    """The ten digits of a language's digit page (1-9, 0), when it has its own."""
    if not merges:
        return ""
    out = {"body": None, "maps": [], "softkeys": [], "inline_maps": []}
    for m in merges:
        collect(res, m, out)
    if not out["inline_maps"] and not out["maps"]:
        return ""
    find_splitters(res, ["wear_softkeys_digit"])
    keys = softkeys(res, ["wear_softkeys_digit"] + out["softkeys"])
    plain, _ = mapping(res, out["maps"], out["inline_maps"])
    order = ["key_pos_0_0", "key_pos_0_1", "key_pos_0_2", "key_pos_0_3", "key_pos_0_4",
             "key_pos_1_0", "key_pos_1_1", "key_pos_1_2", "key_pos_1_3", "key_pos_1_4"]
    s = ""
    for p in order:
        k = key_of(keys, plain.get(p))
        if k is None:
            return ""
        s += k["d"]
    return s if s != "1234567890" else ""

def lang_match(cond, tag):
    """Gboard's language condition ("ar|fa|ur|az-IR") against a keyboard's tag: the tag itself, a tag under it
    ("ur" takes "ur-PK"), or a tag without a region under a condition of its language with one ("iw-IL" takes
    "iw", whose region is the system's)."""
    t = (tag or "").replace("_", "-")
    for tok in (cond or "").split("|"):
        tok = tok.strip().replace("_", "-")
        if not tok:
            continue
        if t == tok or t.startswith(tok + "-"):
            return True
        if "-" not in t and tok.split("-")[0] == t:
            return True
    return False

def cond_mapping(res, names, tag):
    """view id -> soft key id of the key mappings that apply to the language: Gboard's <if language>,
    <else_if language> and <else> chains (around a key_mapping or inside one, in included files too);
    the plain state only."""
    plain = {}
    def walk(el):
        taken = None
        for ch in el:
            if ch.tag == "if":
                taken = lang_match(ch.get("language"), tag)
                if taken:
                    walk(ch)
            elif ch.tag == "else_if":
                if taken is False and lang_match(ch.get("language"), tag):
                    taken = True
                    walk(ch)
            elif ch.tag == "else":
                if taken is False:
                    taken = True
                    walk(ch)
            else:
                taken = None
                if ch.tag == "key_mapping":
                    if not ch.get("state"):
                        walk(ch)
                elif ch.tag == "mapping":
                    plain[ref(ch.get("view_id"))] = ref(ch.get("key_id"))
                elif ch.tag == "include":
                    walk(res.xml(ref(ch.get("href"))))
                else:
                    walk(ch)
    for n in names:
        walk(res.xml(n))
    return plain

DIGIT_PUNCT = ["key_pos_2_0", "key_pos_2_1", "key_pos_2_2", "key_pos_2_3"]

def punct_of(res, tag, merges):
    """The ?123 page's punctuation row (its four keys after the =\\< key) for the language."""
    out = {"body": None, "maps": [], "softkeys": [], "inline_maps": []}
    collect(res, "wear_keyboard_digit", out)
    for m in merges:
        collect(res, m, out)
    find_splitters(res, out["softkeys"])
    keys = softkeys(res, out["softkeys"])
    plain = cond_mapping(res, out["maps"], tag)
    ks = [key_of(keys, plain.get(pos)) for pos in DIGIT_PUNCT]
    if any(k is None for k in ks):
        return None
    return [enc_key({"lo": k, "up": None}) for k in ks]

def symbols_of(res, tag, sym_def):
    """The rows of the =\\< page when the language has its own (wear_keyboard_symbol2), else None."""
    if sym_def != "wear_keyboard_symbol2":
        return None
    out = {"body": None, "maps": [], "softkeys": [], "inline_maps": []}
    collect(res, sym_def, out)
    body = None
    for v in res.xml(sym_def).iter("view"):
        if v.get("type") == "linear" and v.get("layout"):
            body = ref(v.get("layout"))
    rows, _ = body_rows(res, body)
    rows = [[pos for pos in r if re.match(r"key_pos_\d+_\d+$", pos)] for r in rows]
    find_splitters(res, out["softkeys"])
    keys = softkeys(res, out["softkeys"])
    plain = cond_mapping(res, out["maps"], tag)
    enc = []
    for r in rows:
        row = []
        for pos in r:
            k = key_of(keys, plain.get(pos))
            row.append(enc_key({"lo": k, "up": None}) if k else None)
        enc.append(row)
    return enc

def imes(res):
    out = []
    for f in sorted(os.listdir(os.path.join(res.root, "xml"))):
        m = re.match(r"wear_ime_(.+)\.xml$", f)
        if not m or SKIP_IMES.search(m.group(1)):
            continue
        root = res.xml(f[:-4])
        ime = root.find("ime")
        if ime is None:
            continue
        cls = ime.get("class", "").rsplit(".", 1)[-1]
        group = ime.find("keyboard_group")
        prime = digit = symbol = None
        for kb in group.findall("keyboard"):
            merges = [ref(x.get("def")) for x in kb.findall("merge")]
            if kb.get("type") == "prime":
                prime = (ref(kb.get("def")), merges)
            elif kb.get("type") == "digit":
                digit = (ref(kb.get("def")), merges)
            elif kb.get("type") == "symbol":
                symbol = ref(kb.get("def"))
        space = ""
        for it in ime.iter("item"):
            if ref(it.get("id")) == "extra_value_space_label":
                space = it.get("value") or ""
        out.append({
            "file": m.group(1),
            "tag": ime.get("language"),
            "cap": ime.get("auto_capital") == "true",
            "cls": cls,
            "variant": group.get("variant"),
            "space": space,
            "prime": prime,
            "digit": digit,
            "symbol": symbol,
        })
    return out

def defaults(res):
    root = ET.parse(os.path.join(res.root, "values", "arrays.xml")).getroot()
    arrays = {a.get("name"): [i.text for i in a.findall("item")] for a in root.findall("array")}
    country = dict(zip(arrays["default_country_locales_keys"], arrays["default_country_locales_values"]))
    language = dict(zip(arrays["default_language_locales_keys"], arrays["default_language_locales_values"]))
    return country, language

def enc_key(k):
    """A key: "x" (it types x, shift types x.toUpperCase(), no long press), else
    [lower, upper, [long press set], [upper long press set], [long press labels], label]
    with the trailing empty items dropped."""
    lo, up = k["lo"], k["up"]
    upd = up["d"] if up else lo["d"]
    simple_upper = upd == lo["d"].upper()
    if not lo["a"] and (not up or not up["a"]) and simple_upper and lo["l"] == lo["d"]             and (not up or up["l"] == up["d"]):
        return lo["d"]
    item = [lo["d"], "" if simple_upper else upd, lo["a"], up["a"] if up else [],
            lo["al"] if lo["al"] and lo["al"] != lo["a"] else [],
            lo["l"] if lo["l"] != lo["d"] else ""]
    while item and (item[-1] == "" or item[-1] == []):
        item.pop()
    return item

def js(v):
    """JSON as JS, with the invisible characters (format, control, private use, odd spaces) escaped"""
    out = []
    for ch in json.dumps(v, ensure_ascii=False):
        cat = unicodedata.category(ch)
        if cat in ("Cf", "Cc", "Co", "Zl", "Zp") or (cat == "Zs" and ch != " "):
            out.append("\\u%04x" % ord(ch))
        else:
            out.append(ch)
    return "".join(out)

RTL = ("ar", "fa", "iw", "he", "ur")

def main(argv):
    table = False
    if argv and argv[0] == "--table":
        table = True
        argv = argv[1:]
    res = Res(argv[0])
    country, language = defaults(res)
    boards = {}
    sigs = {}
    langs = []
    sym_boards = {}
    sym_sigs = {}
    # the ?123 punctuation row everyone else has (English (US)'s): only a language's own is written
    base_punct = None
    for ime in imes(res):
        if ime["tag"] == "en-US" and ime["digit"]:
            base_punct = punct_of(res, ime["tag"], ime["digit"][1])
    for ime in imes(res):
        kb = keyboard(res, *ime["prime"])
        rows = [[enc_key(k) if k else None for k in r] for r in kb["rows"]]
        sym = enc_key(kb["symbol"]) if kb["symbol"] else None
        sig = json.dumps([rows, kb["bottom"], sym], ensure_ascii=False)
        if sig not in sigs:
            # the board's name: its soft key list, and the body when one list serves two bodies
            base = kb["softkeys"][0].replace("wear_softkeys_input_", "") if kb["softkeys"] else ime["file"]
            name = base
            n = 2
            while name in boards:
                name = "%s%d" % (base, n)
                n += 1
            sigs[sig] = name
            boards[name] = {"rows": rows, "bottom": kb["bottom"], "body": kb["body"]}
            if sym is not None:
                boards[name]["symbol"] = sym
        digits = digits_of(res, *ime["digit"]) if ime["digit"] else ""
        entry = {"tag": ime["tag"], "kb": sigs[sig], "cap": ime["cap"]}
        if ime["space"]:
            entry["space"] = ime["space"]
        if digits:
            entry["digits"] = digits
        punct = punct_of(res, ime["tag"], ime["digit"][1]) if ime["digit"] else None
        if punct and punct != base_punct:
            entry["punct"] = punct
        sym_rows = symbols_of(res, ime["tag"], ime["symbol"])
        if sym_rows:
            ssig = json.dumps(sym_rows, ensure_ascii=False)
            if ssig not in sym_sigs:
                sname = ime["file"].split("_")[0]
                n = 2
                while sname in sym_boards:
                    sname = "%s%d" % (ime["file"].split("_")[0], n)
                    n += 1
                sym_sigs[ssig] = sname
                sym_boards[sname] = sym_rows
            entry["sym"] = sym_sigs[ssig]
        if ime["cls"] == "WearKoreanIme":
            entry["engine"] = "hangul"
        if ime["tag"].split("-")[0] in RTL:
            entry["rtl"] = True
        langs.append(entry)
        if table:
            letters = "".join("".join((k if isinstance(k, str) else k[0]) for k in r if k) for r in rows)
            print("%-8s %-10s %-26s %-7s rows %s %s" % (ime["tag"], sigs[sig], kb["body"], kb["bottom"],
                  "/".join(str(len(r)) for r in rows), letters))
    if table:
        return
    w = sys.stdout.write
    w("/*\n * GENERATED by gen-languages.py from Gboard for Wear OS's keyboard definitions (stock CP3A,\n"
      " * com.google.android.inputmethod.latin res/xml wear_ime_*, wear_keyboard_*, wear_keymapping_body_*,\n"
      " * wear_softkeys_*; res/layout keyboard_*_input_area, *_body; values/arrays.xml default_*_locales).\n"
      " * Do not edit; run: gen-languages.py <res> > LanguageKeyboards.js\n"
      " * SPDX-License-Identifier: BSD-3-Clause\n"
      " *\n"
      " * keyboards: name -> { rows: the letter rows, top first, each a list of key places, left to right\n"
      " *   (null: a place with no key, which still takes its share of the row); bottom: \"shift\" (shift,\n"
      " *   space, delete), \"symbol\" (a symbol key in place of shift) or \"plain\" (space and delete);\n"
      " *   symbol: that key }.\n"
      " * A key: \"x\" (types x; shift types x.toUpperCase(); no long press), or [lower, upper (\"\": the\n"
      " *   upper case of lower), [the long press set], [the upper case long press set], [the long press\n"
      " *   labels, when not the set], the key's label (when not what it types)]; trailing empty items are\n"
      " *   left out.\n"
      " * languages: { tag (BCP 47, Gboard's), kb, cap (capitals at the start of a sentence), space (the\n"
      " *   space bar's label with several languages, else the language code), digits (the ?123 page's\n"
      " *   1-9 and 0 when not 1234567890), punct (the ?123 page's four punctuation keys when not English's\n"
      " *   , ! ? .), sym (its =\\< page in symbolBoards when it has its own), engine (\"hangul\": jamo\n"
      " *   compose into syllables), rtl (written right to left) }.\n"
      " * symbolBoards: name -> the rows of a =\\< page of its own (wear_keyboard_symbol2: 7, 7 and 4 keys\n"
      " *   after the 1234 key), keys as above (a label when the key types its mirror: \"(\" types \")\").\n"
      " */\n.pragma library\n\n")
    w("var keyboards = {\n")
    names = sorted(boards)
    for i, n in enumerate(names):
        b = boards[n]
        w("    %s: { rows: [\n" % json.dumps(n))
        for j, r in enumerate(b["rows"]):
            w("        %s%s\n" % (js(r), "," if j + 1 < len(b["rows"]) else ""))
        w("    ], bottom: %s%s }%s  // %s\n" % (json.dumps(b["bottom"]),
          (", symbol: " + js(b["symbol"])) if "symbol" in b else "",
          "," if i + 1 < len(names) else "", b["body"]))
    w("}\n\n")
    w("var symbolBoards = {\n")
    snames = sorted(sym_boards)
    for i, n in enumerate(snames):
        w("    %s: [\n" % json.dumps(n))
        rows = sym_boards[n]
        for j, r in enumerate(rows):
            w("        %s%s\n" % (js(r), "," if j + 1 < len(rows) else ""))
        w("    ]%s\n" % ("," if i + 1 < len(snames) else ""))
    w("}\n\n")
    w("var languages = [\n")
    for i, e in enumerate(langs):
        w("    %s%s\n" % (js(e), "," if i + 1 < len(langs) else ""))
    w("]\n\n")
    w("/* The system locale -> the keyboard languages it turns on first (default_country_locales, by\n"
      " * language_region in lower case; default_language_locales, by language) */\n")
    w("var countryDefaults = %s\n" % json.dumps({k: v.split(",") for k, v in country.items()}, ensure_ascii=False))
    w("var languageDefaults = %s\n" % json.dumps(language, ensure_ascii=False))

if __name__ == "__main__":
    main(sys.argv[1:])
