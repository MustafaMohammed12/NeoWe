#!/usr/bin/env python3
"""Generate NeoWe app icon (1024 PNG) with stdlib only, if missing."""
import os, struct, zlib
path = os.path.join(os.path.dirname(__file__), "..", "NeoWe", "Assets.xcassets",
                    "AppIcon.appiconset", "icon-1024.png")
if os.path.exists(path) and os.path.getsize(path) > 1000:
    raise SystemExit(0)
S = 1024
rows = []
for y in range(S):
    row = bytearray(b"\x00")
    for x in range(S):
        # purple->teal diagonal gradient, white wifi-ish arcs + dot center-bottom
        t = (x + y) / (2 * S)
        r, g, b = int(124 + (0 - 124) * t), int(58 + (184 - 58) * t), int(237 + (166 - 237) * t)
        dx, dy = x - S / 2, y - S * 0.68
        d = (dx * dx + dy * dy) ** 0.5
        ang = dy < 0
        if ang and any(abs(d - rad) < 26 for rad in (150, 270, 390)):
            r = g = b = 255
        if d < 55:
            r = g = b = 255
        row += bytes((r, g, b))
    rows.append(bytes(row))
def chunk(tag, data):
    c = struct.pack(">I", len(data)) + tag + data
    return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
png = (b"\x89PNG\r\n\x1a\n"
       + chunk(b"IHDR", struct.pack(">IIBBBBB", S, S, 8, 2, 0, 0, 0))
       + chunk(b"IDAT", zlib.compress(b"".join(rows), 6))
       + chunk(b"IEND", b""))
os.makedirs(os.path.dirname(path), exist_ok=True)
open(path, "wb").write(png)
print("icon written", len(png))
