"""
Buying Premium on the computer, through Paddle by the project's paddle-checkout function (supabase/functions): the
offer page's prices in the buyer's currency, a checkout opened in the browser, the place a subscription is managed,
and reading the plan again once the browser is left. Paddle's webhook writes the purchase to the account, so the
plan comes back the same way as one given or bought on the phone.
"""

from __future__ import annotations

import time

from playlist_tracker.core import account, plan, sync
from playlist_tracker.core.config import load_config
from playlist_tracker.core.i18n import t

# Where a subscription bought on the phone is managed: Google Play's page of this app's subscription
PLAY_MANAGE_URL = "https://play.google.com/store/account/subscriptions?sku=songlog_premium&package=com.songlog.app"

# The prices change rarely, asked again after this long (and after each purchase)
PRICES_SECONDS = 60 * 60
PERIODS = ("monthly", "yearly", "lifetime")

_prices: dict = {"at": 0.0, "found": None}


def prices() -> dict:
    """{state: ready or unavailable, monthly, yearly, lifetime (each a price text or None), trial (whether the yearly
    plan starts with the free days)}. Unavailable without an account service, without prices set up in Paddle or
    with no connection, and the page then says Soon."""
    if _prices["found"] is not None and time.time() - _prices["at"] < PRICES_SECONDS:
        return _prices["found"]
    found = {"state": "unavailable", "trial": True, **{period: None for period in PERIODS}}
    if account.configured() and account.profile():
        try:
            answer = account.AccountClient().function("paddle-checkout", {"prices": True})
        except account.AccountError:
            answer = None
        if isinstance(answer, dict) and any(answer.get(period) for period in PERIODS):
            found = {"state": "ready", "trial": answer.get("trial") is not False,
                     **{period: answer.get(period) for period in PERIODS}}
            _prices.update(at=time.time(), found=found)
    return found


def checkout(period: str) -> dict:
    """{url} of a Paddle checkout for the plan, which the window opens in the browser, or {error}."""
    if period not in PERIODS:
        return {"error": t("offer.failed")}
    try:
        answer = account.AccountClient().function("paddle-checkout", {"period": period})
    except account.AccountError:
        answer = None
    url = answer.get("url") if isinstance(answer, dict) else None
    if not url:
        return {"error": t("offer.failed")}
    # The trial may be used by the time the prices are asked again
    _prices.update(at=0.0, found=None)
    return {"url": url}


def manage() -> dict:
    """{url} where the account's subscription is managed: Paddle's customer portal for one bought here, Google Play's
    page for any other."""
    membership = load_config().get(account.MEMBERSHIP_KEY) or {}
    if membership.get("source") == "paddle":
        try:
            answer = account.AccountClient().function("paddle-checkout", {"portal": True})
            if isinstance(answer, dict) and answer.get("url"):
                return {"url": answer["url"]}
        except account.AccountError:
            pass  # Google Play's page below, where it is not, but nothing better is known
    return {"url": PLAY_MANAGE_URL}


def refresh() -> dict:
    """Reads the plan and the membership again (back from the browser's checkout, or Restore purchases): {premium,
    changed}."""
    changed = False
    if account.configured() and account.profile():
        try:
            client = account.AccountClient()
            changed = sync.pull_plan(client)
            sync.pull_membership(client)
        except account.AccountError:
            pass
    return {"premium": plan.current() == plan.PREMIUM, "changed": changed}
