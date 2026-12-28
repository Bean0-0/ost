#!/usr/bin/env python3
# SPDX-FileCopyrightText: Copyright the OST contributors
# SPDX-License-Identifier: MIT
"""madeup.py <file>: a made-up Arabic string table for OST: every English text of ids.json, letter by letter in Arabic letters. No text
in it is anybody's translation; it only has the script and the lengths. Its header is the current one, so OST asks no server."""
import json, re, sys
ROOT = "desktop/i18n/"
raw = open(ROOT + "ids.json", "rb").read()
h = 0xCBF29CE484222325
for b in raw:
    h = ((h ^ b) * 0x100000001B3) & 0xFFFFFFFFFFFFFFFF
LETTERS = dict(zip("abcdefghijklmnopqrstuvwxyz", "ابجديفغهيجكلمنوبقرستوفوكيز"))
KEEP = re.compile(r"(<[^>]*>|%L?\d+|%n|\{[^}]*\}|&#?\w+;)")
def arabic(text):
    return "".join(p if i % 2 else "".join(LETTERS.get(c.lower(), c) for c in p) for i, p in enumerate(KEEP.split(text)))
strings = {row[2]: arabic(row[0]) for row in json.loads(raw) if not (len(row) > 4 and row[4])}
version = json.load(open(ROOT + "teams_resources.json"))["teamsVersion"]
json.dump({"teamsVersion": version, "ids": f"{h:016x}", "locale": "ar-sa", "strings": strings}, open(sys.argv[1], "w"), ensure_ascii=False)
print("made-up texts", len(strings), "fingerprint", f"{h:016x}")
