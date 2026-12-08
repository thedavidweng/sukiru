#!/usr/bin/env python3
# /// script
# requires-python = ">=3.10"
# dependencies = ["markdown-it-py==4.3.0"]
# ///
"""Repo policy checks that lint cannot express: file layout, dependency pins,
root instruction links, release build settings, app-icon contrast and comments.
Exits 0 on pass, 1 with one stderr line per violation on failure."""

import json
import re
import sys
from urllib.parse import unquote, urlsplit

from markdown_it import MarkdownIt
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

FORBIDDEN_ROOT_FILES = [
    "CLAUDE.md",
    "GEMINI.md",
    ".cursorrules",
    ".windsurfrules",
    ".clinerules",
    "CONTEXT.md",
    ".mise.toml",
]

COMMENT_BUDGET = 0.12

violations = []


def fail(message):
    violations.append(message)


def check_root_files():
    for name in FORBIDDEN_ROOT_FILES:
        if (ROOT / name).exists():
            fail(f"forbidden/legacy agent config file at repo root: {name}")
    if not (ROOT / "AGENTS.md").is_file():
        fail("AGENTS.md is missing at repo root")


def check_agent_links():
    source = ROOT / "AGENTS.md"
    if not source.is_file():
        return
    # Restrict this gate to Markdown links in the root instructions.
    parser = MarkdownIt("commonmark")
    for token in parser.parse(source.read_text(encoding="utf-8")):
        if token.type != "inline" or token.map is None:
            continue
        line = token.map[0] + 1
        for child in token.children or []:
            if child.type in ("softbreak", "hardbreak"):
                line += 1
                continue
            if child.type == "html_inline":
                line += child.content.count("\n")
                continue
            if child.type != "link_open":
                continue
            href = child.attrGet("href")
            if not href:
                continue
            link = urlsplit(href)
            if link.scheme or link.netloc or not link.path:
                continue
            path = (ROOT / unquote(link.path)).resolve()
            if not path.is_relative_to(ROOT.resolve()) or not path.exists():
                fail(f"AGENTS.md:{line}: broken local link {href}")


def check_release_settings(lines):
    in_release = False
    found = set()
    for line in lines:
        if re.match(r"^\s+Release:\s*$", line):
            in_release = True
            continue
        if in_release:
            if re.match(r"^\s{4}\S", line) and not re.match(r"^\s{6}", line):
                break
            if "SWIFT_OPTIMIZATION_LEVEL" in line:
                match = re.search(r'SWIFT_OPTIMIZATION_LEVEL:\s*["\']?([^"\'\s]+)', line)
                if match and match.group(1) == "-Osize":
                    found.add("SWIFT_OPTIMIZATION_LEVEL")
            if "DEAD_CODE_STRIPPING" in line:
                match = re.search(r"DEAD_CODE_STRIPPING:\s*(\S+)", line)
                if match and match.group(1).upper() in ("YES", "TRUE"):
                    found.add("DEAD_CODE_STRIPPING")
    if "SWIFT_OPTIMIZATION_LEVEL" not in found:
        fail('project.yml: Release config must set SWIFT_OPTIMIZATION_LEVEL: "-Osize"')
    if "DEAD_CODE_STRIPPING" not in found:
        fail("project.yml: Release config must set DEAD_CODE_STRIPPING: YES")


def check_icon():
    path = ROOT / "Resources/SukiruIcon.icon/icon.json"
    try:
        data = json.loads(path.read_text())
    except (OSError, json.JSONDecodeError) as error:
        fail(f"{path.relative_to(ROOT)}: cannot parse ({error})")
        return
    if not isinstance(data.get("fill"), dict) or not data["fill"]:
        fail("icon.json: top-level 'fill' object is missing or empty (light-Dock visibility guard)")
    for index, group in enumerate(data.get("groups") or []):
        opacity = (group.get("shadow") or {}).get("opacity")
        if not isinstance(opacity, (int, float)) or opacity <= 0:
            name = group.get("name", index)
            fail(f"icon.json: groups[{index}] ({name}) shadow.opacity must be > 0 (light-Dock visibility guard)")


def check_comment_budget():
    files = []
    for directory in ("Sources", "App", "Scripts"):
        base = ROOT / directory
        if not base.is_dir():
            continue
        for path in base.rglob("*.swift"):
            name = path.name
            if name.endswith(("Tests.swift", "Test.swift")):
                continue
            if "/Tests/" in str(path) or "/tests/" in str(path):
                continue
            files.append(path)
    total = 0
    comments = 0
    comment_re = re.compile(r"^\s*(//|/\*|\*)")
    for path in files:
        for line in path.read_text().splitlines():
            if not line.strip():
                continue
            total += 1
            if comment_re.match(line):
                comments += 1
    if total and comments > int(total * COMMENT_BUDGET):
        fail(f"comment budget exceeded: {comments} comment lines > 12% of {total} non-blank lines")


def main():
    check_root_files()
    check_agent_links()
    check_release_settings((ROOT / "project.yml").read_text().splitlines())
    check_icon()
    check_comment_budget()
    for violation in violations:
        print(f"policy violation: {violation}", file=sys.stderr)
    return 1 if violations else 0


if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]:
        import unittest

        sys.dont_write_bytecode = True
        tests = unittest.defaultTestLoader.discover(str(ROOT / "Scripts"), pattern="test_repo_policy.py")
        sys.exit(0 if unittest.TextTestRunner().run(tests).wasSuccessful() else 1)
    sys.exit(main())
