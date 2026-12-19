#!/usr/bin/env python3
# Copyright 2026 Leo Cheng
# SPDX-License-Identifier: Apache-2.0
"""Generate the layered papercut stage pieces used by the documentation site.

The scenery is built from cut-paper primitives: each cloud is a union of lobes
with a paper gradient, an inner bevel (light rim top-left, shade bottom-right)
and a soft drop shadow; each wave is a torn strip of paper with a lit top edge.
Everything is deterministic so the committed SVGs can be regenerated verbatim.

Usage: python3 scripts/gen_stage.py
"""

import math
import pathlib
import random

ROOT = pathlib.Path(__file__).resolve().parent.parent
ASSETS = ROOT / "docs" / "assets"

# Low-saturation Morandi paper tones: (highlight, body, shade)
TONES = {
    "cream": ("#fdf6e9", "#f2e4cc", "#d8c3a2"),
    "oat": ("#f3e7d2", "#e5d2b3", "#c7ae89"),
    "sand": ("#ecd4ae", "#d6b384", "#b48a5c"),
    "clay": ("#d9ab88", "#be8d69", "#9a6c4e"),
    "paper": ("#f3ead8", "#f1e6d4", "#eee2ce"),
    "rose": ("#dfc0b1", "#c8a092", "#a67968"),
    "moss": ("#bcc8b3", "#99aa90", "#788a71"),
    "mist": ("#a9c2cf", "#829fae", "#5c7a8a"),
    "slate": ("#7394a7", "#527486", "#38576a"),
    "deep": ("#3f5d6e", "#2c4757", "#1d3442"),
    "pine": ("#52707d", "#395966", "#25404c"),
}


H_WAVE = 250


def f(v):
    return f"{v:.1f}"


def shade_cloud(cid, circles, ellipse, tone):
    """One cloud: gradient body, clipped bevel highlights, soft drop shadow."""
    light, body, dark = TONES[tone]
    xs = [c[0] + c[2] for c in circles] + [ellipse[0] + ellipse[2]]
    ys = [c[1] + c[2] for c in circles] + [ellipse[1] + ellipse[3]]
    x0 = min(c[0] - c[2] for c in circles + [ellipse])
    y0 = min(c[1] - c[2] for c in circles + [ellipse])
    x1 = max(xs)
    y1 = max(ys)
    shapes = "".join(
        f'<circle cx="{f(cx)}" cy="{f(cy)}" r="{f(r)}"/>' for cx, cy, r in circles
    )
    base = f'<ellipse cx="{f(ellipse[0])}" cy="{f(ellipse[1])}" rx="{f(ellipse[2])}" ry="{f(ellipse[3])}"/>' + shapes
    return f'''<g filter="url(#shadow)">
<g fill="url(#g-{cid})">{base}</g>
<g clip-path="url(#cp-{cid})">
<g fill="#fff8ec" opacity="0.34" transform="translate(-3.2,-4.6)">{base}</g>
<g fill="#1b1109" opacity="0.13" transform="translate(4.6,6.4)">{base}</g>
</g>
<defs>
<linearGradient id="g-{cid}" gradientUnits="userSpaceOnUse" x1="{f(x0)}" y1="{f(y0)}" x2="{f(x1)}" y2="{f(y1)}">
<stop offset="0" stop-color="{light}"/>
<stop offset="0.5" stop-color="{body}"/>
<stop offset="1" stop-color="{dark}"/>
</linearGradient>
<clipPath id="cp-{cid}">{base}</clipPath>
</defs>
</g>'''


def cloud_lobes(rng, cx, cy, w, h):
    """Lobes of a cumulus cloud whose box is centred at (cx, cy)."""
    j = lambda s: rng.uniform(-s, s)
    lobes = [
        (-0.34 + j(0.03), 0.06 + j(0.03), 0.24 + j(0.02)),
        (-0.16 + j(0.03), -0.16 + j(0.03), 0.31 + j(0.02)),
        (0.06 + j(0.02), -0.24 + j(0.02), 0.34 + j(0.02)),
        (0.28 + j(0.03), -0.12 + j(0.03), 0.29 + j(0.02)),
        (0.42 + j(0.02), 0.08 + j(0.03), 0.20 + j(0.02)),
    ]
    circles = [(cx + ux * w, cy + uy * h, r * h) for ux, uy, r in lobes]
    ellipse = (cx + 0.02 * w, cy + 0.16 * h, 0.46 * w, 0.22 * h)
    return circles, ellipse


def cloud_bank(corner):
    """A fan of cloud layers pouring in from one corner of a dark stage.

    Each cloud is laid out in corner coordinates (0,0 is the paper corner) and
    nudged so its inner edge stays inside the canvas; only the two screen-edge
    sides are allowed to bleed, which is what makes the bank read as a sheet
    that continues off the stage.
    """
    W, H = 760, 660
    rng = random.Random({"tl": 11, "tr": 23, "bl": 37, "br": 41}[corner])
    shade = {"tl": lambda x, y: (x, y), "tr": lambda x, y: (W - x, y),
             "bl": lambda x, y: (x, H - y), "br": lambda x, y: (W - x, H - y)}[corner]
    out = []
    idx = 0

    def add(x, y, w, tone, squash=0.6):
        nonlocal idx
        h = w * squash
        circles, ellipse = cloud_lobes(rng, 0.0, 0.0, w, h)
        max_x = max([c[0] + c[2] for c in circles] + [ellipse[0] + ellipse[2]])
        max_y = max([c[1] + c[2] for c in circles] + [ellipse[1] + ellipse[3]])
        # keep the inner side clear of the canvas edge (with room for the shadow);
        # only the two screen-edge sides may bleed
        pad_x = 22 + rng.uniform(0, 54)
        pad_y = 22 + rng.uniform(0, 54)
        nx = min(x, W - pad_x - max_x)
        ny = min(y, H - pad_y - max_y)
        circles = [(cx + nx, cy + ny, r) for cx, cy, r in circles]
        ellipse = (ellipse[0] + nx, ellipse[1] + ny, ellipse[2], ellipse[3])
        fcircles = [(*shade(cx, cy), r) for cx, cy, r in circles]
        fell = (*shade(ellipse[0], ellipse[1]), ellipse[2], ellipse[3])
        out.append(shade_cloud(f"{corner}-{idx}", fcircles, fell, tone))
        idx += 1

    # 1. far sheet: deep blue-grey clouds spilling furthest into the opening
    for i, (x, w) in enumerate(((754, 216), (682, 246), (600, 268), (508, 280), (410, 268))):
        add(x - w * 0.22, -30 + i * 6, w, "deep" if i < 3 else "pine", 0.56)
    for i, (y, w) in enumerate(((650, 216), (578, 246), (496, 268), (404, 280), (306, 268))):
        add(-30 + i * 6, y - w * 0.22, w, "deep" if i < 3 else "pine", 0.56)

    # 2. cool slope: slate and mist clouds that peek past the warm sheet at the hem
    for x, y, w, tone in ((744, 4, 198, "slate"), (664, 12, 224, "mist"), (576, 24, 240, "slate"),
                          (484, 30, 246, "mist"), (392, 46, 236, "slate"), (300, 26, 228, "mist"),
                          (216, 44, 220, "pine")):
        add(x - w * 0.22, y, w, tone, 0.58)
    for y, x, w, tone in ((642, -4, 198, "slate"), (562, 10, 224, "mist"), (474, 22, 240, "slate"),
                          (382, 28, 246, "mist"), (290, 44, 236, "slate"), (198, 24, 228, "mist")):
        add(x, y - w * 0.22, w, tone, 0.58)

    # 3. warm paper: sand, clay and rose sheets wrapping the fold
    for x, y, w, tone in ((660, 34, 200, "clay"), (576, 46, 224, "sand"), (486, 52, 232, "clay"),
                          (392, 74, 228, "rose"), (300, 54, 222, "sand"), (210, 78, 214, "clay")):
        add(x - w * 0.22, y, w, tone, 0.6)
    for y, x, w, tone in ((580, 6, 200, "clay"), (494, 44, 224, "sand"), (402, 48, 232, "clay"),
                          (308, 70, 226, "rose"), (216, 52, 220, "sand")):
        add(x, y - w * 0.22, w, tone, 0.6)

    # 4. near sheet: big cream and oat clouds carrying the light
    for x, y, w, tone in ((648, 68, 188, "cream"), (566, 80, 210, "oat"), (476, 92, 208, "cream"),
                          (390, 116, 204, "oat"), (312, 102, 204, "cream"), (228, 122, 204, "oat")):
        add(x - w * 0.22, y, w, tone, 0.6)
    for y, x, w, tone in ((580, 60, 190, "cream"), (498, 74, 210, "oat"), (414, 86, 208, "cream"),
                          (330, 108, 202, "oat"), (250, 96, 200, "cream")):
        add(x, y - w * 0.22, w, tone, 0.6)

    # 5. corner body: stacked warm sheets filling the fold
    add(70, 88, 280, "sand", 0.64)
    add(204, 66, 246, "oat", 0.62)
    add(50, 212, 268, "oat", 0.64)
    add(158, 190, 234, "clay", 0.62)
    add(58, 340, 236, "sand", 0.62)
    add(226, 292, 200, "oat", 0.62)
    add(84, 452, 202, "oat", 0.62)

    # 6. small front puffs: cream and rose accents scattered along the hem
    for x, y, w, tone in ((360, 26, 118, "cream"), (284, 30, 110, "rose"), (206, 24, 112, "cream"),
                          (32, 284, 112, "rose"), (12, 400, 116, "cream"), (144, 404, 126, "cream"),
                          (300, 176, 124, "rose"), (470, 150, 128, "cream"), (612, 96, 118, "rose")):
        add(x - w * 0.22, y, w, tone, 0.66)

    body = "\n".join(out)
    corner_name = {"tl": "top left", "tr": "top right", "bl": "bottom left", "br": "bottom right"}[corner]
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" aria-hidden="true">
<title>Papercut cloud bank, {corner_name}</title>
<defs>
<filter id="shadow" x="-25%" y="-25%" width="150%" height="165%">
<feDropShadow dx="2.5" dy="7" stdDeviation="6" flood-color="#081118" flood-opacity="0.46"/>
</filter>
</defs>
{body}
</svg>
'''


def wave_strip(rng, base_y, amp, wavelength, phase, drift, floor=H_WAVE):
    """A torn strip of paper: smooth crests as a closed path with a top rim."""
    pts = []
    x = -40.0
    while x <= 1480.0:
        t = (x / wavelength) * math.tau + phase
        y = base_y + math.sin(t) * amp + math.sin(t * 0.47 + 1.3) * amp * 0.36 + drift * (x / 1440.0)
        pts.append((x, y))
        x += 26.0
    d = f"M -40 {f(pts[0][1])}"
    for i in range(1, len(pts) - 2, 2):
        p0, p1, p2 = pts[i], pts[i + 1], pts[i + 2]
        d += f" C {f(p1[0])} {f(p1[1])} {f(p2[0])} {f(p2[1])} {f(p2[0])} {f(p2[1])}"
    last = pts[-1]
    d += f" L {f(last[0])} {f(last[1])} L 1480 {floor + 10} L -40 {floor + 10} Z"
    # rim along the crest
    rim = f"M -40 {f(pts[0][1])}"
    for i in range(1, len(pts) - 2, 2):
        p2 = pts[i + 2]
        rim += f" L {f(p2[0])} {f(p2[1])}"
    return d, rim


def waves():
    rng = random.Random(77)
    layers = [
        # (base_y, amp, wavelength, phase, drift, tone, rim opacity)
        (94, 22, 300, 0.4, 18, "deep", 0.14),
        (116, 24, 250, 2.1, -12, "pine", 0.18),
        (138, 22, 220, 4.0, 16, "slate", 0.22),
        (160, 20, 280, 1.2, -10, "mist", 0.26),
        (182, 18, 200, 3.1, 12, "clay", 0.28),
        (202, 16, 236, 5.2, -8, "sand", 0.34),
        (222, 14, 190, 0.9, 10, "oat", 0.38),
        (244, 12, 220, 2.7, -6, "cream", 0.44),
        (264, 10, 260, 4.4, 4, "paper", 0.30),
    ]
    parts = []
    defs = []
    for i, (by, amp, wl, ph, drift, tone, rim_op) in enumerate(layers):
        light, body, dark = TONES[tone]
        d, rim = wave_strip(rng, by, amp, wl, ph, drift)
        defs.append(f'''<linearGradient id="wg-{i}" gradientUnits="userSpaceOnUse" x1="0" y1="{by - amp}" x2="0" y2="{H_WAVE}">
<stop offset="0" stop-color="{light}"/>
<stop offset="0.35" stop-color="{body}"/>
<stop offset="1" stop-color="{dark}"/>
</linearGradient>''')
        parts.append(f'''<g filter="url(#wsh)">
<path d="{d}" fill="url(#wg-{i})"/>
<path d="{rim}" fill="none" stroke="#fff6e6" stroke-width="2.2" stroke-linecap="round" opacity="{rim_op}"/>
</g>''')
    body = "\n".join(parts)
    d = "\n".join(defs)
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1440 {H_WAVE}" preserveAspectRatio="xMidYMax slice" aria-hidden="true">
<title>Layered papercut wave strips</title>
<defs>
{d}
<filter id="wsh" x="-6%" y="-30%" width="112%" height="170%">
<feDropShadow dx="0" dy="-5" stdDeviation="6" flood-color="#060d13" flood-opacity="0.34"/>
</filter>
</defs>
{body}
</svg>
'''


def ink_wash():
    """A dark ink-wash sky for the stage: layered washes, mist and a far moon halo."""
    return '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
<title>Night ink-wash backdrop with a soft moon halo</title>
<defs>
<radialGradient id="sky" cx="58%" cy="38%" r="78%">
<stop offset="0" stop-color="#2f4b59"/>
<stop offset="0.45" stop-color="#1e333f"/>
<stop offset="1" stop-color="#0e1a22"/>
</radialGradient>
<radialGradient id="moon" cx="50%" cy="50%" r="50%">
<stop offset="0" stop-color="#f6e3bf" stop-opacity="0.85"/>
<stop offset="0.42" stop-color="#efd3a4" stop-opacity="0.42"/>
<stop offset="0.72" stop-color="#d9b98e" stop-opacity="0.14"/>
<stop offset="1" stop-color="#d9b98e" stop-opacity="0"/>
</radialGradient>
<radialGradient id="mist" cx="50%" cy="50%" r="50%">
<stop offset="0" stop-color="#c7d8dc" stop-opacity="0.30"/>
<stop offset="0.6" stop-color="#9bb8c3" stop-opacity="0.12"/>
<stop offset="1" stop-color="#9bb8c3" stop-opacity="0"/>
</radialGradient>
<radialGradient id="inkA" cx="50%" cy="50%" r="50%">
<stop offset="0" stop-color="#3c6272" stop-opacity="0.55"/>
<stop offset="0.65" stop-color="#2c4d5c" stop-opacity="0.24"/>
<stop offset="1" stop-color="#2c4d5c" stop-opacity="0"/>
</radialGradient>
<radialGradient id="inkB" cx="50%" cy="50%" r="50%">
<stop offset="0" stop-color="#0a1319" stop-opacity="0.6"/>
<stop offset="0.7" stop-color="#0a1319" stop-opacity="0.25"/>
<stop offset="1" stop-color="#0a1319" stop-opacity="0"/>
</radialGradient>
<filter id="soft" x="-30%" y="-30%" width="160%" height="160%">
<feGaussianBlur stdDeviation="34"/>
</filter>
<filter id="grain">
<feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="7" stitchTiles="stitch"/>
<feColorMatrix type="saturate" values="0"/>
</filter>
</defs>
<rect width="1600" height="1000" fill="url(#sky)"/>
<circle cx="980" cy="330" r="380" fill="url(#moon)"/>
<circle cx="980" cy="320" r="118" fill="#f4e1bd" opacity="0.16"/>
<g filter="url(#soft)">
<ellipse cx="330" cy="240" rx="520" ry="280" fill="url(#inkA)" opacity="0.85"/>
<ellipse cx="1260" cy="660" rx="560" ry="320" fill="url(#inkB)" opacity="0.8"/>
<ellipse cx="700" cy="820" rx="640" ry="260" fill="url(#inkA)" opacity="0.7"/>
<ellipse cx="220" cy="660" rx="380" ry="200" fill="url(#mist)" opacity="0.85"/>
<ellipse cx="1210" cy="160" rx="360" ry="170" fill="url(#mist)" opacity="0.5"/>
<ellipse cx="900" cy="470" rx="420" ry="210" fill="url(#inkB)" opacity="0.35"/>
</g>
<rect width="1600" height="1000" filter="url(#grain)" opacity="0.06"/>
<rect width="1600" height="1000" fill="url(#vig)"/>
<defs>
<radialGradient id="vig" cx="50%" cy="46%" r="72%">
<stop offset="0.55" stop-color="#08121a" stop-opacity="0"/>
<stop offset="1" stop-color="#08121a" stop-opacity="0.62"/>
</radialGradient>
</defs>
</svg>
'''


def main():
    ASSETS.mkdir(parents=True, exist_ok=True)
    files = {
        "stage-ink.svg": ink_wash(),
        "stage-waves.svg": waves(),
    }
    for corner in ("tl", "tr", "bl", "br"):
        files[f"stage-cloud-{corner}.svg"] = cloud_bank(corner)
    for name, text in files.items():
        (ASSETS / name).write_text(text, encoding="utf-8", newline="\n")
        print(f"wrote docs/assets/{name} ({len(text)} bytes)")


if __name__ == "__main__":
    main()
