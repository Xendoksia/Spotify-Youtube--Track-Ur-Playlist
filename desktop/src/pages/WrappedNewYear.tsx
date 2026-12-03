/** The summary's New Year theme (api/wrapped_newyear.py), the year's summary on New Year's Day: a winter midnight
 * in gold, berry red and pine with snow falling. A countdown opens it and fireworks go up as it ends, the song of
 * the year plays in a music box, the artist gets a greeting card, the top songs wait behind an advent calendar's
 * doors, the top artists light up on a string of lights, the new artists fall as snowflakes, the hours burn in a
 * fireplace, the music age comes as a postcard, the genres fill a cookie jar and fireworks close the year. Drawn at
 * the phone's size (wrapped_newyear.dart) and scaled up, so both apps show one layout. Only small parts move, by
 * transform and opacity. */

import { CSSProperties, useEffect, useState } from "react";
import Picture from "../components/Picture";
import { useCountUp } from "../components/motion";
import { useTexts } from "../i18n";
import { useOpenDetail } from "../navigation";

interface Row { name: string; plays: string; key: string }

export type NewYearPart =
  | { type: "countdown"; value: number; kind: "minutes" | "plays" }
  | { type: "musicbox"; cover: string; pins: number; label: string }
  | { type: "greeting"; photo: string; dear: string; body: string; foot: string }
  | { type: "advent"; rows: { n: number; title: string; plays: string; cover: string }[] }
  | { type: "lights"; bulbs: { name: string; plays: string; photo: string; glow: number }[] }
  | { type: "snowflakes"; small: number; flakes: { name: string; gold: boolean }[]; foot: string }
  | { type: "fireplace"; hours: number[]; peak: number }
  | { type: "postcard"; hello: string; bars: { label: string; share: string; value: number; top: boolean }[];
      year: number; stamp: string; age_label: string; age: number }
  | { type: "cookies"; layers: { name: string; share: string; value: number }[] }
  | { type: "finale"; year: string; text: string; artists_title: string; songs_title: string; artists: Row[];
      songs: Row[]; minutes_caption: string; minutes: string; genre_caption: string; genre: string; line: string };

export const NEWYEAR_PARTS = new Set(["countdown", "musicbox", "greeting", "advent", "lights", "snowflakes",
  "fireplace", "postcard", "cookies", "finale"]);

/** The theme's colors, as the phone's */
export const NY_GOLD = "oklch(0.86 0.13 85)";
export const NY_RED = "oklch(0.58 0.2 25)";
export const NY_GREEN = "oklch(0.5 0.12 155)";
const NY_COLORS = [NY_GOLD, NY_RED, "oklch(0.75 0.14 200)", NY_GREEN, "oklch(0.8 0.14 330)"];

const later = (ms: number): CSSProperties => ({ animationDelay: `${ms}ms` });

/** Numbers from 0 to 1, the same for the same seed (as the phone's seasonRandom) */
export function seasonRandom(seed: number): () => number {
  let state = seed;
  const draw = () => (state = (state * 48271) % 2147483647) / 2147483647;
  for (let i = 0; i < 3; i++) draw();
  return draw;
}

/** The flakes falling over a slide: where across, how big and bright, how far they drift and how long they take
 * to fall, the same on the phone (newYearSnow) */
export function newYearSnow(count: number, seed: number) {
  const draw = seasonRandom(seed);
  return Array.from({ length: count }, () => ({
    x: draw(), size: [2, 2, 3, 3, 4, 5][Math.floor(draw() * 6)], o: 0.35 + draw() * 0.55, dx: draw() * 80 - 40,
    seconds: 7 + draw() * 7, start: draw(),
  }));
}

/** The night, the pine forest and the berry red the slides stand on (api/wrapped_newyear.py BACKDROPS) */
const NY_LOOKS = ["night", "pine", "berry"];
const SNOW = newYearSnow(40, 1);

/** The New Year's sky behind every slide: the slide's own color fading in over the one before, and as much snow
 * falling as the slide has */
export function NewYearBackdrop({ look, snow }: { look: string; snow: number }) {
  return (
    <div className="ny-backdrop" aria-hidden="true">
      {NY_LOOKS.map((name) => <span key={name} className={`ny-sky ny-${name}${name === look ? " on" : ""}`} />)}
      <span className="ny-snow">
        {SNOW.map((flake, i) => (
          <span key={i} className={i < snow ? "" : "off"}
                style={{ left: `${flake.x * 100}%`, width: flake.size, height: flake.size, opacity: flake.o, "--dx": `${flake.dx}px`,
                         animationDuration: `${flake.seconds}s`, animationDelay: `${-flake.start * flake.seconds}s` } as CSSProperties} />
        ))}
      </span>
    </div>
  );
}

/** The fireworks going up when the countdown ends: where each bursts as shares of the window, its color, when it is
 * launched (ms after the slide came) and how big it is, the same on the phone (newYearBursts) */
export const NY_BURSTS: [number, number, number, number, number][] = [
  [0.5, 0.2, 0, 3000, 1], [0.2, 0.3, 1, 3200, 0.8], [0.8, 0.26, 2, 3350, 0.85], [0.34, 0.12, 3, 3700, 0.7],
  [0.68, 0.38, 4, 3900, 0.75], [0.12, 0.16, 0, 4300, 0.65], [0.88, 0.12, 1, 4500, 0.7], [0.5, 0.34, 2, 4900, 0.6],
];
/** How long a rocket rises, the sparks of a burst and how long they glow */
export const NY_RISE_MS = 600;
export const NY_SPARKS = 22;
export const NY_SPARK_MS = 1500;

/** The intro's fireworks over the whole window, once: rockets go up from below and burst into sparks that fall
 * as they fade */
export function NewYearFireworks() {
  return (
    <div className="ny-fireworks" aria-hidden="true">
      {NY_BURSTS.map(([x, y, color, launch, size], i) => (
        <span key={i} className="ny-burst" style={{ left: `${x * 100}%`, top: `${y * 100}%`, color: NY_COLORS[color],
                                                    "--rise": `${(1 - y) * 100}vh` } as CSSProperties}>
          <span className="ny-rocket" style={later(launch)} />
          <span className="ny-flash" style={later(launch + NY_RISE_MS)} />
          {Array.from({ length: NY_SPARKS }, (_, k) => {
            const angle = (k / NY_SPARKS) * 2 * Math.PI + i;
            const reach = size * (0.85 + 0.15 * ((k * 7) % 3));
            return <span key={k} className="ny-spark"
                         style={{ "--dx": (Math.cos(angle) * reach).toFixed(3), "--dy": (Math.sin(angle) * reach).toFixed(3),
                                  ...later(launch + NY_RISE_MS) } as CSSProperties} />;
          })}
        </span>
      ))}
    </div>
  );
}

/** The intro's big number after a countdown from ten: the digits run down, go, sparks burst and the number comes
 * up counting. The story picture shows the number */
function Countdown({ part }: { part: Extract<NewYearPart, { type: "countdown" }> }) {
  const { t, number } = useTexts();
  const [counting, setCounting] = useState(() => !!document.querySelector(".page.wrapped.story"));
  useEffect(() => {
    const timer = window.setTimeout(() => setCounting(true), 3200);
    return () => window.clearTimeout(timer);
  }, []);
  const value = Math.round(useCountUp(counting ? part.value : 0));
  const text = part.kind === "minutes" ? t("wrapped.minutes", { minutes: number(value) })
    : value === 1 ? t("stats.plays_one") : t("stats.plays", { count: number(value) });
  return (
    <div className="ny-countdown">
      <span className="ny-digits-window">
        <span className="ny-digits">{Array.from({ length: 11 }, (_, i) => <span key={i}>{10 - i}</span>)}</span>
      </span>
      <span className="ny-rays">
        {Array.from({ length: 16 }, (_, i) => (
          <span key={i} style={{ "--turn": `${i * 22.5}deg`, background: `linear-gradient(${["#fff", NY_GOLD, NY_RED, "oklch(0.75 0.14 200)"][i % 4]}, transparent)` } as CSSProperties} />
        ))}
      </span>
      <span className="wrapped-big ny-number">{text}</span>
    </div>
  );
}

/** Where the music box's pins sit on its cylinder, 180 by 34, scattered the same way on the phone
 * (musicboxPinSpots) */
export function musicboxPinSpots(count: number): [number, number][] {
  const draw = seasonRandom(46);
  return Array.from({ length: count }, () => [8 + draw() * 164, 5 + draw() * 23]);
}

/** The comb's teeth under the cylinder, the same on the phone: where each stands across the box's window */
export const COMB_TEETH = Array.from({ length: 22 }, (_, k) => 20 + k * 8.2);

const NOTE = "M8 4 L18 1 V20 a4 4 0 1 1 -2 -3.4 V7 L10 9 V23 a4 4 0 1 1 -2 -3.4Z";

function MusicBox({ part }: { part: Extract<NewYearPart, { type: "musicbox" }> }) {
  const pins = musicboxPinSpots(part.pins);
  return (
    <div className="scene ny-musicbox">
      <div className="ny-lid"><Picture src={part.cover} alt="" className="ny-lid-cover" /></div>
      <div className="ny-box">
        <div className="ny-window">
          <div className="ny-cylinder">
            {/* Two rounds of pins side by side, so the cylinder turns on without a seam */}
            <div className="ny-pins">
              {[0, 180].map((shift) => pins.map(([x, y], i) => <span key={`${shift}-${i}`} style={{ left: x + shift, top: y }} />))}
            </div>
          </div>
          <svg className="ny-comb" viewBox="0 0 260 70" width="260" height="70" aria-hidden="true">
            {COMB_TEETH.map((x) => <rect key={x} x={x} y="38" width="4" height="18" rx="1" />)}
            <rect className="ny-comb-plate" x="14" y="54" width="192" height="10" rx="2" />
          </svg>
          <svg className="ny-gear" viewBox="-17 -17 34 34" width="34" height="34" aria-hidden="true">
            {Array.from({ length: 10 }, (_, k) => <rect key={k} x="-2.5" y="-16" width="5" height="6" transform={`rotate(${k * 36})`} />)}
            <circle r="11" />
            <circle className="ny-gear-hole" r="3" />
          </svg>
        </div>
        <span className="ny-box-label">{part.label}</span>
      </div>
      <svg className="ny-key" viewBox="0 0 34 40" width="34" height="40" aria-hidden="true">
        <rect x="0" y="17" width="12" height="6" />
        <ellipse cx="22" cy="10" rx="8" ry="9" />
        <ellipse cx="22" cy="30" rx="8" ry="9" />
        <rect x="10" y="15" width="14" height="10" rx="3" />
      </svg>
      {[0, 1, 2].map((i) => (
        <svg key={i} className="ny-note" viewBox="0 0 20 28" width="20" height="28" style={{ left: 150 + i * 30, animationDelay: `${1200 + i * 700}ms` }} aria-hidden="true">
          <path d={NOTE} />
        </svg>
      ))}
    </div>
  );
}

function Greeting({ part }: { part: Extract<NewYearPart, { type: "greeting" }> }) {
  return (
    <div className="scene ny-greeting">
      <div className="ny-card-inside">
        <Picture src={part.photo} alt="" round className="ny-card-photo" />
        <span className="hand ny-card-dear">{part.dear}</span>
        <span className="hand ny-card-body">{part.body}</span>
        <span className="ny-card-foot">{part.foot}</span>
      </div>
      <div className="ny-card-cover">
        <svg viewBox="0 0 100 100" width="120" height="120" aria-hidden="true">
          <Snowflake color={NY_GOLD} />
        </svg>
      </div>
    </div>
  );
}

/** A snowflake's six arms in a 100 square */
function Snowflake({ color, width = 5 }: { color: string; width?: number }) {
  return (
    <g stroke={color} strokeWidth={width} strokeLinecap="round" fill="none">
      {[0, 60, 120, 180, 240, 300].map((a) => (
        <g key={a} transform={`rotate(${a} 50 50)`}>
          <line x1="50" y1="50" x2="50" y2="8" /><line x1="50" y1="24" x2="40" y2="14" /><line x1="50" y1="24" x2="60" y2="14" />
        </g>
      ))}
    </g>
  );
}

function Advent({ part }: { part: Extract<NewYearPart, { type: "advent" }> }) {
  const n = part.rows.length;
  return (
    <div className="scene ny-advent">
      {part.rows.map((row, i) => (
        <div key={row.n} className={`ny-door-frame${i === 0 ? " big" : ""}`}>
          <div className="ny-door-inside">
            <Picture src={row.cover} alt="" className="ny-door-cover" />
            <span className="ny-door-label"><span>{row.title}</span><b>{row.plays}</b></span>
          </div>
          <div className="ny-door" style={later(400 + (n - 1 - i) * 450)}>{row.n}</div>
        </div>
      ))}
    </div>
  );
}

/** Where a bulb hangs on the string of lights, by its place among n, in the box 358 wide: the string sags in the
 * middle (as the phone's lightSpot) */
export function lightSpot(i: number, n: number): [number, number] {
  const x = n > 1 ? 34 + (i * 290) / (n - 1) : 179;
  return [x, 225 - 85 * ((x - 179) / 145) ** 2];
}

/** The string itself, from the box's left edge through every bulb's socket to its right edge */
export function lightWire(n: number): string {
  const points: [number, number][] = [[-16, 110], ...Array.from({ length: n }, (_, i) => lightSpot(i, n)), [374, 110]];
  return points.slice(1).reduce((path, [x, y], i) => {
    const [px, py] = points[i];
    return `${path} Q${((px + x) / 2).toFixed(1)} ${(Math.max(py, y) + 45).toFixed(1)} ${x.toFixed(1)} ${y.toFixed(1)}`;
  }, `M${points[0][0]} ${points[0][1]}`);
}

function Lights({ part }: { part: Extract<NewYearPart, { type: "lights" }> }) {
  const n = part.bulbs.length;
  return (
    <div className="scene ny-lights">
      <svg className="ny-wire" viewBox="-16 0 390 260" width="390" height="260" aria-hidden="true">
        <path d={lightWire(n)} />
      </svg>
      {part.bulbs.map((bulb, i) => {
        const [x, y] = lightSpot(i, n);
        const color = NY_COLORS[i % NY_COLORS.length];
        const glow = 10 + 30 * bulb.glow;
        return (
          <span key={bulb.name} className="ny-bulb" style={{ left: x - 42, top: y, ...later(600 + i * 300) }}>
            <span className="ny-socket" />
            <span className="ny-glass" style={{ boxShadow: `0 0 0 3px ${color}, 0 0 ${glow}px ${glow / 4}px ${color}` }}>
              <Picture src={bulb.photo} alt="" />
            </span>
            <span className="ny-bulb-name">{bulb.name}</span>
            <span className="ny-bulb-plays" style={{ color }}>{bulb.plays}</span>
          </span>
        );
      })}
    </div>
  );
}

/** Where the named snowflakes settle in the box 358 wide, in the order the artists were met (as the phone's) */
export const FLAKE_SPOTS: [number, number][] = [[20, 51], [220, 34], [130, 128], [0, 213], [230, 204], [110, 289], [125, 392]];

function Snowflakes({ part }: { part: Extract<NewYearPart, { type: "snowflakes" }> }) {
  const small = newYearSnow(part.small, 113);
  return (
    <div className="scene ny-flakes">
      <span className="ny-flakes-small">
        {small.map((flake, i) => (
          <svg key={i} viewBox="0 0 100 100" width={8 + 2 * flake.size} height={8 + 2 * flake.size}
               style={{ left: flake.x * 340, opacity: Math.min(0.9, flake.o + 0.05), animationDuration: `${flake.seconds - 1}s`,
                        animationDelay: `${-flake.start * (flake.seconds - 1)}s` }} aria-hidden="true">
            <Snowflake color="#fff" width={6} />
          </svg>
        ))}
      </span>
      {part.flakes.map((flake, i) => {
        const [x, y] = FLAKE_SPOTS[i];
        return (
          <span key={flake.name} className={`ny-flake${flake.gold ? " gold" : ""}`} style={{ left: x, top: y, ...later(400 + i * 300) }}>
            <svg viewBox="0 0 100 100" width="44" height="44" aria-hidden="true"><Snowflake color={flake.gold ? NY_GOLD : "#fff"} /></svg>
            <span>{flake.name}</span>
          </span>
        );
      })}
      {part.foot && <span className="ny-flakes-foot">{part.foot}</span>}
    </div>
  );
}

function Fireplace({ part }: { part: Extract<NewYearPart, { type: "fireplace" }> }) {
  const most = Math.max(1, ...part.hours);
  return (
    <div className="scene ny-fireplace">
      <div className="ny-hearth">
        <span className="ny-mantel" />
        <div className="ny-opening">
          <div className="ny-flames">
            {part.hours.map((plays, h) => (
              <span key={h} className={`ny-flame${plays > most * 0.4 ? " high" : ""}`}
                    style={{ height: Math.max(6, (160 * plays) / most), animationDuration: `${700 + (h % 5) * 150}ms, 800ms`,
                             animationDelay: `${h * 50}ms, ${h * 60}ms` }} />
            ))}
          </div>
          <span className="ny-log" />
          <span className="ny-glow" />
        </div>
      </div>
      <div className="ny-fire-scale"><span>00</span><span>06</span><span>12</span><span>18</span><span>23</span></div>
    </div>
  );
}

function Postcard({ part }: { part: Extract<NewYearPart, { type: "postcard" }> }) {
  return (
    <div className="scene ny-postcard">
      <div className="ny-post">
        <div className="ny-post-left">
          <span className="hand ny-post-hello">{part.hello}</span>
          {part.bars.map((bar, i) => (
            <span key={bar.label} className="ny-post-row">
              <span className="ny-post-label">{bar.label}</span>
              <span className={`ny-post-bar${bar.top ? " top" : ""}`} style={{ width: 4 + bar.value * 60, ...later(800 + i * 150) }} />
              <b>{bar.share}</b>
            </span>
          ))}
        </div>
        <div className="ny-post-right">
          <span className="ny-stamp"><b>{part.year}</b><span>{part.stamp}</span></span>
          <svg className="ny-postmark" viewBox="0 0 120 70" width="120" height="70" aria-hidden="true">
            <circle cx="45" cy="35" r="30" />
            <text x="45" y="32" className="small">{part.age_label}</text>
            <text x="45" y="48" className="big">{part.age}</text>
            <path d="M80 20 q10 -6 20 0 t20 0 M80 35 q10 -6 20 0 t20 0 M80 50 q10 -6 20 0 t20 0" />
          </svg>
        </div>
      </div>
    </div>
  );
}

/** The cookies' shapes in a 40 square, one for each genre (as the phone's): a star, a little man, a tree and a
 * round one, and their colors */
export const COOKIE_SHAPES = [
  "M20 0 L26 14 L40 14 L29 23 L33 38 L20 29 L7 38 L11 23 L0 14 L14 14Z",
  "M20 2 a9 9 0 1 1 0 18 a9 9 0 1 1 0 -18 M8 22 h24 v16 h-24Z",
  "M20 0 L36 38 H4Z",
  "M20 0 C34 0 40 14 40 22 C40 32 30 40 20 40 C10 40 0 32 0 22 C0 14 6 0 20 0Z",
];
/** How many rows of cookies each genre's layer has, as its share of eight, one at least and eight in all at most
 * (as the phone's cookieRows): full rows, so none is cut at the top */
export function cookieRows(values: number[]): number[] {
  const rows = values.map((value) => Math.max(1, Math.round(value * 7)));
  while (rows.reduce((a, b) => a + b, 0) > 8) rows[rows.indexOf(Math.max(...rows))]--;
  return rows;
}

export const COOKIE_COLORS = ["oklch(0.72 0.11 70)", "oklch(0.62 0.12 45)", "oklch(0.78 0.08 85)", "oklch(0.55 0.1 40)"];

function Cookies({ part }: { part: Extract<NewYearPart, { type: "cookies" }> }) {
  const n = part.layers.length;
  const rows = cookieRows(part.layers.map((layer) => layer.value));
  return (
    <div className="scene ny-cookies">
      <div className="ny-jar">
        <span className="ny-jar-lid" />
        <div className="ny-jar-glass">
          {/* The first genre at the bottom, falling in first */}
          {part.layers.map((layer, i) => {
            // Seven to a row, 26 high and 2 apart
            return (
              <div key={layer.name} className="ny-layer" style={{ height: rows[i] * 28, order: n - i, ...later(300 + i * 350) }}>
                {Array.from({ length: rows[i] * 7 }, (_, k) => (
                  <svg key={k} viewBox="0 0 40 40" width="26" height="26" style={{ rotate: `${((k * 37) % 60) - 30}deg` }} aria-hidden="true">
                    <path d={COOKIE_SHAPES[i]} fill={COOKIE_COLORS[i]} />
                  </svg>
                ))}
              </div>
            );
          })}
        </div>
      </div>
      <div className="ny-cookie-legend">
        {part.layers.map((layer, i) => (
          <span key={layer.name}>
            <svg viewBox="0 0 40 40" width="18" height="18" aria-hidden="true"><path d={COOKIE_SHAPES[i]} fill={COOKIE_COLORS[i]} /></svg>
            {layer.name}<b>{layer.share}</b>
          </span>
        ))}
      </div>
    </div>
  );
}

/** The close's bursts going on and on behind the new year: where in the box 358 wide, their color and when they
 * start (as the phone's) */
export const FINALE_BURSTS: [number, number, number, number][] = [
  [44, 50, 0, 0], [304, 30, 1, 600], [184, 0, 2, 1200], [314, 220, 3, 900], [24, 260, 4, 300],
];

function Finale({ part }: { part: Extract<NewYearPart, { type: "finale" }> }) {
  const open = useOpenDetail();
  const column = (title: string, rows: Row[], target: "artist_key" | "track_key") => (
    <div className="ny-finale-column">
      <span className="ny-finale-title">{title}</span>
      {rows.map((row, i) => (
        <button key={row.key} className="clickable" onClick={() => open?.(target, row.key)}>
          <b>{i + 1}</b><span>{row.name}</span><b>{row.plays}</b>
        </button>
      ))}
    </div>
  );
  return (
    <div className="scene ny-finale">
      <span className="ny-finale-bursts" aria-hidden="true">
        {FINALE_BURSTS.map(([x, y, color, delay], i) => (
          <span key={i} style={{ left: x, top: y, color: NY_COLORS[color] }}>
            {Array.from({ length: 15 }, (_, k) => <span key={k} style={{ rotate: `${k * 24}deg`, animationDelay: `${delay + (k % 3) * 50}ms` }} />)}
          </span>
        ))}
      </span>
      <span className="ny-year">{part.year.split("").map((digit, i) => <span key={i} style={later(500 + i * 250)}>{digit}</span>)}</span>
      <span className="ny-finale-text">{part.text}</span>
      <div className="ny-finale-card">
        {column(part.artists_title, part.artists, "artist_key")}
        {column(part.songs_title, part.songs, "track_key")}
      </div>
      <div className="ny-finale-foot">
        <span><span>{part.minutes_caption}</span><b className="big">{part.minutes}</b></span>
        {part.genre && <span className="right"><span>{part.genre_caption}</span><b>{part.genre}</b></span>}
      </div>
      <span className="ny-finale-line">{part.line}</span>
    </div>
  );
}

export default function NewYearPartView({ part }: { part: NewYearPart }) {
  switch (part.type) {
    case "countdown":
      return <Countdown part={part} />;
    case "musicbox":
      return <MusicBox part={part} />;
    case "greeting":
      return <Greeting part={part} />;
    case "advent":
      return <Advent part={part} />;
    case "lights":
      return <Lights part={part} />;
    case "snowflakes":
      return <Snowflakes part={part} />;
    case "fireplace":
      return <Fireplace part={part} />;
    case "postcard":
      return <Postcard part={part} />;
    case "cookies":
      return <Cookies part={part} />;
    case "finale":
      return <Finale part={part} />;
  }
}
