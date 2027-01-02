import tempfile
import unittest
from datetime import datetime, timezone
from pathlib import Path
from unittest import mock

from playlist_tracker.api import social as social_page
from playlist_tracker.core import account, i18n, social
from playlist_tracker.music import listening

USER = {"id": "u-1", "name": "Deniz Kaya", "email": "deniz@example.com"}
SAVED = {"username": "deniz", "display_name": "Deniz", "share_now": True, "share_recent": True,
         "share_stats": False, "share_board": True, "discoverable": True}


class UsernameTest(unittest.TestCase):
    def test_rules_as_the_database_checks_them(self):
        self.assertIsNone(social.username_problem("deniz"))
        self.assertIsNone(social.username_problem("de.niz_92"))
        self.assertEqual(social.username_problem("de"), "short")
        self.assertEqual(social.username_problem("a" * 21), "long")
        self.assertEqual(social.username_problem("deniz kaya"), "chars")
        self.assertEqual(social.username_problem("şeyma"), "chars")
        self.assertEqual(social.username_problem(".deniz"), "edge")
        self.assertEqual(social.username_problem("deniz_"), "edge")
        self.assertEqual(social.username_problem("songlog"), "reserved")

    def test_typed_names_are_cleaned(self):
        self.assertEqual(social.clean_username("  @Deniz "), "deniz")

    def test_a_suggestion_spells_turkish_letters_the_latin_way(self):
        self.assertEqual(social.suggest_username("Deniz Kaya"), "deniz")
        self.assertEqual(social.suggest_username("Şükrü Öztürk"), "sukru")
        self.assertEqual(social.suggest_username("İlker"), "ilker")
        self.assertEqual(social.suggest_username("Al"), "")
        self.assertEqual(social.suggest_username(""), "")


class SocialPageTest(unittest.TestCase):
    def setUp(self):
        self.config = {}
        self.client = mock.Mock()
        for patcher in (mock.patch.object(i18n, "_language", "en"),
                        mock.patch.object(account, "profile", return_value=USER),
                        mock.patch.object(account, "AccountClient", return_value=self.client),
                        mock.patch.object(social, "load_config", side_effect=lambda: dict(self.config)),
                        mock.patch.object(social, "save_config", side_effect=self._save)):
            patcher.start()
            self.addCleanup(patcher.stop)

    def _save(self, config):
        self.config = dict(config)

    def test_a_new_user_gets_a_name_to_start_from(self):
        self.client.rest.return_value = []
        found = social_page.page()
        self.assertTrue(found["logged_in"])
        self.assertIsNone(found["profile"])
        self.assertEqual(found["start"], {"display_name": "Deniz", "username": "deniz"})
        self.assertEqual([s["key"] for s in found["switches"]], list(social.SWITCHES))
        self.client.rest.assert_called_with("GET", f"profiles?user_id=eq.u-1&select={social.COLUMNS}")

    def test_the_profile_read_is_kept_and_shown_offline(self):
        self.client.rest.side_effect = lambda method, path, *rest, **kw: [SAVED] if path.startswith("profiles") else []
        self.assertEqual(social_page.page()["profile"], SAVED)
        self.client.rest.side_effect = account.AccountError("offline")
        found = social_page.page()
        self.assertEqual(found["profile"], SAVED)
        self.assertFalse(found["offline"])

    def test_offline_without_a_kept_profile_says_so(self):
        self.client.rest.side_effect = account.AccountError("offline")
        found = social_page.page()
        self.assertTrue(found["offline"])
        self.assertIsNone(found["profile"])

    def test_logged_out_asks_nothing(self):
        with mock.patch.object(account, "profile", return_value=None):
            self.assertEqual(social_page.page(), {"logged_in": False})
        self.client.rest.assert_not_called()

    def test_a_broken_name_is_told_without_asking_the_server(self):
        self.assertEqual(social_page.check("@De"), {"name": "de", "free": False, "problem": "At least 3 characters"})
        self.client.rest.assert_not_called()

    def test_a_good_name_is_asked_about(self):
        self.client.rest.return_value = True
        self.assertEqual(social_page.check("Deniz"), {"name": "deniz", "free": True, "problem": ""})
        self.client.rest.assert_called_with("POST", "rpc/username_free", {"name": "deniz"})
        self.client.rest.return_value = False
        self.assertEqual(social_page.check("deniz")["problem"], "This name is taken")

    def test_saving_sends_the_cleaned_profile(self):
        self.client.rest.return_value = [SAVED]
        answer = social_page.save({"username": " @Deniz", "display_name": " Deniz ", "share_stats": False})
        self.assertEqual(answer, {"profile": SAVED})
        method, path, row = self.client.rest.call_args.args
        self.assertEqual((method, path.split("?")[0]), ("POST", "profiles"))
        self.assertEqual(row["user_id"], "u-1")
        self.assertEqual(row["username"], "deniz")
        self.assertEqual(row["display_name"], "Deniz")
        self.assertFalse(row["share_stats"])
        self.assertTrue(row["share_now"])
        self.assertIn("merge-duplicates", self.client.rest.call_args.kwargs["prefer"])
        self.assertEqual(self.config[social.PROFILE_KEY], SAVED)

    def test_a_name_taken_meanwhile_or_bad_input_is_an_error(self):
        self.client.rest.side_effect = account.AccountError("duplicate key", 409)
        self.assertEqual(social_page.save({"username": "deniz", "display_name": "Deniz"}),
                         {"error": "This name is taken"})
        self.assertEqual(social_page.save({"username": "deniz", "display_name": "  "}),
                         {"error": "Write a name of up to 30 letters"})
        self.assertEqual(social_page.save({"username": "x", "display_name": "Deniz"}),
                         {"error": "At least 3 characters"})


class FriendsTest(unittest.TestCase):
    """The friends list, the requests and the compare page, from what the database functions answer"""

    def setUp(self):
        self.client = mock.Mock()
        for patcher in (mock.patch.object(i18n, "_language", "en"),
                        mock.patch.object(account, "profile", return_value=USER),
                        mock.patch.object(account, "AccountClient", return_value=self.client),
                        mock.patch.object(social, "cached", return_value=SAVED),
                        mock.patch.object(social, "read", return_value=SAVED),
                        mock.patch.object(social_page.plan, "current", return_value="free")):
            patcher.start()
            self.addCleanup(patcher.stop)

    def row(self, **extra):
        return {"user_id": "f-1", "username": "ece", "display_name": "Ece", "score": 87, "shared": 41,
                "top_shared": ["Evanescence", "Linkin Park", "Metallica"], "now_name": None, "now_at": None,
                "last_name": "Lacrymosa", "last_artist": "Evanescence", "last_album": "Fallen",
                "last_at": "2026-12-06T10:00:00Z", **extra}

    def test_a_song_told_in_the_last_10_minutes_is_live_else_the_last_play_shows(self):
        now = datetime(2026, 12, 6, 12, tzinfo=timezone.utc)
        live = social_page.friend_row(self.row(now_name="Snuff", now_artist="Slipknot", now_album="All Hope",
                                               now_at="2026-12-06T11:55:00+00:00"), now)
        self.assertTrue(live["live"])
        self.assertEqual((live["song"]["name"], live["when"]), ("Snuff", "NOW"))
        self.assertIn("artist=Slipknot", live["cover"])
        old = social_page.friend_row(self.row(now_name="Snuff", now_at="2026-12-06T11:40:00+00:00"), now)
        self.assertFalse(old["live"])
        self.assertEqual(old["song"]["name"], "Lacrymosa")
        # The side list orders by the last play, a live one has none
        self.assertTrue(old["played_at"].startswith("2026-12-06"))
        self.assertIsNone(live["played_at"])
        hidden = social_page.friend_row(self.row(last_name=None, last_at=None), now)
        self.assertIsNone(hidden["song"])
        self.assertEqual(hidden["when"], "")

    def test_the_page_lists_friends_the_best_match_and_both_kinds_of_requests(self):
        people = [{"user_id": "r-1", "username": "selin", "display_name": "Selin", "state": "received",
                   "since": "2026-12-06T10:00:00Z"},
                  {"user_id": "s-1", "username": "ecem", "display_name": "ecem", "state": "sent",
                   "since": "2026-12-06T10:00:00Z"}]
        board = [{"user_id": "f-2", "display_name": "Mert", "ms": 12 * 3600000, "me": False},
                 {"user_id": "u-1", "display_name": "Deniz", "ms": 593 * 60000, "me": True},
                 {"user_id": "f-1", "display_name": "Ece", "ms": 0, "me": False}]
        top = {"track": {"name": "Sad But True", "artist": "Metallica", "plays": 31, "people": 3},
               "artist": {"name": "Linkin Park", "plays": 58, "people": 4}}
        reactions = [{"id": 7, "from_user": "f-1", "kind": "heart", "name": "Numb", "artist": "Linkin Park",
                      "created_at": "2026-12-06T10:00:00Z"}]
        people.append({"user_id": "f-1", "username": "ece", "display_name": "Ece", "state": "friend",
                       "since": "2026-12-01T10:00:00Z"})
        answers = {"rpc/friends_overview": [self.row(), self.row(user_id="f-2", display_name="Mert", score=None)],
                   "rpc/social_list": people, "rpc/week_board": board, "rpc/friends_week_top": top}
        self.client.rest.side_effect = lambda method, path, *rest, **kw: (
            reactions if path.startswith("reactions?") else answers[path])
        found = social_page.page()
        self.assertEqual([f["display_name"] for f in found["friends"]], ["Ece", "Mert"])
        self.assertEqual(found["best"]["display_name"], "Ece")
        self.assertEqual(found["best"]["reason"], "You meet most on Evanescence and Linkin Park")
        self.assertEqual(found["best"]["more"], 38)
        self.assertEqual([p["username"] for p in found["incoming"]], ["selin"])
        self.assertEqual([p["username"] for p in found["sent"]], ["ecem"])
        self.assertEqual(found["limit"], "3 of 10 friends on the free plan")
        self.assertFalse(found["full"])
        # Ece played nothing this week, so the podium leaves her out but keeps the user
        self.assertEqual([(row["display_name"], row["rank"], row["me"]) for row in found["board"]],
                         [("Mert", 1, False), ("You", 2, True)])
        self.assertEqual(found["board"][0]["time"], "12 h 0 min")
        self.assertEqual(found["week_song"]["by"], "3 friends, 31 plays")
        self.assertEqual(found["week_artist"]["name"], "Linkin Park")
        self.assertEqual(found["reactions"][0]["text"], "Ece sent a heart for Numb")
        # The strip's card: the song's cover, the song and who sent it
        self.assertEqual(found["reactions"][0]["cover"], "/api/cover?artist=Linkin+Park&album=&name=Numb")
        self.assertEqual((found["reactions"][0]["song"], found["reactions"][0]["person"]["name"]), ("Numb", "Ece"))

    def test_until_two_played_this_week_last_weeks_podium_and_top_show(self):
        this_week, last_week = social.period_key("week"), social.last_week_key()
        boards = {this_week: [{"user_id": "u-1", "display_name": "Deniz", "ms": 0, "me": True},
                              {"user_id": "f-1", "display_name": "Ece", "ms": 4 * 60000, "me": False}],
                  last_week: [{"user_id": "f-1", "display_name": "Ece", "ms": 9 * 3600000, "me": False},
                              {"user_id": "u-1", "display_name": "Deniz", "ms": 5 * 3600000, "me": True}]}
        tops = {last_week: {"track": {"name": "Numb", "artist": "Linkin Park", "plays": 9, "people": 1}}}
        self.client.rest.side_effect = lambda method, path, body=None: (
            boards[body["week"]] if path == "rpc/week_board" else tops.get(body["week"], {}))
        found = social_page._board(self.client, {})
        self.assertTrue(found["last_week"])
        self.assertEqual([row["display_name"] for row in found["board"]], ["Ece", "You"])
        self.assertEqual(found["week_song"]["by"], "1 friend, 9 plays")
        # Two playing this week bring this week's back
        boards[this_week][0]["ms"] = 60000
        found = social_page._board(self.client, {})
        self.assertFalse(found["last_week"])
        self.assertIsNone(found["week_song"])

    def test_requests_answer_with_a_message(self):
        self.client.rest.return_value = "limit"
        self.assertEqual(social_page.request("@Ece"),
                         {"state": "limit", "message": "The free plan allows up to 10 friends"})
        self.client.rest.assert_called_with("POST", "rpc/send_friend_request", {"name": "ece"})
        self.client.rest.return_value = "accepted"
        self.assertEqual(social_page.answer("f-1", True)["message"], "You are friends now")
        self.client.rest.return_value = "something new"
        self.assertEqual(social_page.request("x")["state"], "not_found")

    def test_a_free_plan_compares_only_weeks(self):
        self.assertTrue(social_page.compare("f-1", "month")["locked"])
        self.client.rest.assert_not_called()

    def test_the_compare_page_puts_both_side_by_side(self):
        detail = {"score": 87, "shared": 41, "only_me": 18, "only_them": 22,
                  "me": {"ms": 593 * 60000, "plays": 174, "artists": 42},
                  "them": {"ms": 461 * 60000, "plays": 142, "artists": 38},
                  "artists": [{"n": "Evanescence", "me": 24, "them": 31}, {"n": "Linkin Park", "me": 27, "them": 11}],
                  "tracks": [{"n": "Lacrymosa", "a": "Evanescence", "me": 7, "them": 14}],
                  "only_me_names": ["Slipknot"], "only_them_names": ["Nightwish"]}
        line = [{"week": week, "score": score} for week, score in zip(social.last_weeks(), [None] * 6 + [82, 87])]
        answers = {"rpc/compare_detail": detail, "rpc/match_history": line}
        self.client.rest.side_effect = lambda method, path, *rest, **kw: answers[path]
        found = social_page.compare("f-1", "week")
        self.assertEqual(found["change"], "+5 since last week")
        self.assertTrue(found["rising"])
        self.assertEqual(found["venn"], {"shared": 41, "only_me": 18, "only_them": 22})
        self.assertEqual(found["side"][0]["me"], "9 h 53 min")
        self.assertEqual(found["side"][1]["them"], "142")
        self.assertAlmostEqual(found["artists"][0]["them_share"], 1.0)
        self.assertEqual(found["tracks"][0]["plays"], "you 7 · them 14")
        self.assertEqual(found["only_me_more"], "and 17 more")
        self.assertEqual([p["id"] for p in found["periods"] if p["locked"]], ["month", "year", "all"])


class NoticeTest(unittest.TestCase):
    """What is new with friends, each told once"""

    def setUp(self):
        self.config = {}
        self.client = mock.Mock()
        self.people = []
        self.reactions = []
        self.client.rest.side_effect = lambda method, path, *rest, **kw: (
            self.reactions if path.startswith("reactions?") else self.people)
        for patcher in (mock.patch.object(i18n, "_language", "en"),
                        mock.patch.object(account, "profile", return_value=USER),
                        mock.patch.object(account, "AccountClient", return_value=self.client),
                        mock.patch.object(social, "cached", return_value=SAVED),
                        mock.patch.object(social_page, "load_config", side_effect=lambda: dict(self.config)),
                        mock.patch.object(social_page, "save_config", side_effect=self._save)):
            patcher.start()
            self.addCleanup(patcher.stop)

    def _save(self, config):
        self.config = dict(config)

    def person(self, user_id, name, state):
        return {"user_id": user_id, "username": name.lower(), "display_name": name, "state": state, "since": ""}

    def test_the_first_look_only_remembers_then_news_are_told_once(self):
        self.people = [self.person("s-1", "Ece", "sent"), self.person("r-1", "Mert", "received")]
        self.reactions = [{"id": 3, "from_user": "f-1", "kind": "fire", "name": "Snuff"}]
        self.assertEqual(social_page.notices(), [])
        self.people = [self.person("s-1", "Ece", "friend"), self.person("r-1", "Mert", "received"),
                       self.person("r-2", "Selin", "received"), self.person("f-1", "Can", "friend")]
        self.reactions = [{"id": 4, "from_user": "f-1", "kind": "same", "name": "Numb"}] + self.reactions
        self.assertEqual(social_page.notices(), ["Selin wants to add you as a friend",
                                                 "Ece accepted your request, you are friends now",
                                                 "Can loves Numb too"])
        self.assertEqual(social_page.notices(), [])

    def test_many_reactions_are_told_as_one(self):
        social_page.notices()
        self.reactions = [{"id": n, "from_user": "f-1", "kind": "heart", "name": "Numb"} for n in range(10, 6, -1)]
        self.assertEqual(social_page.notices(), ["4 new reactions from your friends"])

    def test_another_account_starts_over(self):
        social_page.notices()
        self.config[social_page.SEEN_KEY]["user"] = "someone-else"
        self.people = [self.person("r-1", "Mert", "received")]
        self.assertEqual(social_page.notices(), [])

    def test_a_reaction_is_sent_or_taken_back(self):
        answers = []
        self.client.rest.side_effect = lambda method, path, *rest, **kw: answers.pop(0) if method == "GET" else None
        answers.append([])
        self.assertEqual(social_page.react({"id": "f-1", "kind": "fire", "key": "evanescence|lacrymosa",
                                            "name": "Lacrymosa", "artist": "Evanescence"}), {"sent": ["fire"]})
        self.assertEqual(self.client.rest.call_args.args[:2], ("POST", "reactions"))
        answers.append([{"kind": "fire"}])
        self.assertEqual(social_page.react({"id": "f-1", "kind": "fire", "key": "evanescence|lacrymosa"}), {"sent": []})
        self.assertEqual(self.client.rest.call_args.args[0], "DELETE")
        self.assertIn("error", social_page.react({"id": "f-1", "kind": "wow", "key": "x"}))


class PlayingTest(unittest.TestCase):
    """The song playing on this computer, told to friends"""

    def setUp(self):
        social._told.update(key=None, at=None)
        self.client = mock.Mock()
        self.now = datetime(2026, 12, 6, 12, tzinfo=timezone.utc)
        self.play = {"name": "Snuff", "artist": "Slipknot", "album": "All Hope Is Gone"}

    def test_a_new_song_goes_at_once_and_the_same_one_after_five_minutes(self):
        with mock.patch.object(social, "cached", return_value=SAVED):
            self.assertTrue(social.tell_playing(self.client, "u-1", self.play, self.now))
            path, row = self.client.rest.call_args.args[1:3]
            self.assertEqual(path, "now_playing?on_conflict=user_id")
            self.assertEqual((row["user_id"], row["name"], row["artist"]), ("u-1", "Snuff", "Slipknot"))
            self.assertFalse(social.tell_playing(self.client, "u-1", self.play, self.now.replace(minute=3)))
            self.assertTrue(social.tell_playing(self.client, "u-1", {**self.play, "name": "Psychosocial"},
                                                self.now.replace(minute=3)))
            self.assertTrue(social.tell_playing(self.client, "u-1", {**self.play, "name": "Psychosocial"},
                                                self.now.replace(minute=9)))

    def test_nothing_goes_without_a_profile_that_shares_it(self):
        with mock.patch.object(social, "cached", return_value=None):
            self.assertFalse(social.tell_playing(self.client, "u-1", self.play, self.now))
        with mock.patch.object(social, "cached", return_value={**SAVED, "share_now": False}):
            self.assertFalse(social.tell_playing(self.client, "u-1", self.play, self.now))
        self.client.rest.assert_not_called()


class SnapshotTest(unittest.TestCase):
    """The summaries friends read, from plays in a database of their own"""

    def setUp(self):
        self._folder = tempfile.TemporaryDirectory()
        self.addCleanup(self._folder.cleanup)
        self.db = Path(self._folder.name) / "listening.db"
        plays = [("Linkin Park", "Numb", "2026-12-07 10:00"), ("Linkin Park", "Numb", "2026-12-07 11:00"),
                 ("Linkin Park, Jay-Z", "Numb / Encore", "2026-12-08 09:00"), ("Slipknot", "Snuff", "2026-12-01 12:00"),
                 ("Evanescence", "Lacrymosa", "2026-11-20 12:00")]
        with listening.open_db(self.db) as db:
            for artist, name, at in plays:
                moment = datetime.fromisoformat(at).replace(tzinfo=timezone.utc)
                listening._insert(db, {"artist": artist, "name": name, "album": "Album",
                                       "played_at": listening.to_utc(moment), "ms_played": 180_000}, "local")
        self.now = datetime(2026, 12, 9, 12, tzinfo=timezone.utc).astimezone()

    def test_weeks_are_named_as_iso_weeks(self):
        self.assertEqual(social.week_key(datetime(2026, 12, 7).astimezone()), "2026-W50")
        self.assertEqual(social.week_key(datetime(2026, 12, 29).astimezone()), "2026-W53")
        self.assertEqual(social.week_key(datetime(2027, 1, 4).astimezone()), "2027-W01")

    def test_every_period_is_summed_with_collaborations_credited(self):
        found = {(period, key): data for period, key, data in social.snapshots(self.now, db_path=self.db)}
        self.assertEqual(len([key for period, key in found if period == "week"]), social.WEEKS)
        week = found[("week", "2026-W50")]
        self.assertEqual((week["plays"], week["track_count"], week["ms"]), (3, 2, 9 * 60000))
        self.assertEqual(week["artists"][0], {"k": "linkin park", "n": "Linkin Park", "p": 3, "ms": 9 * 60000})
        self.assertEqual([a["k"] for a in week["artists"]], ["linkin park"])
        self.assertEqual(week["tracks"][0], {"k": "linkin park|numb", "n": "Numb", "a": "Linkin Park", "p": 2})
        self.assertEqual(found[("week", "2026-W49")]["plays"], 1)
        self.assertEqual(found[("month", "2026-12")]["plays"], 4)
        self.assertEqual(found[("all", "all")]["plays"], 5)
        self.assertEqual(found[("quarter", "now")]["plays"], 5)
        recent = found[("recent", "now")]["plays"]
        self.assertEqual(recent[0]["n"], "Numb / Encore")
        self.assertEqual(set(recent[0]), {"n", "a", "al", "at"})

    def test_sending_waits_for_a_profile_and_ten_minutes(self):
        config = {}
        client = mock.Mock()
        with mock.patch.object(social, "load_config", side_effect=lambda: dict(config)),                 mock.patch.object(social, "save_config", side_effect=lambda c: config.update(c)),                 mock.patch.object(social, "snapshots", return_value=[("all", "all", {"plays": 1})]):
            self.assertEqual(social.push(client, "u-1", self.now), 0)
            config[social.PROFILE_KEY] = SAVED
            self.assertEqual(social.push(client, "u-1", self.now), 1)
            self.assertEqual(client.rest.call_args_list[0].args[2][0]["period_key"], "all")
            self.assertTrue(client.rest.call_args_list[1].args[1].startswith("social_snapshots?period=eq.week"))
            self.assertEqual(social.push(client, "u-1", self.now), 0)
            later = self.now.replace(minute=11)
            self.assertEqual(social.push(client, "u-1", later), 1)
            # The same day: the old weeks are not looked at again
            self.assertEqual(client.rest.call_count, 3)


if __name__ == "__main__":
    unittest.main()
