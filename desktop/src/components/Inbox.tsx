/** The notifications box: a bell with the number of summaries not seen yet on it, and the card it opens under
 * itself. It holds the monthly and yearly summaries of the day (api/wrapped.py inbox), seen ones too, until
 * midnight, and under them the last summaries whose day is over, opened again with Premium and locked without
 * it (music/wrapped.py past). */

import { useCallback, useContext, useEffect, useRef, useState } from "react";
import { get } from "../api";
import { useTexts } from "../i18n";
import { useOpenDetail } from "../navigation";
import Icon from "./Icon";
import { ShowPremiumContext } from "./Premium";
import { useLastWeekMoments } from "../pages/Moments";
import ShareDialog from "../pages/Share";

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

/** Today's memories (api/memories.py), which stay in the box while the card is hidden for the day */
interface Memories {
  inbox: string;
  items: { kind: "day" | "artist"; months: number; label: string; title: string; day?: string; key?: string }[];
}

export default function Inbox({ openSummary, version, openDay }: {
  openSummary: (id: string) => void; version: number;
  /** Opens a day's page from a memory */
  openDay?: (day: string, months: number) => void;
}) {
  const { t, number } = useTexts();
  const [items, setItems] = useState<Item[]>([]);
  const [past, setPast] = useState<PastItem[]>([]);
  const [memories, setMemories] = useState<Memories | null>(null);
  const openDetail = useOpenDetail();
  const showPremium = useContext(ShowPremiumContext);
  const [open, setOpen] = useState(false);
  const box = useRef<HTMLDivElement>(null);
  const unseen = items.filter((item) => !item.seen).length;

  const load = useCallback(() => {
    get<{ items: Item[]; past: PastItem[] }>("/api/inbox").then((result) => {
      setItems(result.items);
      setPast(result.past);
    }, () => {});
    get<Memories>("/api/memories").then(setMemories, () => {});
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

  // Last week's moments, their share card a click away
  const moments = useLastWeekMoments();
  const [sharingMoments, setSharingMoments] = useState(false);
  const closeMoments = useCallback(() => setSharingMoments(false), []);
  const hasMoments = !!moments && moments.items.length > 0;
  // Nothing at all in the box: no summary, memory, moments or past summary
  const nothing = items.length === 0 && !(memories && memories.items.length > 0) && !hasMoments && past.length === 0;

  return (
    <div className="inbox" ref={box}>
      <button className={`icon-button bell${open ? " selected" : ""}`} aria-label={t("inbox.title")}
              onClick={() => {
                if (!open) load();
                setOpen(!open);
              }}>
        <Icon name="bell" />
        {unseen > 0 && <span className="badge">{number(unseen)}</span>}
      </button>
      {open && (
        <div className="inbox-card">
          <header className="inbox-header">
            <span>{t("inbox.title")}</span>
            {unseen > 0 && <span className="inbox-new">{t("inbox.new", { count: number(unseen) })}</span>}
            {items.length === 0 && !nothing && <span className="muted inbox-none">{t("inbox.empty")}</span>}
          </header>
          {nothing ? (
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
          {memories && memories.items.length > 0 && (
            <>
              <header className="inbox-header inbox-past"><span>{memories.inbox}</span></header>
              {memories.items.map((memory, index) => (
                <button key={index} className="inbox-item" onClick={() => {
                  setOpen(false);
                  if (memory.kind === "day") openDay?.(memory.day!, memory.months);
                  else openDetail?.("artist_key", memory.key!);
                }}>
                  <Icon name="calendar" className="inbox-lock" />
                  <span className="inbox-text">
                    <strong>{memory.label}</strong>
                    <span className="muted">{memory.title}</span>
                  </span>
                </button>
              ))}
            </>
          )}
          {hasMoments && (
            <>
              <header className="inbox-header inbox-past"><span>{moments!.title}</span></header>
              <button className="inbox-item" onClick={() => {
                setOpen(false);
                setSharingMoments(true);
              }}>
                <Icon name="star" className="inbox-lock" />
                <span className="inbox-text">
                  <strong>{moments!.items[0].title}</strong>
                  <span className="muted">{moments!.period}</span>
                </span>
              </button>
            </>
          )}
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
      {sharingMoments && <ShareDialog period="week" offset={1} start="moments" onClose={closeMoments} />}
    </div>
  );
}
