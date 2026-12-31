import json
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from playlist_tracker.core import account, config

SHIPPED = {"SUPABASE_URL": "https://project.supabase.co", "SUPABASE_KEY": "sb_publishable_x"}


class ShippedSettingsTest(unittest.TestCase):
    """An installed copy has the project's account service without a config.json of its own."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        (self.folder / "app_settings.json").write_text(json.dumps(SHIPPED), encoding="utf-8")
        for name, value in (("CONFIG_PATH", self.folder / "config.json"),
                            ("SHIPPED_PATH", self.folder / "app_settings.json"), ("_shipped", None)):
            patcher = mock.patch.object(config, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)

    def test_a_new_install_has_the_account_service(self):
        self.assertEqual({k: config.load_config()[k] for k in SHIPPED}, SHIPPED)
        self.assertTrue(account.configured(config.load_config()))

    def test_the_shipped_values_are_never_written_into_the_user_s_file(self):
        settings = config.load_config()
        settings["LANGUAGE"] = "tr"
        config.save_config(settings)
        self.assertEqual(json.loads(config.CONFIG_PATH.read_text(encoding="utf-8")), {"LANGUAGE": "tr"})

    def test_a_value_in_config_json_wins(self):
        config.CONFIG_PATH.write_text(json.dumps({"SUPABASE_URL": "https://mine.supabase.co"}), encoding="utf-8")
        self.assertEqual(config.load_config()["SUPABASE_URL"], "https://mine.supabase.co")
        self.assertEqual(config.load_config()["SUPABASE_KEY"], "sb_publishable_x")

    def test_without_the_file_nothing_is_added(self):
        config.SHIPPED_PATH.unlink()
        config._shipped = None
        self.assertEqual(config.load_config(), {})


if __name__ == "__main__":
    unittest.main()
