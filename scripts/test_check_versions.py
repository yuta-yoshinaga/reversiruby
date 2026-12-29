import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("check_versions.py")


class CheckVersionsTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.data = self.root / "data"
        self.data.mkdir()
        (self.root / "Dockerfile").write_text("FROM ruby:4.0.10-trixie\n")
        (self.root / "docker/dev").mkdir(parents=True)
        (self.root / "docker/dev/Dockerfile").write_text("FROM ruby:4.0.10-trixie\n")
        (self.root / "Gemfile").write_text('ruby "~> 4.0.10"\n')
        (self.root / "Gemfile.lock").write_text("    rails (8.1.4.1)\n")
        self.ruby = [{"cycle": "4.0", "eol": False, "latest": "4.0.10"}]
        self.rails = [{"cycle": "8.1", "eol": False, "latest": "8.1.4.1"}]
        self.save()

    def tearDown(self):
        self.temp.cleanup()

    def save(self):
        (self.data / "ruby.json").write_text(json.dumps(self.ruby))
        (self.data / "rails.json").write_text(json.dumps(self.rails))

    def invoke(self, today="2026-01-01"):
        return subprocess.run([sys.executable, str(SCRIPT), "--today", today, "--data-dir", str(self.data), "--root", str(self.root)], capture_output=True, text=True)

    def test_support_boundary_365_and_366_days(self):
        self.ruby[0]["eol"] = "2027-01-01"
        self.save()
        self.assertIn("Ruby", self.invoke().stdout)
        self.ruby[0]["eol"] = "2027-01-02"
        self.save()
        self.assertEqual(self.invoke().stdout, "")

    def test_old_three_part_series_is_accepted(self):
        self.ruby.append({"cycle": "2.0.0", "eol": "2016-02-24", "latest": "2.0.0-p648"})
        self.save()
        result = self.invoke()
        self.assertEqual((result.returncode, result.stdout), (0, ""), result.stderr)

    def test_eol_passed(self):
        self.rails[0]["eol"] = "2025-12-31"
        self.save()
        result = self.invoke()
        self.assertEqual(result.returncode, 0)
        self.assertIn("サポート終了済み", result.stdout)

    def test_only_new_stable_series_and_numeric_order(self):
        self.ruby.extend([
            {"cycle": "4.1", "eol": False, "latest": "4.1.0"},
            {"cycle": "4.2", "eol": False, "latest": "4.2.1"},
        ])
        self.rails.extend([
            {"cycle": "8.9", "eol": False, "latest": "8.9.9.9"},
            {"cycle": "8.10", "eol": False, "latest": "8.10.1.0"},
        ])
        self.save()
        result = self.invoke()
        self.assertIn("4.2", result.stdout)
        self.assertNotIn("新しい安定系列 `4.1`", result.stdout)
        self.assertIn("8.10", result.stdout)
        self.assertNotIn("8.9`", result.stdout)
        self.assertIn("Gemfile.lock, config/application.rb の load_defaults", result.stdout)

    def test_first_release_of_a_series_is_not_reported(self):
        self.ruby.append({"cycle": "4.1", "eol": False, "latest": "4.1.0"})
        self.rails.append({"cycle": "8.2", "eol": False, "latest": "8.2.0.1"})
        self.save()
        self.assertEqual(self.invoke().stdout, "")
        self.ruby[-1]["latest"] = "4.1.1"
        self.save()
        self.assertIn("新しい安定系列 `4.1`（`4.1.1`）", self.invoke().stdout)

    def test_patch_updates_are_not_reported(self):
        self.ruby[0]["latest"] = "4.0.11"
        self.rails[0]["latest"] = "8.1.5.0"
        self.save()
        self.assertEqual(self.invoke().stdout, "")

    def test_dockerfile_mismatch_fails(self):
        (self.root / "docker/dev/Dockerfile").write_text("FROM ruby:4.0.11-trixie\n")
        result = self.invoke()
        self.assertEqual(result.returncode, 1)
        self.assertIn("一致しません", result.stderr)

    def test_stages_of_the_dockerfile_must_match(self):
        dockerfile = self.root / "Dockerfile"
        dockerfile.write_text("FROM ruby:4.0.10-trixie AS gems\nFROM ruby:4.0.10-slim-trixie\n")
        self.assertEqual(self.invoke().returncode, 0)
        dockerfile.write_text("FROM ruby:4.0.10-trixie AS gems\nFROM ruby:4.0.11-slim-trixie\n")
        result = self.invoke()
        self.assertEqual(result.returncode, 1)
        self.assertIn("一致しません", result.stderr)

    def test_images_pinned_to_a_digest(self):
        full, slim = "@sha256:" + "a" * 64, "@sha256:" + "b" * 64
        dockerfile = self.root / "Dockerfile"
        (self.root / "docker/dev/Dockerfile").write_text(f"FROM ruby:4.0.10-trixie{full}\n")
        self.ruby.append({"cycle": "4.1", "eol": False, "latest": "4.1.1"})
        self.save()
        dockerfile.write_text(f"FROM ruby:4.0.10-trixie{full} AS gems\nFROM ruby:4.0.10-slim-trixie{slim}\n")
        result = self.invoke()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("現在の `4.0.10`", result.stdout)
        dockerfile.write_text(f"FROM ruby:4.0.10-trixie{full} AS gems\nFROM ruby:4.0.11-slim-trixie{slim}\n")
        result = self.invoke()
        self.assertEqual(result.returncode, 1)
        self.assertIn("一致しません", result.stderr)

    def test_invalid_json_and_missing_current_series_fail(self):
        (self.data / "ruby.json").write_text("{")
        result = self.invoke()
        self.assertEqual(result.returncode, 1)
        self.assertTrue(result.stderr)
        self.ruby = [{"cycle": "4.1", "latest": "4.1.1", "eol": False}]
        self.save()
        result = self.invoke()
        self.assertEqual(result.returncode, 1)
        self.assertIn("4.0 系列が一覧にありません", result.stderr)


if __name__ == "__main__":
    unittest.main()
