#!/usr/bin/env python3
# Copyright 2026 Leo Cheng
# SPDX-License-Identifier: Apache-2.0
"""Check the documentation site against the rules it is built to:

- five pieces exist: home, guide, API reference, showcase, GitHub entry on every page;
- static HTML is English first, with a language switch and four theme modes + IANA zone;
- CSS keeps custom scrollbars overlay-only and inside the right @supports guard,
  bans single-side colour bars on rounded boxes, and keeps selection/drag guards;
- API reference rows cover every declaration in every pkg.generated.mbti;
- guide outputs are real, not placeholders, and each chapter links from the toc;
- README and skills point at the site and the logo; the docs workflow builds the
  browser engine from src/examples/browser and never commits its output.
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


class Doc(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.tags = []
        self.ids = {}
        self.text_chunks = []
        self.stack = []

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        self.tags.append((tag, attrs))
        if "id" in attrs:
            self.ids[attrs["id"]] = (tag, attrs)
        if tag not in VOID:
            self.stack.append(tag)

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


def parse(path):
    doc = Doc()
    doc.feed(path.read_text(encoding="utf-8"))
    return doc


def find_css_block(css, marker):
    start = css.find(marker)
    if start < 0:
        return -1, -1
    opening = css.find("{", start)
    depth = 0
    i = opening
    while i < len(css):
        if css[i] == "{":
            depth += 1
        elif css[i] == "}":
            depth -= 1
            if depth == 0:
                return start, i + 1
        i += 1
    return start, len(css)


def rule_blocks(css):
    """Yield (selector, body) for every innermost `selector { declarations }` rule."""
    out = []
    depth = 0
    start = 0
    i = 0
    while i < len(css):
        ch = css[i]
        if ch == "{":
            if depth == 0:
                start = i
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                head = css[: start].rstrip()
                sel_start = max(head.rfind("}"), head.rfind(";"), head.rfind("{")) + 1
                selector = head[sel_start:].strip()
                # keep only the tail of a selector list
                selector = re.split(r"[{}]", selector)[-1].strip()
                out.append((selector, css[start + 1 : i]))
        i += 1
    return out


def check_css(errors):
    if not CSS.exists():
        errors.append("css: docs/assets/site.css is missing")
        return
    css = CSS.read_text(encoding="utf-8")
    for selector, body in rule_blocks(css):
        if re.search(r"border-(left|top)\s*:", body) and re.search(r"border-radius\s*:\s*(?!0[\s;])", body):
            errors.append(f"css: {selector} combines a single-side bar with a non-zero radius")
    start, end = find_css_block(css, "@supports not selector(::-webkit-scrollbar)")
    if start < 0:
        errors.append("css: missing @supports not selector(::-webkit-scrollbar) guard")
    else:
        outside = css[:start] + css[end:]
        for prop in ("scrollbar-width", "scrollbar-color"):
            if prop in outside:
                errors.append(f"css: {prop} appears outside the @supports not guard")
    for needle in (
        "::-webkit-scrollbar",
        "html.at-top",
        "font-variant-ligatures: no-contextual",
        "-webkit-user-select: none",
        "user-select: text",
        "-webkit-user-drag: none",
        "prefers-reduced-motion",
        "overflow-x: clip",
        "color-mix(",
    ):
        if needle not in css:
            errors.append(f"css: missing {needle!r}")
    if "scrollbar-width" not in css:
        errors.append("css: no standard scrollbar fallback")
    for bad in ("gh-pages", "jquery", "bootstrap", "tailwind"):
        if bad in css:
            errors.append(f"css: unexpected {bad!r}")


def check_logo(errors):
    path = DOCS / "assets" / "logo.svg"
    try:
        tree = ET.parse(path)
    except (OSError, ET.ParseError) as bad:
        errors.append(f"logo: not readable XML ({bad})")
        return
    root = tree.getroot()
    ns = "{http://www.w3.org/2000/svg}"
    if root.get("viewBox") != "0 0 128 128":
        errors.append("logo: expected viewBox 0 0 128 128")
    if root.find(f"{ns}title") is None:
        errors.append("logo: missing title")
    if any(True for _ in root.iter(f"{ns}image")):
        errors.append("logo: embedded raster is not allowed")
    if not any(True for _ in root.iter(f"{ns}path")):
        errors.append("logo: nothing drawn")


def strip_text(doc):
    return "".join(doc.text_chunks)


def check_pages(errors):
    parsed = {}
    for name in PAGES:
        path = DOCS / name
        if not path.exists():
            errors.append(f"{name}: missing")
            continue
        raw = path.read_text(encoding="utf-8")
        if "\r\n" in raw:
            errors.append(f"{name}: CRLF line endings")
        doc = parse(path)
        parsed[name] = (doc, raw)
        has = lambda tag, **want: any(t == tag and all(a.get(k) == v for k, v in want.items()) for t, a in doc.tags)
        if not has("html", lang="en"):
            errors.append(f"{name}: static language must be en")
        for m in re.finditer(r'data-zh(?:-html)?="[^"]*"[^\s>/=]', raw):
            errors.append(f"{name}: unescaped quote breaks a data-zh attribute near {m.group(0)[:40]!r}")
        if not any(t == "link" and a.get("rel") == "icon" and (a.get("href") or "").startswith("data:image/svg+xml,") and "xmlns='" in (a.get("href") or "") for t, a in doc.tags):
            errors.append(f"{name}: favicon data URI needs xmlns and single quotes")
        if not any(t == "link" and a.get("rel") == "stylesheet" and "assets/site.css" in (a.get("href") or "") for t, a in doc.tags):
            errors.append(f"{name}: missing site stylesheet")
        gh = [a for t, a in doc.tags if t == "a" and "github.com/moonbitstack/moongame" in (a.get("href") or "")]
        if len(gh) < 2:
            errors.append(f"{name}: needs GitHub links in header and footer (found {len(gh)})")
        if not has("img", src="assets/logo.svg"):
            errors.append(f"{name}: header does not draw the logo")
        modes = {a.get("data-theme-opt") for t, a in doc.tags if t == "button" and a.get("data-theme-opt")}
        if modes != {"system", "light", "dark", "scheduled"}:
            errors.append(f"{name}: theme modes are {sorted(modes)}")
        for need in ("settings-toggle", "settings-drawer", "tz-input", "tz-list", "lang-toggle", "main"):
            if need not in doc.ids:
                errors.append(f"{name}: #{need} is missing")
        if not any(t == "a" and a.get("aria-current") == "page" for t, a in doc.tags):
            errors.append(f"{name}: no current nav entry")
        if not any(t == "script" and a.get("src") == "assets/site.js" for t, a in doc.tags):
            errors.append(f"{name}: site.js is not loaded")
        found = EMOJI.findall(strip_text(doc))
        if found:
            errors.append(f"{name}: emoji in copy ({found[:3]})")
        for tag, attrs in doc.tags:
            if "data-zh" in attrs and not (attrs["data-zh"] or "").strip():
                errors.append(f"{name}: empty data-zh on <{tag}>")
            if "data-zh-html" in attrs and not (attrs["data-zh-html"] or "").strip():
                errors.append(f"{name}: empty data-zh-html on <{tag}>")
    for name in ("index.html", "showcase.html"):
        if name in parsed:
            _, raw = parsed[name]
            if "engine/moongame.js" not in raw:
                errors.append(f"{name}: does not load engine/moongame.js")
            if "data-demo=" not in raw:
                errors.append(f"{name}: no live demo card")
    for name in ("index.html", "guide.html", "api.html", "showcase.html"):
        if name in parsed:
            raw = parsed[name][1]
            required = "index.html" if name != "index.html" else "guide.html"
            if required not in raw:
                errors.append(f"{name}: missing link to {required}")
            if "mooncakes.io/docs/moonbitstack/moongame" not in raw:
                errors.append(f"{name}: missing mooncakes entry")
    return parsed


def check_guide(errors, parsed):
    if "guide.html" not in parsed:
        return
    doc, raw = parsed["guide.html"]
    if "PLACEHOLDER" in raw:
        errors.append("guide.html: placeholder output left in a chapter")
    for i in range(1, 10):
        cid = f"g-{i:02d}"
        if cid not in doc.ids:
            errors.append(f"guide.html: chapter #{cid} is missing")
            continue
        block = re.search(rf'<section class="chapter[^"]*" id="{cid}">(.*?)</section>', raw, re.S)
        body = block.group(1) if block else ""
        if 'data-lang="mbt"' not in body:
            errors.append(f"guide.html: {cid} has no compilable MoonBit block")
        out = re.search(rf'<div class="output-block" id="out-{cid}">(.*?)</div>', body, re.S)
        if not out or not out.group(1).strip():
            errors.append(f"guide.html: {cid} has no real output strip")
    for href in re.findall(r'<a href="#(g-\d+)"', raw):
        if href not in doc.ids:
            errors.append(f"guide.html: toc points at missing #{href}")


def check_api(errors, parsed):
    if "api.html" not in parsed:
        return
    doc, raw = parsed["api.html"]
    for marker in ("<!-- PKG_COUNT -->", "<!-- ITEM_COUNT -->", "<!-- TEST_COUNT -->", "<!-- PKG_NAV -->", "<!-- GENERATED_API -->"):
        if marker in raw:
            errors.append(f"api.html: unexpanded placeholder {marker}")
    if "api.template.html" not in [p.name for p in DOCS.glob("*.html")] and not (DOCS / "api.template.html").exists():
        errors.append("api.html: api.template.html is missing")
    pub_lines = 0
    for mbti in sorted((ROOT / "src").rglob("pkg.generated.mbti")):
        rel = mbti.parent.relative_to(ROOT / "src").as_posix()
        if rel.startswith("examples"):
            continue
        for line in mbti.read_text(encoding="utf-8").splitlines():
            if line.startswith("pub"):
                pub_lines += 1
    rows = raw.count('<div class="decl"')
    if rows != pub_lines:
        errors.append(f"api.html: {rows} declaration rows for {pub_lines} public items in pkg.generated.mbti files")
    if raw.count("<section") == 0:
        errors.append("api.html: no package sections")
    for slug in ("pkg-root", "pkg-app", "pkg-asset", "pkg-scene", "pkg-phys", "pkg-spec", "pkg-slice", "pkg-laws"):
        if slug not in doc.ids:
            errors.append(f"api.html: package section #{slug} is missing")
    if not STATS.exists():
        errors.append("stats.js: missing")
    else:
        text = STATS.read_text(encoding="utf-8")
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
                if data.get("packages") != 8:
                    errors.append(f"stats.js: packages {data.get('packages')} != 8")
                if not isinstance(data.get("tests"), int) or data["tests"] <= 0:
                    errors.append("stats.js: tests count missing")


def check_js(errors):
    if not JS.exists():
        errors.append("js: docs/assets/site.js is missing")
        return
    js = JS.read_text(encoding="utf-8")
    if "\r\n" in js:
        errors.append("js: CRLF line endings")
    for needle in ("sessionStorage", "navigator.languages", "Intl.DateTimeFormat", "prefers-color-scheme", "prefers-reduced-motion", "at-top", "dragstart", "ArrowLeft", "view:svg"):
        if needle not in js:
            errors.append(f"js: missing {needle!r}")
    if "localStorage" in js:
        errors.append("js: localStorage is forbidden; use sessionStorage")


def check_workflow_and_repo(errors, parsed):
    wf = ROOT / ".github" / "workflows" / "docs.yml"
    if not wf.exists():
        errors.append("docs.yml: missing")
    else:
        text = wf.read_text(encoding="utf-8")
        if "\r\n" in text:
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
    ignore = (ROOT / ".gitignore").read_text(encoding="utf-8")
    if "docs/engine/" not in ignore:
        errors.append(".gitignore: docs/engine/ must be ignored")
    moonignore = (ROOT / ".moonignore").read_text(encoding="utf-8")
    if "src/examples/" not in moonignore:
        errors.append(".moonignore: src/examples/ must be ignored")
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
    skill = (ROOT / "docs" / "skills" / "moongame" / "SKILL.md").read_text(encoding="utf-8")
    if "\r\n" in skill:
        errors.append("SKILL.md: CRLF line endings")


def main():
    errors = []
    check_css(errors)
    check_logo(errors)
    parsed = check_pages(errors)
    check_guide(errors, parsed)
    check_api(errors, parsed)
    check_js(errors)
    check_workflow_and_repo(errors, parsed)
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
