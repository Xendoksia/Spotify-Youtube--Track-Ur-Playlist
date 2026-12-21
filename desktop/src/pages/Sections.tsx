/** The overview's cards below the charts (api/sections.py): discoveries or forgotten tracks, diversity,
 * genres over time, the streak, this time last year, milestones, genres and the album collage. */

import { useRef, useState } from "react";
import BarList, { BarRow } from "../components/BarList";
import Card from "../components/Card";
import { FamilyWeb, GenreRing, RingSlice } from "../components/GenreWheel";
import Icon from "../components/Icon";
import Picture from "../components/Picture";
import Sigil from "../components/Sigil";
import { Column, useOpenDetail } from "../navigation";
import GenreRibbons from "../components/GenreRibbons";
import { Series, StackedColumn } from "../components/StackedColumns";
import { CardSkeleton } from "../components/Skeleton";
import { useTexts } from "../i18n";
import { curveStyle, Mood } from "../mood";
import { shareElement } from "./Collages";

interface YearAgoRow {
  key: string; title: string; subtitle: string; image: string;
  status: "top" | "still" | "gone"; status_text: string;
}

type ComebackKind = "songs" | "artists";

/** A song or artist come back to (api/sections.py comeback_part): the plays before the break, its length and the
 * plays since */
interface ComebackRow {
  key: string; title: string; subtitle: string; column: Column; image: string; colors: Mood | null;
  before: string; before_dots: number; gap: string; after: string; after_dots: number;
}

interface ComebackPart { story: string; rows: ComebackRow[]; more: string }

export interface SectionsData {
  discoveries: {
    title: string; summary: string; empty: string; tracks_title: string; artists_title: string;
    tracks: BarRow[]; artists: BarRow[];
  } | null;
  forgotten: {
    title: string; summary: string; empty: string; tracks: BarRow[];
    comebacks: {
      title: string; summary: string; empty: string; shown: number;
      kinds: { id: ComebackKind; label: string }[];
      songs: ComebackPart; artists: ComebackPart;
    };
  } | null;
  diversity: {
    title: string; top_title: string; verdict: string;
    values: { label: string; value: number; text: string }[]; artists: BarRow[];
  };
  streak: {
    title: string; value: string; unit: string; longest: string;
    hint: string; record: boolean;
    genre: {
      family: string; headline: string; level_up: string | null; say: string | null;
      road: { labels: string[]; place: number; next: number }; next: string;
    } | null;
    stars: { label: string; column: Column; key: string; title: string; plays: string; image: string; round: boolean }[];
  };
  year_ago: {
    title: string; summary: string; tracks_title: string; artists_title: string;
    tracks: YearAgoRow[]; artists: YearAgoRow[];
  } | null;
  milestones: {
    title: string; summary: string; empty: string;
    items: { date: string; text: string; kind: string; column: Column | null; key: string | null }[];
  };
  collage: {
    title: string; summary: string; empty: string; columns: number; available: boolean;
    albums: { key: string; title: string; artist: string; detail: string; image: string }[];
  };
}

export interface GenresData {
  genres: {
    title: string; summary: string; empty: string; waiting: number; rows: BarRow[];
    /** The biggest genres and the rest as a ring, and the genre families as a web (api/sections.py) */
    ring: RingSlice[]; families: FamilyWeb | null;
  };
  shift: {
    title: string; summary: string; empty: string;
    legend: { series: Series; text: string }[]; columns: StackedColumn[];
  };
  /** When the period's songs first came out (api/sections.py music_age) */
  age: {
    available: boolean; title: string; summary: string; empty: string; median: number | null; age?: number;
    median_caption?: string; sentence?: string; songs_title?: string;
    columns: { label: string; share: string; height: number; top: boolean }[];
    songs: { decade: string; key: string; name: string; artist: string; year: number; plays: string; top: boolean }[];
  };
}

/** Over all time: the tracks forgotten lately, and beside them the songs and artists come back to after a break */
function Forgotten({ data }: { data: NonNullable<SectionsData["forgotten"]> }) {
  const comebacks = data.comebacks;
  const [tab, setTab] = useState<"forgot" | "back">(
    comebacks.songs.rows.length || comebacks.artists.rows.length ? "back" : "forgot");
  const [kind, setKind] = useState<ComebackKind>("songs");
  const [all, setAll] = useState(false);
  const open = useOpenDetail();
  const back = tab === "back";
  const part = comebacks[kind];
  const rows = all ? part.rows : part.rows.slice(0, comebacks.shown);
  return (
    <Card icon="history" title={back ? comebacks.title : data.title} className="forgotten-card">
      <div className="segmented comeback-tabs" role="tablist">
        <button role="tab" aria-selected={!back} className={back ? "" : "selected"} onClick={() => setTab("forgot")}>
          {data.title}
        </button>
        <button role="tab" aria-selected={back} className={back ? "selected" : ""} onClick={() => setTab("back")}>
          {comebacks.title}
        </button>
      </div>
      <p className="card-summary">{back ? comebacks.summary : data.summary}</p>
      {!back ? <BarList rows={data.tracks} empty={data.empty} column="track_key" /> : (
        <div className="comebacks tm-rise">
          <div className="comeback-head">
            <p className="comeback-story">{part.story}</p>
            <div className="segmented comeback-kinds">
              {comebacks.kinds.map((item) => (
                <button key={item.id} className={kind === item.id ? "selected" : ""} aria-pressed={kind === item.id}
                        onClick={() => { setKind(item.id); setAll(false); }}>
                  {item.label}
                </button>
              ))}
            </div>
          </div>
          {rows.length === 0 ? <p className="empty">{comebacks.empty}</p> : (
            <ol className="comeback-list">
              {rows.map((row) => (
                <li key={row.key} className="comeback-row clickable" style={curveStyle(row.colors)}
                    onClick={() => open?.(row.column, row.key)}>
                  <Picture src={row.image} alt={row.title} round={row.column === "artist_key"} className="comeback-picture" />
                  <span className="comeback-body">
                    <span className="comeback-top">
                      <strong className="comeback-title">{row.title}</strong>
                      <strong className="comeback-after">{row.after}</strong>
                    </span>
                    <span className="muted comeback-sub">{row.subtitle}</span>
                    <span className="comeback-strip" role="img"
                          aria-label={`${row.before} · ${row.gap} · ${row.after}`}>
                      <span className="muted comeback-count">{row.before}</span>
                      {Array.from({ length: row.before_dots }, (_, index) => <span key={index} className="comeback-dot faint" />)}
                      <span className="comeback-dash" />
                      <span className="muted comeback-gap">{row.gap}</span>
                      <span className="comeback-dash" />
                      {Array.from({ length: row.after_dots }, (_, index) => <span key={index} className="comeback-dot" />)}
                    </span>
                  </span>
                </li>
              ))}
            </ol>
          )}
          {!all && part.rows.length > comebacks.shown && (
            <button className="list-more" onClick={() => setAll(true)}>{part.more}<Icon name="forward" /></button>
          )}
        </div>
      )}
    </Card>
  );
}

export function Discoveries({ data }: { data: SectionsData }) {
  if (data.forgotten) return <Forgotten data={data.forgotten} />;
  const discoveries = data.discoveries!;
  return (
    <Card icon="star" title={discoveries.title} summary={discoveries.summary}>
      {(discoveries.tracks.length > 0 || discoveries.artists.length > 0) && (
        <div className="pair inner">
          <div>
            <h3 className="column-title">{discoveries.tracks_title}</h3>
            <BarList rows={discoveries.tracks} empty={discoveries.empty} column="track_key" />
          </div>
          <div>
            <h3 className="column-title">{discoveries.artists_title}</h3>
            <BarList rows={discoveries.artists} empty={discoveries.empty} round column="artist_key" />
          </div>
        </div>
      )}
    </Card>
  );
}

export function Diversity({ data }: { data: SectionsData["diversity"] }) {
  return (
    <Card icon="layers" title={data.title}>
      {data.values.length > 0 && (
        <div className="figures">
          {data.values.map((value) => (
            <div key={value.label} className="figure">
              <span className="figure-label">{value.label}</span>
              <span className="figure-value">{value.text}</span>
            </div>
          ))}
        </div>
      )}
      {data.verdict && <p className="verdict">{data.verdict}</p>}
      {data.artists.length > 0 && (
        <>
          <h3 className="column-title">{data.top_title}</h3>
          <BarList rows={data.artists} empty="" round column="artist_key" />
        </>
      )}
    </Card>
  );
}

export function GenreShift({ data }: { data: GenresData["shift"] | null }) {
  if (!data) return <CardSkeleton />;
  return (
    <Card icon="area" title={data.title} summary={data.summary} className="genre-shift">
      <GenreRibbons columns={data.columns} legend={data.legend} empty={data.empty} />
    </Card>
  );
}

/** The run as a road between the step behind it, the next one and the one after, with a flame that slides to
 * the day the run is on (the next step is where the card says something more) */
function StreakRoad({ road }: { road: { labels: string[]; place: number; next: number } }) {
  // Every title is a stop, evenly apart, and the flame sits as far as the run has come between two
  const last = road.labels.length - 1;
  const reached = (road.place / last) * 100;
  return (
    <div className="road-line">
      <span className="road-fill" style={{ width: `${reached}%` }} />
      <span className="road-flame" style={{ left: `${reached}%` }}>{"\u{1F525}"}</span>
      {road.labels.map((label, index) => (
        <span key={index} className={`road-stop${index < road.next ? " passed" : index === road.next ? " next" : ""}`}
              style={{ left: `${(index / last) * 100}%` }}>
          <span className="road-dot" />
          <span className="road-label">{label}</span>
        </span>
      ))}
    </div>
  );
}

/** The days in a row with a play, the longest run and the road to the next step; a word of its own only on a
 * step or a new record (api/sections.py streak_card) */
export function Streak({ data }: { data: SectionsData["streak"] }) {
  const open = useOpenDetail();
  return (
    <Card icon="calendar" title={data.title} summary={data.longest}>
      <div className="streak">
        <div className="streak-count">
          <span className="streak-value">{data.value}</span>
          <span className="streak-unit">{data.unit}</span>
        </div>
      </div>
      <p className={`streak-hint${data.record ? " record" : ""}`}>{data.hint}</p>
      {data.genre && (
        <div className={`streak-level${data.genre.level_up ? " special" : ""}`}>
          <div className="streak-level-head">
            <span className="streak-sigil"><Sigil family={data.genre.family} size={60} /></span>
            <span className="streak-level-text">
              <strong className="streak-title">{data.genre.headline}</strong>
              {data.genre.level_up && <strong className="streak-special">{data.genre.level_up}</strong>}
              {data.genre.say && <span className="streak-say">{data.genre.say}</span>}
            </span>
          </div>
          <div className="streak-road">
            <StreakRoad road={data.genre.road} />
            <p className="muted road-text">{data.genre.next}</p>
          </div>
        </div>
      )}
      {data.stars.length > 0 && (
        <div className="streak-stars">
          {data.stars.map((star) => (
            <button key={star.column} className="streak-star clickable" onClick={() => open?.(star.column, star.key)}>
              <Picture src={star.image} alt={star.title} round={star.round} className="streak-picture" />
              <span className="streak-star-text">
                <span className="muted">{star.label}</span>
                <strong>{star.title}</strong>
              </span>
              <span className="muted">{star.plays}</span>
            </button>
          ))}
        </div>
      )}
    </Card>
  );
}

function YearAgoList({ rows, column }: { rows: YearAgoRow[]; column: Column }) {
  const open = useOpenDetail();
  const round = column === "artist_key";
  return (
    <div className="year-ago-list">
      {rows.map((row) => (
        <button key={row.key} className="streak-star clickable" onClick={() => open?.(column, row.key)}>
          <Picture src={row.image} alt={row.title} round={round} className="streak-picture" />
          <span className="streak-star-text">
            <strong>{row.title}</strong>
            {row.subtitle && <span className="muted">{row.subtitle}</span>}
          </span>
          <span className={`year-ago-status ${row.status}`}>{row.status_text}</span>
        </button>
      ))}
    </div>
  );
}

/** The tracks and artists played most in the same month a year earlier, each with where it stands this month, only
 * once there were plays then (api/sections.py year_ago) */
export function YearAgo({ data }: { data: SectionsData["year_ago"] }) {
  if (!data) return null;
  return (
    <Card icon="history" title={data.title} summary={data.summary}>
      <div className="pair inner">
        <div>
          <h3 className="column-title">{data.tracks_title}</h3>
          <YearAgoList rows={data.tracks} column="track_key" />
        </div>
        <div>
          <h3 className="column-title">{data.artists_title}</h3>
          <YearAgoList rows={data.artists} column="artist_key" />
        </div>
      </div>
    </Card>
  );
}

export function Milestones({ data }: { data: SectionsData["milestones"] }) {
  const open = useOpenDetail();
  return (
    <Card icon="flag" title={data.title} summary={data.summary}>
      {data.items.length === 0 ? <p className="empty">{data.empty}</p> : (
        // A timeline across the card, the oldest on the left, each one's words over and under the line in turn
        <ol className="milestone-line" style={{ gridTemplateColumns: `repeat(${data.items.length}, 1fr)` }}>
          {[...data.items].reverse().map((item, index) => (
            <li key={index} className={`milestone${index % 2 ? " under" : ""}${item.column ? " clickable" : ""}`}
                onClick={item.column && open ? () => open(item.column!, item.key!) : undefined}>
              <span className="milestone-words">
                <span className="milestone-date">{item.date}</span>
                <span className="milestone-text">{item.text}</span>
              </span>
              <span className="milestone-dot" />
            </li>
          ))}
        </ol>
      )}
    </Card>
  );
}

export function Genres({ data }: { data: GenresData["genres"] | null }) {
  if (!data) return <CardSkeleton />;
  return (
    <Card icon="tag" title={data.title} summary={data.summary} className="genres">
      {data.ring.length === 0 || !data.families ? (
        <p className="empty">{data.empty}</p>
      ) : (
        <div className="genre-wheel">
          <GenreRing slices={data.ring} />
          <FamilyWeb data={data.families} />
        </div>
      )}
    </Card>
  );
}

export function MusicAge({ data }: { data: GenresData["age"] | null }) {
  const open = useOpenDetail();
  if (!data) return <CardSkeleton />;
  if (!data.available) return null;
  return (
    <Card icon="calendar" title={data.title} summary={data.summary} className="music-age">
      {data.median === null ? (
        <p className="empty">{data.empty}</p>
      ) : (
        <div className="age-body">
          <div className="age-main">
            <div className="age-head">
              <div className="age-median">
                <span className="age-year">{data.age}</span>
                <span className="muted">{data.median_caption}</span>
              </div>
              <p>{data.sentence}</p>
            </div>
            <div className="age-columns" style={{ gridTemplateColumns: `repeat(${data.columns.length}, minmax(0, 1fr))` }}>
              {data.columns.map((column) => (
                <div key={column.label} className={`age-column${column.top ? " top" : ""}`}>
                  <span className="age-share">{column.share}</span>
                  <span className="age-bar" style={{ height: `${Math.max(column.height * 100, 2)}%` }} />
                  <span className="age-label">{column.label}</span>
                </div>
              ))}
            </div>
          </div>
          <div className="age-songs">
            <span className="age-songs-title">{data.songs_title}</span>
            {data.songs.map((song) => (
              <button key={song.decade} className={`age-song clickable${song.top ? " top" : ""}`}
                      onClick={() => open?.("track_key", song.key)}>
                <span className="age-song-decade">{song.decade}</span>
                <span className="age-song-name">{song.name} <span className="muted">· {song.artist}, {song.year}</span></span>
                <span className="muted">{song.plays}</span>
              </button>
            ))}
          </div>
        </div>
      )}
    </Card>
  );
}

/** The period's covers in a grid, and the way to the collages page's other layouts (with Premium, else a lock that
 * leads to Premium) */
export function Collage({ data, onMore, locked, periodTitle }: {
  data: SectionsData["collage"]; onMore?: () => void; locked?: boolean; periodTitle?: string;
}) {
  const { t } = useTexts();
  const open = useOpenDetail();
  // The grid as a picture with the mark under it, with or without Premium
  const grid = useRef<HTMLDivElement>(null);
  const [shared, setShared] = useState<string | null>(null);
  const share = async (kind: "save" | "copy") => {
    if (!grid.current) return;
    const message = await shareElement(grid.current, kind, "songlog-collage.png", t,
                                       `${data.title}${periodTitle ? ` · ${periodTitle}` : ""}`);
    if (!message) return;
    setShared(message);
    window.setTimeout(() => setShared(null), 2000);
  };
  const actions = data.albums.length > 0 && (
    <>
      {shared && <span className="muted card-shared">{shared}</span>}
      <button className="icon-button" title={t("wrapped.share.save")} onClick={() => share("save")}><Icon name="download" /></button>
      <button className="icon-button" title={t("wrapped.share.copy")} onClick={() => share("copy")}><Icon name="layers" /></button>
    </>
  );
  if (!data.available) return null;
  return (
    <Card icon="disc" title={data.title} summary={data.summary} actions={actions}>
      {data.albums.length === 0 ? (
        <p className="empty">{data.empty}</p>
      ) : (
        <div className="collage" ref={grid} style={{ gridTemplateColumns: `repeat(${data.columns}, minmax(0, 1fr))` }}>
          {data.albums.map((album) => (
            <div key={album.key} className="collage-cell clickable" title={`${album.title}\n${album.artist}\n${album.detail}`}
                 onClick={() => open?.("album", album.key)}>
              <Picture src={album.image} alt={album.title} className="collage-picture" />
            </div>
          ))}
        </div>
      )}
      {onMore && data.albums.length > 0 && (
        <button className="list-more" onClick={onMore}>
          {locked && <Icon name="lock" />}{t("collage.more")}<Icon name="forward" />
        </button>
      )}
    </Card>
  );
}
