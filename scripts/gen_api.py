#!/usr/bin/env python3
# Copyright 2026 Leo Cheng
# SPDX-License-Identifier: Apache-2.0
"""Generate docs/api.html and docs/assets/stats.js from docs/api.template.html,
each package's pkg.generated.mbti interface file, and the `///` comments in its sources.

Usage: python3 scripts/gen_api.py
"""

import html
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TEMPLATE = ROOT / "docs" / "api.template.html"
OUT = ROOT / "docs" / "api.html"
STATS = ROOT / "docs" / "assets" / "stats.js"

PACKAGES = [
    ("moonbitstack/moongame", "pkg-root",
     "The facade: create an empty application or one preloaded with the four built-in plugins."),
    ("moonbitstack/moongame/app", "pkg-app",
     "Application assembly: the App runtime, plugins, fixed-step loop, config resolution, session lifetime and frame pipeline."),
    ("moonbitstack/moongame/asset", "pkg-asset",
     "Path-keyed asset store with generation-tracked hot reload and validated WAV / GLB loading."),
    ("moonbitstack/moongame/scene", "pkg-scene",
     "Scene graph over the component world with hierarchical transform propagation."),
    ("moonbitstack/moongame/phys", "pkg-phys",
     "2D and 3D physics simulations with pose interpolation, raycasts, collision events, rollback frame ledger, navmesh, and AI brain wrappers."),
    ("moonbitstack/moongame/input", "pkg-input",
     "Typed action mapping with chords, input buffering, deadzone remapping, rollback bit packing, and multi-device normalization."),
    ("moonbitstack/moongame/d2", "pkg-d2",
     "2D suite: Z/Y-sorted sprite auto-batching, texture atlases, nine-slice panels, chunked animated tilemaps, cameras, parallax, and 2D lighting."),
    ("moonbitstack/moongame/d3", "pkg-d3",
     "3D render queue, PBR/Toon materials, glTF scene spawner, skeletal animation FSM, foot-plant IK, and spring-bone driver."),
    ("moonbitstack/moongame/editor", "pkg-editor",
     "Toggleable runtime editor state, entity inspector, timeline scrubber, profiler stats, gizmo drag helpers, and structured AI command dispatch."),
    ("moonbitstack/moongame/spec", "pkg-spec",
     "Shared contracts: frame stages, the fixed-step clock, asset handles, 2D transforms, the plugin registry and the open Plugin trait."),
    ("moonbitstack/moongame/slice", "pkg-slice",
     "A deterministic playable PaddleArena slice with lives, game over, restart, snapshots, rollback checks and four render backends."),
    ("moonbitstack/moongame/laws", "pkg-laws",
     "Proof laws for fixed-step bounds, stage ordering, reload generations, plugin counts and non-negative substeps."),
]

DECL_SRC = re.compile(
    r"^pub(?:\([a-z]+\))?\s+(?:async\s+)?(?:fn(?:\[[^\]]*\])?|let|struct|enum|suberror|trait|type)\s+([A-Za-z_]\w*(?:::[A-Za-z_]\w*)?)"
)
IMPL_SRC = re.compile(r"^pub(?:\([a-z]+\))?\s+impl\b")
SKIP_TOP = ("//", "#")


def read_meta():
    mod = (ROOT / "moon.mod").read_text(encoding="utf-8")
    name = re.search(r'^name\s*=\s*"([^"]+)"', mod, re.M).group(1)
    return name


def count_tests():
    total = 0
    for path in sorted((ROOT / "src").rglob("*_test.mbt")):
        rel = path.relative_to(ROOT / "src").as_posix()
        if rel.startswith("examples/"):
            continue
        text = path.read_text(encoding="utf-8")
        total += len(re.findall(r'^test\s+"', text, re.M))
    return total


IMPL_KEY = re.compile(r"pub(?:\([a-z]+\))?\s+impl\s+(@?[\w.]+)\s+for\s+([A-Za-z_]\w*)")


def collect_docs(folder):
    """Doc comments keyed by declaration name and by `trait for Type` for impls."""
    named = {}
    impls = {}
    for path in sorted(folder.glob("*.mbt")):
        if path.name.endswith(("_test.mbt", "_wbtest.mbt")):
            continue
        pending = []
        for line in path.read_text(encoding="utf-8").splitlines():
            stripped = line.strip()
            if stripped == "///|":
                pending = []
                continue
            if stripped.startswith("///"):
                pending.append(stripped[3:].strip())
                continue
            if not stripped or stripped.startswith("#"):
                continue
            if IMPL_SRC.match(stripped):
                if pending:
                    im = IMPL_KEY.search(stripped)
                    if im:
                        impls.setdefault(f"{im.group(1)} for {im.group(2)}", " ".join(pending))
                pending = []
                continue
            m = DECL_SRC.match(stripped)
            if m:
                if pending:
                    named[m.group(1)] = " ".join(p for p in pending if p)
                pending = []
                continue
            pending = []
    return named, impls


def parse_mbti(path):
    """Return (entries, total). Each entry: kind, key, lines."""
    lines = path.read_text(encoding="utf-8").splitlines()
    entries = []
    total = 0
    attrs = []
    i = 0
    while i < len(lines):
        line = lines[i]
        if line.startswith("#"):
            attrs.append(line)
            i += 1
            continue
        if not line.startswith("pub"):
            if line.strip() and not line.startswith("//"):
                attrs = []
            i += 1
            continue
        total += 1
        head = ("\n".join(attrs) + "\n" if attrs else "") + line
        attrs = []
        if line.rstrip().endswith("{") and " using " not in line and not re.match(r"^pub(?:\([a-z]+\))?\s+impl\b", line):
            block = [head]
            i += 1
            while i < len(lines):
                block.append(lines[i])
                if lines[i].startswith("}"):
                    break
                i += 1
            text = "\n".join(block)
            m = re.match(r"pub(?:\([a-z]+\))?\s+(struct|enum|suberror|trait)\s+(\w+)", line)
            kind = m.group(1) if m else "block"
            key = m.group(2) if m else f"block-{total}"
            entries.append({"kind": kind, "key": key, "text": text})
            i += 1
            continue
        m = re.match(r"pub(?:\([a-z]+\))?\s+(?:async\s+)?fn(?:\[[^\]]*\])?\s+([A-Za-z_]\w*(?:::[A-Za-z_]\w*)?)", line)
        if m:
            entries.append({"kind": "fn", "key": m.group(1), "text": head})
            i += 1
            continue
        m = re.match(r"pub\(all\)\s+let\s+(\w+)", line)
        if m:
            entries.append({"kind": "let", "key": m.group(1), "text": head})
            i += 1
            continue
        m = re.match(r"pub\s+let\s+(\w+)", line)
        if m:
            entries.append({"kind": "let", "key": m.group(1), "text": head})
            i += 1
            continue
        m = re.match(r"pub(?:\([a-z]+\))?\s+type\s+(\w+)", line)
        if m:
            entries.append({"kind": "type", "key": m.group(1), "text": head})
            i += 1
            continue
        if re.match(r"^pub(?:\([a-z]+\))?\s+impl\b", line):
            entries.append({"kind": "impl", "key": None, "text": head})
            i += 1
            continue
        entries.append({"kind": "other", "key": None, "text": head})
        i += 1
    return entries, total


def prose(text):
    if not text:
        return ""
    escaped = html.escape(text, quote=False)
    escaped = re.sub(r"`([^`]+)`", r"<code>\1</code>", escaped)
    return f'<p class="decl-doc">{escaped}</p>'


def slug(key):
    return re.sub(r"[^a-z0-9]+", "-", key.lower()).strip("-")


def main():
    mod = read_meta()
    folders = {
        "pkg-root": ROOT / "src",
        "pkg-app": ROOT / "src" / "app",
        "pkg-asset": ROOT / "src" / "asset",
        "pkg-scene": ROOT / "src" / "scene",
        "pkg-phys": ROOT / "src" / "phys",
        "pkg-input": ROOT / "src" / "input",
        "pkg-d2": ROOT / "src" / "d2",
        "pkg-d3": ROOT / "src" / "d3",
        "pkg-editor": ROOT / "src" / "editor",
        "pkg-spec": ROOT / "src" / "spec",
        "pkg-slice": ROOT / "src" / "slice",
        "pkg-laws": ROOT / "src" / "laws",
    }
    sections = []
    nav = []
    total_items = 0
    missing_docs = []
    for pkg, anchor_slug, intro in PACKAGES:
        folder = folders[anchor_slug]
        named_docs, impl_docs = collect_docs(folder)
        entries, total = parse_mbti(folder / "pkg.generated.mbti")
        total_items += total
        rows = []
        for index, entry in enumerate(entries):
            doc = ""
            if entry["key"]:
                doc = named_docs.get(entry["key"], "")
                if not doc:
                    missing_docs.append(f"{pkg}: {entry['key']}")
            elif entry["kind"] == "impl":
                im = IMPL_KEY.search(entry["text"].splitlines()[-1])
                if im:
                    doc = impl_docs.get(f"{im.group(1)} for {im.group(2)}", "")
                if not doc:
                    missing_docs.append(f"{pkg}: {entry['text'].splitlines()[-1]}")
            else:
                missing_docs.append(f"{pkg}: {entry['text'].splitlines()[-1]}")
            ident = f'{anchor_slug}-{slug(entry["key"] or ("impl-" + str(index)))}'
            escaped_sig = html.escape(entry["text"], quote=False)
            rows.append(
                f'        <article class="decl" id="{ident}">\n'
                f'          <pre class="sig" data-nocheck><code>{escaped_sig}</code></pre>\n'
                f'          {prose(doc)}\n'
                f'        </article>'
            )
        short = pkg.split("/", 1)[1] if "/" in pkg else "moongame"
        nav.append(
            f'      <li><a href="#{anchor_slug}">{html.escape(short)}<span>{len(entries)}</span></a></li>'
        )
        sections.append(
            f'    <section class="pkg" id="{anchor_slug}">\n'
            f'      <div class="pkg-head">\n'
            f'        <h2>{html.escape(short)}</h2>\n'
            f'        <span class="pkg-count">{len(entries)} declarations</span>\n'
            f'      </div>\n'
            f'      <p class="pkg-intro">{html.escape(intro)}</p>\n'
            f'      <div class="decls">\n'
            + "\n".join(rows)
            + "\n      </div>\n    </section>"
        )

    tests = count_tests()
    log = (
        "/* Generated by scripts/gen_api.py from moon.mod and the package interface files. */\n"
        "window.MOONGAME_STATS = "
        + "{\"packages\": %d, \"declarations\": %d, \"tests\": %d, \"targets\": 4};\n"
        % (len(PACKAGES), total_items, tests)
    )
    STATS.write_text(log, encoding="utf-8", newline="\n")

    template = TEMPLATE.read_text(encoding="utf-8")
    out_html = (
        template.replace("<!-- PKG_COUNT -->", str(len(PACKAGES)))
        .replace("<!-- ITEM_COUNT -->", str(total_items))
        .replace("<!-- TEST_COUNT -->", str(tests))
        .replace("<!-- PKG_NAV -->", "\n".join(nav))
        .replace("<!-- GENERATED_API -->", "\n".join(sections))
    )
    leftovers = [
        marker for marker in ("<!-- PKG_COUNT -->", "<!-- ITEM_COUNT -->", "<!-- TEST_COUNT -->", "<!-- PKG_NAV -->", "<!-- GENERATED_API -->")
        if marker in out_html
    ]
    row_count = out_html.count('<article class="decl"')
    if leftovers or row_count != total_items:
        print(
            f"api.html is incomplete: {len(leftovers)} unexpanded markers, {row_count}/{total_items} rows",
            file=sys.stderr,
        )
        print("\n".join(leftovers), file=sys.stderr)
        return 1
    OUT.write_text(out_html, encoding="utf-8", newline="\n")
    if missing_docs:
        print(f"{len(missing_docs)} declarations have no documentation:", file=sys.stderr)
        for item in missing_docs:
            print(f"  {item}", file=sys.stderr)
        return 1
    print(
        f"wrote {OUT.relative_to(ROOT).as_posix()} ({len(PACKAGES)} packages, "
        f"{total_items} declarations, {tests} tests per backend)"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
