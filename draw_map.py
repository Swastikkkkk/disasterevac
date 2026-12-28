"""
Draws docs/reroute.svg, the picture in the README, from the real building map.

It runs the same search rule as Pathfinder.swift on venue.json: skip blocked
points, then take the shortest way to any exit that is left.

Run: python3 draw_map.py
"""
import heapq
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
VENUE = json.loads((ROOT / "DisasterAR/Resources/venue.json").read_text())
POINTS = {p["id"]: p for p in VENUE["waypoints"]}
START, HAZARD = "L1_R204", "L1_EXIT_N"

W, H, PANEL = 1200, 620, 552
BG, CARD, FLOOR, LINE, INK, MUTED, WARN = "#0b0b0d", "#141417", "#26262c", "#2a2a30", "#f5f5f7", "#9a9aa3", "#f0b429"
FONT = "-apple-system, BlinkMacSystemFont, 'SF Pro Display', Poppins, 'Segoe UI', sans-serif"
# where each label sits relative to its point: dx, dy, anchor
LABELS = {
    "L1_ENTRANCE": (0, 34, "middle"), "L1_R201": (0, 34, "middle"), "L1_R204": (0, -24, "middle"),
    "L1_WASH": (0, -22, "middle"), "L1_STAIR": (-6, -24, "middle"), "L1_EXIT_N": (0, -24, "middle"),
    "L1_EXIT_W": (0, 34, "middle"),
}


def way_out(start, blocked):
    links = {}
    for e in VENUE["edges"]:
        links.setdefault(e["from"], []).append((e["to"], e["distance"]))
        links.setdefault(e["to"], []).append((e["from"], e["distance"]))
    queue, seen = [(0.0, start, [start])], set()
    while queue:
        metres, here, path = heapq.heappop(queue)
        if here in seen:
            continue
        seen.add(here)
        if POINTS[here]["kind"] == "exit":
            return metres, path
        for nxt, d in links.get(here, []):
            if nxt not in blocked and nxt not in seen:
                heapq.heappush(queue, (metres + d, nxt, path + [nxt]))
    return None


def panel(x0, title, note, path, hazard=None):
    def xy(pid):
        p = POINTS[pid]
        return x0 + PANEL / 2 + p["x"] * 14.5, 510 - p["y"] * 16.5

    def text(x, y, s, size=15, fill=INK, weight=400, anchor="start"):
        return (f'<text x="{x:.0f}" y="{y:.0f}" font-size="{size}" fill="{fill}" '
                f'font-weight="{weight}" text-anchor="{anchor}">{s}</text>')

    out = [f'<rect x="{x0}" y="32" width="{PANEL}" height="{H - 64}" rx="24" fill="{CARD}" stroke="{LINE}"/>',
           text(x0 + 32, 80, title, 24, weight=600), text(x0 + 32, 108, note, 16, MUTED)]
    for e in VENUE["edges"]:
        (a, b), (c, d) = xy(e["from"]), xy(e["to"])
        out.append(f'<path d="M{a:.0f} {b:.0f}L{c:.0f} {d:.0f}" stroke="{FLOOR}" stroke-width="26" stroke-linecap="round"/>')
    line = " ".join(f"{a:.0f},{b:.0f}" for a, b in map(xy, path))
    out.append(f'<polyline points="{line}" fill="none" stroke="{INK}" stroke-width="5" '
               f'stroke-linecap="round" stroke-linejoin="round" marker-end="url(#tip)"/>')
    for pid, p in POINTS.items():
        x, y = xy(pid)
        if pid == hazard:
            out.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="20" fill="none" stroke="{WARN}" stroke-width="2"/>')
            out.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="8" fill="{WARN}"/>')
        elif pid == path[0]:
            out.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="10" fill="{INK}"/>')
        elif pid != path[-1]:
            out.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="4" fill="#6b6b75"/>')
        if pid in LABELS:
            dx, dy, anchor = LABELS[pid]
            on = pid in (path[0], path[-1])
            colour = WARN if pid == hazard else INK if on else MUTED
            out.append(text(x + dx, y + dy, p["label"].replace(" Emergency", ""), 14, colour, 600 if on else 400, anchor))
    return out


def main():
    before, after = way_out(START, set()), way_out(START, {HAZARD})
    names = [POINTS[r[1][-1]]["label"].replace(" Emergency", "").lower() for r in (before, after)]
    svg = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" font-family="{FONT}">',
           f'<defs><marker id="tip" viewBox="0 0 10 10" refX="7" refY="5" markerWidth="4" markerHeight="4" orient="auto">'
           f'<path d="M0 0L10 5L0 10z" fill="{INK}"/></marker></defs>',
           f'<rect width="{W}" height="{H}" rx="32" fill="{BG}"/>']
    svg += panel(32, "You are in Room 204", f"Nearest way out: {names[0]}, {before[0]:.0f} m", before[1])
    svg += panel(W - 32 - PANEL, "Fire reported at the north exit", f"New way out: {names[1]}, {after[0]:.0f} m", after[1], HAZARD)
    svg.append("</svg>")
    (ROOT / "docs").mkdir(exist_ok=True)
    (ROOT / "docs/reroute.svg").write_text("\n".join(svg))
    print(before, after, sep="\n")


if __name__ == "__main__":
    main()
