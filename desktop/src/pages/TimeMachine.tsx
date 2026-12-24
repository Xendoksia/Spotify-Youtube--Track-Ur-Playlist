/** The time machine on the all time page (api/time_machine.py): the years side by side, or the months while there
 * are not two years yet, a picked one's board beside another one when asked, and the artists that stayed. */

import { CSSProperties, useCallback, useContext, useEffect, useRef, useState } from "react";
import { get } from "../api";
import BarList, { BarRow } from "../components/BarList";
import Card from "../components/Card";
import ColumnChart, { Bucket } from "../components/ColumnChart";
import Picture from "../components/Picture";
import { CardSkeleton } from "../components/Skeleton";
import { OpenSettingsContext } from "./Settings";
import { useTexts } from "../i18n";
import { useOpenDetail } from "../navigation";

type Kind = "up" | "down" | "same";

interface Unit {
  key: string; label: string; short: string; hours: string; artist: string; genre: string; current: boolean; ongoing: string;
  song: { key: string; title: string; artist: string; image: string };
}

interface Board {
  title: string; note: string; compare_title: string; close: string;
  figures: { label: string; text: string }[];
  compare: { head: string[]; rows: { label: string; a: string; b: string; diff: string; kind: Kind }[]; sentence: string } | null;
  tabs: { id: Tab; label: string }[];
  songs: { rows: BarRow[]; drop: string | null };
  artists: { rows: BarRow[]; drop: string | null };
  genres: {
    bars: { label: string; tooltip: string; parts: { series: number | "other"; share: number }[] }[];
    legend: { series: number; name: string; share: string; delta?: string; kind?: Kind }[];
    text: string; empty: string;
  };
  hours: {
    buckets: Bucket[]; previous: Omit<Bucket, "label">[] | null;
    legend: { current: string; previous: string } | null; text: string;
  };
}

interface Matrix {
  title: string; summary: string; text: string;
  heads: { key: string; label: string; selected: boolean; compared: boolean }[];
  rows: { key: string; name: string; image: string; cells: { rank: number | null; tooltip: string }[] }[];
}

export interface TimeMachineData {
  kind: "year" | "month"; title: string; summary: string;
  waiting: { text: string; progress: number; progress_text: string; import: string; action: string } | null;
  units: Unit[]; pick: string | null; compare: string | null; board: Board | null; matrix: Matrix | null;
}

type Tab = "songs" | "artists" | "genres" | "hours";

/** A dot's size by the artist's place that unit: the top one biggest, an empty ring outside the top ten */
function dotSize(rank: number | null): number {
  return rank === null ? 9 : rank === 1 ? 18 : rank <= 3 ? 14 : rank <= 5 ? 10 : 7;
}

export default function TimeMachine() {
  const [pick, setPick] = useState<string | null>(null);
  const [compare, setCompare] = useState<string | null>(null);
  const [tab, setTab] = useState<Tab>("songs");
  const [data, setData] = useState<TimeMachineData | null>(null);
  const latest = useRef(0);
  const open = useOpenDetail();
  const openSettings = useContext(OpenSettingsContext);
  const { t } = useTexts();

  // The boards asked for so far, by pick and compared unit: a click shows its board at once, as on the phone, which
  // works them out itself, and the backend's answer only refreshes it
  const answers = useRef(new Map<string, TimeMachineData>());
  const ask = useCallback((p: string | null, c: string | null) =>
    get<TimeMachineData>("/api/time-machine", { pick: p ?? "", compare: c ?? "" }).then((answer) => {
      answers.current.set(`${p ?? ""}|${c ?? ""}`, answer);
      if (p === null) answers.current.set(`${answer.pick ?? ""}|${c ?? ""}`, answer);
      return answer;
    }), []);
  const load = useCallback(() => {
    const request = ++latest.current;
    const kept = answers.current.get(`${pick ?? ""}|${compare ?? ""}`);
    if (kept) setData(kept);
    ask(pick, compare).then((answer) => {
      if (request !== latest.current) return;
      setData(answer);
      // The boards a next click may open, one after the other in the background: every unit alone and the picked
      // one beside each other unit
      const next = [...answer.units.map((unit) => [unit.key, null] as const),
        ...answer.units.map((unit) => [answer.pick, unit.key] as const)]
        .filter(([p, c]) => p !== c && !answers.current.has(`${p ?? ""}|${c ?? ""}`));
      next.reduce((chain, [p, c]) => chain.then(() => {
        if (request === latest.current && !answers.current.has(`${p ?? ""}|${c ?? ""}`)) return ask(p, c).then(() => {});
      }, () => {}), Promise.resolve() as Promise<void>);
    }, () => {});
  }, [pick, compare, ask]);
  useEffect(load, [load]);
  useEffect(() => window.tracker.onEvent((message) => {
    if (message.event === "synced" || message.event === "plays" || message.event === "genres") {
      // New plays or genres change every board
      answers.current.clear();
      load();
    }
  }), [load]);

  if (!data) return <CardSkeleton />;
  if (data.waiting) {
    const waiting = data.waiting;
    return (
      <Card icon="history" title={data.title} className="time-machine">
        <div className="tm-wait">
          <svg className="tm-wait-rings" viewBox="0 0 96 96" aria-hidden>
            <circle cx="48" cy="48" r="16" className="tm-ring" />
            <circle cx="48" cy="48" r="28" className="tm-ring dashed" />
            <circle cx="48" cy="48" r="40" className="tm-ring dashed" />
            <circle cx="48" cy="48" r="16" className="tm-ring filled" pathLength={100}
                    strokeDasharray={`${waiting.progress * 100} 100`} transform="rotate(-90 48 48)" />
          </svg>
          <p>{waiting.text}</p>
        </div>
        <div className="tm-progress"><span style={{ width: `${waiting.progress * 100}%` }} /></div>
        <p className="muted tm-small">{waiting.progress_text}</p>
        <div className="tm-import">
          <p className="muted">{waiting.import}</p>
          <button className="button" onClick={openSettings}>{waiting.action}</button>
        </div>
      </Card>
    );
  }
  const board = data.board!;
  const matrix = data.matrix!;
  const choose = (key: string) => {
    setPick(key);
    if (key === data.compare) setCompare(null);
  };
  const shown = data.units;
  const picked = pick ?? data.pick;
  return (
    <Card icon="history" title={data.title} summary={data.summary} className="time-machine">
      <div className="tm-strip" role="list">
        {shown.map((unit) => (
          <button key={unit.key} role="listitem" aria-pressed={unit.key === picked}
                  className={`tm-unit${unit.key === picked ? " selected" : ""}${unit.key === compare ? " compared" : ""}`}
                  onClick={() => choose(unit.key)}>
            <span className="tm-unit-head"><strong>{unit.label}</strong><span className="muted">
              {unit.current && <span className="tm-live" title={unit.ongoing} aria-label={unit.ongoing} />}{unit.hours}
            </span></span>
            <Picture src={unit.song.image} alt={unit.song.title} className="tm-unit-cover" />
            <span className="tm-unit-song">{unit.song.title}</span>
            <span className="muted tm-unit-line">{unit.song.artist}</span>
            {unit.genre && <span className="muted tm-unit-line">{unit.genre}</span>}
          </button>
        ))}
      </div>

      <div className="tm-board">
        <div className="tm-board-head">
          <strong className="tm-board-title">{board.title}</strong>
          <span className="muted tm-small">{board.note}</span>
        </div>
        <div className="tm-compare-bar">
          <span className="muted tm-small">{board.compare_title}</span>
          {compare && <button className="link-button tm-small tm-close" onClick={() => setCompare(null)}>{board.close}</button>}
        </div>
        <div className="tm-chips">
          {shown.filter((unit) => unit.key !== picked).map((unit) => (
            <button key={unit.key} aria-pressed={unit.key === compare}
                    className={`tm-chip${unit.key === compare ? " selected" : ""}`}
                    onClick={() => setCompare(unit.key === compare ? null : unit.key)}>
              {/* Two arrows facing each other: setting it beside the one picked */}
              <svg className="tm-chip-icon" viewBox="0 0 16 16" aria-hidden>
                <path d="M2 5h10M9 2l3 3-3 3M14 11H4M7 8l-3 3 3 3" />
              </svg>
              {unit.label}
            </button>
          ))}
        </div>
        {board.compare ? (
          <div className="tm-rise" key={data.compare}>
            <p className="tm-sentence">{board.compare.sentence}</p>
            <div className="tm-table">
              <div className="tm-table-row head">
                <span />
                <strong>{board.compare.head[0]}</strong>
                <span>{board.compare.head[1]}</span>
                <span>{board.compare.head[2]}</span>
              </div>
              {board.compare.rows.map((row) => (
                <div key={row.label} className="tm-table-row">
                  <span>{row.label}</span>
                  <strong>{row.a}</strong>
                  <span className="muted">{row.b}</span>
                  <span className={`tm-diff ${row.kind}`}>{row.diff}</span>
                </div>
              ))}
            </div>
          </div>
        ) : (
          <div className="figures tm-figures tm-rise" key={data.pick ?? ""}>
            {board.figures.map((figure) => (
              <div key={figure.label} className="figure">
                <span className="figure-value">{figure.text}</span>
                <span className="figure-label">{figure.label}</span>
              </div>
            ))}
          </div>
        )}

        <div className="segmented tm-tabs" role="tablist">
          {board.tabs.map((item) => (
            <button key={item.id} role="tab" aria-selected={tab === item.id}
                    className={tab === item.id ? "selected" : ""} onClick={() => setTab(item.id)}>
              {item.label}
            </button>
          ))}
        </div>
        <div className="tm-tab tm-fade" key={`${tab}|${data.pick}|${data.compare}`}>
        {(tab === "songs" || tab === "artists") && (
          <div className="tm-list">
            <BarList rows={board[tab].rows} empty={t("stats.empty")} round={tab === "artists"}
                     column={tab === "songs" ? "track_key" : "artist_key"} />
            {board[tab].drop && <p className="muted tm-small">{board[tab].drop}</p>}
          </div>
        )}
        {tab === "genres" && (board.genres.bars.length === 0 ? <p className="empty">{board.genres.empty}</p> : (
          <div className="tm-genres">
            {board.genres.bars.map((bar) => (
              <div key={bar.label} className="tm-genre-bar" title={bar.tooltip}>
                <span className="muted tm-small">{bar.label}</span>
                <span className="tm-genre-parts">
                  {bar.parts.map((part) => (
                    <span key={part.series} className="tm-genre-part"
                          style={{ flexGrow: part.share, background: `var(--series-${part.series})` } as CSSProperties} />
                  ))}
                </span>
              </div>
            ))}
            <div className="tm-legend">
              {board.genres.legend.map((entry) => (
                <span key={entry.name} className="tm-legend-item">
                  <span className="tm-swatch" style={{ background: `var(--series-${entry.series})` }} />
                  <span className="tm-legend-name">{entry.name}</span>
                  <strong>{entry.share}</strong>
                  {entry.delta !== undefined && <span className={`tm-diff ${entry.kind}`}>{entry.delta}</span>}
                </span>
              ))}
            </div>
            {board.genres.text && <p className="tm-sentence">{board.genres.text}</p>}
          </div>
        ))}
        {tab === "hours" && (
          <div className="tm-hours">
            <ColumnChart buckets={board.hours.buckets} empty={t("stats.empty")}
                         comparison={board.hours.previous && board.hours.legend
                           ? { previous: board.hours.previous, legend: board.hours.legend } : null} />
            <p className="tm-sentence">{board.hours.text}</p>
          </div>
        )}
        </div>
      </div>

      <div className="tm-matrix-part">
        <h3 className="column-title">{matrix.title}</h3>
        <p className="muted tm-small">{matrix.summary}</p>
        <div className="tm-matrix" style={{ "--tm-columns": matrix.heads.length } as CSSProperties}>
          <span /><span />
          {matrix.heads.map((head) => (
            <button key={head.key} onClick={() => choose(head.key)}
                    className={`tm-head${head.selected ? " selected" : ""}${head.compared ? " compared" : ""}`}>
              {head.label}
            </button>
          ))}
          {matrix.rows.map((row) => (
            <div key={row.key} className="tm-matrix-row clickable" onClick={() => open?.("artist_key", row.key)}>
              <Picture src={row.image} alt={row.name} round className="tm-matrix-photo" />
              <span className="tm-matrix-name">{row.name}</span>
              {row.cells.map((cell, index) => (
                <span key={index} title={cell.tooltip}
                      className={`tm-cell${matrix.heads[index].selected ? " selected" : ""}${matrix.heads[index].compared ? " compared" : ""}`}>
                  <span className={`tm-dot${cell.rank === null ? " away" : ""}`}
                        style={{ transform: `scale(${dotSize(cell.rank) / 18})` }} />
                </span>
              ))}
            </div>
          ))}
        </div>
        {matrix.text && <p className="tm-sentence">{matrix.text}</p>}
      </div>
    </Card>
  );
}
