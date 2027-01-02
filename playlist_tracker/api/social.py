"""
The Friends section for the desktop window (pages/Friends.tsx): the setup the first time, with a username, the name
friends see and what they may see, and the same form again from the section and the account page. Then the friends
with their match scores and songs, finding and asking people by username, the requests, blocking, a friend's page and
the compare page. The phone's screens/friends_screen.dart shows the same.
"""

from __future__ import annotations

from datetime import datetime, timedelta
from urllib.parse import quote, urlencode

from playlist_tracker.api.profile import _ago
from playlist_tracker.core import account, plan, social, sync
from playlist_tracker.core.config import load_config, save_config
from playlist_tracker.core.errors import TrackerError
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import listening
from playlist_tracker.music.text import duration_text, month_name

# What a friend plays shows as live this long after their phone last told it
LIVE = timedelta(minutes=10)

# What send_friend_request and answer_friend_request answer, each with its message
ANSWERS = ("sent", "accepted", "friend", "already_sent", "self", "limit", "no_profile", "not_found", "declined")


def _switches() -> list[dict]:
    return [{"key": key, "title": t(f"social.{key}"), "detail": t(f"social.{key}.detail")} for key in social.SWITCHES]


def _moment(iso: str | None) -> datetime | None:
    if not iso:
        return None
    try:
        return datetime.fromisoformat(iso.replace("Z", "+00:00").replace(" ", "T")).astimezone()
    except ValueError:
        return None


def _cover(artist: str | None, album: str | None, name: str | None) -> str:
    return "/api/cover?" + urlencode({"artist": artist or "", "album": album or "", "name": name or ""})


def _photo(name: str) -> str:
    return "/api/artist-photo?name=" + quote(name or "")


def _initial(name: str | None) -> str:
    return (name or "?").strip()[:1].upper() or "?"


def _person(row: dict) -> dict:
    return {"id": row["user_id"], "username": row.get("username") or "",
            "display_name": row.get("display_name") or t("social.someone"),
            "initial": _initial(row.get("display_name"))}


def friend_row(row: dict, now: datetime | None = None) -> dict:
    """A friend of public.friends_overview for the tab: the score, and the song they play now (live for 10 minutes)
    or played last, with its cover."""
    now = (now or datetime.now()).astimezone()
    playing = _moment(row.get("now_at"))
    live = bool(playing and now - playing < LIVE and row.get("now_name"))
    prefix = "now" if live else "last"
    song = None
    if row.get(f"{prefix}_name"):
        song = {"name": row[f"{prefix}_name"], "artist": row.get(f"{prefix}_artist") or "",
                "album": row.get(f"{prefix}_album") or ""}
    last = _moment(row.get("last_at"))
    return {
        **_person(row),
        "score": row.get("score"), "shared": row.get("shared") or 0, "top_shared": row.get("top_shared") or [],
        "live": live, "song": song,
        "when": t("social.live") if live else (_ago(last) if last and song else ""),
        # For the side list's order: who plays now first, then who played last
        "played_at": last.isoformat() if last and not live else None,
        "cover": _cover(song["artist"], song["album"], song["name"]) if song else None,
    }


def _best(friends: list[dict]) -> dict | None:
    """The friend with the highest score, with the shared artists to say why."""
    scored = [friend for friend in friends if friend["score"] is not None]
    if not scored:
        return None
    best = max(scored, key=lambda friend: friend["score"])
    names = best["top_shared"][:2]
    return {**best,
            "reason": t("social.best.reason", artists=t("social.and").join(names)) if names else "",
            "shared_text": t("social.best.shared", count=number(best["shared"])),
            "photos": [{"name": name, "photo": _photo(name)} for name in best["top_shared"][:4]],
            "more": max(0, best["shared"] - min(4, len(best["top_shared"])))}


def page() -> dict:
    """The profile read again (the one kept here when offline), a name to start from when there is none, and with a
    profile the friends, the best match and the requests."""
    user = account.profile()
    if not user:
        return {"logged_in": False}
    client = account.AccountClient()
    found, offline = social.cached(), False
    try:
        found = social.read(client, user["id"])
    except TrackerError:
        offline = True
    name = (user.get("name") or "").strip()
    result = {
        "logged_in": True,
        "offline": offline and found is None,
        "profile": found,
        "switches": _switches(),
        "start": {"display_name": name.split(" ")[0][:social.NAME_LENGTH] if name else "",
                  "username": social.suggest_username(name or (user.get("email") or "").split("@")[0])},
        "friends": [], "incoming": [], "sent": [], "best": None, "limit": "", "full": False,
    }
    if not found or offline:
        return result
    try:
        friends = [friend_row(row) for row in client.rest("POST", "rpc/friends_overview", {}) or []]
        people = client.rest("POST", "rpc/social_list", {}) or []
        names = {row["user_id"]: row["display_name"] for row in people}
        week = _board(client, names) if friends else {"last_week": False, "board": [], "week_song": None,
                                                      "week_artist": None}
        reactions = _reactions(client, names)
    except TrackerError:
        return {**result, "friends_offline": True}
    limit = plan.limits()["friends"]
    sent = [_person(row) for row in people if row["state"] == "sent"]
    return {
        **result,
        "friends": friends,
        "best": _best(friends),
        "incoming": [{**_person(row), "when": _ago(_moment(row["since"])) if _moment(row["since"]) else ""}
                     for row in people if row["state"] == "received"],
        "sent": sent,
        "limit": t("social.limit", count=number(len(friends) + len(sent)), limit=number(limit)) if limit else "",
        "full": bool(limit and len(friends) + len(sent) >= limit),
        **week,
        "reactions": reactions,
    }


def search(q: str) -> dict:
    """Findable people whose username starts with what was typed, with how each stands: none, friend, sent or
    received."""
    if len(social.clean_username(q)) < 2:
        return {"people": []}
    try:
        rows = account.AccountClient().rest("POST", "rpc/search_profiles", {"q": q}) or []
    except TrackerError as error:
        return {"people": [], "error": t("social.failed", error=str(error))}
    return {"people": [{**_person(row), "state": row["state"]} for row in rows]}


def _answer(state: str) -> dict:
    state = state if state in ANSWERS else "not_found"
    return {"state": state, "message": t(f"social.answer.{state}")}


def _call(fn: str, payload: dict) -> dict:
    try:
        return _answer(str(account.AccountClient().rest("POST", f"rpc/{fn}", payload)))
    except TrackerError as error:
        return {"state": "error", "message": t("social.failed", error=str(error))}


def request(name: str) -> dict:
    """Ask someone by username."""
    return _call("send_friend_request", {"name": social.clean_username(name)})


def answer(user_id: str, accept: bool) -> dict:
    """Accept or turn down a request."""
    return _call("answer_friend_request", {"other": user_id, "accept": bool(accept)})


def _act(fn: str, user_id: str) -> dict:
    try:
        account.AccountClient().rest("POST", f"rpc/{fn}", {"other": user_id})
    except TrackerError as error:
        return {"error": t("social.failed", error=str(error))}
    return {"done": True}


def remove(user_id: str) -> dict:
    """Unfriend, take back a sent request or turn down a received one."""
    return _act("remove_friend", user_id)


def block(user_id: str) -> dict:
    return _act("block_user", user_id)


def unblock(user_id: str) -> dict:
    return _act("unblock_user", user_id)


def blocked() -> dict:
    try:
        rows = account.AccountClient().rest("POST", "rpc/blocked_list", {}) or []
    except TrackerError as error:
        return {"people": [], "error": t("social.failed", error=str(error))}
    return {"people": [_person(row) for row in rows]}


def _periods(chosen: str) -> list[dict]:
    allowed = plan.limits()["friend_periods"]
    return [{"id": period, "label": t(f"stats.period.{period}"), "locked": period not in allowed,
             "selected": period == chosen} for period in social.PERIODS]


def _numbers(data: dict | None) -> list[dict]:
    if not data:
        return []
    return [{"value": duration_text((data.get("ms") or 0) // 60000), "label": t("social.number.time")},
            {"value": number(data.get("plays") or 0), "label": t("social.number.plays")},
            {"value": number(data.get("artist_count") or 0), "label": t("social.number.artists")}]


def _band(score: int | None) -> str:
    """How a score reads: high, good, some or low."""
    if score is None or score < 30:
        return "low"
    return "high" if score >= 75 else "good" if score >= 50 else "some"


def friend(user_id: str, period: str = "week") -> dict:
    """A friend's page: who they are, what they play now, the match with them, and for the period their numbers,
    top artists and songs (the ones played here too marked), their last plays, and their songs never played here."""
    period = period if period in plan.limits()["friend_periods"] else "week"
    client = account.AccountClient()
    key = social.period_key(period)
    try:
        rows = client.rest("GET", f"profiles?user_id=eq.{user_id}&select={social.COLUMNS}") or []
        if not rows:
            return {"gone": True}
        snaps = client.rest("GET", f"social_snapshots?user_id=eq.{user_id}&select=period,period_key,data"
                                   f"&or=(and(period.eq.{period},period_key.eq.{key}),period.eq.recent,period.eq.all)")
        playing = client.rest("GET", f"now_playing?user_id=eq.{user_id}&select=name,artist,album,updated_at") or []
        match = client.rest("POST", "rpc/compare_with", {"other": user_id})
        people = client.rest("POST", "rpc/social_list", {}) or []
    except TrackerError as error:
        return {"error": t("social.failed", error=str(error))}
    profile = rows[0]
    by = {row["period"]: row["data"] for row in snaps or []}
    shown = by.get(period)
    artist_keys, track_keys = social.my_keys()
    now = datetime.now().astimezone()
    song = None
    moment = _moment(playing[0].get("updated_at")) if playing else None
    if moment and now - moment < LIVE and playing[0].get("name"):
        song = {"name": playing[0]["name"], "artist": playing[0].get("artist") or "",
                "album": playing[0].get("album") or "",
                "cover": _cover(playing[0].get("artist"), playing[0].get("album"), playing[0]["name"])}
    since = next((_moment(row["since"]) for row in people if row["user_id"] == user_id), None)
    new = [track for track in (by.get("all") or {}).get("tracks", []) if track["k"] not in track_keys][:10]
    may_discover = plan.limits()["friend_discover"]
    target = song or next(({"name": play["n"], "artist": play["a"]} for play in (by.get("recent") or {}).get("plays", [])),
                          None)
    react_to = None
    if target:
        key = f"{listening.key(target['artist'])}|{listening.key(target['name'])}"
        try:
            kinds = [row["kind"] for row in client.rest(
                "GET", f"reactions?from_user=eq.{account.profile()['id']}&to_user=eq.{user_id}"
                       f"&track_key=eq.{quote(key)}&select=kind") or []]
        except TrackerError:
            kinds = []
        react_to = {"key": key, "name": target["name"], "artist": target["artist"], "sent": kinds}
    score = (match or {}).get("score")
    names = (match or {}).get("top_shared") or []
    shared = number((match or {}).get("shared") or 0)
    return {
        "id": user_id, "username": profile["username"], "display_name": profile["display_name"],
        "react_to": react_to,
        "initial": _initial(profile["display_name"]),
        "since": t("social.since", date=f"{since.day} {month_name(since.month)}") if since else "",
        "now": song,
        "match": None if score is None else {
            "score": score, "title": t(f"social.match.{_band(score)}"),
            "text": t("social.match.text", count=shared, artists=t("social.and").join(names[:2])) if names
            else t("social.match.count", count=shared)},
        "periods": _periods(period),
        "stats_hidden": not profile.get("share_stats"),
        "numbers": _numbers(shown),
        "artists": [{"key": a["k"], "name": a["n"], "photo": _photo(a["n"]), "shared": a["k"] in artist_keys}
                    for a in (shown or {}).get("artists", [])[:5]],
        "tracks": [{"rank": index + 1, "name": tr["n"], "artist": tr["a"], "cover": _cover(tr["a"], "", tr["n"]),
                    "plays": t("social.plays", count=number(tr["p"])), "shared": tr["k"] in track_keys}
                   for index, tr in enumerate((shown or {}).get("tracks", [])[:5])],
        "recent": [{"name": play["n"], "artist": play["a"], "cover": _cover(play["a"], play.get("al"), play["n"]),
                    "when": _ago(_moment(play["at"])) if _moment(play["at"]) else ""}
                   for play in (by.get("recent") or {}).get("plays", [])[:5]],
        "discover": [{"name": tr["n"], "artist": tr["a"], "cover": _cover(tr["a"], "", tr["n"]),
                      "plays": t("social.plays", count=number(tr["p"]))} for tr in new] if may_discover else [],
        "discover_title": t("social.discover.title", name=profile["display_name"]),
        "discover_locked": bool(new) and not may_discover,
        "discover_covers": [_cover(tr["a"], "", tr["n"]) for tr in new[:4]],
    }


def _more(count: int) -> str:
    return t("social.compare.more", count=number(count)) if count > 0 else ""


def compare(user_id: str, period: str = "week") -> dict:
    """The compare page: the score with its last weeks, how many artists are shared or only one's, both numbers
    side by side, the shared artists with each one's plays, the shared songs and a few only one of them plays."""
    period = period if period in social.PERIODS else "week"
    if period not in plan.limits()["friend_periods"]:
        return {"locked": True, "periods": _periods(period)}
    client = account.AccountClient()
    try:
        found = client.rest("POST", "rpc/compare_detail",
                            {"other": user_id, "which": period, "pkey": social.period_key(period)})
        line = client.rest("POST", "rpc/match_history", {"other": user_id, "weeks": social.last_weeks()}) or []
    except TrackerError as error:
        return {"error": t("social.failed", error=str(error)), "periods": _periods(period)}
    scores = [row.get("score") for row in line]
    known = [score for score in scores if score is not None]
    change = known[-1] - known[-2] if len(known) >= 2 and scores and scores[-1] is not None else 0
    if not found:
        return {"empty": t("social.compare.empty"), "periods": _periods(period), "line": scores}
    me, them = found.get("me") or {}, found.get("them")
    side = []
    for label, field, show in (("social.number.time", "ms", lambda v: duration_text(v // 60000)),
                               ("social.number.plays", "plays", number),
                               ("social.number.artists", "artists", number)):
        mine, theirs = me.get(field) or 0, (them or {}).get(field)
        top = max(mine, theirs or 0) or 1
        side.append({"label": t(label), "me": show(mine), "them": show(theirs) if theirs is not None else "",
                     "me_share": mine / top, "them_share": (theirs or 0) / top})
    artists = found.get("artists") or []
    only_me, only_them = found.get("only_me_names") or [], found.get("only_them_names") or []
    most = max([max(a["me"], a["them"]) for a in artists], default=1) or 1
    return {
        "periods": _periods(period),
        "score": found.get("score"), "line": scores,
        "change": t("social.compare.change", change=f"{'+' if change > 0 else ''}{change}") if change else "",
        "rising": change > 0,
        "venn": {"shared": found.get("shared") or 0, "only_me": found.get("only_me") or 0,
                 "only_them": found.get("only_them") or 0},
        "hidden": them is None,
        "side": side,
        "artists": [{"name": a["n"], "photo": _photo(a["n"]), "me": int(a["me"]), "them": int(a["them"]),
                     "me_share": a["me"] / most, "them_share": a["them"] / most} for a in artists],
        "tracks": [{"name": tr["n"], "artist": tr["a"], "cover": _cover(tr["a"], "", tr["n"]),
                    "plays": t("social.compare.both", me=number(int(tr["me"])), them=number(int(tr["them"])))}
                   for tr in found.get("tracks") or []],
        "only_me": only_me, "only_them": only_them,
        "only_me_more": _more((found.get("only_me") or 0) - len(only_me)),
        "only_them_more": _more((found.get("only_them") or 0) - len(only_them)),
    }


def check(name: str) -> dict:
    """Whether a username can be used, as the user types it: {name, free, problem}."""
    name = social.clean_username(name)
    problem = social.username_problem(name)
    if problem:
        return {"name": name, "free": False, "problem": t(f"social.username.{problem}")}
    try:
        taken = not social.free(account.AccountClient(), name)
    except TrackerError:
        return {"name": name, "free": None, "problem": ""}
    return {"name": name, "free": not taken, "problem": t("social.username.taken") if taken else ""}


def save(body: dict) -> dict:
    """Make or change the profile: {profile} or {error}."""
    user = account.profile()
    if not user:
        return {"error": t("social.login_needed")}
    name = social.clean_username(body.get("username", ""))
    problem = social.username_problem(name)
    if problem:
        return {"error": t(f"social.username.{problem}")}
    shown = (body.get("display_name") or "").strip()
    if not shown or len(shown) > social.NAME_LENGTH:
        return {"error": t("social.display_name.bad")}
    try:
        saved = social.save(account.AccountClient(), user["id"],
                            {"username": name, "display_name": shown,
                             **{key: bool(body.get(key, True)) for key in social.SWITCHES}})
    except social.UsernameTaken:
        return {"error": t("social.username.taken")}
    except TrackerError as error:
        return {"error": t("social.save_failed", error=str(error))}
    # A new profile's summaries go at once, so friends see them without waiting for the next sync
    if sync.syncer:
        sync.syncer.wake()
    return {"profile": saved}


REACTIONS = ("fire", "heart", "same")
# What was already told of, so each request, friendship and reaction is told once
SEEN_KEY = "SOCIAL_SEEN"
# More new reactions than this are told as one notice
REACTIONS_TOLD = 3
# How many need to have played in a week for its podium to show (the phone's boardLeast)
BOARD_LEAST = 2


def _board(client, people: dict[str, str]) -> dict:
    """The week's podium (public.week_board) and the song and artist the friends played most this week, or last
    week's until BOARD_LEAST have played this week, as on a Monday morning."""
    week = social.period_key("week")
    rows = client.rest("POST", "rpc/week_board", {"week": week}) or []
    last_week = False
    if played_on(rows) < BOARD_LEAST:
        before = client.rest("POST", "rpc/week_board", {"week": social.last_week_key()}) or []
        if played_on(before) >= BOARD_LEAST:
            week, rows, last_week = social.last_week_key(), before, True
    top = client.rest("POST", "rpc/friends_week_top", {"week": week}) or {}
    board = [{"id": row["user_id"], "rank": index + 1, "me": bool(row.get("me")),
              "display_name": t("social.board.you") if row.get("me") else row.get("display_name") or "",
              "initial": _initial(row.get("display_name")), "time": duration_text((row.get("ms") or 0) // 60000),
              "share": (row.get("ms") or 0) / max(1, board_top(rows))}
             for index, row in enumerate(rows) if row.get("ms") or row.get("me")]
    song, artist = top.get("track"), top.get("artist")
    return {
        "last_week": last_week,
        "board": board if len(board) > 1 else [],
        "week_song": {"name": song["name"], "artist": song["artist"], "cover": _cover(song["artist"], "", song["name"]),
                      "by": week_by(song["people"], song["plays"])}
        if song else None,
        "week_artist": {"name": artist["name"], "photo": _photo(artist["name"]), "by": week_by(artist["people"], artist["plays"])}
        if artist else None,
    }


def week_by(people: int, plays: int) -> str:
    """Who played the week's song or artist and how often, one friend said as one."""
    return t("social.week.by_one" if people == 1 else "social.week.by", people=number(people), plays=number(plays))


def played_on(rows: list[dict]) -> int:
    """How many on a week_board answer played that week."""
    return sum(1 for row in rows if row.get("ms"))


def board_top(rows: list[dict]) -> int:
    return max([row.get("ms") or 0 for row in rows], default=0)


def _reaction_text(row: dict, people: dict[str, str]) -> str:
    kind = row["kind"] if row.get("kind") in REACTIONS else "fire"
    return t(f"social.notice.{kind}", name=people.get(row["from_user"]) or t("social.someone"),
             song=row.get("name") or "")


def _reactions(client, people: dict[str, str]) -> list[dict]:
    """The last reactions friends sent to the user, as many as the strip shows (the phone's Friends.received), each
    with its song's cover."""
    rows = client.rest("GET", f"reactions?to_user=eq.{account.profile()['id']}&select=id,from_user,kind,name,"
                              "artist,created_at&order=id.desc&limit=10") or []
    return [{"id": row["id"],
             "person": {"id": row["from_user"], "initial": _initial(people.get(row["from_user"])),
                        "name": people.get(row["from_user"]) or t("social.someone")},
             "text": _reaction_text(row, people),
             "kind": row["kind"] if row.get("kind") in REACTIONS else "fire",
             "song": row.get("name") or "", "artist": row.get("artist") or "",
             "cover": _cover(row.get("artist"), "", row.get("name")),
             "when": _ago(_moment(row["created_at"])) if _moment(row["created_at"]) else ""} for row in rows]


def react(body: dict) -> dict:
    """Send a reaction to a friend's song, or take it back when it was sent: {sent: the kinds sent now}."""
    user = account.profile()
    kind, other, key = body.get("kind"), body.get("id"), body.get("key") or ""
    if not user or kind not in REACTIONS or not other or not key:
        return {"error": t("social.failed", error="")}
    client = account.AccountClient()
    where = f"reactions?from_user=eq.{user['id']}&to_user=eq.{other}&track_key=eq.{quote(key)}"
    try:
        sent = {row["kind"] for row in client.rest("GET", where + "&select=kind") or []}
        if kind in sent:
            client.rest("DELETE", where + f"&kind=eq.{kind}")
            sent.discard(kind)
        else:
            client.rest("POST", "reactions", {"to_user": other, "kind": kind, "track_key": key,
                                              "name": body.get("name") or "", "artist": body.get("artist") or ""},
                        "return=minimal")
            sent.add(kind)
    except TrackerError as error:
        return {"error": t("social.failed", error=str(error))}
    return {"sent": sorted(sent)}


def notices() -> list[str]:
    """What is new since the last look, each told once: requests to the user, requests of theirs accepted, and
    reactions to them. The first look only remembers what is there."""
    user = account.profile()
    if not user or not social.cached():
        return []
    client = account.AccountClient()
    people = client.rest("POST", "rpc/social_list", {}) or []
    reactions = client.rest("GET", f"reactions?to_user=eq.{user['id']}&select=id,from_user,kind,name&order=id.desc"
                                   "&limit=20") or []
    names = {row["user_id"]: row["display_name"] for row in people}
    received = {row["user_id"] for row in people if row["state"] == "received"}
    sent = {row["user_id"] for row in people if row["state"] == "sent"}
    friends = {row["user_id"] for row in people if row["state"] == "friend"}
    config = load_config()
    seen = config.get(SEEN_KEY)
    if seen and seen.get("user") != user["id"]:
        seen = None
    newest = max([row["id"] for row in reactions] + [(seen or {}).get("reaction", 0)])
    messages = []
    if seen:
        messages += [t("social.notice.request", name=names[who]) for who in received - set(seen["received"])]
        messages += [t("social.notice.accepted", name=names[who]) for who in friends & set(seen["sent"])]
        fresh = [row for row in reactions if row["id"] > seen["reaction"]]
        if len(fresh) > REACTIONS_TOLD:
            messages.append(t("social.notice.reactions", count=number(len(fresh))))
        else:
            messages += [_reaction_text(row, names) for row in fresh]
    config = load_config()
    config[SEEN_KEY] = {"user": user["id"], "received": sorted(received), "sent": sorted(sent), "reaction": newest}
    save_config(config)
    return messages
