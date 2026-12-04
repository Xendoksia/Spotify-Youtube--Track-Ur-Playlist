import unittest
from datetime import date, datetime

from playlist_tracker.music import note
from tests.test_listening import ListeningTestCase

NOW = datetime(2026, 12, 5, 12).astimezone()


class NoteTest(ListeningTestCase):
    def test_a_weekly_note_comes_on_mondays_and_a_daily_one_every_day(self):
        self.assertEqual(note.note_day(date(2026, 12, 5), 7), date(2026, 11, 30))
        self.assertEqual(note.note_day(date(2026, 11, 30), 7), date(2026, 11, 30))
        self.assertEqual(note.note_day(date(2026, 12, 5), 1), date(2026, 12, 5))

    def test_the_note_tells_the_seven_days_before_its_day(self):
        for day in (28, 29, 30):
            self.play("Linkin Park", "Numb", f"2026-11-{day} 20:00")
        self.play("Evanescence", "Lacrymosa", "2026-12-02 21:00")
        self.play("Metallica", "One", "2026-11-25 20:00")  # the week before
        self.play("Metallica", "One", "2026-11-26 20:00")
        for day in (1, 2, 3):
            self.play("Göksel", "Kıskanıyorum", f"2026-11-0{day} 10:00")  # long ago
        found = note.note(1, now=NOW, db_path=self.db)
        self.assertEqual((found["day"], found["start"], found["end"]), ("2026-12-05", "2026-11-28", "2026-12-04"))
        self.assertEqual((found["plays"], found["top"], found["new"]), (4, {"name": "Linkin Park", "plays": 3}, 2))
        self.assertEqual((found["part"], found["change"]), ("evening", 100))
        self.assertEqual([song["name"] for song in found["back"]], ["Kıskanıyorum"])

    def test_no_plays_in_the_seven_days_is_no_note(self):
        self.play("Metallica", "One", "2026-11-01 20:00")
        self.assertIsNone(note.note(1, now=NOW, db_path=self.db))

    def test_half_rounds_away_from_zero_as_on_the_phone(self):
        self.assertEqual((note._round(2.5), note._round(-2.5), note._round(-23.4)), (3, -3, -23))


if __name__ == "__main__":
    unittest.main()
