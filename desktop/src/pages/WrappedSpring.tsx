/** The summary's spring theme (api/wrapped_spring.py), March's summary on the first of April: a fresh morning after
 * rain in blossom pink, leaf green and sunny yellow, with petals falling. A bud opens on the month's minutes, the
 * song of the month hatches from an egg, the artist blossoms as a cherry tree, the top songs fill a honeycomb, the
 * top artists fly as kites, the new artists come as butterflies, the hours fall on a sundial, the music age is a
 * seed packet, the genres make a bouquet and a pop-up card closes the month. Drawn at the phone's size
 * (wrapped_spring.dart) and scaled up, so both apps show one layout. Only small parts move, by transform and
 * opacity. */

import { CSSProperties, useEffect, useState } from "react";
import Picture from "../components/Picture";
import { useCountUp } from "../components/motion";
import { useTexts } from "../i18n";
import { useOpenDetail } from "../navigation";
import { FLAKE_SPOTS, seasonRandom } from "./WrappedNewYear";

interface Row { name: string; plays: string; key: string }

export type SpringPart =
  | { type: "bloom"; value: number; kind: "minutes" | "plays" }
  | { type: "egg"; cover: string; name: string; artist: string; line: string }
  | { type: "cherry"; photo: string; name: string; blooms: number; line: string; note: string }
  | { type: "honeycomb"; cells: { n: number; title: string; plays: string; cover: string }[] }
  | { type: "kites"; kites: { name: string; plays: string; photo: string; height: number }[] }
  | { type: "butterflies"; small: number; flies: { name: string; gold: boolean }[]; foot: string }
  | { type: "sundial"; hours: number[]; peak: number }
  | { type: "seeds"; brand: string; label: string; year: number; harvest: string;
      rows: { label: string; share: string; seeds: number; top: boolean }[]; foot: string }
  | { type: "bouquet"; genres: { name: string; share: string; stems: number }[] }
  | { type: "popup"; title: string; period: string; artists_title: string; songs_title: string; artists: Row[];
      songs: Row[]; minutes_caption: string; minutes: string; genre_caption: string; genre: string; line: string };

export const SPRING_PARTS = new Set(["bloom", "egg", "cherry", "honeycomb", "kites", "butterflies", "sundial", "seeds",
  "bouquet", "popup"]);

/** The theme's colors, as the phone's */
export const SP_PINK = "oklch(0.84 0.1 355)";
export const SP_LEAF = "oklch(0.72 0.17 140)";
export const SP_SUN = "oklch(0.9 0.14 95)";
const SP_LILAC = "oklch(0.75 0.14 300)";
const SP_SKY = "oklch(0.7 0.15 230)";

const later = (ms: number): CSSProperties => ({ animationDelay: `${ms}ms` });

/** The petals falling over a slide: where across, how big, their color, how far they drift and how long they take to
 * fall, the same on the phone (springPetals) */
export function springPetals(count: number, seed: number) {
  const draw = seasonRandom(seed);
  return Array.from({ length: count }, () => ({
    x: draw(), size: [7, 8, 10, 12][Math.floor(draw() * 4)], color: Math.floor(draw() * 3), o: 0.5 + draw() * 0.4,
    dx: draw() * 160 - 80, seconds: 8 + draw() * 7, start: draw(),
  }));
}

export const PETAL_COLORS = [SP_PINK, "oklch(0.92 0.05 350)", "#ffffff"];
const PETALS = springPetals(22, 3);
const SP_LOOKS = ["morning", "meadow", "blossom"];

/** The spring sky behind every slide: the slide's own color fading in over the one before, and as many petals
 * falling as the slide has */
export function SpringBackdrop({ look, petals }: { look: string; petals: number }) {
  return (
    <div className="ny-backdrop" aria-hidden="true">
      {SP_LOOKS.map((name) => <span key={name} className={`ny-sky sp-${name}${name === look ? " on" : ""}`} />)}
      <span className="sp-petals">
        {PETALS.map((petal, i) => (
          <span key={i} className={i < petals ? "" : "off"}
                style={{ left: `${petal.x * 100}%`, width: petal.size, height: petal.size * 0.7, background: PETAL_COLORS[petal.color],
                         opacity: petal.o, "--dx": `${petal.dx}px`, animationDuration: `${petal.seconds}s`,
                         animationDelay: `${-petal.start * petal.seconds}s` } as CSSProperties} />
        ))}
      </span>
    </div>
  );
}

/** A flower's petals round a sunny heart in a 100 square */
export function Flower({ color, size, center = SP_SUN, petals = 6 }: { color: string; size: number; center?: string; petals?: number }) {
  return (
    <svg viewBox="0 0 100 100" width={size} height={size} aria-hidden="true">
      {Array.from({ length: petals }, (_, i) => (
        <ellipse key={i} cx="50" cy="24" rx="15" ry="24" fill={color} transform={`rotate(${(i * 360) / petals} 50 50)`} />
      ))}
      <circle cx="50" cy="50" r="14" fill={center} />
    </svg>
  );
}

/** The intro: a bud opening, the month's minutes in its heart counting up once it is open */
function Bloom({ part }: { part: Extract<SpringPart, { type: "bloom" }> }) {
  const { t, number } = useTexts();
  const [counting, setCounting] = useState(() => !!document.querySelector(".page.wrapped.story"));
  useEffect(() => {
    const timer = window.setTimeout(() => setCounting(true), 1300);
    return () => window.clearTimeout(timer);
  }, []);
  const value = Math.round(useCountUp(counting ? part.value : 0));
  return (
    <div className="scene sp-bloom">
      <svg viewBox="0 0 300 300" width="300" height="300" aria-hidden="true">
        <defs>
          <radialGradient id="sp-petal" cx="50%" cy="90%" r="90%">
            <stop offset="0" stopColor="oklch(0.7 0.16 355)" /><stop offset="1" stopColor="oklch(0.94 0.05 350)" />
          </radialGradient>
        </defs>
        <path d="M150 300 C150 250 140 230 150 190" className="sp-stem" />
        {[0, 72, 144, 216, 288].map((a, i) => (
          <ellipse key={a} cx="150" cy="76" rx="50" ry="74" fill="url(#sp-petal)" className="sp-bud-petal"
                   style={{ "--a": `${a}deg`, ...later(400 + i * 80) } as CSSProperties} />
        ))}
        <circle cx="150" cy="150" r="70" className="sp-bud-heart" />
      </svg>
      <span className="sp-bloom-number">
        {number(value)}
        <span>{t(part.kind === "minutes" ? "wrapped.bloom.minutes" : "wrapped.bloom.plays")}</span>
      </span>
    </div>
  );
}

/** The nest's strands, as the phone's */
const NEST = Array.from({ length: 14 }, (_, i) =>
  `M${10 + i * 7} ${40 + (i % 3) * 8} Q150 ${130 + (i % 4) * 6} ${290 - i * 7} ${42 + (i % 2) * 10}`);

function Egg({ part }: { part: Extract<SpringPart, { type: "egg" }> }) {
  return (
    <div className="scene sp-egg">
      <div className="sp-nest-box">
        <div className="sp-egg-shell">
          <Picture src={part.cover} alt="" className="sp-egg-cover" />
          <span className="sp-egg-top" />
          <span className="sp-egg-low" />
        </div>
        <svg className="sp-nest" viewBox="0 0 300 110" width="300" height="110" aria-hidden="true">
          {NEST.map((d, i) => <path key={i} d={d} stroke={`oklch(${0.45 + (i % 3) * 0.06} 0.06 60)`} />)}
        </svg>
      </div>
      <span className="sp-egg-name">{part.name}</span>
      <span className="sp-egg-artist">{part.artist}</span>
      <span className="sp-egg-line">{part.line}</span>
    </div>
  );
}

/** Where each blossom of the cherry tree sits in its 300 by 330 crown, the same on the phone (cherryBlooms) */
export function cherryBlooms(count: number): [number, number][] {
  const draw = seasonRandom(85);
  return Array.from({ length: count }, () => {
    const turn = draw() * 2 * Math.PI;
    const across = Math.sqrt(draw());
    const down = Math.sqrt(draw());
    return [150 + 130 * across * Math.cos(turn), 120 + 85 * down * Math.sin(turn)];
  });
}

function Cherry({ part }: { part: Extract<SpringPart, { type: "cherry" }> }) {
  const blooms = cherryBlooms(part.blooms);
  return (
    <div className="scene sp-cherry">
      <div className="sp-tree">
        <svg viewBox="0 0 300 330" width="300" height="330" aria-hidden="true">
          <path className="sp-trunk" d="M140 330 C140 260 120 230 100 190 M150 330 C155 250 180 220 210 180 M145 270 C130 230 160 200 150 150" />
          <ellipse cx="150" cy="120" rx="140" ry="96" className="sp-crown" />
          {blooms.map(([x, y], i) => (
            <g key={i} transform={`translate(${x.toFixed(1)} ${y.toFixed(1)})`}>
              <g className="sp-blossom" style={later(800 + (i * 2400) / Math.max(1, blooms.length))}>
                {[0, 72, 144, 216, 288].map((a) => (
                  <circle key={a} cx={(5 * Math.cos((a * Math.PI) / 180)).toFixed(1)} cy={(5 * Math.sin((a * Math.PI) / 180)).toFixed(1)}
                          r="4" fill={i % 4 ? SP_PINK : "#fff"} />
                ))}
                <circle r="2" fill={SP_SUN} />
              </g>
            </g>
          ))}
        </svg>
        <Picture src={part.photo} alt="" round className="sp-tree-photo" />
      </div>
      <span className="sp-cherry-name">{part.name}</span>
      <span className="sp-cherry-line">{part.line}</span>
      {part.note && <span className="sp-cherry-note">{part.note}</span>}
    </div>
  );
}

/** Where the honeycomb's cells sit in its 358 by 330 box, the first in the middle and bigger (as the phone's) */
export const HONEY_CELLS: [number, number, number][] = [[179, 160, 118], [86, 106, 96], [272, 106, 96], [86, 214, 96], [272, 214, 96]];
/** The bees' flights round the comb, the same on the phone */
export const BEE_PATHS = [0, 1, 2].map((i) =>
  `M${30 + i * 90} 40 C${110 + i * 40} -30 ${300 - i * 60} 100 ${200 - i * 30} 300 S 30 280 ${30 + i * 90} 40`);

function Bee() {
  return (
    <svg viewBox="0 0 30 20" width="30" height="20" aria-hidden="true">
      <ellipse cx="15" cy="12" rx="10" ry="7" fill={SP_SUN} />
      <path d="M11 6 V18 M17 6 V18" stroke="oklch(0.25 0.03 60)" strokeWidth="3" />
      <ellipse cx="12" cy="4" rx="6" ry="4" className="sp-wing" />
      <ellipse cx="19" cy="4" rx="6" ry="4" className="sp-wing" />
    </svg>
  );
}

function Honeycomb({ part }: { part: Extract<SpringPart, { type: "honeycomb" }> }) {
  return (
    <div className="scene sp-honey">
      <div className="sp-comb">
        {part.cells.map((cell, i) => {
          const [x, y, size] = HONEY_CELLS[i];
          return (
            // The first over the others round it
            <div key={cell.n} className="sp-cell" style={{ left: x - size / 2, top: y - size / 2, width: size, height: size, zIndex: i === 0 ? 1 : 0, ...later(400 + i * 250) }}>
              <Picture src={cell.cover} alt="" className="sp-cell-cover" />
              <span className="sp-cell-badge">{cell.n}</span>
            </div>
          );
        })}
        {BEE_PATHS.map((path, i) => (
          <span key={i} className="sp-bee" style={{ offsetPath: `path('${path}')`, animationDuration: `${5 + i}s`, animationDelay: `${i * 800}ms` } as CSSProperties}>
            <Bee />
          </span>
        ))}
      </div>
      <ol className="sp-honey-list">
        {part.cells.map((cell) => <li key={cell.n}><b>{cell.n}</b><span>{cell.title}</span><b>{cell.plays}</b></li>)}
      </ol>
    </div>
  );
}

/** Where each kite flies in its 358 by 470 box, as high as its plays, and where all the strings meet (as the phone's) */
export function kiteSpot(i: number, n: number, height: number): [number, number] {
  return [n > 1 ? (i * 288) / (n - 1) : 144, 30 + (1 - height) * 240];
}
const KITE_COLORS = [SP_PINK, SP_SUN, SP_LEAF, SP_SKY, "oklch(0.7 0.2 25)"];

function Kites({ part }: { part: Extract<SpringPart, { type: "kites" }> }) {
  const n = part.kites.length;
  return (
    <div className="scene sp-kites">
      <svg className="sp-strings" viewBox="0 0 358 470" width="358" height="470" aria-hidden="true">
        {part.kites.map((kite, i) => {
          const [x, y] = kiteSpot(i, n, kite.height);
          return <path key={i} d={`M${x + 35} ${y + 58} Q${x + 10} ${y + 260} 179 470`} />;
        })}
      </svg>
      {part.kites.map((kite, i) => {
        const [x, y] = kiteSpot(i, n, kite.height);
        const color = KITE_COLORS[i % KITE_COLORS.length];
        return (
          <div key={kite.name} className="sp-kite" style={{ left: x, top: y, animationDelay: `${300 + i * 250}ms, ${-i * 600}ms`,
                                                           animationDuration: `1600ms, ${2600 + i * 300}ms` }}>
            <span className="sp-kite-sail" style={{ boxShadow: `0 0 0 3px ${color}` }}>
              <Picture src={kite.photo} alt="" />
            </span>
            <span className="sp-kite-name">{kite.name}</span>
            <span className="sp-kite-plays" style={{ color }}>{kite.plays}</span>
          </div>
        );
      })}
    </div>
  );
}

/** A butterfly, its wings beating, each one in its own time */
function Butterfly({ color, size, beat = 0 }: { color: string; size: number; beat?: number }) {
  return (
    <svg viewBox="0 0 40 30" width={size} height={size * 0.75} aria-hidden="true">
      <g className="sp-wings" style={{ animationDelay: `${-beat * 250}ms` }}>
        <path d="M20 15 C10 0 0 4 4 14 C0 24 12 28 20 15Z" fill={color} />
        <path d="M20 15 C30 0 40 4 36 14 C40 24 28 28 20 15Z" fill={color} />
      </g>
      <rect x="19" y="6" width="2" height="18" rx="1" fill="oklch(0.25 0.03 260)" />
    </svg>
  );
}

const FLY_COLORS = [SP_PINK, SP_SUN, "#ffffff", SP_LILAC];

function Butterflies({ part }: { part: Extract<SpringPart, { type: "butterflies" }> }) {
  const draw = seasonRandom(9);
  const small = Array.from({ length: part.small }, () => ({
    x: draw() * 340, y: draw() * 440, color: FLY_COLORS[Math.floor(draw() * 4)], seconds: 4 + draw() * 4, start: draw(),
  }));
  return (
    <div className="scene sp-flies">
      {small.map((fly, i) => (
        <span key={i} className="sp-fly-small" style={{ left: fly.x, top: fly.y, animationDuration: `${fly.seconds}s`, animationDelay: `${-fly.start * fly.seconds}s` }}>
          <Butterfly color={fly.color} size={16} beat={fly.start} />
        </span>
      ))}
      {part.flies.map((fly, i) => {
        const [x, y] = FLAKE_SPOTS[i];
        return (
          <span key={fly.name} className={`sp-fly${fly.gold ? " gold" : ""}`}
                style={{ left: x + 5, top: y, animationDelay: `${300 + i * 250}ms, ${i * 500}ms`, animationDuration: `1600ms, ${4000 + (i % 3) * 1000}ms` }}>
            <Butterfly color={fly.gold ? SP_SUN : [SP_PINK, SP_LILAC, SP_SKY][i % 3]} size={54} beat={(i * 0.37) % 1} />
            <span>{fly.name}</span>
          </span>
        );
      })}
      {part.foot && <span className="sp-flies-foot">{part.foot}</span>}
    </div>
  );
}

function Sundial({ part }: { part: Extract<SpringPart, { type: "sundial" }> }) {
  const most = Math.max(1, ...part.hours);
  const rad = (degrees: number) => (degrees * Math.PI) / 180;
  return (
    <div className="scene sp-sundial">
      <span className="sp-sun" />
      <svg viewBox="0 0 300 200" width="320" height="214" aria-hidden="true">
        <path d="M10 160 A140 140 0 0 1 290 160Z" className="sp-dial" />
        {part.hours.map((plays, h) => {
          const a = rad(180 + (h + 0.5) * 7.5);
          return (
            <line key={h} x1="150" y1="160" x2={(150 + 130 * Math.cos(a)).toFixed(1)} y2={(160 + 130 * Math.sin(a)).toFixed(1)}
                  stroke={`rgb(255 255 255 / ${(0.15 + (0.6 * plays) / most).toFixed(2)})`} strokeWidth={(2 + (6 * plays) / most).toFixed(1)}
                  className="sp-mark" style={later(400 + h * 50)} />
          );
        })}
        <text x="16" y="182" className="sp-dial-hour">00</text>
        <text x="150" y="16" className="sp-dial-hour middle">12</text>
        <text x="284" y="182" className="sp-dial-hour end">24</text>
        <g className="sp-shadow" style={{ "--turn": `${(part.peak + 0.5) * 7.5 - 90}deg` } as CSSProperties}>
          <path d="M150 160 L150 40 L158 40 Z" />
        </g>
        <path d="M150 160 L150 70 L178 160Z" fill={SP_SUN} />
      </svg>
    </div>
  );
}

function Seeds({ part }: { part: Extract<SpringPart, { type: "seeds" }> }) {
  return (
    <div className="scene sp-seeds">
      <div className="sp-packet">
        <span className="sp-packet-edge" />
        <span className="sp-packet-brand">{part.brand}</span>
        <div className="sp-packet-head">
          <span className="sp-packet-flower"><Flower color={SP_PINK} size={70} center="oklch(0.55 0.15 40)" /></span>
          <span>
            <span className="sp-packet-label">{part.label}</span>
            <span className="sp-packet-year">{part.year}</span>
            <span className="sp-packet-harvest">{part.harvest}</span>
          </span>
        </div>
        <div className="sp-packet-rows">
          {part.rows.map((row, i) => (
            <span key={row.label} className="sp-packet-row">
              <span className="sp-packet-decade">{row.label}</span>
              <span className="sp-packet-seeds">
                {Array.from({ length: row.seeds }, (_, k) => (
                  <span key={k} className={row.top ? "top" : ""} style={later(800 + i * 200 + k * 30)} />
                ))}
              </span>
              <b>{row.share}</b>
            </span>
          ))}
        </div>
        <span className="sp-packet-foot">{part.foot}</span>
      </div>
    </div>
  );
}

const BOUQUET_COLORS = [SP_PINK, SP_SUN, SP_LILAC, "#ffffff"];

/** Each stem of the bouquet: its genre, its turn and its length, fanned from the left, as the phone's */
export function bouquetStems(stems: number[]): [number, number, number][] {
  const total = stems.reduce((a, b) => a + b, 0);
  const out: [number, number, number][] = [];
  stems.forEach((count, genre) => {
    for (let j = 0; j < count; j++) {
      const k = out.length;
      out.push([genre, -40 + (total > 1 ? (k * 80) / (total - 1) : 40), 160 + (j % 3) * 18]);
    }
  });
  return out;
}

function Bouquet({ part }: { part: Extract<SpringPart, { type: "bouquet" }> }) {
  const stems = bouquetStems(part.genres.map((genre) => genre.stems));
  return (
    <div className="scene sp-bouquet">
      <svg viewBox="0 0 300 340" width="300" height="340" aria-hidden="true">
        {stems.map(([genre, turn, length], k) => (
          <g key={k} transform={`rotate(${turn.toFixed(1)} 150 300)`}>
            <g className="sp-stem-grow" style={later(300 + k * 40)}>
              <line x1="150" y1="300" x2="150" y2={300 - length} className="sp-bouquet-stem" />
              <g transform={`translate(139 ${289 - length})`}>
                {Array.from({ length: 6 }, (_, i) => (
                  <ellipse key={i} cx="11" cy="5.3" rx="3.3" ry="5.3" fill={BOUQUET_COLORS[genre]} transform={`rotate(${i * 60} 11 11)`} />
                ))}
                <circle cx="11" cy="11" r="3.1" fill={SP_SUN} />
              </g>
            </g>
          </g>
        ))}
        <path d="M100 250 L150 330 L200 250 Z" className="sp-wrap" />
        <path d="M120 280 Q150 300 180 280" className="sp-ribbon" />
      </svg>
      <div className="sp-bouquet-legend">
        {part.genres.map((genre, i) => (
          <span key={genre.name}><Flower color={BOUQUET_COLORS[i]} size={18} />{genre.name}<b>{genre.share}</b></span>
        ))}
      </div>
    </div>
  );
}

/** The flowers popping up from the card's top edge: where, their color and size (as the phone's) */
export const POPUP_FLOWERS: [number, number, number, number][] = [
  [10, -40, 0, 70], [80, -60, 1, 56], [140, -70, 2, 66], [210, -55, 3, 58], [262, -42, 0, 64],
];

function Popup({ part }: { part: Extract<SpringPart, { type: "popup" }> }) {
  const open = useOpenDetail();
  const column = (title: string, rows: Row[], target: "artist_key" | "track_key") => (
    <div className="sp-popup-column">
      <b>{title}</b>
      {rows.map((row, i) => (
        <button key={row.key} className="clickable" onClick={() => open?.(target, row.key)}>{i + 1}. {row.name}</button>
      ))}
    </div>
  );
  return (
    <div className="scene sp-popup">
      <div className="sp-popup-card">
        {POPUP_FLOWERS.map(([x, y, color, size], i) => (
          <span key={i} className="sp-popup-flower" style={{ left: x, top: y, ...later(800 + i * 120) }}>
            <Flower color={BOUQUET_COLORS[color]} size={size} />
          </span>
        ))}
        <span className="hand sp-popup-title">{part.title}</span>
        <span className="sp-popup-period">{part.period}</span>
        <div className="sp-popup-columns">
          {column(part.artists_title, part.artists, "artist_key")}
          {column(part.songs_title, part.songs, "track_key")}
        </div>
        <div className="sp-popup-foot">
          <span><span>{part.minutes_caption}</span><b className="big">{part.minutes}</b></span>
          {part.genre && <span className="right"><span>{part.genre_caption}</span><b>{part.genre}</b></span>}
        </div>
        <span className="sp-popup-line">{part.line}</span>
      </div>
    </div>
  );
}

export default function SpringPartView({ part }: { part: SpringPart }) {
  switch (part.type) {
    case "bloom":
      return <Bloom part={part} />;
    case "egg":
      return <Egg part={part} />;
    case "cherry":
      return <Cherry part={part} />;
    case "honeycomb":
      return <Honeycomb part={part} />;
    case "kites":
      return <Kites part={part} />;
    case "butterflies":
      return <Butterflies part={part} />;
    case "sundial":
      return <Sundial part={part} />;
    case "seeds":
      return <Seeds part={part} />;
    case "bouquet":
      return <Bouquet part={part} />;
    case "popup":
      return <Popup part={part} />;
  }
}
