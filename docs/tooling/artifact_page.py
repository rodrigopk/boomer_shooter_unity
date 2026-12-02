#!/usr/bin/env python3
"""Turn a committed tutorial HTML file into an artifact-ready page (ADR-0029).

Committed tutorials in docs/tutorials/ are full HTML documents that link the shared
`_theme.css`, so they open offline from file://. The Claude Artifact tool wants something
slightly different: no <!doctype>/<html>/<head>/<body> wrapper (it adds its own skeleton)
and no external stylesheets (its CSP only allows Google Fonts). This script bridges the
two without touching the committed file.

Usage:
    python3 docs/tooling/artifact_page.py docs/tutorials/<name>.html [out_dir]

Writes <out_dir>/<name>.html (default out_dir: .artifacts/) and prints the relative
asset paths the page references (images etc.). Publish those alongside the page by
mapping each one in the Artifact tool's `files` parameter, e.g.
    {"wall-texture-v2-reference.png": "docs/tutorials/wall-texture-v2-reference.png"}

Standard library only.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

THEME_LINK = re.compile(r'<link[^>]+href="_theme\.css"[^>]*>\s*', re.I)
META_SKELETON = re.compile(r'<meta[^>]+(charset|name="viewport")[^>]*>\s*', re.I)
HEAD = re.compile(r"<head[^>]*>(.*?)</head>", re.I | re.S)
BODY = re.compile(r"<body[^>]*>(.*?)</body>", re.I | re.S)
# Embedded assets only (src=); plain links (href=) to other repo docs are left as-is.
LOCAL_SRC = re.compile(r'\bsrc="(?!https?:|data:)([^"]+)"', re.I)


def build(page: str, theme_css: str) -> str:
    """Return the artifact-ready page for one committed tutorial document."""
    head_match = HEAD.search(page)
    body_match = BODY.search(page)
    if not head_match or not body_match:
        raise ValueError("expected a full HTML document with <head> and <body>")
    head = META_SKELETON.sub("", head_match.group(1))
    head = THEME_LINK.sub(f"<style>\n{theme_css.strip()}\n</style>\n", head)
    return head.strip() + "\n\n" + body_match.group(1).strip() + "\n"


def local_assets(page: str) -> list[str]:
    """Relative asset paths (images, etc.) the page references, excluding the theme."""
    return sorted(set(LOCAL_SRC.findall(page)))


def main(argv: list[str]) -> int:
    if len(argv) not in (2, 3):
        print(__doc__, file=sys.stderr)
        return 2
    src = Path(argv[1])
    out_dir = Path(argv[2]) if len(argv) == 3 else Path(".artifacts")
    theme = (src.parent / "_theme.css").read_text(encoding="utf-8")
    page = src.read_text(encoding="utf-8")
    out_dir.mkdir(parents=True, exist_ok=True)
    out = out_dir / src.name
    out.write_text(build(page, theme), encoding="utf-8")
    print(f"page: {out}")
    for asset in local_assets(page):
        print(f"asset: {asset} -> {src.parent / asset}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
