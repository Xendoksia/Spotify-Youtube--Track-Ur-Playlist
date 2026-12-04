/** The Listening section: the Statistics and Recently played tabs, and in their place the pages of tracks,
 * artists and albums opened from either, with back / forward between the pages visited. */

import { useCallback, useEffect, useRef, useState } from "react";
import { get } from "../api";
import Marker from "../components/Marker";
import { useTexts } from "../i18n";
import { Mood, moodStyle } from "../mood";
import { Column, OpenDetailContext } from "../navigation";
import Detail, { DetailToolbar, Visit } from "./Detail";
import Overview from "./Overview";
import Recent from "./Recent";
import Collages from "./Collages";
import TopList, { ListVisit } from "./TopList";
import Wrapped from "./Wrapped";

type Tab = "stats" | "recent";

/** A page asked for from outside the section (the mini player, Discover); n tells two asks for the same page
 * apart. back returns to the section it was asked from once its pages are closed */
export interface OpenRequest extends Visit {
  n: number;
  back?: () => void;
}

export default function Listening({ request }: { request: OpenRequest | null }) {
  const { t } = useTexts();
  const [tab, setTab] = useState<Tab>("stats");
  // The detail pages visited since the tab was left, and the one on display (-1: the tab)
  const [visits, setVisits] = useState<Visit[]>([]);
  const [index, setIndex] = useState(-1);
  const [detailTitle, setDetailTitle] = useState("");
  const [detailMood, setDetailMood] = useState<Mood | null>(null);
  const detailLoaded = useCallback((title: string, mood: Mood | null) => {
    setDetailTitle(title);
    setDetailMood(mood);
  }, []);
  const tabScroll = useRef(0);
  // The summary on display, over the tabs; opening one makes it no longer new in the bell's box
  const [summary, setSummary] = useState<string | null>(null);
  const [inboxVersion, setInboxVersion] = useState(0);
  const openSummary = useCallback((id: string) => {
    setList(null);
    setVisits([]);
    setIndex(-1);
    setTab("stats");
    setSummary(id);
    scroller()?.scrollTo(0, 0);
  }, []);
  const closeSummary = useCallback(() => setSummary(null), []);
  // The whole top list on display, over the tabs; the pages opened from it show over it
  const [list, setList] = useState<ListVisit | null>(null);
  const listScroll = useRef(0);
  const openList = useCallback((visit: ListVisit) => {
    listScroll.current = scroller()?.scrollTop ?? 0;
    setList(visit);
    scroller()?.scrollTo(0, 0);
  }, []);
  const closeList = useCallback(() => {
    setList(null);
    requestAnimationFrame(() => scroller()?.scrollTo(0, listScroll.current));
  }, []);
  // Opened: the backend marked it seen, so the bell counts again
  const summarySeen = useCallback(() => setInboxVersion((version) => version + 1), []);

  // The summary opens only from the "ready" notification (the one waiting, while its day lasts) or the bell, never
  // by itself; "?summary" opens the last month's on any day, "&theme=sky" in that look
  useEffect(() => {
    const search = new URLSearchParams(location.search);
    const open = async (force: boolean) => {
      try {
        const due = await get<{ id: string | null }>("/api/wrapped/due",
          force ? { force: 1, ...(search.get("theme") ? { theme: search.get("theme")! } : {}) } : {});
        if (due.id) openSummary(due.id);
      } catch {
        // The backend is starting
      }
    };
    if (search.has("summary")) open(true);
    return window.tracker.onEvent((message) => {
      if (message.event === "open-summary") open(false);
    });
  }, [openSummary]);

  const scroller = () => document.querySelector(".content");
  // Where closing the pages returns to when they were opened from another section
  const returnTo = useRef<(() => void) | null>(null);
  const openDetail = useCallback((column: Column, key: string) => {
    if (index < 0) {
      tabScroll.current = scroller()?.scrollTop ?? 0;
      returnTo.current = null;
    }
    // Opening a page drops the pages that were ahead of the current one
    setVisits((before) => [...before.slice(0, index + 1), { column, key }]);
    setIndex(index + 1);
    scroller()?.scrollTo(0, 0);
  }, [index]);
  const closeDetail = useCallback(() => {
    setVisits([]);
    setIndex(-1);
    if (returnTo.current) {
      const back = returnTo.current;
      returnTo.current = null;
      back();
      return;
    }
    requestAnimationFrame(() => scroller()?.scrollTo(0, tabScroll.current));
  }, []);
  const step = useCallback((direction: number) => {
    // Back from the first page returns to the tab
    if (index + direction < 0) closeDetail();
    else if (index + direction < visits.length) {
      setIndex(index + direction);
      scroller()?.scrollTo(0, 0);
    }
  }, [index, visits.length, closeDetail]);

  const openRef = useRef(openDetail);
  openRef.current = openDetail;
  useEffect(() => {
    if (!request) return;
    openRef.current(request.column, request.key);
    returnTo.current = request.back ?? null;
  }, [request]);

  // Esc closes the page, Alt+Left and Alt+Right move between the pages visited, as in the Tk window
  useEffect(() => {
    const onKey = (event: KeyboardEvent) => {
      if (index < 0) {
        if (event.key === "Escape" && list) closeList();
        return;
      }
      if (event.key === "Escape") closeDetail();
      else if (event.altKey && event.key === "ArrowLeft") step(-1);
      else if (event.altKey && event.key === "ArrowRight") step(1);
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [index, step, closeDetail, list, closeList]);

  const visit = index >= 0 ? visits[index] : null;
  const layer = visit !== null || summary !== null || list !== null;
  return (
    <OpenDetailContext.Provider value={openDetail}>
      {!layer && (
        <nav className="tabs">
          <Marker watch={tab} underline />
          {(["stats", "recent"] as Tab[]).map((name) => (
            <button key={name} className={tab === name ? "selected" : ""} onClick={() => setTab(name)}>
              {t(name === "stats" ? "stats.tab" : "listening.recent_tab")}
            </button>
          ))}
        </nav>
      )}
      {visit && (
        <div className={`page stats-page detail-page${detailMood ? " has-mood" : ""}`} style={moodStyle(detailMood)}>
          <DetailToolbar title={detailTitle} canForward={index < visits.length - 1}
                         onBack={() => step(-1)} onForward={() => step(1)} onClose={closeDetail} />
          <Detail key={`${visit.column}:${visit.key}`} visit={visit} onLoaded={detailLoaded} />
        </div>
      )}
      {/* A page opened from the summary shows over it, and closing the page returns to the summary */}
      {summary !== null && <div hidden={visit !== null}><Wrapped id={summary} active={visit === null} onClose={closeSummary} onSeen={summarySeen} /></div>}
      {list !== null && summary === null && (
        <div hidden={visit !== null}>
          {list.kind === "collage"
            ? <Collages visit={list} onClose={closeList} />
            : <TopList visit={list} onClose={closeList} />}
        </div>
      )}
      {/* Both tabs are kept while hidden, so they come back as they were left */}
      <Overview hidden={layer || tab !== "stats"} openSummary={openSummary} inboxVersion={inboxVersion}
                openList={openList} />
      <Recent hidden={layer || tab !== "recent"} />
    </OpenDetailContext.Provider>
  );
}
