# /// script
# requires-python = ">=3.10"
# dependencies = ["PyYAML==6.0.4"]
# ///
"""Check the SwiftPM/Xcode package boundary and Sparkle's release-tools pin."""

import argparse
import json
import re
import subprocess
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

import yaml

ROOT = Path(__file__).resolve().parents[1]
SPARKLE_URL = "https://github.com/sparkle-project/Sparkle"


def problems(package, resolved, project, release):
    errors = []
    if package["dependencies"] or resolved["pins"]:
        errors.append("SwiftPM dependencies and resolved pins must be empty (ADR 0015)")
    if any(target["type"] == "binary" for target in package["targets"]):
        errors.append("SwiftPM binary targets are not allowed")
    packages = project["packages"]
    sparkle = packages.get("Sparkle", {})
    if set(packages) != {"SukiruCore", "Sparkle"} or packages.get("SukiruCore") != {"path": "."}:
        errors.append("XcodeGen packages must be the local SukiruCore and Sparkle")
    version = sparkle.get("exactVersion")
    if (set(sparkle) != {"url", "exactVersion"} or sparkle.get("url") != SPARKLE_URL
            or not isinstance(version, str) or not re.fullmatch(r"2\.\d+\.\d+", version)):
        errors.append("pin the official Sparkle 2 package to an exact version")
    targets = project["targets"]
    consumers = [name for name, target in targets.items() for dependency in target.get("dependencies", [])
                 if dependency.get("package") == "Sparkle"]
    if consumers != ["Sukiru"] or targets["Sukiru"]["type"] != "application":
        errors.append("only the Sukiru application target can depend on Sparkle")
    env = release["jobs"]["release"]["env"]
    if env.get("SPARKLE_VERSION") != version:
        errors.append("release tools pin must match the project Sparkle version")
    if not re.fullmatch(r"[a-f0-9]{64}", str(env.get("SPARKLE_TARBALL_SHA256", ""))):
        errors.append("release tools require a literal SHA-256")
    return errors


def parsed(command):
    return json.loads(subprocess.check_output(command, cwd=ROOT))


def xcode_project():
    with TemporaryDirectory() as tmp:
        output = Path(tmp) / "project.json"
        subprocess.run(["xcodegen", "dump", "--type", "json", "--file", output], cwd=ROOT, check=True)
        return json.loads(output.read_text(encoding="utf-8"))


def release_config():
    return yaml.safe_load((ROOT / ".github/workflows/release.yml").read_text(encoding="utf-8"))


class PolicyTests(unittest.TestCase):
    def setUp(self):
        self.package = {"dependencies": [], "targets": [{"type": "regular"}]}
        self.resolved = json.loads((ROOT / "Package.resolved").read_text(encoding="utf-8"))
        self.project = yaml.safe_load((ROOT / "project.yml").read_text(encoding="utf-8"))
        self.release = release_config()

    def check(self):
        return problems(self.package, self.resolved, self.project, self.release)

    def test_repository_project_and_pin(self):
        self.assertEqual(self.check(), [])

    def test_reject_swiftpm_package_and_resolved_pin(self):
        self.package["dependencies"] = [{"sourceControl": {}}]
        self.assertIn("SwiftPM dependencies and resolved pins must be empty (ADR 0015)", self.check())
        self.package["dependencies"] = []
        self.resolved["pins"] = ["stale"]
        self.assertIn("SwiftPM dependencies and resolved pins must be empty (ADR 0015)", self.check())

    def test_reject_binary_target(self):
        self.package["targets"].append({"type": "binary"})
        self.assertIn("SwiftPM binary targets are not allowed", self.check())

    def test_reject_extra_app_package(self):
        self.project["packages"]["Other"] = {"path": "vendor"}
        self.assertIn("XcodeGen packages must be the local SukiruCore and Sparkle", self.check())

    def test_reject_non_exact_or_wrong_source_sparkle(self):
        good_package = self.project["packages"]["Sparkle"]
        for package in ({"url": SPARKLE_URL, "from": "2.10.0"},
                        {"url": "https://example.com/Sparkle", "exactVersion": "2.10.0"},
                        {**good_package, "branch": "main"}):
            with self.subTest(package=package):
                self.project["packages"]["Sparkle"] = package
                self.assertIn("pin the official Sparkle 2 package to an exact version", self.check())

    def test_reject_sparkle_outside_application(self):
        self.project["targets"]["SukiruUITests"]["dependencies"].append({"package": "Sparkle"})
        self.assertIn("only the Sukiru application target can depend on Sparkle", self.check())

    def test_release_only_change_can_fail(self):
        env = self.release["jobs"]["release"]["env"]
        env["SPARKLE_VERSION"] = self.project["packages"]["Sparkle"]["exactVersion"] + "-different"
        env["SPARKLE_TARBALL_SHA256"] = "not-a-checksum"
        self.assertIn("release tools pin must match the project Sparkle version", self.check())
        self.assertIn("release tools require a literal SHA-256", self.check())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true", help="run policy fixtures without Swift/Xcode")
    args = parser.parse_args()
    if args.self_test:
        return 0 if unittest.TextTestRunner().run(
            unittest.defaultTestLoader.loadTestsFromTestCase(PolicyTests)
        ).wasSuccessful() else 1
    try:
        errors = problems(
            parsed(["swift", "package", "dump-package"]),
            json.loads((ROOT / "Package.resolved").read_text(encoding="utf-8")),
            xcode_project(),
            release_config(),
        )
    except (OSError, ValueError, KeyError, TypeError, subprocess.CalledProcessError, yaml.YAMLError) as error:
        parser.exit(1, f"dependency policy could not read build configuration: {error}\n")
    for problem in errors:
        print(problem)
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
