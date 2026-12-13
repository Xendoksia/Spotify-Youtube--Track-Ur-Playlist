import { curveStyle, Mood } from "../mood";
import { Column, useOpenDetail } from "../navigation";
import Change, { RankChange } from "./Change";
import Picture from "./Picture";
import { usePageLayout } from "../layouts";
import { HifiLadder } from "../layouts/hifi";
import { TitleStrip } from "../layouts/jukebox";
import { Highlighter, seedOf } from "../layouts/fanzin";
import { Flaps } from "../layouts/pano";
import { roman, ROMAN_RANKS } from "../layouts/fantazi";

export interface BarRow {
  key: string;
  rank?: number;
  title: string;
  subtitle: string;
  value: number;
  value_text: string;
  detail: string;
  change?: RankChange | null;
  image?: string;
  /** The page a row opens when it names its own (a track not heard yet has null and opens nothing) */
  column?: Column | null;
  /** The two colors of its cover or photo, which its bar takes, else the charts' green */
  colors?: Mood | null;
}

/** Rows with a bar as long as their value, optionally ranked and with a picture; bars grow to new values, each
 * in the two colors of its picture when the row has them.
 * A click on a row opens its page: column names the kind of all rows, or each row names its own. */
export default function BarList({ rows, empty, round = false, column }: {
  rows: BarRow[]; empty: string; round?: boolean; column?: Column;
}) {
  const open = useOpenDetail();
  const layout = usePageLayout();
  if (!rows.length) return <p className="empty">{empty}</p>;
  const most = Math.max(...rows.map((row) => row.value), 1);
  const ranked = rows.some((row) => row.rank !== undefined);
  // The Jukebox layout's rows are title strips beside a chrome key with the rank, without pictures
  const jukebox = layout === "jukebox";
  const pictures = !jukebox && rows.some((row) => row.image);
  const changes = rows.some((row) => row.change !== undefined);
  // The Cassette layout lists running times under the plays, which need more room than the plays alone
  const columns = [ranked && (jukebox || layout === "fantazi" ? "36px" : "24px"), pictures && (layout === "plak" ? "58px" : "40px"), "1fr", layout === "kaset" ? "auto" : "44px", changes && "46px"]
    .filter(Boolean).join(" ");
  return (
    <ol className={`bar-list${pictures ? "" : " compact"}${round ? " round" : ""}`}>
      {rows.map((row) => {
        const target = row.column === undefined ? column : row.column;
        const clickable = Boolean(open && target);
        return (
          <li key={row.key} className={`bar-row${clickable ? " clickable" : ""}`}
              style={{ gridTemplateColumns: columns, ...curveStyle(row.colors) }}
              title={`${row.title}\n${row.subtitle}\n${row.detail}${row.change ? `\n${row.change.long}` : ""}`}
              onClick={clickable ? () => open!(target!, row.key) : undefined}>
            {ranked && (
              <span className="rank">
                {layout === "pano" && row.rank !== undefined ? <Flaps text={String(row.rank).padStart(2, "0")} />
                  : (layout === "hifi" || layout === "uzay") && row.rank !== undefined ? String(row.rank).padStart(2, "0")
                  // The High fantasy layout's ranks in Roman numerals while they stay short
                  : layout === "fantazi" && row.rank !== undefined && row.rank <= ROMAN_RANKS ? roman(row.rank) : row.rank}
              </span>
            )}
            {pictures && (layout === "plak"
              // The Record Shop layout's covers in a crate, the record's edge showing behind them
              ? <span className="pd-rec"><Picture src={row.image ?? ""} alt={row.title} round={round} className="bar-picture" /></span>
              : <Picture src={row.image ?? ""} alt={row.title} round={round} className="bar-picture" />)}
            {jukebox ? <TitleStrip title={row.title} subtitle={row.subtitle} share={row.value / most} /> : <div className="bar-body">
              {layout === "fanzin" ? (
                // The Zine layout's bar is a highlighter stroke behind the name
                <Highlighter seed={seedOf(row.key)} share={row.value / most}>
                  <div className="bar-text">
                    <span className="bar-title">{row.title}</span>
                    <span className="bar-subtitle">{row.subtitle}</span>
                  </div>
                </Highlighter>
              ) : (
                <div className="bar-text">
                  <span className="bar-title">{row.title}</span>
                  <span className="bar-subtitle">{row.subtitle}</span>
                </div>
              )}
              {layout === "fanzin" ? null : layout === "hifi" ? (
                // The Hi-Fi layout's bar is a ladder of LEDs
                <HifiLadder share={row.value / most} label={row.value_text} />
              ) : (
                <div className="bar-track">
                  <div className={`bar-fill${row.colors ? " colored" : ""}`} style={{ width: `${(row.value * 100) / most}%` }} />
                </div>
              )}
            </div>}
            <span className="bar-value">
              {layout === "pano" ? <Flaps text={row.value_text} /> : row.value_text}
              {/* The row's listening time, the last part of its detail, shown by a layout that lists running times */}
              <span className="bar-time">{runningTime(row.detail)}</span>
            </span>
            {changes && <span className="bar-change"><Change change={row.change ?? null} /></span>}
            {/* The Board layout's lamp line under a row, as long as its plays */}
            {layout === "pano" && <span className="pn-lampbar" style={{ width: `${((row.value * 100) / most).toFixed(1)}%` }} />}
          </li>
        );
      })}
    </ol>
  );
}

/** A row's listening time: the last part of its detail's first line ("12 plays · 41 min"), none without one. The
 * lines after it say other things, such as when a discovery was first played. */
export function runningTime(detail: string): string {
  const parts = detail.split("\n")[0].split("·");
  return parts.length > 1 ? parts[parts.length - 1].trim() : "";
}
