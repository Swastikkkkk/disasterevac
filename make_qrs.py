#!/usr/bin/env python3
"""
Generate printable QR PNGs for every waypoint in DisasterAR/Resources/venue.json.
Each QR encodes that node's JSON payload, which the app decodes to locate you.

Usage:
    pip install "qrcode[pil]"
    python3 make_qrs.py
Outputs PNGs into ./qr_codes/ — print them and stick on walls at the grid spacing.
"""
import json
import os

try:
    import qrcode
except ImportError:
    raise SystemExit('Run: pip install "qrcode[pil]"')

HERE = os.path.dirname(os.path.abspath(__file__))
VENUE = os.path.join(HERE, "DisasterAR", "Resources", "venue.json")
OUT = os.path.join(HERE, "qr_codes")
os.makedirs(OUT, exist_ok=True)

with open(VENUE, "r", encoding="utf-8") as f:
    venue = json.load(f)

for wp in venue["waypoints"]:
    # Compact payload the app expects (matches QRPayload.swift).
    payload = {
        "id": wp["id"],
        "x": wp["x"],
        "y": wp["y"],
        "level": wp["level"],
        "heading": wp["heading"],
    }
    text = json.dumps(payload, separators=(",", ":"))
    img = qrcode.make(text)
    path = os.path.join(OUT, f'{wp["id"]}.png')
    img.save(path)
    print(f'{wp["label"]:28s} -> {path}')

print(f"\nDone. {len(venue['waypoints'])} QR codes written to {OUT}")
