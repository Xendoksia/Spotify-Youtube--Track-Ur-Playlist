import unittest
from unittest import mock

from playlist_tracker.api import credits
from playlist_tracker.api.overview import artist_url
from playlist_tracker.core import i18n
from playlist_tracker.music import artwork

CREDITS = {
    "Juniper Static": {"author": "Ada Lindqvist", "license": "CC BY-SA 4.0", "source": "https://commons.example/a"},
    "Mira Okonkwo-Lind": {"author": "Tomás Herrera", "license": "CC BY 2.0", "source": "https://commons.example/b"},
    "Kestrel Avenue": {"author": "Kenji Watanabe", "license": "CC BY-SA 4.0", "source": "https://commons.example/c"},
    "Polar Arcade": {"author": "Ada Lindqvist", "license": "CC BY-SA 4.0", "source": "https://commons.example/d"},
}


class CreditsTest(unittest.TestCase):
    def setUp(self):
        i18n.set_language("en")
        self.addCleanup(i18n.set_language, None)
        patcher = mock.patch.object(artwork, "photo_credit", CREDITS.get)
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_the_line_groups_the_photographers_by_licence(self):
        self.assertEqual(
            credits.line(["Juniper Static", "Mira Okonkwo-Lind", "Kestrel Avenue", "Polar Arcade", "No Photo"]),
            "Photos: Ada Lindqvist, Kenji Watanabe (CC BY-SA 4.0), Tomás Herrera (CC BY 2.0) · Wikimedia Commons")

    def test_one_photo_and_none(self):
        self.assertEqual(credits.line(["Juniper Static"]), "Photo: Ada Lindqvist (CC BY-SA 4.0) · Wikimedia Commons")
        self.assertEqual(credits.line(["No Photo"]), "")

    def test_a_slide_s_photos_are_found_wherever_its_parts_put_them(self):
        slide = {"caption": "", "parts": [{"type": "ring", "src": artist_url("Juniper Static")},
                                          {"lineup": [{"image": artist_url("Kestrel Avenue")},
                                                      {"image": "/api/cover?artist=A&album=B&name=C"}]},
                                          {"star": {"image": artist_url("Juniper Static")}}]}
        self.assertEqual(credits.names_in(slide), ["Juniper Static", "Kestrel Avenue"])

    def test_the_page_lists_the_credited_photos_by_licence_most_first(self):
        kept = {artwork.artist_path(name).name: credit for name, credit in CREDITS.items()}
        with mock.patch.object(artwork, "all_photo_credits", return_value=kept), \
                mock.patch.object(credits, "_artists", return_value=["Polar Arcade", "Mira Okonkwo-Lind", "No Photo",
                                                                     "Kestrel Avenue", "Juniper Static"]):
            page = credits.page()
        self.assertEqual([(g["license"], g["count"]) for g in page["groups"]],
                         [("CC BY-SA 4.0", "3 photos"), ("CC BY 2.0", "1 photo")])
        self.assertEqual([r["artist"] for r in page["groups"][0]["rows"]],
                         ["Juniper Static", "Kestrel Avenue", "Polar Arcade"])
        self.assertEqual(page["groups"][1]["rows"][0]["author"], "Photo: Tomás Herrera")


if __name__ == "__main__":
    unittest.main()
