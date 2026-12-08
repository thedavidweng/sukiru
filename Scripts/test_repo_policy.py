import importlib.util
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    "repo_policy", Path(__file__).with_name("check-repo-policy.py")
)
policy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(policy)


class AgentLinksTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        context = patch.object(policy, "ROOT", self.root)
        context.start()
        self.addCleanup(context.stop)
        policy.violations.clear()

    def test_existing_relative_link_and_non_file_links(self):
        (self.root / "decision record.md").write_text("# Choice\n", encoding="utf-8")
        (self.root / "AGENTS.md").write_text(
            "[Decision](decision%20record.md#choice) [Here](#local) "
            "[External](https://example.com/spec)\n", encoding="utf-8"
        )
        policy.check_agent_links()
        self.assertEqual(policy.violations, [])

    def test_deleted_link_target(self):
        (self.root / "AGENTS.md").write_text("# Title\n\n[Rule](docs/missing.md)\n", encoding="utf-8")
        policy.check_agent_links()
        self.assertEqual(policy.violations, ["AGENTS.md:3: broken local link docs/missing.md"])

    def test_link_inside_multiline_paragraph_reports_its_own_line(self):
        (self.root / "AGENTS.md").write_text(
            "Introduction\nsee [Rule](docs/missing.md)\nand  \n[Other](docs/gone.md)\n", encoding="utf-8"
        )
        policy.check_agent_links()
        self.assertEqual(policy.violations, [
            "AGENTS.md:2: broken local link docs/missing.md",
            "AGENTS.md:4: broken local link docs/gone.md",
        ])

    def test_path_outside_repository_is_rejected(self):
        (self.root / "AGENTS.md").write_text("[Other](../other.md)\n", encoding="utf-8")
        policy.check_agent_links()
        self.assertEqual(policy.violations, ["AGENTS.md:1: broken local link ../other.md"])

    def test_titled_and_angle_bracket_links(self):
        (self.root / "AGENTS.md").write_text(
            '[Titled](docs/missing.md "Description")\n\n'
            '[Spaces](<docs/missing with spaces.md>)\n', encoding="utf-8"
        )
        policy.check_agent_links()
        self.assertEqual(policy.violations, [
            "AGENTS.md:1: broken local link docs/missing.md",
            "AGENTS.md:3: broken local link docs/missing%20with%20spaces.md",
        ])

    def test_code_examples_are_not_links(self):
        (self.root / "AGENTS.md").write_text(
            '`[Example](not-a-link.md)`\n\n'
            '```markdown\n[Another](not-a-link-either.md)\n```\n', encoding="utf-8"
        )
        policy.check_agent_links()
        self.assertEqual(policy.violations, [])
