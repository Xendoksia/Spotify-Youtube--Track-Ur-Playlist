"""
A small JSON API on 127.0.0.1 for the desktop window (desktop/, Electron). Every request carries the token
the window was started with, as an X-Token header or a token query parameter (for images), so web pages
open in a browser cannot read the listening history.
"""

from __future__ import annotations

import json
import threading
import traceback
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Callable
from urllib.parse import parse_qs, urlparse

from playlist_tracker.api import (admin, credits, data, detail, legal, listening, memories, moments, overview, premium,
                                  recommend, releases, search, sections, settings, share, social, time_machine, trust,
                                  wrapped)
from playlist_tracker.api.account import AVATAR_PATH, Account
from playlist_tracker.core import i18n, plan
from playlist_tracker.core.config import load_config
from playlist_tracker.music import artwork, releases as music_releases, services


class Api:
    """The routes; tracker is None in a window started while another copy records."""

    # What was found in the background (genres, artist facts, track lists) is told to the window at most this often
    FOUND_EVENT_SECONDS = 3

    def __init__(self, token: str, tracker, set_tracking: Callable[[bool], None], emit: Callable[..., None],
                 account: Account):
        self.token = token
        self.account = account
        self.emit = emit
        self._found_timers: dict[str, threading.Timer] = {}
        self._found_callbacks: dict[str, Callable[[], None]] = {}
        self._found_lock = threading.Lock()
        self.tracker = tracker
        self.set_tracking = set_tracking
        self.routes: dict[tuple[str, str], Callable[[dict, dict], object]] = {
            ("GET", "/api/app"): self.app,
            ("GET", "/api/overview"): self.overview,
            ("GET", "/api/top-list"): lambda query, body: overview.top_list(
                query.get("kind", "tracks"), query.get("period", "week"), int(query.get("offset", 0))),
            ("GET", "/api/sections"): self.sections,
            ("GET", "/api/collage"): lambda query, body: overview.collage_page(
                query.get("period", "week"), int(query.get("offset", 0))),
            ("GET", "/api/genres"): self.genres,
            ("GET", "/api/memories"): lambda query, body: memories.memories(),
            ("GET", "/api/moments"): lambda query, body: moments.last_week(),
            ("GET", "/api/day"): lambda query, body: memories.day_page(query["day"], int(query.get("months", 0))),
            ("GET", "/api/time-machine"): lambda query, body: time_machine.time_machine(
                query.get("pick") or None, query.get("compare") or None),
            ("GET", "/api/detail"): self.detail,
            ("GET", "/api/search"): lambda query, body: search.search(query.get("q", "")),
            ("GET", "/api/recommend"): lambda query, body: recommend.recommendations(self.found("recommend")),
            ("POST", "/api/recommend/open"):
                lambda query, body: recommend.open_song(body["artist"], body.get("title", "")),
            ("POST", "/api/recommend/hide"):
                lambda query, body: recommend.hide(body["kind"], body["key"], body["name"]),
            ("POST", "/api/recommend/show"): lambda query, body: recommend.show(body["kind"], body["key"]),
            ("GET", "/api/recommend/hidden"): lambda query, body: recommend.hidden_list(),
            ("POST", "/api/recommend/fame"): lambda query, body: recommend.set_fame(body["fame"]),
            ("GET", "/api/recommend/previews"): lambda query, body: recommend.previews(),
            ("GET", "/api/recommend/preview"):
                lambda query, body: recommend.preview(query.get("artist", ""), query.get("title", "")),
            ("GET", "/api/releases"): lambda query, body: releases.page(self.found("releases")),
            ("GET", "/api/share-card"):
                lambda query, body: share.card(query.get("period", "week"), int(query.get("offset", 0))),
            ("POST", "/api/releases/watch"): lambda query, body: releases.watch(body),
            ("GET", "/api/inbox"): lambda query, body: wrapped.inbox(),
            ("GET", "/api/wrapped"): lambda query, body: wrapped.summary(query["id"]),
            ("GET", "/api/wrapped/due"): lambda query, body: wrapped.due(query.get("force") == "1"),
            ("GET", "/api/now"): self.now,
            ("GET", "/api/settings"): lambda q, b: settings.settings(),
            ("POST", "/api/settings"): lambda q, b: settings.save(b, emit),
            ("GET", "/api/settings/browser"): lambda q, b: settings.browser_question(),
            ("POST", "/api/settings/browser"): lambda q, b: settings.answer_browser(b, emit),
            ("GET", "/api/settings/open-in"): lambda q, b: settings.open_in_question(),
            ("POST", "/api/settings/open-in"): lambda q, b: settings.answer_open_in(b, emit),
            ("POST", "/api/import-history"): lambda q, b: settings.import_history(list(b["paths"]), emit),
            ("GET", "/api/help"): lambda q, b: settings.help_page(),
            ("GET", "/api/photo-credits"): lambda q, b: credits.page(),
            ("GET", "/api/account"): lambda q, b: account.page(),
            ("GET", "/api/plan"): lambda q, b: plan.info(),
            ("GET", "/api/premium/prices"): lambda q, b: premium.prices(),
            ("POST", "/api/premium/checkout"): lambda q, b: premium.checkout(b.get("period", "")),
            ("POST", "/api/premium/manage"): lambda q, b: premium.manage(),
            ("POST", "/api/premium/refresh"): lambda q, b: premium.refresh(),
            ("POST", "/api/promo/redeem"): lambda q, b: admin.redeem(b.get("code", "")),
            ("GET", "/api/messages"): lambda q, b: {"messages": admin.messages()},
            ("POST", "/api/messages/read"): lambda q, b: admin.read(b["id"]),
            ("GET", "/api/admin/state"): lambda q, b: admin.state(),
            ("GET", "/api/admin/codes"): lambda q, b: admin.codes(),
            ("POST", "/api/admin/codes"): lambda q, b: admin.create(b),
            ("POST", "/api/admin/codes/close"): lambda q, b: admin.close(b.get("code", "")),
            ("POST", "/api/admin/codes/save"): lambda q, b: admin.save_codes(b.get("path", ""), list(b.get("codes") or [])),
            ("GET", "/api/admin/members"): lambda q, b: admin.members(),
            ("POST", "/api/admin/gift"): lambda q, b: admin.gift(b["user"], b.get("months", 0)),
            ("GET", "/api/admin/messages"): lambda q, b: admin.sent(),
            ("POST", "/api/admin/messages"): lambda q, b: admin.send(b),
            ("POST", "/api/admin/messages/withdraw"): lambda q, b: admin.withdraw(b["id"]),
            ("POST", "/api/plays/delete"): lambda q, b: trust.delete_play(b, emit),
            ("GET", "/api/ignored"): lambda q, b: trust.ignored_list(),
            ("POST", "/api/ignored"): lambda q, b: trust.ignore(b, emit),
            ("GET", "/api/legal"): lambda q, b: legal.text(q.get("document", "")),
            ("GET", "/api/legal/state"): lambda q, b: legal.state(),
            ("POST", "/api/legal/remember"): lambda q, b: legal.remember(b.get("agreed")),
            ("POST", "/api/legal/accept"): lambda q, b: legal.accept(),
            ("POST", "/api/account/skip"): lambda q, b: account.skip(),
            ("POST", "/api/account/login"): lambda q, b: account.login(b.get("remember")),
            ("POST", "/api/account/send-code"): lambda q, b: account.send_code(b.get("email", ""), b.get("remember")),
            ("POST", "/api/account/verify-code"): lambda q, b: account.verify_code(b.get("email", ""), b.get("code", "")),
            ("POST", "/api/account/refresh"): lambda q, b: account.refresh(),
            ("POST", "/api/account/logout"): lambda q, b: account.logout(),
            ("POST", "/api/account/delete"): lambda q, b: account.delete_account(),
            ("GET", "/api/account/export-name"): lambda q, b: {"name": data.file_name()},
            ("POST", "/api/account/export"): lambda q, b: data.export(b.get("path", "")),
            ("POST", "/api/account/sync"): lambda q, b: account.sync_now(),
            ("POST", "/api/account/check"): lambda q, b: account.check_now(),
            ("GET", "/api/social"): lambda q, b: social.page(),
            ("GET", "/api/social/username"): lambda q, b: social.check(q.get("name", "")),
            ("POST", "/api/social/profile"): lambda q, b: social.save(b),
            ("GET", "/api/social/search"): lambda q, b: social.search(q.get("q", "")),
            ("POST", "/api/social/request"): lambda q, b: social.request(b.get("name", "")),
            ("POST", "/api/social/answer"): lambda q, b: social.answer(b["id"], bool(b.get("accept"))),
            ("POST", "/api/social/remove"): lambda q, b: social.remove(b["id"]),
            ("POST", "/api/social/block"): lambda q, b: social.block(b["id"]),
            ("POST", "/api/social/unblock"): lambda q, b: social.unblock(b["id"]),
            ("GET", "/api/social/blocked"): lambda q, b: social.blocked(),
            ("GET", "/api/social/friend"): lambda q, b: social.friend(q["id"], q.get("period", "week")),
            ("GET", "/api/social/compare"): lambda q, b: social.compare(q["id"], q.get("period", "week")),
            ("POST", "/api/social/react"): lambda q, b: social.react(b),
            ("GET", "/api/recent"): self.recent,
            ("GET", "/api/recording"): self.get_recording,
            ("POST", "/api/recording"): self.set_recording,
        }

    def app(self, query, body):
        """The interface texts in the chosen language and the chosen theme ("system", "light" or "dark")."""
        language = i18n.current()
        config = load_config()
        theme = config.get("THEME")
        return {"language": language, "theme": theme if theme in ("light", "dark") else "system",
                "close_to_tray": config.get("CLOSE_TO_TRAY", True) is not False,
                "backdrop": settings.current_backdrop(config),
                "layout": settings.current_layout(config),
                "open_in": services.current(config),
                "strings": {**i18n.STRINGS[i18n.DEFAULT_LANGUAGE], **i18n.STRINGS[language]}}

    def overview(self, query, body):
        return overview.overview(query.get("period", "week"), int(query.get("offset", 0)))

    def sections(self, query, body):
        return sections.sections(query.get("period", "week"), int(query.get("offset", 0)))

    def genres(self, query, body):
        return sections.genres(query.get("period", "week"), int(query.get("offset", 0)), self.found("genres"))

    def detail(self, query, body):
        return {"page": detail.detail(query["column"], query["key"], self.found("detail"))}

    def found(self, event: str) -> Callable[[], None]:
        """A callback for background lookups that sends the event once a few seconds after the first call."""
        if event in self._found_callbacks:
            return self._found_callbacks[event]

        def send():
            with self._found_lock:
                self._found_timers.pop(event, None)
            self.emit(event)

        def arrived():
            with self._found_lock:
                if event not in self._found_timers:
                    timer = self._found_timers[event] = threading.Timer(self.FOUND_EVENT_SECONDS, send)
                    timer.daemon = True
                    timer.start()
        self._found_callbacks[event] = arrived
        return arrived

    def now(self, query, body):
        return listening.now_playing(self.tracker)

    def recent(self, query, body):
        return listening.recent()

    def get_recording(self, query, body):
        if self.tracker is None:
            return {"available": False, "enabled": False}
        return {"available": True, "enabled": self.tracker.enabled}

    def set_recording(self, query, body):
        if self.tracker is not None:
            self.set_tracking(bool(body.get("enabled")))
        return self.get_recording(query, body)

    def image(self, path: str, query: dict) -> Path | None:
        if path == "/api/cover":
            return artwork.fetch_cover(query.get("artist", ""), query.get("album", ""), query.get("name", ""))
        if path == "/api/artist-photo":
            return artwork.fetch_artist(query.get("name", ""))
        if path == "/api/release-cover":
            return music_releases.fetch_cover(query.get("id", ""))
        if path == "/api/video-thumbnail":
            return artwork.fetch_video_thumbnail(query.get("id", ""))
        if path == "/api/avatar":
            return AVATAR_PATH if AVATAR_PATH.exists() else None
        return None


IMAGE_PATHS = ("/api/cover", "/api/artist-photo", "/api/release-cover", "/api/video-thumbnail", "/api/avatar")


def handler_for(api: Api):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, format, *args):  # stdout carries the events to the window
            pass

        def _allowed(self, query: dict) -> bool:
            return api.token in (self.headers.get("X-Token"), query.get("token"))

        def _send(self, status: int, data: bytes, content_type: str, cache: bool = False):
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Access-Control-Allow-Origin", "*")
            if cache:
                self.send_header("Cache-Control", "max-age=86400")
            self.end_headers()
            self.wfile.write(data)

        def _json(self, status: int, value):
            self._send(status, json.dumps(value, ensure_ascii=False).encode("utf-8"), "application/json")

        def do_OPTIONS(self):
            self.send_response(204)
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Headers", "X-Token, Content-Type")
            self.send_header("Access-Control-Allow-Methods", "GET, POST")
            self.end_headers()

        def do_GET(self):
            self._handle("GET")

        def do_POST(self):
            self._handle("POST")

        def _handle(self, method: str):
            url = urlparse(self.path)
            query = {k: v[0] for k, v in parse_qs(url.query).items()}
            if not self._allowed(query):
                return self._json(403, {"error": "forbidden"})
            if method == "GET" and url.path in IMAGE_PATHS:
                path = api.image(url.path, query)
                if path is None:
                    return self._send(404, b"", "image/jpeg")
                # The account picture changes with the account, so it is not kept by the window
                return self._send(200, path.read_bytes(), "image/jpeg", cache=url.path != "/api/avatar")
            route = api.routes.get((method, url.path))
            if route is None:
                return self._json(404, {"error": "not found"})
            body = {}
            if method == "POST":
                length = int(self.headers.get("Content-Length") or 0)
                body = json.loads(self.rfile.read(length) or b"{}") if length else {}
            try:
                self._json(200, route(query, body))
            except (ValueError, KeyError) as error:
                self._json(400, {"error": str(error)})
            except Exception:
                traceback.print_exc()
                self._json(500, {"error": "internal"})

    return Handler


def start(api: Api) -> ThreadingHTTPServer:
    """Serve on a free port of 127.0.0.1 on a background thread; the port is server.server_address[1]."""
    server = ThreadingHTTPServer(("127.0.0.1", 0), handler_for(api))
    server.daemon_threads = True
    threading.Thread(target=server.serve_forever, name="api", daemon=True).start()
    return server
