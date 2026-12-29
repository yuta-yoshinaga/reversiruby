import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).parent
UPDATE = SCRIPTS / "shared-page-update.sh"
SYNC = SCRIPTS / "shared-page.sh"


class SharedPageUpdateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.origin = self.root / "origin.git"
        self.repo = self.root / "clone"
        self.source = self.root / "source"
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.source.mkdir()
        subprocess.run(["git", "init", "--bare", str(self.origin)], check=True, capture_output=True)
        subprocess.run(["git", "clone", str(self.origin), str(self.repo)], check=True, capture_output=True)
        self.git("config", "user.name", "Fixture")
        self.git("config", "user.email", "fixture@example.invalid")
        for directory in ("js", "css", "images", "fonts"):
            (self.source / "public" / directory).mkdir(parents=True, exist_ok=True)
            (self.source / "public" / directory / "asset.txt").write_text("v2 asset")
        (self.source / "public" / "index.html").write_text("        Reversi.start('#reversi');\n")
        (self.repo / "scripts").mkdir()
        shutil.copy2(UPDATE, self.repo / "scripts/shared-page-update.sh")
        shutil.copy2(SYNC, self.repo / "scripts/shared-page.sh")
        (self.repo / "scripts/shared-page.version").write_text("v1.0.0\n")
        (self.repo / "public").mkdir()
        (self.repo / "public/index.html").write_text("old\n")
        (self.repo / "marker").write_text("base")
        self.git("add", "scripts", "public", "marker")
        self.git("commit", "-m", "base")
        self.git("branch", "-M", "develop")
        self.git("push", "-u", "origin", "develop")
        self.gh_log = self.root / "gh.log"
        self.prs = self.root / "prs.json"
        self.prs.write_text("[]")
        gh = self.bin / "gh"
        gh.write_text('''#!/usr/bin/env python3
import json, os, sys
a=sys.argv[1:]
with open(os.environ["GH_LOG"], "a") as f: f.write(json.dumps(a)+"\\n")
if os.environ.get("GH_FAIL"): sys.exit(9)
if a[:2] == ["api", "repos/yuta-yoshinaga/reversigo/releases/latest"]:
 print(os.environ.get("LATEST", "v2.0.0")); sys.exit(0)
if a[:3] == ["pr", "list", "--head"]: print(open(os.environ["PRS"]).read()); sys.exit(0)
if a[:2] in (["pr", "create"], ["pr", "edit"]): sys.exit(0)
sys.exit(8)
''')
        gh.chmod(0o755)
        self.report = self.root / "report.md"
        self.env = {**os.environ, "PATH": f"{self.bin}:{os.environ['PATH']}", "GH_LOG": str(self.gh_log), "PRS": str(self.prs), "LATEST": "v2.0.0", "SHARED_PAGE_SOURCE": str(self.source), "RUNNER_TEMP": str(self.root)}

    def tearDown(self):
        self.temp.cleanup()

    def git(self, *args, check=True):
        return subprocess.run(["git", *args], cwd=self.repo, check=check, capture_output=True, text=True)

    def invoke(self):
        return subprocess.run(["bash", "scripts/shared-page-update.sh", str(self.report)], cwd=self.repo, env=self.env, capture_output=True, text=True)

    def calls(self):
        return [json.loads(line) for line in self.gh_log.read_text().splitlines()] if self.gh_log.exists() else []

    def test_new_release_pushes_exact_payload_and_creates_pr(self):
        result = self.invoke()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.repo / "scripts/shared-page.version").read_text(), "v2.0.0\n")
        self.assertEqual((self.repo / "public/js/asset.txt").read_text(), "v2 asset")
        self.assertEqual(self.git("show", "-s", "--format=%ae", "HEAD").stdout.strip(), "41898282+github-actions[bot]@users.noreply.github.com")
        changed = self.git("diff-tree", "--no-commit-id", "--name-only", "-r", "HEAD").stdout.splitlines()
        self.assertEqual(set(changed), {"scripts/shared-page.version", "public/index.html", "public/js/asset.txt", "public/css/asset.txt", "public/images/asset.txt", "public/fonts/asset.txt"})
        self.assertEqual(self.git("rev-parse", "origin/chore/shared-page").stdout.strip(), self.git("rev-parse", "HEAD").stdout.strip())
        self.assertEqual((self.repo / "scripts/shared-page-update.sh").stat().st_mode & 0o111, 0o111)
        self.assertEqual(self.git("show", "HEAD:public/js/asset.txt").stdout, "v2 asset")
        self.assertIn(["pr", "create", "--base", "develop", "--head", "chore/shared-page", "--title", "feat: use the page of reversigo v2.0.0", "--body-file", str(self.root / "shared-page-pr.md")], self.calls())
        pr_body = (self.root / "shared-page-pr.md").read_text()
        for detail in ("v1.0.0 → v2.0.0", "reversigo/compare/v1.0.0...v2.0.0", "`docs/page-server-contract.md`", "`features: ['resume', 'redraw', 'undo', 'changeSettings', 'Moves', 'GameResult', 'Type3']`", "PC とスマホ", "`index.html` の `<head>`", "閉じると v2.0.0 は見送り"):
            self.assertIn(detail, pr_body)
        self.assertEqual(self.git("show", "HEAD:marker").stdout, "base")

    def test_same_old_and_numeric_release_comparisons(self):
        for current in ("v2.0.0", "v3.0.0"):
            with self.subTest(current=current):
                (self.repo / "scripts/shared-page.version").write_text(current + "\n")
                self.gh_log.unlink(missing_ok=True)
                result = self.invoke()
                self.assertEqual(result.returncode, 0)
                self.assertIn("up to date", result.stdout)
                self.assertFalse(any(call[:2] == ["pr", "create"] for call in self.calls()))
        (self.repo / "scripts/shared-page.version").write_text("v1.10.0\n")
        self.env["LATEST"] = "v1.9.0"
        result = self.invoke()
        self.assertEqual(result.returncode, 0)
        self.assertIn("up to date", result.stdout)
        (self.repo / "scripts/shared-page.version").write_text("v1.9.0\n")
        self.env["LATEST"] = "v1.10.0"
        result = self.invoke()
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        self.assertEqual((self.repo / "scripts/shared-page.version").read_text(), "v1.10.0\n")

    def test_invalid_tag_and_gh_failure_do_not_report(self):
        for env in ({"LATEST": "latest"}, {"GH_FAIL": "1"}):
            self.report.write_text("stale")
            self.env.update(env)
            result = self.invoke()
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(self.report.read_text(), "")
            self.env.pop("GH_FAIL", None)
            self.env["LATEST"] = "v2.0.0"

    def test_same_open_closed_and_other_authors(self):
        for state in ("OPEN", "CLOSED"):
            self.prs.write_text(json.dumps([{"number": 5, "title": "feat: use the page of reversigo v2.0.0", "state": state, "author": {"login": "app/github-actions"}, "isCrossRepository": False}]))
            result = self.invoke()
            self.assertEqual(result.returncode, 0)
            self.assertFalse((self.repo / "public/js/asset.txt").exists())
        self.prs.write_text(json.dumps([{"number": 6, "title": "feat: use the page of reversigo v2.0.0", "state": "OPEN", "author": {"login": "human"}, "isCrossRepository": False}]))
        result = self.invoke()
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        self.assertTrue((self.repo / "public/js/asset.txt").exists())

    def test_other_open_bot_pr_is_edited(self):
        self.env["LATEST"] = "v1.5.0"
        self.assertEqual(self.invoke().returncode, 0)
        first_sha = self.git("rev-parse", "origin/chore/shared-page").stdout.strip()
        self.prs.write_text(json.dumps([{"number": 8, "title": "feat: use the page of reversigo v1.5.0", "state": "OPEN", "author": {"login": "app/github-actions"}, "isCrossRepository": False}]))
        (self.source / "public/js/asset.txt").write_text("new v2 asset")
        self.env["LATEST"] = "v2.0.0"
        result = self.invoke()
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        self.assertTrue(any(call[:3] == ["pr", "edit", "8"] for call in self.calls()), self.calls())
        self.assertNotEqual(self.git("rev-parse", "origin/chore/shared-page").stdout.strip(), first_sha)
        self.assertEqual(self.git("show", "origin/chore/shared-page:scripts/shared-page.version").stdout.strip(), "v2.0.0")

    def test_sync_failure_reports_and_does_not_push(self):
        (self.source / "public/unknown").write_text("bad")
        result = self.invoke()
        self.assertEqual(result.returncode, 0)
        self.assertIn("v1.0.0 から v2.0.0", self.report.read_text())
        self.assertIn("unknown entry", self.report.read_text())
        self.assertEqual(self.git("rev-parse", "HEAD").stdout.strip(), self.git("rev-parse", "origin/develop").stdout.strip())

    def test_public_unchanged_and_human_branch_are_not_overwritten(self):
        for directory in ("js", "css", "images", "fonts"):
            (self.repo / "public" / directory).mkdir()
            (self.repo / "public" / directory / "asset.txt").write_text("v2 asset")
        (self.repo / "public/index.html").write_text("        Reversi.start('#reversi', { storage: 'ruby', dialect: 'legacy', features: ['resume', 'redraw', 'undo', 'changeSettings', 'Moves', 'GameResult', 'Type3'] });\n")
        self.git("add", "public")
        self.git("commit", "-m", "already same")
        self.git("push", "origin", "HEAD:develop")
        result = self.invoke()
        self.assertEqual(result.returncode, 0)
        self.assertIn("public/ is unchanged", result.stdout)
        self.assertEqual((self.repo / "scripts/shared-page.version").read_text(), "v1.0.0\n")

        self.git("checkout", "develop")
        self.git("checkout", "-b", "chore/shared-page")
        (self.repo / "human.txt").write_text("human")
        self.git("add", "human.txt")
        self.git("commit", "-m", "human")
        self.git("push", "origin", "chore/shared-page")
        human = self.git("rev-parse", "HEAD").stdout
        self.git("checkout", "develop")
        (self.source / "public/js/asset.txt").write_text("v3 asset")
        self.env["LATEST"] = "v3.0.0"
        result = self.invoke()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("人の作業", self.report.read_text())
        self.assertEqual(self.git("ls-remote", "origin", "refs/heads/chore/shared-page").stdout.split()[0], human.strip())
        self.assertFalse(any(call[:2] == ["pr", "create"] for call in self.calls()))

    def test_amended_bot_commit_is_not_overwritten(self):
        self.assertEqual(self.invoke().returncode, 0)
        (self.repo / "public/js/asset.txt").write_text("human fix")
        self.git("commit", "-a", "--amend", "--no-edit")
        self.git("push", "--force", "origin", "chore/shared-page")
        amended = self.git("rev-parse", "HEAD").stdout
        self.git("checkout", "develop")
        self.env["LATEST"] = "v3.0.0"
        self.assertEqual(self.invoke().returncode, 0)
        self.assertIn("人の作業", self.report.read_text())
        self.assertEqual(self.git("ls-remote", "origin", "refs/heads/chore/shared-page").stdout.split()[0], amended.strip())

    def test_refuses_to_run_outside_actions(self):
        del self.env["RUNNER_TEMP"]
        self.assertNotEqual(self.invoke().returncode, 0)
        self.assertEqual(self.calls(), [])


if __name__ == "__main__":
    unittest.main()
