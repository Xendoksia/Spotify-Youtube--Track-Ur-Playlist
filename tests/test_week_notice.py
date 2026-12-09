import unittest
from datetime import datetime
from unittest import mock

from playlist_tracker.core import i18n
from playlist_tracker.music import listening, week_notice
from tests.test_listening import ListeningTestCase


class WeekNoticeTest(ListeningTestCase):
    def setUp(self):
        super().setUp()
        self.config = {}
        for patcher in (mock.patch.object(i18n, "_language", "en"),
                        mock.patch.object(week_notice, "load_config", side_effect=lambda: dict(self.config)),
                        mock.patch.object(week_notice, "save_config", side_effect=self._save),
                        mock.patch.object(listening, "DB_PATH", self.db)):
            patcher.start()
            self.addCleanup(patcher.stop)
        # The functions take their db_path default from when they were defined: lead them to the test's
        for name in ("summary", "top_artists"):
            original = getattr(listening, name)
            patcher = mock.patch.object(week_notice.listening, name,
                                        lambda *args, original=original: original(*args, db_path=self.db))
            patcher.start()
            self.addCleanup(patcher.stop)

    def _save(self, config):
        self.config = dict(config)

    def monday(self, hour):
        return datetime(2026, 12, 7, hour).astimezone()

    def test_on_monday_from_ten_the_week_before_is_told_once(self):
        self.play("Linkin Park", "Numb", "2026-12-03 12:00")
        self.assertIsNone(week_notice.due(self.monday(9)))
        self.assertEqual(week_notice.due(self.monday(10)), "Your week in review is ready: 1 plays, most of all Linkin Park.")
        week_notice.told(self.monday(10))
        self.assertIsNone(week_notice.due(self.monday(11)))

    def test_not_on_other_days_nor_after_a_silent_week(self):
        self.assertIsNone(week_notice.due(self.monday(12)))
        self.play("Linkin Park", "Numb", "2026-12-03 12:00")
        self.assertIsNone(week_notice.due(datetime(2026, 12, 8, 12).astimezone()))


if __name__ == "__main__":
    unittest.main()
