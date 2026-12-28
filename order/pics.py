#!/usr/bin/env python3
# SPDX-FileCopyrightText: Copyright the OST contributors
# SPDX-License-Identifier: MIT
"""pics.py <out.tgz> <folder>...: each folder's pictures in 64 colours, packed."""
import io, os, sys, tarfile
from PIL import Image
with tarfile.open(sys.argv[1], "w:gz") as t:
    for d in sys.argv[2:]:
        for f in sorted(os.listdir(f"{d}/shots")):
            b = io.BytesIO()
            Image.open(f"{d}/shots/{f}").convert("RGB").quantize(64).save(b, "PNG", optimize=True)
            i = tarfile.TarInfo(f"{d}/{f}"); i.size = b.tell(); b.seek(0); t.addfile(i, b)
