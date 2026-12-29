import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("shared-page.sh")
START = b"        Reversi.start('#reversi');"
EXPECTED_START = b"        Reversi.start('#reversi', { storage: 'ruby', dialect: 'legacy', features: ['resume', 'redraw', 'undo', 'changeSettings', 'Moves', 'GameResult', 'Type3'] });"


class SharedPageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name) / "repo"
        self.source = Path(self.temp.name) / "source"
        (self.root / "scripts").mkdir(parents=True)
        (self.root / "public").mkdir()
        (self.source / "public").mkdir(parents=True)
        self.write_source()
        self.env = {**os.environ, "SHARED_PAGE_ROOT": str(self.root), "SHARED_PAGE_SOURCE": str(self.source)}

    def tearDown(self):
        self.temp.cleanup()

    def write_source(self, startup=START, content=b"source"):
        public = self.source / "public"
        for name in ("js", "css", "images", "fonts"):
            (public / name).mkdir(exist_ok=True)
            (public / name / "file name.txt").write_bytes(content)
        (public / "index.html").write_bytes(b"<html>\n" + startup + b"\n</html>")

    def invoke(self, *args):
        return subprocess.run(["bash", str(SCRIPT), *args], env=self.env, capture_output=True, text=True)

    def sync(self):
        result = self.invoke("sync", "v1.2.3")
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_sync_then_check_and_no_final_newline(self):
        (self.source / "public" / "index.html").write_bytes(START)
        self.sync()
        result = self.invoke("check")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), "public/ matches reversigo v1.2.3")
        self.assertEqual((self.root / "public" / "index.html").read_bytes(), EXPECTED_START)

    def test_manifest_is_optional_copy_and_checked(self):
        manifest = self.source / "public" / "manifest.json"
        manifest.write_text('{"name":"source"}\n')
        self.sync()
        local = self.root / "public" / "manifest.json"
        self.assertEqual(local.read_text(), '{"name":"source"}\n')
        self.assertEqual(self.invoke("check").returncode, 0)
        local.write_text('{"name":"changed"}\n')
        self.assert_drift("manifest.json")
        local.unlink()
        self.assert_drift("manifest.json")
        local.write_text("extra\n")
        manifest.unlink()
        self.assert_drift("manifest.json")
        self.sync()
        self.assertFalse(local.exists())

    def test_manifest_directory_is_rejected_without_changes(self):
        self.sync()
        manifest = self.source / "public" / "manifest.json"
        manifest.mkdir()
        before = (self.root / "public" / "index.html").read_bytes()
        result = self.invoke("sync", "v2.0.0")
        self.assertEqual(result.returncode, 1)
        self.assertIn("manifest.json", result.stderr)
        self.assertEqual((self.root / "public" / "index.html").read_bytes(), before)

    def test_local_manifest_directory_is_rejected_without_changes(self):
        self.sync()
        manifest = self.root / "public" / "manifest.json"
        manifest.mkdir()
        before = (self.root / "public/index.html").read_bytes()
        result = self.invoke("sync", "v2.0.0")
        self.assertEqual(result.returncode, 1)
        self.assertIn("manifest.json", result.stderr)
        self.assertEqual((self.root / "public/index.html").read_bytes(), before)

    def assert_drift(self, *expected):
        result = self.invoke("check")
        self.assertEqual(result.returncode, 1, result.stderr)
        for text in expected:
            # Newer diff versions put quotes around names that contain spaces.
            self.assertIn(text, result.stderr.replace("'", ""))

    def test_detects_a_changed_file(self):
        self.sync()
        (self.root / "public" / "js" / "file name.txt").write_text("changed")
        self.assert_drift("actual/js/file name.txt differ")

    def test_detects_an_extra_file_even_when_empty(self):
        self.sync()
        (self.root / "public" / "css" / "extra name.txt").write_bytes(b"")
        self.assert_drift("Only in actual/css: extra name.txt")

    def test_detects_a_missing_file_even_when_empty(self):
        (self.source / "public" / "images" / "empty.txt").write_bytes(b"")
        self.sync()
        (self.root / "public" / "images" / "empty.txt").unlink()
        self.assert_drift("Only in expected/images: empty.txt")

    def test_detects_a_missing_directory(self):
        self.sync()
        shutil.rmtree(self.root / "public" / "fonts")
        self.assert_drift("actual/fonts")

    def test_reports_every_difference(self):
        self.sync()
        (self.root / "public" / "js" / "file name.txt").write_text("changed")
        (self.root / "public" / "fonts" / "extra.txt").write_text("extra")
        self.assert_drift("actual/js/file name.txt differ", "Only in actual/fonts: extra.txt")

    def test_detects_index_changes(self):
        self.sync()
        index = self.root / "public" / "index.html"
        good = index.read_bytes()
        for old, new in ((b"<html>", b"<body>"), (b", features: ['resume', 'redraw', 'undo', 'changeSettings', 'Moves', 'GameResult', 'Type3']", b""), (b"</html>", b"</html>\n")):
            with self.subTest(old=old):
                self.assertEqual(good.count(old), 1)
                index.write_bytes(good.replace(old, new))
                self.assert_drift("public/index.html")
        index.write_bytes(good)
        self.assertEqual(self.invoke("check").returncode, 0)

    def test_invalid_source_startup_leaves_public_untouched(self):
        self.sync()
        before = {p.relative_to(self.root).as_posix(): p.read_bytes() for p in (self.root / "public").rglob("*") if p.is_file()}
        for startup in (b"no startup", START + b"\n" + START):
            self.write_source(startup=startup)
            result = self.invoke("sync", "v2.0.0")
            self.assertNotEqual(result.returncode, 0)
            after = {p.relative_to(self.root).as_posix(): p.read_bytes() for p in (self.root / "public").rglob("*") if p.is_file()}
            self.assertEqual(after, before)

    def test_unknown_source_entries_fail_sync_and_check_without_changes(self):
        self.sync()
        version = self.root / "scripts" / "shared-page.version"
        public = self.root / "public"
        (public / "kept.txt").write_bytes(b"keep")
        before_public = {p.relative_to(public).as_posix(): p.read_bytes() for p in public.rglob("*") if p.is_file()}
        before_version = version.read_bytes()
        for entry_name, is_dir in (("unknown file.txt", False), (".unknown-dir", True)):
            with self.subTest(entry=entry_name):
                entry = self.source / "public" / entry_name
                if is_dir:
                    entry.mkdir()
                else:
                    entry.write_bytes(b"unknown")
                for command in (("sync", "v2.0.0"), ("check",)):
                    result = self.invoke(*command)
                    self.assertEqual(result.returncode, 1, result.stderr)
                    self.assertIn(f"unknown entry in source public/: {entry_name}", result.stderr)
                    after_public = {p.relative_to(public).as_posix(): p.read_bytes() for p in public.rglob("*") if p.is_file()}
                    self.assertEqual(after_public, before_public)
                    self.assertEqual(version.read_bytes(), before_version)
                if is_dir:
                    entry.rmdir()
                else:
                    entry.unlink()

    def test_sync_removes_old_files_keeps_404_and_writes_version(self):
        public = self.root / "public"
        (public / "js").mkdir()
        (public / "js" / "old.txt").write_text("old")
        (public / "404.html").write_text("keep")
        self.sync()
        self.assertFalse((public / "js" / "old.txt").exists())
        self.assertEqual((public / "404.html").read_text(), "keep")
        self.assertEqual((self.root / "scripts" / "shared-page.version").read_text(), "v1.2.3\n")

    def test_invalid_tag_fails(self):
        result = self.invoke("sync", "v1.2")
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.root / "scripts" / "shared-page.version").exists())


if __name__ == "__main__":
    unittest.main()
