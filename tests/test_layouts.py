import unittest
from unittest import mock

from playlist_tracker.api import settings
from playlist_tracker.core import plan


def on_plan(name: str):
    return mock.patch.dict("os.environ", {plan.FORCED_ENV: name})


class LayoutsTest(unittest.TestCase):
    def test_classic_is_the_default_and_unbuilt_layouts_are_not_taken(self):
        with on_plan("premium"):
            self.assertEqual(settings.current_layout({}), "klasik")
            self.assertEqual(settings.current_layout({"LAYOUT": "nothing"}), "klasik")
            # A layout not built yet is not taken (all twelve are built now, so one is made unbuilt here)
            with mock.patch.object(settings, "READY_LAYOUTS", ("klasik", "pixel")):
                self.assertEqual(settings.current_layout({"LAYOUT": "plak"}), "klasik")
            self.assertEqual(set(settings.READY_LAYOUTS), set(settings.LAYOUTS))

    def test_free_plan_shows_classic_and_keeps_the_choice(self):
        with mock.patch.object(settings, "READY_LAYOUTS", ("klasik", "pixel")):
            config = {"LAYOUT": "pixel"}
            with on_plan("free"):
                self.assertEqual(settings.current_layout(config), "klasik")
            with on_plan("premium"):
                self.assertEqual(settings.current_layout(config), "pixel")

    def test_cover_light_and_record_backdrops_are_premium(self):
        with on_plan("free"):
            self.assertEqual(settings.current_backdrop({"BACKDROP": "e"}), "a")
            self.assertEqual(settings.current_backdrop({"BACKDROP": "b"}), "b")
        with on_plan("premium"):
            self.assertEqual(settings.current_backdrop({"BACKDROP": "h"}), "h")

    def test_settings_list_layouts_with_locks_and_soon(self):
        config = {"LAYOUT": "klasik"}
        with mock.patch.object(settings, "load_config", lambda: dict(config)), on_plan("free"):
            data = settings.settings()
        layouts = {item["id"]: item for item in data["layouts"]}
        self.assertEqual(list(layouts), list(settings.LAYOUTS))
        self.assertFalse(layouts["klasik"]["locked"])
        self.assertTrue(layouts["pixel"]["locked"])
        self.assertEqual(layouts["klasik"]["ready"], True)
        backdrops = {item["id"]: item["locked"] for item in data["backdrops"]}
        self.assertEqual(backdrops, {"a": False, "b": False, "e": True, "h": True})

    def test_a_new_layout_is_saved_and_synced(self):
        config = {"LAYOUT": "klasik"}
        with mock.patch.object(settings, "READY_LAYOUTS", ("klasik", "pixel")), \
                mock.patch.object(settings, "load_config", lambda: dict(config)), \
                mock.patch.object(settings, "save_config", config.update), \
                mock.patch.object(settings.background, "autostart_enabled", lambda: False), \
                mock.patch.object(settings.sync, "syncer", None), on_plan("premium"):
            settings.save({"layout": "pixel", "language": settings.i18n.current(), "theme": "system"}, lambda *a: None)
            self.assertEqual(config["LAYOUT"], "pixel")
            self.assertFalse(config["SETTINGS_SYNCED"])
        with on_plan("free"):
            # The free plan cannot choose one
            config2 = {"LAYOUT": "klasik"}
            with mock.patch.object(settings, "READY_LAYOUTS", ("klasik", "pixel")), \
                    mock.patch.object(settings, "load_config", lambda: dict(config2)), \
                    mock.patch.object(settings, "save_config", config2.update), \
                    mock.patch.object(settings.background, "autostart_enabled", lambda: False):
                settings.save({"layout": "pixel", "language": settings.i18n.current(), "theme": "system"}, lambda *a: None)
            self.assertEqual(config2["LAYOUT"], "klasik")


if __name__ == "__main__":
    unittest.main()
