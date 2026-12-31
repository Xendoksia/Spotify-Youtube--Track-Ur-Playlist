/** A month (or a year) in review, slide by slide (api/wrapped.py), as stories: each slide on a stage in its
 * picture's color, a bar per slide filling while it shows and turning to the next by itself. The parts of a slide
 * come in one after another, numbers count up and bars grow, and the old slide fades out before the next. The
 * stage itself does not move: a moving window-sized background stutters on the laptop's graphics. */

import { CSSProperties, MouseEvent, useContext, useEffect, useMemo, useRef, useState } from "react";
import { get, StoryLook } from "../api";
import ColumnChart, { Bucket } from "../components/ColumnChart";
import Icon, { IconName } from "../components/Icon";
import { useCountUp } from "../components/motion";
import Picture from "../components/Picture";
import { ShowPremiumContext, usePlan } from "../components/Premium";
import Sigil from "../components/Sigil";
import { crackleSamples, fireworksSamples, heartbeatSamples, rainSamples, springSamples, waveSamples, holdEffect, playEffect, stopEffect, typingSamples } from "../effects";
import { AppInfo, makeTexts, TextsContext, useTexts } from "../i18n";
import type { Mood } from "../mood";
import { Column, useOpenDetail } from "../navigation";
import { holdPreview, playPreview, preloadPreview, stopPreview } from "../preview";
import AnalogPartView, { AnalogPart, ANALOG_PARTS } from "./WrappedAnalog";
import AutumnPartView, { AutumnBackdrop, AutumnPart, AUTUMN_PARTS } from "./WrappedAutumn";
import EndPartView, { EndPart, END_PARTS, SkyBackdrop, SkyIntro, StageCurtain, TYPE_MS, TYPE_START_MS } from "./WrappedEnds";
import NewYearPartView, { NewYearBackdrop, NewYearFireworks, NewYearPart, NEWYEAR_PARTS, NY_BURSTS, NY_RISE_MS } from "./WrappedNewYear";
import SpringPartView, { SpringBackdrop, SpringPart, SPRING_PARTS } from "./WrappedSpring";
import SummerPartView, { SummerBackdrop, SummerPart, SUMMER_PARTS } from "./WrappedSummer";
import ScenePartView, { ScenePart, SCENE_PARTS } from "./WrappedScene";
import SkyPartView, { SkyPart, SKY_PARTS } from "./WrappedSky";

type Part =
  | { type: "big"; value: number; kind: "minutes" | "plays" | "new_tracks" | "new_artists" | "times" }
  | { type: "chip"; text: string; icon: IconName | "up" | "down" }
  | { type: "record"; src: string }
  | { type: "ring"; src: string; share: number; small?: boolean }
  | { type: "constellation"; items: { src: string; title: string; column: Column; key: string; date: string;
      bright: boolean }[] }
  | { type: "race"; title: string; start: string; end: string; top: Racer; runner: Racer }
  | { type: "idcard"; brand: string; period: string; photo: string; age_label: string; age: number;
      born_label: string; born: number; decade_label: string; decade: string; code: string; text: string;
      segments: { label: string; share: string; value: number; top: boolean }[] }
  | { type: "clock"; hours: number[]; peak: string; label: string }
  | { type: "calendar"; counts: number[]; columns: number; blank: number; headers: string[] }
  | { type: "podium"; round: boolean; rows: PodiumRow[] }
  | { type: "spotlight"; name: string; family: string; share: string; message: string;
      photos: { src: string; title: string; column: Column; key: string }[];
      others: { family: string; name: string; value: number; text: string }[] }
  | { type: "heading"; text: string }
  | { type: "story"; title: string; text: string }
  | { type: "text"; text: string; muted: boolean; gap: boolean }
  | { type: "image"; src: string; round: boolean }
  | { type: "columns"; buckets: Bucket[] }
  | { type: "months"; items: { name: string; hours: string; song: string; artist: string; picked: boolean }[] }
  | ScenePart
  | AnalogPart
  | SkyPart
  | NewYearPart
  | SpringPart
  | SummerPart
  | AutumnPart
  | EndPart
;

interface Racer {
  name: string;
  plays: number;
  /** Plays up to the end of each day of the month (each month of a year) */
  values: number[];
}

interface PodiumRow {
  key: string;
  column: Column;
  title: string;
  subtitle: string;
  value_text: string;
  image: string;
  plays: number;
  /** "Tie", a word under the name, how far behind the first */
  badge: string;
  note: string;
  gap: string;
}

interface Slide {
  caption: string;
  parts: Part[];
  mood?: Mood | null;
  /** The first slide on a stage behind a curtain (the classic and the stage theme) */
  curtain?: boolean;
  /** The sky theme's first slide: the clouds parting before the moon or the sun coming up */
  sky_intro?: string | null;
  /** The song whose 30 second preview plays while the slide shows */
  song?: { artist: string; title: string } | null;
  /** A season's sky behind the slide and how many flakes or petals fall on it (api/wrapped_newyear.py BACKDROPS) */
  backdrop?: string;
  snow?: number;
  /** The New Year's first slide: fireworks go up as its countdown ends, and its other parts wait this long for it */
  fireworks?: boolean;
  wait?: number;
  /** The credit of the artist photos on the slide, under its saved picture (api/credits.py) */
  credit?: string;
}

interface SummaryData {
  id: string;
  title: string;
  /** The month's look (music/wrapped.py THEMES) */
  theme: string;
  /** The sky theme's look this time (music/wrapped.py SKY_LOOKS), its night behind every slide */
  sky: string | null;
  /** The season whose look the summary has (music/wrapped.py SEASONS), its sky changing with the slides */
  season: string | null;
  slides: Slide[];
  mood: Mood | null;
}

/** How long a slide shows before the next comes by itself (as on the phone) */
const SLIDE_MS = 15000;

/** A deep violet when the month has no colored cover */
const DEFAULT_HUE = 285;

/** The slide's own picture's hue, else the month's turned a little further each slide so none look alike (as on
 * the phone, wrapped_stage.dart) */
function slideHue(data: SummaryData, index: number): number {
  return data.slides[index].mood?.hue ?? ((data.mood?.hue ?? DEFAULT_HUE) + index * 47) % 360;
}

// The old slide fades out, then the parts of the new one come in one after another (as the Tk window)
const FADE_OUT_MS = 180;
const REVEAL_DELAY_MS = 60;
const REVEAL_STEP_MS = 110;

/** How far into the slide showing it is, in ms: its story bar's fill, which holds with the slide */
function slideElapsed(): number {
  const fill = document.querySelector(".page.wrapped:not(.story) .story-fill:not(.done):not(.waiting)");
  const time = fill?.getAnimations()[0]?.currentTime;
  return typeof time === "number" ? time : 0;
}

/** True once the part's turn to appear came */
function useShown(delay: number): boolean {
  const [shown, setShown] = useState(false);
  useEffect(() => {
    const timer = window.setTimeout(() => setShown(true), delay);
    return () => window.clearTimeout(timer);
  }, [delay]);
  return shown;
}

function Big({ part, delay }: { part: Extract<Part, { type: "big" }>; delay: number }) {
  const { t, number } = useTexts();
  const shown = useCountUp(useShown(delay) ? part.value : 0);
  const value = Math.round(shown);
  const text = part.kind === "minutes" ? t("wrapped.minutes", { minutes: number(value) })
    : part.kind === "new_tracks" ? t("wrapped.new_tracks", { count: number(value) })
    : part.kind === "new_artists" ? t("wrapped.new_artists.big", { count: number(value) })
    : part.kind === "times" ? t("wrapped.times", { count: number(value) })
    : value === 1 ? t("stats.plays_one") : t("stats.plays", { count: number(value) });
  return <span className="wrapped-big">{text}</span>;
}

function Columns({ part, delay }: { part: Extract<Part, { type: "columns" }>; delay: number }) {
  const shown = useShown(delay);
  const buckets = shown ? part.buckets : part.buckets.map((bucket) => ({ ...bucket, value: 0.0001 }));
  return <div className="wrapped-wide"><ColumnChart buckets={buckets} empty="" /></div>;
}


/** The months of the year recording began side by side, each with its hours and its number one song, the last
 * one picked out (api/wrapped.py months_side_by_side) */
function Months({ part, delay }: { part: Extract<Part, { type: "months" }>; delay: number }) {
  const { t } = useTexts();
  return (
    <div className={`wrapped-months${part.items.length > 2 ? " many" : ""}`}>
      {part.items.map((item, index) => (
        <div key={item.name} className={`wrapped-month reveal${item.picked ? " picked" : ""}`}
             style={{ animationDelay: `${delay + index * 140}ms` }}>
          <span className="wrapped-month-name">{item.name}</span>
          <strong className="wrapped-month-hours">{item.hours}</strong>
          {item.song && <span className="wrapped-month-song">{t("wrapped.first.months.top", { song: item.song })}</span>}
          {item.artist && <span className="wrapped-month-artist">{item.artist}</span>}
        </div>
      ))}
    </div>
  );
}

/* The pictures that fill the slides. Only small parts move, and only by transform: the record turns, the rings
 * beat, the stars float. Bars, arcs and dots grow in once with CSS and then stand still */

function Chip({ part }: { part: Extract<Part, { type: "chip" }> }) {
  const glyph = part.icon === "up" ? "\u2197" : part.icon === "down" ? "\u2198" : null;
  return (
    <span className="wrapped-chip">
      {glyph ? <span className="wrapped-chip-arrow">{glyph}</span> : <Icon name={part.icon as IconName} />}
      {part.text}
    </span>
  );
}

function Record({ part }: { part: Extract<Part, { type: "record" }> }) {
  return (
    <div className="wrapped-record">
      <div className="record-slide">
        <div className="record-disc">
          <Picture src={part.src} alt="" round className="record-label" />
        </div>
        <div className="record-sheen" />
      </div>
      <Picture src={part.src} alt="" className="record-cover" />
    </div>
  );
}

function Ring({ part }: { part: Extract<Part, { type: "ring" }> }) {
  // The ring's length is its share of the circle: the stroke is dashed to that length and drawn in once
  const radius = 116;
  const length = 2 * Math.PI * radius;
  return (
    <div className={`wrapped-ring${part.small ? " small" : ""}`}>
      <span className="ring-beat" />
      <span className="ring-beat late" />
      <svg viewBox="0 0 250 250" className="ring-arc">
        <circle cx="125" cy="125" r={radius} className="ring-track" />
        <circle cx="125" cy="125" r={radius} className="ring-fill"
                style={{ strokeDasharray: `${length * Math.min(1, part.share)} ${length}`, "--ring-length": length } as CSSProperties} />
      </svg>
      <Picture src={part.src} alt="" round className="ring-photo" />
    </div>
  );
}

/** Where each star of the constellation sits, as shares of the box, in the order the artists were met: a path that
 * winds down the box, with room round each for the bright one's bigger bubble (as the phone's ConstellationBubbles) */
const STAR_SPOTS: [number, number][] = [
  [0.18, 0.17], [0.5, 0.12], [0.82, 0.21], [0.74, 0.52], [0.38, 0.5], [0.18, 0.8], [0.6, 0.83],
];

/** The faint dots of the sky behind */
const SKY_DOTS: [number, number, number][] = [
  [0.04, 0.04, 1.4], [0.94, 0.06, 1.2], [0.9, 0.36, 1.6], [0.03, 0.36, 1], [0.56, 0.3, 1.2], [0.97, 0.72, 1.4],
  [0.47, 0.97, 1.2], [0.06, 0.98, 1.6], [0.7, 0.66, 1], [0.32, 0.3, 1], [0.9, 0.97, 1], [0.26, 0.64, 1.1],
];

/** The new artists as stars joined in the order they were met, each with the day, the one behind the slide's
 * song bigger and bright */
function Constellation({ part, delay }: { part: Extract<Part, { type: "constellation" }>; delay: number }) {
  const open = useOpenDetail();
  const width = 440;
  const height = 420;
  const items = part.items.slice(0, STAR_SPOTS.length);
  const points = items.map((_, index) => `${STAR_SPOTS[index][0] * width},${STAR_SPOTS[index][1] * height}`).join(" ");
  return (
    <div className="wrapped-constellation" style={{ width, height }}>
      <svg width={width} height={height} aria-hidden="true">
        {SKY_DOTS.map(([x, y, r], index) => <circle key={index} cx={x * width} cy={y * height} r={r} className="sky-dot" />)}
        <polyline points={points} className="constellation-path" style={{ animationDelay: `${delay}ms` }} />
      </svg>
      {items.map((item, index) => {
        const size = item.bright ? 112 : 70;
        const [x, y] = STAR_SPOTS[index];
        return (
          <div key={item.key} className="star" style={{ left: x * width - size / 2, top: y * height - size / 2, width: size,
                                                       animationDelay: `${delay + index * 110}ms, ${-index * 700}ms` }}>
            <button className={`star-photo clickable${item.bright ? " bright" : ""}`} title={item.title}
                    style={{ width: size, height: size }} onClick={() => open?.(item.column, item.key)}>
              <Picture src={item.src} alt={item.title} round />
            </button>
            <span className="star-date">{item.date}</span>
          </div>
        );
      })}
    </div>
  );
}

/** The top artist's running total against the runner-up's over the month, the finish on the right */
function Race({ part, delay }: { part: Extract<Part, { type: "race" }>; delay: number }) {
  const width = 380;
  const height = 150;
  const most = Math.max(1, ...part.top.values, ...part.runner.values);
  const last = Math.max(1, part.top.values.length - 1);
  const finish = width - 12;
  const x = (index: number) => (index / last) * finish;
  const y = (value: number) => height - 4 - (value / most) * (height - 14);
  const line = (values: number[]) => values.map((value, index) => `${x(index).toFixed(1)},${y(value).toFixed(1)}`).join(" ");
  const style = { animationDelay: `${delay}ms` };
  const end = (values: number[]) => y(values[values.length - 1] ?? 0);
  return (
    <div className="wrapped-race">
      <span className="race-title">{part.title}</span>
      <svg viewBox={`0 0 ${width} ${height}`} width={width} height={height} role="img" aria-label={part.title}>
        <line x1={0} y1={height - 1} x2={width} y2={height - 1} className="race-floor" />
        <line x1={finish} y1={0} x2={finish} y2={height} className="race-finish" />
        <polyline points={line(part.runner.values)} pathLength={1} className="race-line runner" style={style} />
        <polyline points={line(part.top.values)} pathLength={1} className="race-line top" style={style} />
        <circle cx={finish} cy={end(part.runner.values)} r={5} className="race-end runner" />
        <circle cx={finish} cy={end(part.top.values)} r={6} className="race-end top" />
      </svg>
      <div className="race-axis"><span>{part.start}</span><span>{part.end}</span></div>
      <div className="race-legend">
        <span><span className="race-key top" />{part.top.name} {part.top.plays}</span>
        <span><span className="race-key runner" />{part.runner.name} {part.runner.plays}</span>
      </div>
    </div>
  );
}

/** The period's music age as an ID card, the oldest song's cover as its photo */
function IdCard({ part }: { part: Extract<Part, { type: "idcard" }> }) {
  return (
    <div className="wrapped-idcard-wrap">
      <div className="wrapped-idcard">
        <div className="idcard-head"><span className="idcard-brand">{part.brand}</span><span>{part.period}</span></div>
        <div className="idcard-body">
          <Picture src={part.photo} alt="" className="idcard-photo" />
          <div className="idcard-fields">
            <span className="idcard-field">
              <span className="idcard-label">{part.age_label}</span><span className="idcard-age">{part.age}</span>
            </span>
            <span className="idcard-field">
              <span className="idcard-label">{part.born_label}</span><span className="idcard-born">{part.born}</span>
            </span>
            <span className="idcard-field wide">
              <span className="idcard-label">{part.decade_label}</span><span className="idcard-decade">{part.decade}</span>
            </span>
          </div>
        </div>
        <div className="idcard-strip" role="img" aria-label={part.segments.map((s) => `${s.label} ${s.share}`).join(", ")}>
          {part.segments.map((segment, index) => (
            <span key={segment.label} className={`idcard-segment tone-${index % 4}${segment.top ? " top" : ""}`}
                  style={{ flexGrow: Math.max(segment.value, 0.01) }} />
          ))}
        </div>
        <div className="idcard-legend">
          {part.segments.map((segment) => (
            <span key={segment.label} className={segment.top ? "top" : ""}>{segment.label} {segment.share}</span>
          ))}
        </div>
        <span className="idcard-code">{part.code}</span>
      </div>
      <span className="wrapped-text">{part.text}</span>
    </div>
  );
}

function Clock({ part, delay }: { part: Extract<Part, { type: "clock" }>; delay: number }) {
  const most = Math.max(1, ...part.hours);
  const peak = part.hours.indexOf(Math.max(...part.hours));
  const inner = 62;
  const outer = 112;
  return (
    <div className="wrapped-clock">
      <svg viewBox="-140 -140 280 280">
        <circle r={inner - 7} className="clock-face" />
        {part.hours.map((count, hour) => {
          const angle = (hour / 24) * 360 + 7.5;
          const length = 4 + ((outer - inner - 4) * count) / most;
          return (
            <g key={hour} transform={`rotate(${angle})`}>
              <line y1={-inner} y2={-inner - length} className={hour === peak ? "clock-bar peak" : "clock-bar"}
                    style={{ animationDelay: `${delay + hour * 30}ms` }} />
            </g>
          );
        })}
        {[0, 6, 12, 18].map((hour) => {
          const angle = (hour / 24) * 2 * Math.PI;
          return (
            <text key={hour} x={Math.sin(angle) * (outer + 16)} y={-Math.cos(angle) * (outer + 16)}
                  className="clock-label">{String(hour).padStart(2, "0")}</text>
          );
        })}
      </svg>
      <div className="clock-center">
        <span className="clock-peak">{part.peak}</span>
        <span className="clock-caption">{part.label}</span>
      </div>
    </div>
  );
}

function Calendar({ part, delay }: { part: Extract<Part, { type: "calendar" }>; delay: number }) {
  const cell = 34;
  const most = Math.max(1, ...part.counts);
  const busiest = part.counts.indexOf(most);
  const rows = Math.ceil((part.blank + part.counts.length) / part.columns);
  return (
    <div className="wrapped-calendar">
      {part.headers.length > 0 && (
        <div className="calendar-headers" style={{ gridTemplateColumns: `repeat(${part.columns}, ${cell}px)` }}>
          {part.headers.map((header, index) => <span key={index}>{header}</span>)}
        </div>
      )}
      <svg width={cell * part.columns} height={cell * rows}>
        {part.counts.map((count, index) => {
          const place = part.blank + index;
          const cx = (place % part.columns + 0.5) * cell;
          const cy = (Math.floor(place / part.columns) + 0.5) * cell;
          const style = { animationDelay: `${delay + (index * 600) / part.counts.length}ms` };
          if (!count) return <circle key={index} cx={cx} cy={cy} r={2.5} className="calendar-dot empty" style={style} />;
          return (
            <g key={index} className="calendar-dot" style={style}>
              <circle cx={cx} cy={cy} r={4 + 10 * Math.sqrt(count / most)} opacity={0.35 + (0.6 * count) / most} />
              {index === busiest && <circle cx={cx} cy={cy} r={cell / 2 - 1} className="calendar-ring" />}
            </g>
          );
        })}
      </svg>
    </div>
  );
}

/** A crown drawn over the first place */
function Crown() {
  return (
    <svg className="podium-crown" viewBox="0 0 34 24" width="34" height="24" aria-hidden="true">
      <path d="M3 20 L5 6 L12 13 L17 3 L22 13 L29 6 L31 20 Z" />
    </svg>
  );
}

/** The top three on steps as high as their plays, the first in the middle with a crown, rising from the third; the
 * fourth and fifth come in below with a bar of their plays */
function Podium({ part, delay }: { part: Extract<Part, { type: "podium" }>; delay: number }) {
  const open = useOpenDetail();
  // Shown left to right: the second, the first, the third, each rising after the one on the next step down
  const order = [1, 0, 2].filter((rank) => rank < part.rows.length);
  const rises = [300, 150, 0];
  const most = Math.max(1, part.rows[0]?.plays ?? 1);
  return (
    <div className="wrapped-podium">
      <div className="podium-steps">
        {order.map((rank) => {
          const row = part.rows[rank];
          return (
            <button key={row.key} className={`podium-place clickable rank-${rank + 1}`}
                    onClick={() => open?.(row.column, row.key)}>
              <div className="podium-top" style={{ animationDelay: `${delay + rises[rank] + 350}ms` }}>
                {rank === 0 && <Crown />}
                <Picture src={row.image} alt={row.title} round={part.round} className="podium-picture" />
                <span className="podium-title">{row.title}</span>
                {row.subtitle && <span className="podium-subtitle">{row.subtitle}</span>}
                {row.badge && <span className="podium-badge">{row.badge}</span>}
                {row.note && <span className="podium-note">{row.note}</span>}
              </div>
              <div className="podium-step" style={{ animationDelay: `${delay + rises[rank]}ms`,
                                                     height: 56 + (row.plays / most) * 110 }}>
                <span className="podium-rank">{rank + 1}</span>
                <span className="podium-value">{row.value_text}</span>
                {row.gap && <span className="podium-gap">{row.gap}</span>}
              </div>
            </button>
          );
        })}
      </div>
      <div className="podium-floor" />
      {part.rows.slice(3).map((row, index) => (
        <button key={row.key} className="podium-row clickable" style={{ animationDelay: `${delay + 900 + index * 120}ms` }}
                onClick={() => open?.(row.column, row.key)}>
          <span className="podium-row-rank">{index + 4}</span>
          <Picture src={row.image} alt={row.title} round={part.round} className="podium-row-picture" />
          <span className="podium-row-text">
            <span className="podium-row-title">{row.title}</span>
            {(row.note || row.subtitle) && <span className="podium-subtitle">{row.note || row.subtitle}</span>}
            <span className="podium-row-bar"><span style={{ width: `${(row.plays / most) * 100}%` }} /></span>
          </span>
          {row.badge && <span className="podium-badge">{row.badge}</span>}
          <span className="podium-subtitle">{row.value_text}</span>
        </button>
      ))}
    </div>
  );
}

/** The biggest genre in the spotlight: its sigil round its top artist, its other artists, a word to its listener
 * and the next genres */
function Spotlight({ part, delay }: { part: Extract<Part, { type: "spotlight" }>; delay: number }) {
  const open = useOpenDetail();
  const later = (step: number) => ({ animationDelay: `${delay + step}ms` });
  const [top, ...rest] = part.photos;
  return (
    <div className="wrapped-spotlight">
      <div className="spotlight-sigil" style={later(0)}>
        <Sigil family={part.family} size={230}>
          {top && (
            <button className="clickable" title={top.title} onClick={() => open?.(top.column, top.key)}>
              <Picture src={top.src} alt={top.title} round />
            </button>
          )}
        </Sigil>
      </div>
      <span className="spotlight-name reveal" style={later(250)}>{part.name}</span>
      <span className="spotlight-share reveal" style={later(350)}>{part.share}</span>
      {rest.length > 0 && (
        <div className="spotlight-photos">
          {rest.map((photo, index) => (
            <button key={photo.key} className="spotlight-photo clickable" title={photo.title} style={later(500 + index * 120)}
                    onClick={() => open?.(photo.column, photo.key)}>
              <Picture src={photo.src} alt={photo.title} round />
            </button>
          ))}
        </div>
      )}
      <span className="spotlight-message reveal" style={later(850)}>{"\u201C"}{part.message}{"\u201D"}</span>
      {part.others.map((other, index) => (
        <div key={other.name} className="spotlight-other reveal" style={later(1100 + index * 150)}>
          <Sigil family={other.family} size={34} still />
          <span className="spotlight-other-body">
            <span className="spotlight-other-line"><span>{other.name}</span><span className="muted">{other.text}</span></span>
            <span className="spotlight-bar">
              <span style={{ width: `${Math.min(100, other.value)}%`, ...later(1200 + index * 150) }} />
            </span>
          </span>
        </div>
      ))}
    </div>
  );
}

function PartView({ part, order, wait = 0 }: { part: Part; order: number; wait?: number }) {
  // The parts after the first wait for it when it takes its time (the New Year's countdown)
  const delay = REVEAL_DELAY_MS + order * REVEAL_STEP_MS + (order > 1 ? wait : 0);
  const style = { animationDelay: `${delay}ms` };
  let content;
  switch (part.type) {
    case "big":
      content = <Big part={part} delay={delay} />;
      break;
    case "heading":
      content = <span className="wrapped-name">{part.text}</span>;
      break;
    case "story":
      if (!part.title) return null;
      content = (
        <div className="wrapped-story">
          <span className="wrapped-story-title">{part.title}</span>
          {part.text && <span className="wrapped-text">{part.text}</span>}
        </div>
      );
      break;
    case "text":
      content = <span className={part.muted ? "wrapped-text muted" : "wrapped-text"}>{part.text}</span>;
      break;
    case "image":
      content = <Picture src={part.src} alt="" round={part.round} className="wrapped-picture" />;
      break;
    case "columns":
      content = <Columns part={part} delay={delay} />;
      break;
    case "months":
      content = <Months part={part} delay={delay} />;
      break;
    case "chip":
      content = <Chip part={part} />;
      break;
    case "record":
      content = <Record part={part} />;
      break;
    case "ring":
      content = <Ring part={part} />;
      break;
    case "constellation":
      return <Constellation part={part} delay={delay} />;
    case "race":
      content = <Race part={part} delay={delay} />;
      break;
    case "idcard":
      content = <IdCard part={part} />;
      break;
    case "clock":
      content = <Clock part={part} delay={delay} />;
      break;
    case "calendar":
      content = <Calendar part={part} delay={delay} />;
      break;
    case "podium":
      return <Podium part={part} delay={delay} />;
    case "spotlight":
      return <Spotlight part={part} delay={delay} />;
    default:
      if (END_PARTS.has(part.type)) content = <EndPartView part={part as EndPart} />;
      else if (NEWYEAR_PARTS.has(part.type)) content = <NewYearPartView part={part as NewYearPart} />;
      else if (SPRING_PARTS.has(part.type)) content = <SpringPartView part={part as SpringPart} />;
      else if (SUMMER_PARTS.has(part.type)) content = <SummerPartView part={part as SummerPart} />;
      else if (AUTUMN_PARTS.has(part.type)) content = <AutumnPartView part={part as AutumnPart} />;
      else if (SKY_PARTS.has(part.type)) content = <SkyPartView part={part as SkyPart} />;
      else if (ANALOG_PARTS.has(part.type)) content = <AnalogPartView part={part as AnalogPart} />;
      else if (SCENE_PARTS.has(part.type)) content = <ScenePartView part={part as ScenePart} />;
      else return null;
  }
  return <div className={`reveal${"gap" in part && part.gap ? " gap" : ""}`} style={style}>{content}</div>;
}

/** A season's sky behind the slides, its own color and as much snow or petals falling as the slide has */
function SeasonBackdrop({ season, look, count = 0 }: { season: string; look?: string; count?: number }) {
  if (season === "spring") return <SpringBackdrop look={look ?? "morning"} petals={count} />;
  if (season === "summer") return <SummerBackdrop look={look ?? "sea"} glints={count} />;
  if (season === "autumn") return <AutumnBackdrop look={look ?? "amber"} leaves={count} />;
  return <NewYearBackdrop look={look ?? "night"} snow={count} />;
}

/** How long the stage's lights take to drift round once (as on the phone, wrapped_stage.dart) */
const DRIFT_MS = 26000;

/** The stage in one hue with its three soft lights drifting. The lights are drawn once and only moved, so the
 * graphics card shifts them without painting; their clock is shared, so a new stage fading in over the old one
 * has its lights where the old one's are */
function StageLayer({ hue, fade }: { hue: number; fade: boolean }) {
  const [delay] = useState(() => -(performance.now() % DRIFT_MS));
  const style = { "--stage-h": hue } as CSSProperties;
  const light = { animationDelay: `${delay}ms`, animationDuration: `${DRIFT_MS}ms` };
  return (
    <div className={fade ? "stage-layer fade" : "stage-layer"} style={style}>
      <span className="stage-light one" style={light} />
      <span className="stage-light two" style={light} />
      <span className="stage-light three" style={light} />
    </div>
  );
}

/** One slide alone as a story picture, in the hidden window that draws it (electron/main.ts storyPicture): the
 * stage still, the slide in its final state with nothing moving, the summary's name with the app's under it. It
 * says when its numbers have counted up and its pictures are in */
export function WrappedStory({ id, slide, mark }: { id: string; slide: number; mark: boolean }) {
  const [info, setInfo] = useState<AppInfo | null>(null);
  const [data, setData] = useState<SummaryData | null>(null);
  useEffect(() => {
    get<AppInfo>("/api/app").then((loaded) => {
      document.documentElement.lang = loaded.language;
      setInfo(loaded);
    }, () => window.tracker.storyReady());
    get<SummaryData>("/api/wrapped", { id }).then(setData, () => window.tracker.storyReady());
  }, [id]);
  useEffect(() => {
    if (!info || !data) return;
    // The parts come in and count up over about two seconds, then the pictures still loading are waited for
    const timer = window.setTimeout(async () => {
      await Promise.all(Array.from(document.images, (image) => image.complete ? null
        : new Promise((resolve) => { image.onload = image.onerror = resolve; })));
      requestAnimationFrame(() => requestAnimationFrame(() => window.tracker.storyReady()));
    }, 2400);
    return () => window.clearTimeout(timer);
  }, [info, data]);
  const texts = useMemo(() => (info ? makeTexts(info) : null), [info]);
  if (!texts || !data) return null;
  const shown = data.slides[Math.min(slide, data.slides.length - 1)];
  return (
    <TextsContext.Provider value={texts}>
      <div className={`page wrapped story${data.season ? ` season-${data.season}` : ""}`} style={{ "--stage-h": slideHue(data, slide) } as CSSProperties}>
        <div className="stage-back" aria-hidden="true">
          {data.season ? <SeasonBackdrop season={data.season} look={shown.backdrop} count={shown.snow} />
            : data.sky ? <SkyBackdrop look={data.sky} moon={slide !== 0} /> : <StageLayer hue={slideHue(data, slide)} fade={false} />}
        </div>
        {shown.curtain && <StageCurtain />}
        {shown.sky_intro && <SkyIntro look={shown.sky_intro} />}
        <div className="wrapped-stage">
          <div className="wrapped-slide">
            {shown.caption && (
              <div className="reveal wrapped-caption">
                {shown.caption.toLocaleUpperCase(document.documentElement.lang || undefined)}
              </div>
            )}
            {shown.parts.map((part, order) => <PartView key={order} part={part} order={order + 1} wait={shown.wait} />)}
          </div>
        </div>
        <footer className="story-footer">
          {shown.credit && <small className="story-credit">{shown.credit}</small>}
          <span>{data.title}</span>
          {mark && <strong>Songlog</strong>}
        </footer>
      </div>
    </TextsContext.Provider>
  );
}

export default function Wrapped({ id, active, onClose, onSeen }: {
  id: string; active: boolean; onClose: () => void; onSeen: () => void;
}) {
  const { t } = useTexts();
  const [data, setData] = useState<SummaryData | null>(null);
  const [index, setIndex] = useState(0);
  const [leaving, setLeaving] = useState(false);
  const [paused, setPaused] = useState(false);
  const [shareOpen, setShareOpen] = useState(false);
  const [sound, setSound] = useState(true);
  // "Saved" or "Copied" for a moment after sharing
  const [shared, setShared] = useState<string | null>(null);
  const sharing = useRef(false);
  // With Premium the pictures are twice as big, without Songlog's name, and every slide may be saved at once
  const limits = usePlan()?.limits;
  const look: StoryLook = { scale: limits?.wrapped_scale ?? 1, mark: limits?.wrapped_mark ?? true };
  const showPremium = useContext(ShowPremiumContext);
  // The slide shown before, whose stage stays under the new one while that fades in
  const [below, setBelow] = useState(0);
  const last = useRef(0);
  useEffect(() => {
    setBelow(last.current);
    last.current = index;
    // Once the new stage covers it, the old one goes, so only one set of lights keeps drifting
    const timer = window.setTimeout(() => setBelow(index), 800);
    return () => window.clearTimeout(timer);
  }, [index]);

  useEffect(() => {
    setData(null);
    setIndex(0);
    get<SummaryData>("/api/wrapped", { id }).then((result) => {
      setData(result);
      onSeen();
      // The slides' songs are loaded ahead, so each starts as its slide comes
      result.slides.forEach((slide) => slide.song && preloadPreview(slide.song.artist, slide.song.title));
    }, () => onClose());
  }, [id, onClose, onSeen]);

  // The song of the slide showing plays, and stops with the slide, the summary or the sound turned off; turned
  // back on it goes on from as far into the slide as it has come
  const song = data?.slides[index]?.song;
  useEffect(() => {
    if (song && sound && active) playPreview(song.artist, song.title, slideElapsed() / 1000);
    else stopPreview();
  }, [song?.artist, song?.title, sound, active]);
  useEffect(() => stopPreview, []);
  // Paused, the song waits too
  useEffect(() => holdPreview(paused || shareOpen), [paused, shareOpen]);

  // The analog theme's typewriter, the stage theme's pulse and the New Year's fireworks and fire have sounds of
  // their own (effects.ts), played with the sound on from as far into the slide as it has come
  const effect = useMemo(() => {
    const parts = data?.slides[index]?.parts ?? [];
    const typed = parts.find((part) => part.type === "typewriter");
    if (typed && typed.type === "typewriter") {
      return { samples: typingSamples(typed.lines.map((line) => line.text), TYPE_MS, TYPE_START_MS), loop: false };
    }
    if (parts.some((part) => part.type === "countdown")) {
      return { samples: fireworksSamples(NY_BURSTS.map((burst) => burst[3]), NY_RISE_MS), loop: false };
    }
    if (parts.some((part) => part.type === "fireplace")) return { samples: crackleSamples(), loop: true };
    if (parts.some((part) => part.type === "bloom")) return { samples: springSamples(400, 80, 1300), loop: false };
    // The sea under the summer's rising sun and at its tide
    if (parts.some((part) => part.type === "tide" || part.type === "sunrise")) return { samples: waveSamples(), loop: true };
    // The rain running down the autumn's window
    if (parts.some((part) => part.type === "window")) return { samples: rainSamples(), loop: true };
    return parts.some((part) => part.type === "pulse") ? { samples: heartbeatSamples(), loop: true } : null;
  }, [data, index]);
  useEffect(() => {
    if (effect && sound && active) playEffect(effect.samples, effect.loop, slideElapsed() / 1000);
    else stopEffect();
    return stopEffect;
  }, [effect, sound, active]);
  useEffect(() => holdEffect(paused || shareOpen), [paused, shareOpen]);

  const count = data?.slides.length ?? 0;
  const step = (direction: number) => {
    const next = index + direction;
    if (leaving || next < 0 || next >= count) return;
    setLeaving(true);
    window.setTimeout(() => {
      setIndex(next);
      setLeaving(false);
      // The new slide runs again, even when the one before was paused
      setPaused(false);
    }, FADE_OUT_MS);
  };

  // Left and right move between the slides, Esc closes the summary (not while a page opened from it is over it)
  useEffect(() => {
    if (!active) return;
    const onKey = (event: KeyboardEvent) => {
      if (event.key === "Escape") onClose();
      else if (event.key === "ArrowRight") step(1);
      else if (event.key === "ArrowLeft") step(-1);
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  });

  if (!data) return null;
  const slide = data.slides[index];
  // A click on the left third of the stage goes back and anywhere else on, as in stories; rows and buttons that
  // do something of their own are left to it
  const onStage = (event: MouseEvent<HTMLDivElement>) => {
    if ((event.target as HTMLElement).closest("button, a, .clickable")) return;
    const box = event.currentTarget.getBoundingClientRect();
    step(event.clientX - box.left < box.width / 3 ? -1 : 1);
  };
  // The slide showing as a story picture (drawn in a hidden window, WrappedStory), saved or copied; the slide
  // holds meanwhile
  const share = async (kind: "save" | "copy") => {
    setShareOpen(false);
    if (sharing.current) return;
    sharing.current = true;
    const wasPaused = paused;
    setPaused(true);
    try {
      const story = await window.tracker.story(data.id, index, look);
      if (kind === "copy") {
        // The picture's bytes from its data address (not fetched, which the page's rules may not allow)
        const bytes = Uint8Array.from(atob(story.split(",")[1]), (char) => char.charCodeAt(0));
        await navigator.clipboard.write([new ClipboardItem({ "image/png": new Blob([bytes], { type: "image/png" }) })]);
        setShared(t("wrapped.share.copied"));
      } else if (await window.tracker.saveImage(`songlog-${data.id}-${index + 1}.png`, t("wrapped.share.filetype"), story)) {
        setShared(t("wrapped.share.saved"));
      }
      window.setTimeout(() => setShared(null), 2000);
    } finally {
      sharing.current = false;
      setPaused(wasPaused);
    }
  };
  // Every slide in a folder, with how many are done showing meanwhile. Without Premium the summary holds and the
  // way to Premium opens
  const shareAll = async () => {
    setShareOpen(false);
    if (!limits?.wrapped_all) {
      setPaused(true);
      showPremium("wrapped");
      return;
    }
    if (sharing.current) return;
    sharing.current = true;
    const wasPaused = paused;
    setPaused(true);
    const count = data.slides.length;
    const stop = window.tracker.onStoryProgress((done) => setShared(t("wrapped.share.saving", { done, count })));
    try {
      const saved = await window.tracker.storyAll(data.id, count, look, `songlog-${data.id}`);
      setShared(saved ? t("wrapped.share.saved_all", { count: saved }) : null);
      window.setTimeout(() => setShared(null), 2500);
    } finally {
      stop();
      sharing.current = false;
      setPaused(wasPaused);
    }
  };
  // A page opened from the summary over it holds the slide too, and so does the share menu
  const holding = paused || !active || shareOpen;
  return (
    <div className={`page wrapped${data.season ? ` season-${data.season}` : ""}`} style={{ "--stage-h": slideHue(data, index) } as CSSProperties}>
      <div className="stage-back" aria-hidden="true">
        {data.season ? <SeasonBackdrop season={data.season} look={slide.backdrop} count={slide.snow} />
          : data.sky ? <SkyBackdrop look={data.sky} moon={index !== 0} /> : (
          <>
            {below !== index && below < count && <StageLayer key={`below${below}`} hue={slideHue(data, below)} fade={false} />}
            <StageLayer key={`stage${index}`} hue={slideHue(data, index)} fade={below !== index} />
          </>
        )}
      </div>
      <div className="story-bars">
        {data.slides.map((_, bar) => (
          <button key={bar} className="story-bar" aria-label={String(bar + 1)} onClick={() => step(bar - index)}>
            <span key={bar === index ? `fill${index}` : "fill"}
                  className={bar < index ? "story-fill done" : bar === index ? "story-fill" : "story-fill waiting"}
                  style={bar === index ? { animationDuration: `${SLIDE_MS}ms`, animationPlayState: holding ? "paused" : "running" } : undefined}
                  onAnimationEnd={() => step(1)} />
          </button>
        ))}
      </div>
      <header className="toolbar">
        <button className="icon-button" disabled={index === 0} onClick={() => step(-1)}><Icon name="back" /></button>
        <button className="icon-button" disabled={index >= count - 1} onClick={() => step(1)}><Icon name="forward" /></button>
        <h1 className="period-title">{data.title}</h1>
        <span className="spacer" />
        {shared && <span className="wrapped-shared">{shared}</span>}
        <div className="wrapped-share">
          <button className="icon-button" title={t("wrapped.share")} onClick={() => setShareOpen(!shareOpen)}>
            <Icon name="share" />
          </button>
          {shareOpen && (
            <div className="wrapped-share-menu">
              <button onClick={() => share("save")}><Icon name="download" />{t("wrapped.share.save")}</button>
              <button onClick={() => share("copy")}><Icon name="layers" />{t("wrapped.share.copy")}</button>
              <button onClick={shareAll}>
                <Icon name={limits?.wrapped_all ? "folder" : "lock"} />{t("wrapped.share.all")}
              </button>
            </div>
          )}
        </div>
        <button className="icon-button" title={t(sound ? "wrapped.sound_off" : "wrapped.sound_on")}
                onClick={() => setSound(!sound)}><Icon name={sound ? "volume" : "mute"} /></button>
        <button className="icon-button" title={t(paused ? "wrapped.play" : "wrapped.pause")}
                onClick={() => setPaused(!paused)}><Icon name={paused ? "play" : "pause"} /></button>
        <button className="icon-button" onClick={onClose}><Icon name="close" /></button>
      </header>
      {slide.curtain && <StageCurtain key={index} />}
      {slide.sky_intro && <SkyIntro key={index} look={slide.sky_intro} />}
      {slide.fireworks && <NewYearFireworks key={index} />}
      <div className={`wrapped-stage${leaving ? " leaving" : ""}`} onClick={onStage}>
        <div key={index} className="wrapped-slide">
          {slide.caption && (
            <div className="reveal wrapped-caption" style={{ animationDelay: `${REVEAL_DELAY_MS}ms` }}>
              {slide.caption.toLocaleUpperCase(document.documentElement.lang || undefined)}
            </div>
          )}
          {slide.parts.map((part, order) => <PartView key={order} part={part} order={order + 1} wait={slide.wait} />)}
        </div>
      </div>
    </div>
  );
}
