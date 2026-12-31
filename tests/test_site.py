import json
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import importlib.util

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("build_site", ROOT / "site" / "build_site.py")
build_site = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build_site)


class SiteTest(unittest.TestCase):
    """The public pages carry exactly the texts the apps show, so Play's links never tell another story."""

    def test_every_paragraph_of_every_text_is_on_its_page(self):
        for document in build_site.PAGES:
            page = build_site.legal_page(document)
            data = json.loads((ROOT / "legal" / f"{document}.json").read_text(encoding="utf-8"))
            for language in ("tr", "en"):
                for section in data[language]["sections"]:
                    for paragraph in section["p"]:
                        self.assertIn(build_site.html.escape(paragraph), page, f"{document} {language}")
            self.assertIn(f"v{data['version']}", page)

    def test_the_deletion_page_tells_both_ways_in_both_languages(self):
        page = build_site.delete_page()
        for words in ("Hesabımı sil", "Delete my account", build_site.CONTACT, "Google Play"):
            self.assertIn(words, page)

    def test_build_writes_the_legal_pages_and_leaves_the_download_page_alone_without_an_installer(self):
        with tempfile.TemporaryDirectory() as folder, mock.patch.object(build_site, "OUT", Path(folder)),                 mock.patch.object(build_site, "installer", return_value=None):
            (Path(folder) / "index.html").write_text("<p>page</p>", encoding="utf-8")
            names = sorted(path.name for path in build_site.build())
            self.assertEqual((Path(folder) / "index.html").read_text(encoding="utf-8"), "<p>page</p>")
        self.assertEqual(names, ["consent.html", "delete.html", "privacy.html", "terms.html"])

    def test_the_download_page_names_the_installer_it_links(self):
        page = '<span id="dl-version">0</span> <span id="dl-size">0 MB</span> <code class="x" id="dl-sha">old</code>'
        stamped = build_site.stamp_download(page, {"dl-version": "1.2.0", "dl-size": "196 MB", "dl-sha": "ab12"})
        self.assertEqual(stamped, '<span id="dl-version">1.2.0</span> <span id="dl-size">196 MB</span> '
                                  '<code class="x" id="dl-sha">ab12</code>')


if __name__ == "__main__":
    unittest.main()
