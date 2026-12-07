#!/usr/bin/env python3
"""Repo policy checks that lint cannot express: file layout, dependency pins,
release build settings, app-icon contrast guard and the comment budget.
Exits 0 on pass, 1 with one stderr line per violation on failure."""

import json
import re
import sys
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


def check_package_swift():
    text = (ROOT / "Package.swift").read_text()
    for match in re.finditer(r"\.package\s*\(", text):
        line = text[: match.start()].count("\n") + 1
        fail(f"Package.swift:{line}: third-party package dependency is not allowed")


def parse_project_yml():
    lines = (ROOT / "project.yml").read_text().splitlines()
    packages = {}
    in_packages = False
    for line in lines:
        if re.match(r"^packages:\s*$", line):
            in_packages = True
            continue
        if in_packages:
            if line and not line[0].isspace():
                break
            entry = re.match(r"^  (\S+):\s*$", line)
            if entry:
                packages[entry.group(1)] = []
            elif packages:
                packages[next(reversed(packages))].append(line.strip())
    return lines, packages


def check_packages(packages):
    allowed = {"SukiruCore", "Sparkle"}
    for name in packages:
        if name not in allowed:
            fail(f"project.yml: unexpected package '{name}' (only SukiruCore and Sparkle are allowed)")
    if "SukiruCore" not in packages:
        fail("project.yml: packages section is missing SukiruCore")
    elif not any(re.match(r"path:\s*\.\s*$", item) for item in packages["SukiruCore"]):
        fail("project.yml: SukiruCore must be a local package with 'path: .'")
    if "Sparkle" not in packages:
        fail("project.yml: packages section is missing Sparkle")
        return None
    version = None
    for item in packages["Sparkle"]:
        match = re.match(r'exactVersion:\s*["\']?([^"\'\s]+)', item)
        if match:
            version = match.group(1)
    if version is None:
        fail("project.yml: Sparkle must be pinned with exactVersion")
    return version


def check_sparkle_version(project_version):
    if project_version is None:
        return
    text = (ROOT / ".github/workflows/release.yml").read_text()
    match = re.search(r'SPARKLE_VERSION:\s*["\']?([^"\'\s]+)', text)
    if not match:
        fail("release.yml: SPARKLE_VERSION is not set")
    elif match.group(1) != project_version:
        fail(
            f"Sparkle version mismatch: project.yml exactVersion {project_version} "
            f"!= release.yml SPARKLE_VERSION {match.group(1)}"
        )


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
    check_package_swift()
    lines, packages = parse_project_yml()
    sparkle_version = check_packages(packages)
    check_sparkle_version(sparkle_version)
    check_release_settings(lines)
    check_icon()
    check_comment_budget()
    for violation in violations:
        print(f"policy violation: {violation}", file=sys.stderr)
    return 1 if violations else 0


if __name__ == "__main__":
    sys.exit(main())
