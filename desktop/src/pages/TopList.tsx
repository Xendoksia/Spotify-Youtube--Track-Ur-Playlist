/** The whole top list a top list card opens: up to 100 songs, artists or albums of a period, each opening its page.
 * Without Premium the first few show and the rest stay blurred in their places under a lock. The phone draws the
 * same (screens/listening/top_list_screen.dart). */

import { useContext, useEffect, useRef, useState } from "react";
import { get } from "../api";
import Icon from "../components/Icon";
import Picture from "../components/Picture";
import { ShowPremiumContext, usePlan } from "../components/Premium";
import { useTexts } from "../i18n";
import { curveStyle, Mood } from "../mood";
import { Column, useOpenDetail } from "../navigation";

export type ListKind = "tracks" | "artists" | "albums";
type Period = "week" | "month" | "year" | "all";
const PERIODS: Period[] = ["week", "month", "year", "all"];
const KINDS: ListKind[] = ["tracks", "artists", "albums"];
// Locked rows drawn blurred under the lock card: enough to fill the space under it, as a blur over every one of
// them would weigh on the graphics card (the phone's TopListScreen.blurredRows)
const BLURRED_ROWS = 20;

/** The list asked for: which kind, of which period ("collage": the collages page, pages/Collages.tsx) */
export interface ListVisit {
  kind: ListKind | "collage";
  /** One of PERIODS, or a range of days picked by hand */
  period: string;
  offset: number;
}

interface ListRow {
  key: string;
  column: Column;
  rank: number;
  title: string;
  subtitle: string;
  plays: number;
  value_text: string;
  time_text: string;
  image: string;
  colors: Mood | null;
}

interface ListData {
  period_title: string;
  title: string;
  head: { title: string; plays: string; time: string };
  rows: ListRow[];
  /** How many rows show without Premium, null when all do */
  open: number | null;
  lock: { title: string; text: string; action: string } | null;
}

export default function TopList({ visit, onClose }: { visit: ListVisit; onClose: () => void }) {
  const { t } = useTexts();
  const [kind, setKind] = useState<ListKind>(visit.kind as ListKind);
  const [period, setPeriod] = useState<string>(visit.period);
  const [offset, setOffset] = useState(visit.offset);
  const [data, setData] = useState<ListData | null>(null);
  const [error, setError] = useState<string | null>(null);
  const latest = useRef(0);
  const openDetail = useOpenDetail();
  const showPremium = useContext(ShowPremiumContext);
  // Without Premium the statistics reach the last 12 months: all time shows a lock and leads to Premium
  const locked = usePlan()?.limits.history_days != null;

  useEffect(() => {
    const request = ++latest.current;
    get<ListData>("/api/top-list", { kind, period, offset }).then(
      (result) => {
        if (request === latest.current) {
          setData(result);
          setError(null);
        }
      },
      (reason) => request === latest.current && setError(String(reason)),
    );
  }, [kind, period, offset]);

  const rows = data?.rows ?? [];
  const open = data?.open ?? rows.length;
  // The first three stand on a podium, the second and third either side of the first, the list goes on under it
  const podium = rows.length >= 3 ? [rows[1], rows[0], rows[2]] : [];
  const first = podium.length ? 3 : 0;
  const most = Math.max(...rows.map((row) => row.plays), 1);
  const row = (item: ListRow, locked: boolean) => (
    <li key={item.key} className={`top-row${locked ? " locked" : " clickable"}`} style={curveStyle(item.colors)}
        onClick={locked || !openDetail ? undefined : () => openDetail(item.column, item.key)}>
      <span className="rank">{item.rank}</span>
      <Picture src={item.image} alt={item.title} round={kind === "artists"} className="top-picture" />
      <div className="top-text">
        <span className="bar-title">{item.title}</span>
        <span className="bar-subtitle">{item.subtitle}</span>
      </div>
      <div className="bar-track">
        <div className={`bar-fill${item.colors ? " colored" : ""}`} style={{ width: `${(item.plays * 100) / most}%` }} />
      </div>
      <span className="bar-value">{item.value_text}</span>
      <span className="top-time">{item.time_text}</span>
    </li>
  );

  return (
    <div className="page stats-page top-list-page">
      <header className="toolbar">
        <button className="icon-button" onClick={onClose}><Icon name="back" /></button>
        <h1 className="period-title">{t("list.title")}</h1>
        <span className="muted top-list-period">{data?.period_title}</span>
        <span className="spacer" />
      </header>

      {/* The kinds and the periods under the toolbar, which stays as a detail page's */}
      <div className="top-list-bar">
        <nav className="tabs top-list-kinds">
          {KINDS.map((name) => (
            <button key={name} className={kind === name ? "selected" : ""} onClick={() => setKind(name)}>
              {t(`list.kind.${name}`)}
            </button>
          ))}
        </nav>
            <div className="segmented" role="tablist">
              {PERIODS.map((name) => (
                <button key={name} role="tab" aria-selected={period === name}
                        className={`${period === name ? "selected" : ""}${name === "all" && locked ? " locked" : ""}`}
                        onClick={() => {
                          if (name === "all" && locked) return showPremium("history");
                          setPeriod(name);
                          setOffset(0);
                        }}>
                  {t(`stats.period.${name}`)}{name === "all" && locked && <Icon name="lock" />}
                </button>
              ))}
            </div>
      </div>

      {error && <p className="error">{error}</p>}
      {data && (
        <section className="card top-list-card">
          {rows.length === 0 ? <p className="empty">{t("stats.empty")}</p> : (
            <>
              {podium.length > 0 && (
                <div className="top-podium">
                  {podium.map((item) => (
                    <button key={item.key} className={`top-podium-step top-place-${item.rank}`} style={curveStyle(item.colors)}
                            onClick={openDetail ? () => openDetail(item.column, item.key) : undefined}>
                      <Picture src={item.image} alt={item.title} round={kind === "artists"} className="top-podium-picture" />
                      <span className="top-podium-medal">{item.rank}</span>
                      <strong className="top-podium-title">{item.title}</strong>
                      <span className="muted top-podium-subtitle">{item.subtitle}</span>
                      <span className="top-podium-plays">
                        <strong>{item.value_text}</strong>
                        <span className="muted">{data.head.plays.toLocaleLowerCase()} · {item.time_text}</span>
                      </span>
                    </button>
                  ))}
                </div>
              )}
              <div className="top-row top-head">
                <span className="rank">#</span><span /><span>{data.head.title}</span><span />
                <span className="bar-value">{data.head.plays}</span><span className="top-time">{data.head.time}</span>
              </div>
              <ol className="top-rows">{rows.slice(first, open).map((item) => row(item, false))}</ol>
              {data.lock && (
                <div className="top-locked">
                  <ol className="top-rows" aria-hidden>{rows.slice(open, open + BLURRED_ROWS).map((item) => row(item, true))}</ol>
                  <div className="top-unlock">
                    <span className="premium-lock-icon"><Icon name="lock" /></span>
                    <strong>{data.lock.title}</strong>
                    <span className="muted">{data.lock.text}</span>
                    <button className="button primary" onClick={() => showPremium("lists")}>{data.lock.action}</button>
                  </div>
                </div>
              )}
            </>
          )}
        </section>
      )}
    </div>
  );
}
