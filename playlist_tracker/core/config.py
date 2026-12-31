"""
Settings in config.json and where the app keeps its files.
"""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path

# Settings and history live next to the program: the repository, or the backend .exe built by build.py. The
# installed desktop window (desktop/) keeps them in a folder of its own, which it names in PLAYLIST_TRACKER_DATA
_DATA_DIR = os.environ.get("PLAYLIST_TRACKER_DATA")
BASE_DIR = (Path(_DATA_DIR) if _DATA_DIR
            else Path(sys.executable).resolve().parent if getattr(sys, "frozen", False)
            else Path(__file__).resolve().parents[2])
CONFIG_PATH = BASE_DIR / "config.json"
# The account service every installed copy uses, the project's address and its public (publishable) key, put in
# the backend by build.py from mobile/config.json as the phone's build carries them. A value in config.json wins (a
# developer's own project) and these are never written into it.
SHIPPED_PATH = Path(getattr(sys, "_MEIPASS", Path(__file__).resolve().parents[2])) / "app_settings.json"
SHIPPED_KEYS = ("SUPABASE_URL", "SUPABASE_KEY")
_shipped: dict | None = None


def shipped() -> dict:
    global _shipped
    if _shipped is None:
        try:
            found = json.loads(SHIPPED_PATH.read_text(encoding="utf-8"))
            _shipped = {key: found[key] for key in SHIPPED_KEYS if isinstance(found.get(key), str) and found[key]}
        except (OSError, ValueError, AttributeError):
            _shipped = {}
    return _shipped


def load_config() -> dict:
    config = json.loads(CONFIG_PATH.read_text(encoding="utf-8")) if CONFIG_PATH.exists() else {}
    for key, value in shipped().items():
        if not config.get(key):
            config[key] = value
    return config


def save_config(config: dict) -> None:
    # The shipped account settings stay in the program, so a later version's take over
    kept = {key: value for key, value in config.items() if not (key in shipped() and value == shipped()[key])}
    CONFIG_PATH.write_text(json.dumps(kept, ensure_ascii=False, indent=2), encoding="utf-8")
