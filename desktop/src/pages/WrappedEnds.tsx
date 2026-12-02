/** The first and the last slides of the summary in each theme (api/wrapped_ends.py). The classic and the stage
 * theme open on a stage whose curtain draws back under a lit sign, and each theme closes on a card of its own: the
 * classic on a record's back sleeve, the stage on a backstage pass, the analog on a newspaper's front page and the
 * sky on a star chart. Drawn at the phone's size (wrapped_ends.dart) and scaled up, so both apps show one layout.
 * The record slides out of its sleeve, the pass swings on its lanyard, the paper spins in and the constellation is
 * drawn between the stars. */

import { CSSProperties, useEffect, useState } from "react";

import Picture from "../components/Picture";
import { useCountUp } from "../components/motion";
import { useTexts } from "../i18n";
import { Column, useOpenDetail } from "../navigation";

interface Row { name: string; plays: string; key: string }
interface SongRow extends Row { artist: string }

export type EndPart =
  | { type: "marquee"; sign: string; caption: string }
  | { type: "sleeve"; label: string; code: string; title: string[]; line: string; a_title: string; b_title: string;
      a: (SongRow & { code: string })[]; b: (Row & { code: string })[]; notes: { label: string; value: string }[] }
  | { type: "pass"; head: string; tour: string; badge: string; star_label: string;
      star: { name: string; key: string; image: string; plays: string }; lineup_label: string;
      lineup: (Row & { image: string })[]; setlist_label: string; setlist: SongRow[]; minutes_label: string;
      minutes: string; genre: string; line: string }
  | { type: "newspaper"; name: string; date: string; issue: string; price: string; headline: string; photo: string;
      key: string; caption: string; songs_title: string; artists_title: string; songs: Row[]; artists: Row[];
      number_title: string; number: string; weather_title: string; weather: string; weather_text: string;
      line: string }
  | { type: "starmap"; title: string; text: string; stars: { name: string; key: string; plays: string; size: number }[];
      dim: [number, number, number, number][]; songs_title: string; songs: SongRow[]; minutes_caption: string;
      minutes: number; genre_caption: string; genre: string };

export const END_PARTS = new Set(["marquee", "sleeve", "pass", "newspaper", "starmap"]);

/** Where the chart's bright stars shine, the first at the top, in its 340 px square (as the phone's) */
const CHART_STARS: [number, number][] = [[170, 90], [252, 158], [208, 252], [100, 222], [88, 128]];

const later = (ms: number): CSSProperties => ({ animationDelay: `${ms}ms` });

/** A barcode's bars, the same for the same text (as the phone's) */
function Barcode({ text, className }: { text: string; className: string }) {
  const bars = Array.from({ length: 26 }, (_, i) => 1 + ((text.charCodeAt(i % text.length) * (i + 7)) % 3));
  return <span className={className} aria-hidden="true">{bars.map((w, i) => <span key={i} style={{ width: w }} />)}</span>;
}

/** The stage behind the first slide: a spotlight on its boards, and the curtain drawing back from the middle */
export function StageCurtain() {
  return (
    <div className="stage-curtain" aria-hidden="true">
      <span className="curtain-beam" />
      <span className="curtain-floor" />
      <span className="curtain-panel left" />
      <span className="curtain-panel right" />
      <span className="curtain-valance" />
    </div>
  );
}

function rowButton(open: ReturnType<typeof useOpenDetail>, column: Column, key: string) {
  return { className: "clickable", onClick: () => open?.(column, key) };
}

function Sleeve({ part }: { part: Extract<EndPart, { type: "sleeve" }> }) {
  const open = useOpenDetail();
  const side = (title: string, rows: (Row & { code: string; artist?: string })[], column: Column, start: number) => (
    <div className="sleeve-side">
      <span className="sleeve-side-title">{title}</span>
      {rows.map((row, i) => (
        <button key={row.key} {...rowButton(open, column, row.key)} style={later(start + i * 90)}>
          <span className="sleeve-code">{row.code}</span>
          <span className="sleeve-name"><b>{row.name}</b>{row.artist ? `  ·  ${row.artist}` : ""}</span>
          <b>{row.plays}</b>
        </button>
      ))}
    </div>
  );
  return (
    <div className="scene end-sleeve">
      <span className="sleeve-disc" />
      <div className="sleeve-card">
        <span className="sleeve-ring" />
        <div className="sleeve-top"><span>{part.label}</span><span>{part.code} · STEREO</span></div>
        <div className="sleeve-title">{part.title.map((line, i) => <span key={i}>{line}</span>)}</div>
        <div className="sleeve-line">{part.line}</div>
        {side(part.a_title, part.a, "track_key", 700)}
        {side(part.b_title, part.b, "artist_key", 1200)}
        <div className="sleeve-foot">
          <span className="sleeve-notes">
            {part.notes.map((note) => <span key={note.label}><b>{note.label}</b> {note.value}</span>)}
          </span>
          <Barcode text={part.code} className="sleeve-barcode" />
        </div>
      </div>
    </div>
  );
}

function Pass({ part }: { part: Extract<EndPart, { type: "pass" }> }) {
  const open = useOpenDetail();
  return (
    <div className="scene end-pass">
      <span className="pass-ribbon"><span>SONGLOG</span></span>
      <span className="pass-clip" />
      <div className="pass-card">
        <span className="pass-slot" />
        <div className="pass-head">
          <span className="pass-titles"><span className="pass-kicker">{part.head}</span><span className="pass-tour">{part.tour}</span></span>
          <span className="pass-badge">{part.badge}</span>
        </div>
        <button className="pass-star clickable" onClick={() => open?.("artist_key", part.star.key)}>
          <Picture src={part.star.image} alt={part.star.name} />
          <span className="pass-star-text">
            <span className="pass-label accent">{part.star_label}</span>
            <span className="pass-star-name">{part.star.name}</span>
            <span>{part.star.plays}</span>
          </span>
        </button>
        {part.lineup.length > 0 && (
          <div className="pass-section">
            <span className="pass-label">{part.lineup_label}</span>
            {part.lineup.map((row) => (
              <button key={row.key} {...rowButton(open, "artist_key", row.key)}>
                <Picture src={row.image} alt="" />
                <span className="pass-name">{row.name}</span><b>{row.plays}</b>
              </button>
            ))}
          </div>
        )}
        <div className="pass-section setlist">
          <span className="pass-label">{part.setlist_label}</span>
          {part.setlist.map((row, i) => (
            <button key={row.key} {...rowButton(open, "track_key", row.key)}>
              <span className="pass-rank">{i + 1}</span>
              <span className="pass-name"><b>{row.name}</b> <span className="pass-faint">{row.artist}</span></span>
              <b>{row.plays}</b>
            </button>
          ))}
        </div>
        <div className="pass-foot">
          <span className="pass-time"><span className="pass-label">{part.minutes_label}</span><span className="pass-minutes">{part.minutes}</span></span>
          {part.genre && <span className="pass-stamp">{part.genre}</span>}
          <Barcode text={part.tour} className="pass-barcode" />
        </div>
        <span className="pass-holo" />
      </div>
      <span className="pass-line">{part.line}</span>
    </div>
  );
}

function Newspaper({ part }: { part: Extract<EndPart, { type: "newspaper" }> }) {
  const open = useOpenDetail();
  const column = (title: string, rows: Row[], target: Column) => (
    <div className="news-column">
      <span className="news-column-title">{title}</span>
      {rows.map((row, i) => (
        <button key={row.key} {...rowButton(open, target, row.key)}>
          <b>{i + 1}.</b> {row.name} <span className="news-faint">{row.plays}</span>
        </button>
      ))}
    </div>
  );
  return (
    <div className="scene end-news">
      <div className="news-paper">
        <div className="news-dateline"><span>{part.date}</span><span>{part.issue}</span>{part.price && <span>{part.price}</span>}</div>
        <div className="news-name">{part.name}</div>
        <div className="news-rule" />
        <div className="news-headline">{part.headline}</div>
        <button className="news-photo clickable" onClick={() => open?.("artist_key", part.key)}>
          <Picture src={part.photo} alt="" />
        </button>
        <div className="news-caption">{part.caption}</div>
        <div className="news-columns">
          {column(part.songs_title, part.songs, "track_key")}
          {column(part.artists_title, part.artists, "artist_key")}
        </div>
        <div className="news-box">
          <span><span className="news-box-title">{part.number_title}</span><span className="news-number">{part.number}</span></span>
          {part.weather && (
            <span className="news-weather">
              <span className="news-box-title">{part.weather_title}</span>
              <b>{part.weather}</b>
              <span>{part.weather_text}</span>
            </span>
          )}
        </div>
        <div className="news-line">{part.line}</div>
      </div>
    </div>
  );
}

function StarMap({ part }: { part: Extract<EndPart, { type: "starmap" }> }) {
  const open = useOpenDetail();
  const { number } = useTexts();
  // The minutes count up once the chart is in
  const [counting, setCounting] = useState(false);
  useEffect(() => {
    const timer = window.setTimeout(() => setCounting(true), 900);
    return () => window.clearTimeout(timer);
  }, []);
  const minutes = useCountUp(counting ? part.minutes : 0);
  const stars = part.stars.slice(0, CHART_STARS.length);
  const points = stars.map((_, i) => CHART_STARS[i]);
  const path = points.length > 1 ? `M${points.map(([x, y]) => `${x} ${y}`).join(" L")}${points.length > 2 ? " Z" : ""}` : "";
  return (
    <div className="scene end-stars">
      <span className="stars-title">{part.title}</span>
      <span className="stars-text">{part.text}</span>
      <svg className="stars-chart" viewBox="0 0 340 340" role="img" aria-label={part.title}>
        <circle cx="170" cy="170" r="160" className="chart-sky" />
        {[40, 80, 120, 160].map((r) => <circle key={r} cx="170" cy="170" r={r} className="chart-ring" />)}
        {Array.from({ length: 12 }, (_, i) => {
          const a = (i * 30 * Math.PI) / 180;
          return <line key={i} x1="170" y1="170" x2={170 + 160 * Math.cos(a)} y2={170 + 160 * Math.sin(a)} className="chart-spoke" />;
        })}
        {Array.from({ length: 60 }, (_, i) => {
          const a = (i * 6 * Math.PI) / 180;
          const inner = i % 5 ? 152 : 146;
          return <line key={i} x1={170 + 160 * Math.cos(a)} y1={170 + 160 * Math.sin(a)}
                       x2={170 + inner * Math.cos(a)} y2={170 + inner * Math.sin(a)} className="chart-tick" />;
        })}
        {part.dim.map(([x, y, r, o], i) => (
          <circle key={i} cx={x} cy={y} r={r} className="chart-dim" style={{ opacity: o, animationDelay: `${200 + (i % 20) * 40}ms` }} />
        ))}
        {path && <path d={path} pathLength={1} className="chart-line" />}
        {stars.map((star, i) => {
          const [x, y] = CHART_STARS[i];
          return (
            <g key={star.key} className="chart-star clickable" onClick={() => open?.("artist_key", star.key)} style={later(400 + i * 180)}>
              <circle cx={x} cy={y} r={star.size * 2.6} className="chart-glow" />
              <circle cx={x} cy={y} r={star.size} className="chart-bright" />
              <text x={x} y={y + star.size + 14} className="chart-name">{star.name}</text>
              <text x={x} y={y + star.size + 27} className="chart-plays">{star.plays}</text>
            </g>
          );
        })}
      </svg>
      <div className="stars-songs">
        <span className="stars-label">{part.songs_title}</span>
        {part.songs.map((row) => (
          <button key={row.key} {...rowButton(open, "track_key", row.key)}>
            <svg className="stars-mark" width="12" height="12" viewBox="0 0 12 12" aria-hidden="true"><path d="M6 0Q7 5 12 6Q7 7 6 12Q5 7 0 6Q5 5 6 0Z" /></svg>
            <span className="stars-name"><b>{row.name}</b> <span className="stars-faint">{row.artist}</span></span>
            <b>{row.plays}</b>
          </button>
        ))}
      </div>
      <div className="stars-foot">
        <span><span className="stars-small">{part.minutes_caption}</span><span className="stars-big">{number(minutes)}</span></span>
        {part.genre && <span className="right"><span className="stars-small">{part.genre_caption}</span><span className="stars-genre">{part.genre}</span></span>}
      </div>
    </div>
  );
}

export default function EndPartView({ part }: { part: EndPart }) {
  switch (part.type) {
    case "marquee":
      return (
        <div className="scene end-marquee">
          <div className="marquee-sign">
            <span className="marquee-bulbs">{Array.from({ length: 14 }, (_, i) => <span key={i} style={later(i * 90)} />)}</span>
            <span className="marquee-text">{part.sign}</span>
            <span className="marquee-bulbs">{Array.from({ length: 14 }, (_, i) => <span key={i} style={later((13 - i) * 90)} />)}</span>
          </div>
          <span className="marquee-caption">{part.caption}</span>
        </div>
      );
    case "sleeve":
      return <Sleeve part={part} />;
    case "pass":
      return <Pass part={part} />;
    case "newspaper":
      return <Newspaper part={part} />;
    case "starmap":
      return <StarMap part={part} />;
  }
}
