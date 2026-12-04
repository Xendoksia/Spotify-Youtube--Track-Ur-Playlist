/** The notifications box: a bell with the number of summaries not seen yet on it, and the card it opens under
 * itself. It holds the monthly and yearly summaries of the day (api/wrapped.py inbox), seen ones too, until
 * midnight, and under them the last summaries whose day is over, opened again with Premium and locked without
 * it (music/wrapped.py past). Holding the bell down lists the last month's summary in each of its looks instead, to check the designs
 * on any day (music/wrapped.py THEMES). */

import { useCallback, useContext, useEffect, useRef, useState } from "react";
import { get } from "../api";
import { useTexts } from "../i18n";
import Icon from "./Icon";
import { ShowPremiumContext } from "./Premium";

// Each theme, the sky in both of its looks ("sky2" is the second, music/wrapped.py TEST_LOOKS), and the seasons'
const THEMES = ["classic", "stage", "analog", "sky", "sky2", "newyear", "spring", "summer", "autumn"];

// The New Year's look is the year's summary's, so it opens that month's year
const YEAR_THEMES = new Set(["newyear"]);

interface Item {
  id: string;
  title: string;
  detail: string;
  seen: boolean;
}

interface PastItem {
  id: string;
  title: string;
  detail: string;
  locked: boolean;
}

export default function Inbox({ openSummary, version }: { openSummary: (id: string) => void; version: number }) {
  const { t, number } = useTexts();
  const [items, setItems] = useState<Item[]>([]);
  const [past, setPast] = useState<PastItem[]>([]);
  const showPremium = useContext(ShowPremiumContext);
  const [open, setOpen] = useState(false);
  const box = useRef<HTMLDivElement>(null);
  // The month whose looks the card lists after the bell was held down
  const [themes, setThemes] = useState<string | null>(null);
  const hold = useRef(0);
  const held = useRef(false);
  const unseen = items.filter((item) => !item.seen).length;

  const load = useCallback(() => {
    get<{ items: Item[]; past: PastItem[] }>("/api/inbox").then((result) => {
      setItems(result.items);
      setPast(result.past);
    }, () => {});
  }, []);
  // version changes when a summary was opened, which is then no longer new
  useEffect(load, [load, version]);
  // A summary became ready, or was seen on another device
  useEffect(() => window.tracker.onEvent((message) => {
    if (message.event === "inbox" || message.event === "synced") load();
  }), [load]);
  // When the month turns while the window is open
  useEffect(() => {
    const onVisible = () => !document.hidden && load();
    document.addEventListener("visibilitychange", onVisible);
    return () => document.removeEventListener("visibilitychange", onVisible);
  }, [load]);

  // A click anywhere else or Esc closes the card
  useEffect(() => {
    if (!open) return;
    const onDown = (event: MouseEvent) => {
      if (!box.current?.contains(event.target as Node)) setOpen(false);
    };
    const onKey = (event: KeyboardEvent) => event.key === "Escape" && setOpen(false);
    document.addEventListener("mousedown", onDown);
    window.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("mousedown", onDown);
      window.removeEventListener("keydown", onKey);
    };
  }, [open]);

  const startHold = () => {
    held.current = false;
    hold.current = window.setTimeout(async () => {
      held.current = true;
      try {
        const due = await get<{ id: string | null }>("/api/wrapped/due", { force: 1 });
        if (due.id) {
          setThemes(due.id);
          setOpen(true);
        }
      } catch {
        // The backend is starting
      }
    }, 700);
  };
  const endHold = () => window.clearTimeout(hold.current);

  return (
    <div className="inbox" ref={box}>
      <button className={`icon-button bell${open ? " selected" : ""}`} aria-label={t("inbox.title")}
              onPointerDown={startHold} onPointerUp={endHold} onPointerLeave={endHold}
              onClick={() => {
                // The click ending a hold leaves the list of looks open
                if (held.current) {
                  held.current = false;
                  return;
                }
                setThemes(null);
                if (!open) load();
                setOpen(!open);
              }}>
        <Icon name="bell" />
        {unseen > 0 && <span className="badge">{number(unseen)}</span>}
      </button>
      {open && themes && (
        <div className="inbox-card">
          <header className="inbox-header"><span>{t("wrapped.themes.title")}</span></header>
          {THEMES.map((theme) => (
            <button key={theme} className="inbox-item" onClick={() => {
              setOpen(false);
              openSummary(`${YEAR_THEMES.has(theme) ? themes.slice(0, 4) : themes}~${theme}`);
            }}>
              <span className="inbox-dot seen" />
              <span className="inbox-text">
                <strong>{t(`wrapped.theme.${theme}`)}</strong>
                <span className="muted">{t("wrapped.themes.detail")}</span>
              </span>
            </button>
          ))}
        </div>
      )}
      {open && !themes && (
        <div className="inbox-card">
          <header className="inbox-header">
            <span>{t("inbox.title")}</span>
            {unseen > 0 && <span className="inbox-new">{t("inbox.new", { count: number(unseen) })}</span>}
          </header>
          {items.length === 0 ? (
            <div className="inbox-empty">
              <Icon name="bell" />
              <strong>{t("inbox.empty")}</strong>
              <span className="muted">{t("inbox.empty.detail")}</span>
            </div>
          ) : items.map((item) => (
            <button key={item.id} className="inbox-item" onClick={() => {
              setOpen(false);
              openSummary(item.id);
            }}>
              <span className={`inbox-dot${item.seen ? " seen" : ""}`} />
              <span className="inbox-text">
                <strong>{item.title}</strong>
                <span className="muted">{item.detail}</span>
              </span>
            </button>
          ))}
          {past.length > 0 && (
            <>
              <header className="inbox-header inbox-past"><span>{t("wrapped.inbox.past")}</span></header>
              {past.map((item) => (
                <button key={item.id} className={`inbox-item${item.locked ? " locked" : ""}`} onClick={() => {
                  setOpen(false);
                  if (item.locked) showPremium("past");
                  else openSummary(item.id);
                }}>
                  {item.locked ? <Icon name="lock" className="inbox-lock" /> : <span className="inbox-dot seen" />}
                  <span className="inbox-text">
                    <strong>{item.title}</strong>
                    <span className="muted">{item.detail}</span>
                  </span>
                </button>
              ))}
            </>
          )}
        </div>
      )}
    </div>
  );
}
