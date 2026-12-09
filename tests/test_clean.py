import unittest

from playlist_tracker.music.apps import clean, skipped

# (artist, title) as YouTube Music gives them, and as a play keeps them
CASES = [
    (("Linkin Park - Topic", "Numb"), ("Linkin Park", "Numb")),
    (("LinkinParkVEVO", "Linkin Park - Numb (Official Music Video) [4K]"), ("Linkin Park", "Numb")),
    (("Evanescence", "Bring Me To Life (Lyrics)"), ("Evanescence", "Bring Me To Life")),
    (("Duman", "Bu Akşam (Şarkı Sözleri) | Duman"), ("Duman", "Bu Akşam")),
    (("DJ X", "Numb x In The End Mashup"), ("DJ X", "Numb x In The End")),
    (("Tarkan", "Şımarık - Lyrics"), ("Tarkan", "Şımarık")),
    (("Sezen Aksu Official", "Gidiyorum 【MV】"), ("Sezen Aksu", "Gidiyorum")),
    (("Ati242", "Akşam (Official Audio) (Prod. Xmen)"), ("Ati242", "Akşam (Prod. Xmen)")),
    (("Metallica", "One (Remastered)"), ("Metallica", "One (Remastered)")),
    (("Skillet", "Monster [HD] (Lyric Video)"), ("Skillet", "Monster")),
    (("NF", "The Search (Audio)"), ("NF", "The Search")),
    (("Mor ve Ötesi", "Bir Derdim Var (Türkçe Altyazılı)"), ("Mor ve Ötesi", "Bir Derdim Var")),
    (("Starset", "Monster (Remix)"), ("Starset", "Monster (Remix)")),
]


class CleanTest(unittest.TestCase):
    def test_video_names_lose_what_only_the_video_carries(self):
        for given, kept in CASES:
            self.assertEqual(clean("ytmusic", *given), kept, given)

    def test_spotify_names_are_kept_as_they_are(self):
        self.assertEqual(clean("spotify", "A - Topic", "Song (Official Video)"), ("A - Topic", "Song (Official Video)"))

    def test_mashups_and_medleys_are_not_songs(self):
        for title in ("Numb x In The End Mashup", "Linkin Park Mash-Up (Official)", "90s Medley", "Summer MEGAMIX 2026",
                      "Best Mashups", "Starset x Breaking Benjamin - Monster", "Numb × Faint", "Numb vs. Faint"):
            self.assertTrue(skipped("ytmusic", title), title)
        for title in ("Numb", "Mashed Potatoes", "Xenia", "Remix (Extended)", "Lux Aeterna", "Versus"):
            self.assertFalse(skipped("ytmusic", title), title)
        self.assertFalse(skipped("spotify", "Numb x In The End Mashup"))

    def test_a_name_made_only_of_notes_stays(self):
        self.assertEqual(clean("ytmusic", "A", "(Official Video)"), ("A", "(Official Video)"))


if __name__ == "__main__":
    unittest.main()
