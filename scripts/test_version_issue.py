import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("version-issue.sh")
TITLE = "Ruby / Rails の更新確認"
# Another issue by the same bot, listed first, must never be touched.
OTHER = {"number": 7, "title": "other", "author": {"login": "app/github-actions"}, "body": "other"}


class VersionIssueTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.log = self.root / "log"
        self.issue_file = self.root / "issues.json"
        self.issue_file.write_text("[]")
        self.body = self.root / "body.md"
        self.body.write_text("needs update\n")
        gh = self.bin / "gh"
        gh.write_text('''#!/usr/bin/env python3
import json, os, sys
args=sys.argv[1:]
with open(os.environ["GH_LOG"], "a") as f: f.write(json.dumps(args) + "\\n")
if args[:3] == ["issue", "list", "--state"]:
 if os.environ.get("GH_FAIL"): sys.exit(9)
 print(open(os.environ["ISSUES"]).read())
elif args[:2] in (["issue", "create"], ["issue", "edit"], ["issue", "comment"], ["issue", "close"]): pass
else: sys.exit(8)
''')
        gh.chmod(0o755)
        self.env = {**os.environ, "PATH": f"{self.bin}:{os.environ['PATH']}", "GH_LOG": str(self.log), "ISSUES": str(self.issue_file)}

    def tearDown(self):
        self.temp.cleanup()

    def invoke(self, *args):
        return subprocess.run(["bash", str(SCRIPT), str(self.body), *args], env=self.env, capture_output=True, text=True)

    def calls(self):
        return [json.loads(line) for line in self.log.read_text().splitlines()] if self.log.exists() else []

    def set_issue(self, author="app/github-actions", body="old\n", title=TITLE):
        self.issue_file.write_text(json.dumps([OTHER, {"number": 42, "title": title, "author": {"login": author}, "body": body}]))

    def test_create_edit_same_body_and_close(self):
        self.assertEqual(self.invoke().returncode, 0)
        self.assertEqual(self.calls()[-1], ["issue", "create", "--title", TITLE, "--body-file", str(self.body)])
        self.set_issue()
        self.assertEqual(self.invoke().returncode, 0)
        self.assertEqual(self.calls()[-1], ["issue", "edit", "42", "--body-file", str(self.body)])
        self.set_issue(body="needs update")
        before = len(self.calls())
        self.assertEqual(self.invoke().returncode, 0)
        self.assertEqual(len(self.calls()), before + 1)
        self.assertFalse(any(call[:2] == ["issue", "edit"] for call in self.calls()[before:]))
        self.body.write_text("")
        self.assertEqual(self.invoke().returncode, 0)
        self.assertEqual([call[:3] for call in self.calls()][-2:], [["issue", "comment", "42"], ["issue", "close", "42"]])

    def test_human_issue_with_same_title_is_untouched(self):
        self.set_issue(author="human")
        self.assertEqual(self.invoke().returncode, 0)
        self.assertEqual(self.calls()[-1][:2], ["issue", "create"])

    def test_list_failure_propagates(self):
        self.env["GH_FAIL"] = "1"
        self.assertNotEqual(self.invoke().returncode, 0)

    def test_custom_title_is_used_for_create_and_search(self):
        title = "画面の更新が止まっています"
        self.assertEqual(self.invoke(title).returncode, 0)
        self.assertEqual(self.calls()[-1], ["issue", "create", "--title", title, "--body-file", str(self.body)])
        self.set_issue()
        self.assertEqual(self.invoke(title).returncode, 0)
        self.assertEqual(self.calls()[-1][:2], ["issue", "create"])
        self.set_issue(title=title)
        self.assertEqual(self.invoke(title).returncode, 0)
        self.assertEqual(self.calls()[-1], ["issue", "edit", "42", "--body-file", str(self.body)])
        self.assertEqual(len(self.calls()), 6)


if __name__ == "__main__":
    unittest.main()
