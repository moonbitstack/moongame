#!/usr/bin/env python3
# Copyright 2026 Leo Cheng
# SPDX-License-Identifier: Apache-2.0
"""Check the moongame documentation site against the rules it is built to.

- five pieces exist: home, guide, API reference, showcase and GitHub entries in
  the header and footer of every page, with links to every sibling page;
- static HTML is English first, with a zh translation on every copied string,
  a language switch, four theme modes and an IANA time-zone field;
- the page scrollbar is a floating paper thumb: native bars are hidden, the
  topbar spans 100vw and nothing reserves a scrollbar gutter;
- only local assets load: no remote fonts, styles or scripts;
- the API reference covers every declaration in every pkg.generated.mbti;
- the guide keeps nine chapters, each with a compilable MoonBit block and a
  real output strip; the home page keeps the eight-sheet stack and live cards;
- the logo, mascot and stage scenery are valid vector art with a title and no
  embedded rasters; README, SKILL and the workflows reference the site.
"""

import json
import pathlib
import re
import sys
import xml.etree.ElementTree as ET
from html.parser import HTMLParser

ROOT = pathlib.Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"
CSS = DOCS / "assets" / "site.css"
JS = DOCS / "assets" / "site.js"
STATS = DOCS / "assets" / "stats.js"
PAGES = ["index.html", "guide.html", "api.html", "showcase.html"]
EMOJI = re.compile("[\U0001F000-\U0001FAFF\u2600-\u27BF\uFE0F]")
VOID = {"br", "img", "link", "meta", "input", "hr", "source", "use", "path", "rect", "circle", "ellipse", "line", "stop", "option"}
THEMES = {"system", "light", "dark", "scheduled"}
PKG_ANCHORS = ["pkg-root", "pkg-app", "pkg-asset", "pkg-scene", "pkg-phys", "pkg-spec", "pkg-slice", "pkg-laws"]
STAGE_ASSETS = ["stage-ink.svg", "stage-waves.svg", "stage-cloud-tl.svg", "stage-cloud-tr.svg", "stage-cloud-bl.svg", "stage-cloud-br.svg"]
SVG_NS = "{http://www.w3.org/2000/svg}"


class Doc(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.tags = []
        self.ids = {}
        self.text_chunks = []
        self.stack = []
        self.open_attrs = []

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        self.tags.append((tag, attrs))
        if "id" in attrs:
            self.ids[attrs["id"]] = (tag, attrs)
        if tag not in VOID:
            self.stack.append(tag)
            self.open_attrs.append(attrs)

    def handle_startendtag(self, tag, attrs):
        attrs = dict(attrs)
        self.tags.append((tag, attrs))
        if "id" in attrs:
            self.ids[attrs["id"]] = (tag, attrs)

    def handle_data(self, data):
        self.text_chunks.append(data)

    def handle_endtag(self, tag):
        if self.stack and self.stack[-1] == tag:
            self.stack.pop()
            self.open_attrs.pop()


def parse(path):
    doc = Doc()
    doc.feed(path.read_text(encoding="utf-8"))
    return doc


def read(path):
    raw = path.read_bytes()
    return raw, raw.decode("utf-8")


def has_tag(doc, tag, **want):
    return any(t == tag and all(a.get(k) == v for k, v in want.items()) for t, a in doc.tags)


def check_css(errors):
    if not CSS.exists():
        errors.append("css: docs/assets/site.css is missing")
        return
    raw, css = read(CSS)
    if b"\r\n" in raw:
        errors.append("css: CRLF line endings")
    for needle in (
        "scrollbar-width: none",
        "html::-webkit-scrollbar",
        ".scroll-rail",
        ".scroll-thumb",
        "position: fixed",
        "overflow-x: clip",
        "font-variant-ligatures: no-contextual",
        "-webkit-user-select: none",
        "user-select: text",
        "-webkit-user-drag: none",
        "prefers-reduced-motion",
        "color-mix(",
        "100vw",
        "no-contextual",
    ):
        if needle not in css:
            errors.append(f"css: missing {needle!r}")
    if "localStorage" in css:
        errors.append("css: unexpected localStorage reference")
    for bad in ("gh-pages", "jquery", "bootstrap", "tailwind", "fonts.googleapis"):
        if bad in css:
            errors.append(f"css: unexpected {bad!r}")
    # topbar must be full-bleed and the root scrollbar hidden without a gutter
    m = re.search(r"\.topbar\s*\{([^}]*)\}", css, re.S)
    if not m or "width: 100vw" not in m.group(1):
        errors.append("css: .topbar must span 100vw")
    m_fb = re.search(r"@supports not selector\(::-webkit-scrollbar\)\s*\{([^}]*\{[^}]*\}[^}]*)\}", css, re.S)
    if not m_fb or "scrollbar-width: none" not in m_fb.group(1):
        errors.append("css: @supports not selector(::-webkit-scrollbar) must hide the native html scrollbar")
    for selector, body in re.findall(r"([^{}]+)\{([^{}]*)\}", css):
        if re.search(r"border-(left|top)\s*:\s*\d+px solid\s+(?!transparent)", body) and "border-radius" in body:
            errors.append(f"css: {selector.strip()[:40]} mixes a single-side bar with a radius")


def check_svg(path, errors, expect_viewbox):
    try:
        tree = ET.parse(path)
    except (OSError, ET.ParseError) as bad:
        errors.append(f"{path.name}: not readable XML ({bad})")
        return None
    root = tree.getroot()
    if root.tag != f"{SVG_NS}svg":
        errors.append(f"{path.name}: root is not svg")
    if root.get("viewBox") != expect_viewbox:
        errors.append(f"{path.name}: expected viewBox {expect_viewbox!r}, got {root.get('viewBox')!r}")
    if root.find(f"{SVG_NS}title") is None:
        errors.append(f"{path.name}: missing <title>")
    if any(True for _ in root.iter(f"{SVG_NS}image")):
        errors.append(f"{path.name}: embedded raster is not allowed")
    shapes = sum(1 for tag in ("path", "circle", "ellipse", "rect", "line", "polygon") for _ in root.iter(f"{SVG_NS}{tag}"))
    if shapes == 0:
        errors.append(f"{path.name}: nothing drawn")
    return root


def check_art(errors):
    check_svg(DOCS / "assets" / "logo.svg", errors, "0 0 128 128")
    check_svg(DOCS / "assets" / "rabbit.svg", errors, "0 0 280 340")
    for name in STAGE_ASSETS:
        expected = "0 0 1440 250" if name == "stage-waves.svg" else "0 0 1600 1000" if name == "stage-ink.svg" else "0 0 760 660"
        check_svg(DOCS / "assets" / name, errors, expected)


def check_pages(errors, docs):
    for name in PAGES:
        path = DOCS / name
        if not path.exists():
            errors.append(f"{name}: missing")
            continue
        raw_bytes, raw = read(path)
        if b"\r\n" in raw_bytes:
            errors.append(f"{name}: CRLF line endings")
        if "PLACEHOLDER" in raw:
            errors.append(f"{name}: placeholder text left in page")
        if "fonts.googleapis" in raw or "fonts.gstatic" in raw:
            errors.append(f"{name}: remote font references are not allowed")
        for tag, attrs in parse(path).tags:
            if tag == "script" and attrs.get("src", "").startswith(("http:", "https:", "//")):
                errors.append(f"{name}: remote script {attrs['src']}")
            if tag == "link" and attrs.get("rel") == "stylesheet" and attrs.get("href", "").startswith(("http:", "https:", "//")):
                errors.append(f"{name}: remote stylesheet {attrs.get('href')}")
        doc = parse(path)
        docs[name] = (doc, raw)
        if not has_tag(doc, "html", lang="en"):
            errors.append(f"{name}: static language must be en")
        if not has_tag(doc, "link", rel="stylesheet", href="assets/site.css"):
            errors.append(f"{name}: missing assets/site.css")
        if not has_tag(doc, "script", src="assets/site.js"):
            errors.append(f"{name}: missing assets/site.js")
        if not has_tag(doc, "script", src="assets/stats.js"):
            errors.append(f"{name}: missing assets/stats.js")
        if not any(t == "link" and a.get("rel") == "icon" and (a.get("href") or "").startswith("data:image/svg+xml,") and "xmlns='" in (a.get("href") or "") for t, a in doc.tags):
            errors.append(f"{name}: favicon data URI needs xmlns and single quotes")
        if not has_tag(doc, "div", **{"class": "scroll-rail"}) or "scroll-thumb" not in raw:
            errors.append(f"{name}: floating scroll thumb markup is missing")
        gh = [a for t, a in doc.tags if t == "a" and "github.com/moonbitstack/moongame" in (a.get("href") or "")]
        if len(gh) < 2:
            errors.append(f"{name}: needs GitHub links in header and footer (found {len(gh)})")
        if not has_tag(doc, "img", src="assets/logo.svg"):
            errors.append(f"{name}: header does not draw the logo")
        modes = {a.get("data-theme-opt") for t, a in doc.tags if t == "button" and a.get("data-theme-opt")}
        if modes != THEMES:
            errors.append(f"{name}: theme modes are {sorted(modes)}")
        for need in ("settings-toggle", "settings-drawer", "drawer-veil", "tz-input", "tz-list", "tz-status", "lang-toggle", "main"):
            if need not in doc.ids:
                errors.append(f"{name}: #{need} is missing")
        if not any(t == "a" and a.get("aria-current") == "page" for t, a in doc.tags):
            errors.append(f"{name}: no current nav entry")
        found = EMOJI.findall("".join(doc.text_chunks))
        if found:
            errors.append(f"{name}: emoji in copy ({found[:3]})")
        for tag, attrs in doc.tags:
            if "data-zh" in attrs and not (attrs["data-zh"] or "").strip():
                errors.append(f"{name}: empty data-zh on <{tag}>")
            if "data-zh-html" in attrs and not (attrs["data-zh-html"] or "").strip():
                errors.append(f"{name}: empty data-zh-html on <{tag}>")
        for m in re.finditer(r'data-zh(?:-html)?="[^"]*"[^\s>/=]', raw):
            errors.append(f"{name}: unescaped quote breaks a data-zh attribute near {m.group(0)[:44]!r}")
        # every page links its siblings and mooncakes
        for target in PAGES:
            if target not in raw:
                errors.append(f"{name}: missing link to {target}")
        if "mooncakes.io/docs/moonbitstack/moongame" not in raw:
            errors.append(f"{name}: missing mooncakes entry")
        if name in ("index.html", "showcase.html"):
            if "engine/moongame.js" not in raw:
                errors.append(f"{name}: does not load engine/moongame.js")
            if "data-demo=" not in raw:
                errors.append(f"{name}: no live demo root")
            if 'data-live-view' not in raw:
                errors.append(f"{name}: no live view target")
            if 'data-bind="lives"' not in raw or "puppet-over" not in raw:
                errors.append(f"{name}: live card lacks the lives counter or game-over slip")
        if "localStorage" in raw:
            errors.append(f"{name}: localStorage is forbidden; use sessionStorage")


def check_guide(errors, docs):
    if "guide.html" not in docs:
        return
    doc, raw = docs["guide.html"]
    first = doc.ids.get("g-01")
    if not first:
        errors.append("guide.html: chapter #g-01 is missing")
    for i in range(1, 10):
        cid = f"g-{i:02d}"
        if cid not in doc.ids:
            errors.append(f"guide.html: chapter #{cid} is missing")
            continue
        block = re.search(rf'<section class="chapter[^"]*" id="{cid}">(.*?)</section>', raw, re.S)
        body = block.group(1) if block else ""
        if 'data-lang="mbt"' not in body:
            errors.append(f"guide.html: {cid} has no compilable MoonBit block")
        out = re.search(rf'<div class="run-out" id="out-{cid}">(.*?)</div>', body, re.S)
        if not out or not out.group(1).strip():
            errors.append(f"guide.html: {cid} has no real output strip")
    if raw.count('<section class="chapter') != 9:
        errors.append("guide.html: expected exactly nine chapters")
    for href in re.findall(r'<a href="#(g-\d+)"', raw):
        if href not in doc.ids:
            errors.append(f"guide.html: toc points at missing #{href}")


def check_index(errors, docs):
    if "index.html" not in docs:
        return
    doc, raw = docs["index.html"]
    if raw.count('class="layer-tab"') != 8:
        errors.append(f"index.html: expected 8 layer tabs, found {raw.count('class=\"layer-tab\"')}")
    if raw.count('class="slab"') != 8:
        errors.append(f"index.html: expected 8 slabs in the stack, found {raw.count('class=\"slab\"')}")
    if raw.count('class="specimen"') != 3:
        errors.append("index.html: expected three frame specimens")
    if 'id="layer-detail"' not in raw:
        errors.append("index.html: layer detail panel is missing")
    for bind in ("tick", "score", "lives", "assetGen"):
        if f'data-bind="{bind}"' not in raw:
            errors.append(f"index.html: live card bind {bind} is missing")
    if "standee" not in raw or "assets/rabbit.svg" not in raw:
        errors.append("index.html: mascot standee is missing")


def check_api(errors, docs):
    if "api.html" not in docs:
        return
    doc, raw = docs["api.html"]
    for marker in ("<!-- PKG_COUNT -->", "<!-- ITEM_COUNT -->", "<!-- TEST_COUNT -->", "<!-- PKG_NAV -->", "<!-- GENERATED_API -->"):
        if marker in raw:
            errors.append(f"api.html: unexpanded placeholder {marker}")
    if not (DOCS / "api.template.html").exists():
        errors.append("api.html: api.template.html is missing")
    pub_lines = 0
    for mbti in sorted((ROOT / "src").rglob("pkg.generated.mbti")):
        rel = mbti.parent.relative_to(ROOT / "src").as_posix()
        if rel.startswith("examples"):
            continue
        for line in mbti.read_text(encoding="utf-8").splitlines():
            if line.startswith("pub"):
                pub_lines += 1
    rows = raw.count('<article class="decl"')
    if rows != pub_lines:
        errors.append(f"api.html: {rows} declaration rows for {pub_lines} public items in pkg.generated.mbti files")
    for slug in PKG_ANCHORS:
        if slug not in doc.ids:
            errors.append(f"api.html: package section #{slug} is missing")
        if f'href="#{slug}"' not in raw:
            errors.append(f"api.html: package nav is missing #{slug}")
    ids = re.findall(r'<article class="decl" id="([^"]+)"', raw)
    if len(ids) != len(set(ids)):
        errors.append("api.html: duplicate declaration ids")
    if not STATS.exists():
        errors.append("stats.js: missing")
    else:
        raw_stats, text = read(STATS)
        if b"\r\n" in raw_stats:
            errors.append("stats.js: CRLF line endings")
        m = re.search(r"window\.MOONGAME_STATS\s*=\s*(\{.*\});", text)
        if not m:
            errors.append("stats.js: cannot read MOONGAME_STATS")
        else:
            try:
                data = json.loads(m.group(1))
            except json.JSONDecodeError as bad:
                errors.append(f"stats.js: invalid JSON ({bad})")
            else:
                if data.get("declarations") != rows:
                    errors.append(f"stats.js: declarations {data.get('declarations')} != api rows {rows}")
                if data.get("packages") != 12:
                    errors.append(f"stats.js: packages {data.get('packages')} != 12")
                if not isinstance(data.get("tests"), int) or data["tests"] <= 0:
                    errors.append("stats.js: tests count missing")
                if data.get("targets") != 4:
                    errors.append("stats.js: targets != 4")


def check_js(errors):
    if not JS.exists():
        errors.append("js: docs/assets/site.js is missing")
        return
    raw, js = read(JS)
    if b"\r\n" in raw:
        errors.append("js: CRLF line endings")
    for needle in (
        "sessionStorage",
        "Intl.DateTimeFormat",
        "prefers-color-scheme",
        "prefers-reduced-motion",
        "scroll-thumb",
        "dragstart",
        "ArrowLeft",
        "view:svg",
        "mgDemo",
        "LAYERS",
        "data-dir",
        "data-backend-tab",
        "gameOver",
        "is-over",
    ):
        if needle not in js:
            errors.append(f"js: missing {needle!r}")
    if "localStorage" in js:
        errors.append("js: localStorage is forbidden; use sessionStorage")


def check_repo(errors, docs):
    wf = ROOT / ".github" / "workflows" / "docs.yml"
    if not wf.exists():
        errors.append("docs.yml: missing")
    else:
        raw, text = read(wf)
        if b"\r\n" in raw:
            errors.append("docs.yml: CRLF line endings")
        for needle in (
            "name: Docs",
            "ubuntu-26.04",
            "actions/configure-pages@v6",
            "actions/upload-pages-artifact@v5",
            "actions/deploy-pages@v5",
            "src/examples/browser",
            "docs/engine/moongame.js",
            "scripts/gen_api.py",
            "scripts/check_snippets.py",
            "scripts/check_site.py",
            "git diff --exit-code",
        ):
            if needle not in text:
                errors.append(f"docs.yml: missing {needle!r}")
        if "gh-pages" in text:
            errors.append("docs.yml: must not deploy to gh-pages")
    ci = ROOT / ".github" / "workflows" / "ci.yml"
    raw_ci, ci_text = read(ci)
    if b"\r\n" in raw_ci:
        errors.append("ci.yml: CRLF line endings")
    for needle in ("scripts/gen_api.py", "scripts/check_site.py", 'supported_targets'):
        if needle not in ci_text:
            errors.append(f"ci.yml: missing {needle!r}")
    ignore = (ROOT / ".gitignore").read_text(encoding="utf-8")
    if "docs/engine/" not in ignore:
        errors.append(".gitignore: docs/engine/ must be ignored")
    moonignore = (ROOT / ".moonignore").read_text(encoding="utf-8")
    for needle in ("src/examples/", "docs/engine/"):
        if needle not in moonignore:
            errors.append(f".moonignore: missing {needle!r}")
    readme = (ROOT / "README.md").read_text(encoding="utf-8")
    for href in (
        "docs/assets/logo.svg",
        "https://moonbitstack.github.io/moongame/",
        "https://moonbitstack.github.io/moongame/guide.html",
        "https://moonbitstack.github.io/moongame/api.html",
        "https://moonbitstack.github.io/moongame/showcase.html",
        "mooncakes.io",
    ):
        if href not in readme:
            errors.append(f"README: missing entry {href}")
    if "fox" in readme.lower():
        errors.append("README: stale fox wording from the previous mascot")
    skill = DOCS / "skills" / "moongame" / "SKILL.md"
    if not skill.exists():
        errors.append("SKILL.md: missing")
    else:
        raw_skill, _ = read(skill)
        if b"\r\n" in raw_skill:
            errors.append("SKILL.md: CRLF line endings")


def main():
    errors = []
    docs = {}
    check_css(errors)
    check_art(errors)
    check_pages(errors, docs)
    check_guide(errors, docs)
    check_index(errors, docs)
    check_api(errors, docs)
    check_js(errors)
    check_repo(errors, docs)
    for name in PAGES:
        if (DOCS / name).exists():
            print(f"checked {name}")
    if errors:
        for error in errors:
            print(f"  {error}", file=sys.stderr)
        print(f"{len(errors)} problems", file=sys.stderr)
        return 1
    print("site is consistent")
    return 0


if __name__ == "__main__":
    sys.exit(main())
