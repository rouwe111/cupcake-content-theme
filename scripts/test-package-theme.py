#!/usr/bin/env python3
"""Regression tests for the release package and automatic version selection."""
import importlib.util
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

spec = importlib.util.spec_from_file_location("package_theme", Path(__file__).with_name("package-theme.py"))
theme = importlib.util.module_from_spec(spec)
spec.loader.exec_module(theme)


class ThemePackageTests(unittest.TestCase):
    def test_version_selection(self):
        self.assertEqual(theme.choose_version("1.1.7", ["v1.1.7"], []), "1.1.8")
        self.assertEqual(theme.choose_version("2.0.0", ["v1.1.7"], []), "2.0.0")
        self.assertEqual(theme.choose_version("1.1.7", ["v1.1.8", "v1.1.9"], ["v1.1.8"]), "1.1.8")
        self.assertEqual(theme.choose_version("1.1.7", ["v1.2.9", "v1.2.10", "v9.0.0-rc"], []), "1.2.11")

    def test_installable_deterministic_zip(self):
        with tempfile.TemporaryDirectory() as temp:
            first = Path(temp) / "first.zip"
            second = Path(temp) / "second.zip"
            original = theme.source_version()
            theme.package(first, "9.0.1")
            theme.package(second, "9.0.1")
            self.assertEqual(first.read_bytes(), second.read_bytes())
            with ZipFile(first) as archive:
                files = set(archive.namelist())
                self.assertEqual(archive.testzip(), None)
                for name in theme.REQUIRED:
                    self.assertIn(f"{theme.SLUG}/{name}", files)
                for name in files:
                    self.assertTrue(name.startswith(f"{theme.SLUG}/"))
                    self.assertNotIn("/.github/", name)
                    self.assertNotIn("/scripts/", name)
                    self.assertNotIn("/.git", name)
                self.assertIn(f"{theme.SLUG}/inc/elementor/class-elementor-integration.php", files)
                self.assertIn(f"{theme.SLUG}/assets/css/main.css", files)
                self.assertIn(b"Version: 9.0.1", archive.read(f"{theme.SLUG}/style.css"))
                self.assertEqual(theme.source_version(), original)


if __name__ == "__main__":
    unittest.main()
