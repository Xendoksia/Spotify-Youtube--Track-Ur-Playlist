/** The summary's autumn theme (api/wrapped_autumn.py), September's summary on the first of October: amber
 * afternoons, rainy windows and forest dusk in maple red, gold and olive, leaves falling. A maple leaf drifts down on
 * the month's minutes, the song of the month is a drop on a leaf falling into a puddle, the artist is a maple tree
 * turning red, the top songs are pumpkins in a field, the top artists are books on a library shelf, the new artists
 * are acorns a squirrel gathers, the hours run down a rainy window with the sound of the rain, the music age is a
 * library card, the genres are the stripes of a knitted scarf and a sealed letter closes the month. Drawn at the
 * phone's size (wrapped_autumn.dart) and scaled up, so both apps show one layout. Only small parts move, by
 * transform and opacity. */

import { CSSProperties, useEffect, useState } from "react";
import Picture from "../components/Picture";
import { useCountUp } from "../components/motion";
import { useTexts } from "../i18n";
import { useOpenDetail } from "../navigation";
import { seasonRandom } from "./WrappedNewYear";

interface Row { name: string; plays: string; key: string }

export type AutumnPart =
  | { type: "leaf"; value: number; kind: "minutes" | "plays" }
  | { type: "drop"; cover: string; name: string; artist: string; plays: string; line: string }
  | { type: "maple"; photo: string; name: string; leaves: number; line: string; note: string }
  | { type: "pumpkins"; pumpkins: { n: number; title: string; plays: string; cover: string; size: number }[] }
  | { type: "books"; books: { name: string; plays: string; photo: string; height: number }[] }
  | { type: "acorns"; small: number; acorns: { name: string; gold: boolean }[]; foot: string }
  | { type: "window"; hours: number[]; peak: number }
  | { type: "library"; heading: string; year: number; text: string; columns: string[];
      rows: { label: string; share: string; value: number; top: boolean }[] }
  | { type: "scarf"; stripes: { name: string; share: string; size: number }[] }
  | { type: "letter"; title: string; artists_title: string; songs_title: string; artists: Row[]; songs: Row[];
      minutes_caption: string; minutes: string; genre_caption: string; genre: string; line: string };

export const AUTUMN_PARTS = new Set(["leaf", "drop", "maple", "pumpkins", "books", "acorns", "window", "library", "scarf",
  "letter"]);

/** The theme's colors, as the phone's */
export const AU_MAPLE = "oklch(0.64 0.19 38)";
export const AU_GOLD = "oklch(0.8 0.15 75)";
export const AU_RUST = "oklch(0.52 0.14 35)";
export const AU_OLIVE = "oklch(0.62 0.12 115)";
const AU_ORANGE = "oklch(0.7 0.17 55)";
const AU_PLUM = "oklch(0.52 0.11 300)";
/** The leaves' colors, falling and on the maple */
export const LEAF_COLORS = [AU_MAPLE, AU_GOLD, AU_RUST, AU_OLIVE];

const later = (ms: number): CSSProperties => ({ animationDelay: `${ms}ms` });

/** A maple leaf in a 24 square, its stem down the middle */
export const LEAF_PATH = "M12 0 L14 6 L20 4 L17 10 L24 11 L18 15 L20 21 L13 18 L12 24 L11 18 L4 21 L6 15 L0 11 L7 10 L4 4 L10 6Z";

function Leaf({ color, size }: { color: string; size: number }) {
  return (
    <svg viewBox="0 0 24 24" width={size} height={size} aria-hidden="true">
      <path d={LEAF_PATH} fill={color} />
      <path d="M12 24 V8" stroke="rgb(0 0 0 / 0.25)" strokeWidth="1" />
    </svg>
  );
}

/** The leaves falling over a slide: where across, how big, their color, how far they sway and how long they take to
 * fall, the same on the phone (autumnLeaves) */
export function autumnLeaves(count: number, seed: number) {
  const draw = seasonRandom(seed);
  return Array.from({ length: count }, () => ({
    x: draw(), size: [12, 14, 16, 18][Math.floor(draw() * 4)], color: Math.floor(draw() * 4), o: 0.6 + draw() * 0.35,
    dx: draw() * 120 - 60, seconds: 9 + draw() * 7, start: draw(),
  }));
}

const LEAVES = autumnLeaves(16, 9);
const AU_LOOKS = ["amber", "rain", "forest", "dusk"];

/** The autumn sky behind every slide: the slide's own color fading in over the one before, and as many leaves
 * falling as the slide has */
export function AutumnBackdrop({ look, leaves }: { look: string; leaves: number }) {
  return (
    <div className="ny-backdrop" aria-hidden="true">
      {AU_LOOKS.map((name) => <span key={name} className={`ny-sky au-${name}${name === look ? " on" : ""}`} />)}
      <span className="au-leaves">
        {LEAVES.map((leaf, i) => (
          <span key={i} className={i < leaves ? "" : "off"}
                style={{ left: `${leaf.x * 100}%`, opacity: leaf.o, "--dx": `${leaf.dx}px`, animationDuration: `${leaf.seconds}s`,
                         animationDelay: `${-leaf.start * leaf.seconds}s` } as CSSProperties}>
            <Leaf color={LEAF_COLORS[leaf.color]} size={leaf.size} />
          </span>
        ))}
      </span>
    </div>
  );
}

/** The intro: a maple leaf drifting down, the month's minutes coming up on it once it lands */
function DriftingLeaf({ part }: { part: Extract<AutumnPart, { type: "leaf" }> }) {
  const { t, number } = useTexts();
  const [counting, setCounting] = useState(() => !!document.querySelector(".page.wrapped.story"));
  useEffect(() => {
    const timer = window.setTimeout(() => setCounting(true), 3000);
    return () => window.clearTimeout(timer);
  }, []);
  const value = Math.round(useCountUp(counting ? part.value : 0));
  return (
    <div className="scene au-intro">
      <div className="au-big-leaf">
        <Leaf color={AU_MAPLE} size={260} />
        <span className="au-leaf-number">{number(value)}<span>{t(part.kind === "minutes" ? "wrapped.bloom.minutes" : "wrapped.bloom.plays")}</span></span>
      </div>
    </div>
  );
}

/** When the drops start dripping from the song's drop, one every 2.2 seconds, as the phone's */
export const DRIP_MS = 2000;

function Drop({ part }: { part: Extract<AutumnPart, { type: "drop" }> }) {
  return (
    <div className="scene au-drop">
      <div className="au-drop-box">
        <svg className="au-branch" viewBox="0 0 360 120" width="360" height="120" aria-hidden="true">
          <path d="M0 30 Q180 60 360 20" stroke="oklch(0.35 0.05 50)" strokeWidth="8" fill="none" />
          <g transform="translate(135 25) scale(3.75)">
            <path d={LEAF_PATH} fill={AU_GOLD} />
          </g>
        </svg>
        <span className="au-puddle"><Picture src={part.cover} alt="" /></span>
        {[0, 1].map((i) => <span key={i} className="au-ripple" style={later(DRIP_MS + i * 300)} />)}
        <span className="au-drip" style={later(DRIP_MS)} />
        <span className="au-drop-water">
          <Picture src={part.cover} alt="" />
          <i />
        </span>
      </div>
      <span className="au-name">{part.name}</span>
      <span className="au-by">{part.artist}</span>
      <span className="au-line">{part.line}</span>
    </div>
  );
}

/** Where each leaf of the maple sits in its 300 by 340 box and how it is turned, as the phone's mapleLeaves */
export function mapleLeaves(count: number): [number, number, number][] {
  const draw = seasonRandom(85);
  return Array.from({ length: count }, () => {
    const turn = draw() * 2 * Math.PI;
    const across = Math.sqrt(draw());
    return [150 + 135 * across * Math.cos(turn), 130 + 95 * across * Math.sin(turn), draw() * 360];
  });
}

function Maple({ part }: { part: Extract<AutumnPart, { type: "maple" }> }) {
  const leaves = mapleLeaves(part.leaves);
  return (
    <div className="scene au-maple">
      <div className="au-tree">
        <svg viewBox="0 0 300 340" width="300" height="340" aria-hidden="true">
          <path className="au-trunk" d="M140 340 C140 270 120 240 95 200 M152 340 C156 260 185 230 215 190 M146 280 C130 240 160 200 150 150" />
          {leaves.map(([x, y, turn], i) => (
            <g key={i} transform={`translate(${(x - 9).toFixed(1)} ${(y - 9).toFixed(1)}) rotate(${turn.toFixed(0)} 9 9)`}>
              <path className="au-maple-leaf" d={LEAF_PATH} transform="scale(0.75)" fill={[AU_MAPLE, AU_GOLD, AU_RUST, AU_ORANGE][i % 4]}
                    style={later(500 + (i * 2400) / Math.max(1, leaves.length))} />
            </g>
          ))}
        </svg>
        <Picture src={part.photo} alt="" round className="au-tree-photo" />
      </div>
      <span className="au-name">{part.name}</span>
      <span className="au-line">{part.line}</span>
      {part.note && <span className="au-note">{part.note}</span>}
    </div>
  );
}

/** Where each pumpkin stands in the 358 by 350 field, the first in front in the middle: the middle of its bottom,
 * as the phone's */
export const PUMPKIN_SPOTS: [number, number][] = [[179, 300], [80, 140], [278, 140], [62, 300], [296, 300]];

function Pumpkins({ part }: { part: Extract<AutumnPart, { type: "pumpkins" }> }) {
  return (
    <div className="scene au-pumpkins">
      <span className="au-ground back" />
      <span className="au-ground" />
      {part.pumpkins.map((pumpkin, i) => {
        const width = 56 + 64 * pumpkin.size;
        const [x, bottom] = PUMPKIN_SPOTS[i];
        return (
          <span key={pumpkin.n} className="au-pumpkin-spot" style={{ left: x - 55, top: bottom - width * 0.8, ...later(300 + i * 200) }}>
            <span className="au-pumpkin" style={{ width, height: width * 0.8, ...later(300 + i * 200) }}>
              <span className="au-stem" />
              <span className="au-pumpkin-cover" style={{ width: width * 0.46, height: width * 0.46 }}><Picture src={pumpkin.cover} alt="" round /></span>
            </span>
            <span className="au-pumpkin-name">{pumpkin.n}. {pumpkin.title}</span>
            <b>{pumpkin.plays}</b>
          </span>
        );
      })}
    </div>
  );
}

const BOOK_COLORS = [AU_RUST, AU_OLIVE, "oklch(0.45 0.1 260)", AU_MAPLE, AU_PLUM];

function Books({ part }: { part: Extract<AutumnPart, { type: "books" }> }) {
  return (
    <div className="scene au-books">
      <div className="au-shelf-row">
        {part.books.map((book, i) => {
          const height = 140 + 140 * book.height;
          return (
            <span key={book.name} className="au-book" style={{ height, "--book": BOOK_COLORS[i], ...later(300 + i * 180) } as CSSProperties}>
              <Picture src={book.photo} alt="" round className="au-book-photo" />
              <span className="au-book-name" style={{ maxHeight: height - 90 }}>{book.name}</span>
              <b>{book.plays}</b>
            </span>
          );
        })}
      </div>
      <span className="au-shelf" />
    </div>
  );
}

/** An acorn facing up in a 30 by 36 box */
function Acorn({ color, size }: { color: string; size: number }) {
  return (
    <svg viewBox="0 0 30 36" width={size} height={size * 1.2} aria-hidden="true">
      <path d="M4 14 Q15 4 26 14 Z" fill="oklch(0.42 0.06 50)" />
      <rect x="3" y="10" width="24" height="6" rx="3" fill="oklch(0.42 0.06 50)" />
      <path d="M5 16 Q5 34 15 35 Q25 34 25 16Z" fill={color} />
      <rect x="14" y="2" width="2" height="8" fill="oklch(0.35 0.05 50)" />
    </svg>
  );
}

const ACORN = "oklch(0.62 0.12 55)";
/** Where the named acorns land in their 358 by 460 box, as the phone's */
export const ACORN_SPOTS: [number, number][] = [[10, 10], [238, 0], [124, 80], [0, 170], [240, 160], [124, 250], [238, 300]];

/** The pile of small acorns: where each lies, how it is turned and when it drops, the same on the phone (acornPile) */
export function acornPile(count: number) {
  const draw = seasonRandom(5);
  return Array.from({ length: count }, () => {
    const across = draw() * 200 - 100;
    return { x: 230 + across, y: 395 + draw() * 30 + Math.abs(across) * 0.15, turn: draw() * 80 - 40, start: 300 + draw() * 2200 };
  });
}

function Acorns({ part }: { part: Extract<AutumnPart, { type: "acorns" }> }) {
  return (
    <div className="scene au-acorns">
      <div className="au-acorn-box">
        {acornPile(part.small).map((acorn, i) => (
          <span key={i} className="au-acorn-small" style={{ left: acorn.x, top: acorn.y, rotate: `${acorn.turn}deg`, ...later(acorn.start) }}>
            <Acorn color={ACORN} size={18} />
          </span>
        ))}
        {part.acorns.map((acorn, i) => {
          const [x, y] = ACORN_SPOTS[i];
          return (
            <span key={acorn.name} className={`au-acorn${acorn.gold ? " gold" : ""}`} style={{ left: x, top: y, ...later(500 + i * 300) }}>
              <Acorn color={acorn.gold ? AU_GOLD : ACORN} size={40} />
              <span>{acorn.name}</span>
            </span>
          );
        })}
        <svg className="au-squirrel" viewBox="0 0 120 120" width="110" height="110" aria-hidden="true">
          <path d="M30 110 C10 100 0 70 20 50 C40 30 20 10 40 5 C60 0 70 30 50 50 C40 60 50 80 60 85" fill={AU_RUST} />
          <ellipse cx="75" cy="85" rx="28" ry="24" fill="oklch(0.6 0.13 45)" />
          <circle cx="92" cy="58" r="16" fill="oklch(0.6 0.13 45)" />
          <circle cx="97" cy="54" r="3" fill="oklch(0.15 0.02 260)" />
          <path d="M84 44 L86 34 L92 44Z" fill="oklch(0.6 0.13 45)" />
          <ellipse cx="100" cy="88" rx="7" ry="9" fill={ACORN} />
        </svg>
      </div>
      {part.foot && <span className="au-acorn-foot">{part.foot}</span>}
    </div>
  );
}

/** The drops running down the window, five for each hour, of which as many show as its plays: how far down each
 * starts, how long it takes to run down and where in its run it is, the same on the phone (windowDrops) */
export function windowDrops() {
  const draw = seasonRandom(3);
  return Array.from({ length: 24 }, () => Array.from({ length: 5 }, () => ({ top: draw() * 60, seconds: 2.5 + draw() * 1.5, start: draw() })));
}

const DROPS = windowDrops();

function RainyWindow({ part }: { part: Extract<AutumnPart, { type: "window" }> }) {
  const most = Math.max(1, ...part.hours);
  return (
    <div className="scene au-window">
      <div className="au-pane">
        <span className="au-glow" />
        <span className="au-mullion" />
        <div className="au-trails">
          {part.hours.map((plays, h) => (
            <span key={h} className="au-trail-column">
              {DROPS[h].slice(0, Math.round((5 * plays) / most)).map((drop, k) => (
                <span key={k} className="au-run" style={{ top: drop.top, animationDuration: `${drop.seconds}s`, animationDelay: `${-drop.start * drop.seconds}s` }} />
              ))}
              <span className={`au-trail${h === part.peak ? " peak" : ""}`} style={{ height: 6 + (240 * plays) / most, ...later(400 + h * 40) }} />
            </span>
          ))}
        </div>
      </div>
      <div className="au-scale"><span>00</span><span>06</span><span>12</span><span>18</span><span>23</span></div>
    </div>
  );
}

/** How each stamp sits on the library card, the same on the phone */
export const STAMP_TURNS = [-6, 4, -3, 5, -4, 3];

function Library({ part }: { part: Extract<AutumnPart, { type: "library" }> }) {
  return (
    <div className="scene au-library">
      <div className="au-card">
        <span className="au-card-heading">{part.heading}</span>
        <div className="au-card-year">
          <b>{part.year}</b>
          <span className="hand">{part.text}</span>
        </div>
        <div className="au-card-row head">{part.columns.map((column) => <span key={column}>{column}</span>)}</div>
        {part.rows.map((row, i) => (
          <div key={row.label} className="au-card-row">
            <span>{row.label}</span>
            <span className={`au-card-bar${row.top ? " top" : ""}`} style={{ width: 4 + row.value * 120, ...later(800 + i * 300) }} />
            <span className="au-stamp" style={{ rotate: `${STAMP_TURNS[i % STAMP_TURNS.length]}deg`, ...later(1000 + i * 300) }}>{row.share}</span>
          </div>
        ))}
      </div>
    </div>
  );
}

/** The scarf's stripes: each one's top, height, when its knitting starts and how long it takes, in seconds, as the
 * phone's scarfStripes. Each at least tall enough for its tag */
export const SCARF_HEIGHT = 360;
export function scarfStripes(sizes: number[]) {
  const spare = SCARF_HEIGHT - 34 * sizes.length;
  let top = 0;
  let start = 0.5;
  return sizes.map((size) => {
    const stripe = { top, height: 34 + spare * size, start, seconds: 0.35 + 0.9 * size };
    top += stripe.height;
    start += stripe.seconds;
    return stripe;
  });
}

export const STRIPE_COLORS = [AU_MAPLE, AU_OLIVE, AU_GOLD, AU_PLUM];

function Scarf({ part }: { part: Extract<AutumnPart, { type: "scarf" }> }) {
  const stripes = scarfStripes(part.stripes.map((stripe) => stripe.size));
  const knitted = stripes.length ? stripes[stripes.length - 1].start + stripes[stripes.length - 1].seconds : 0.5;
  const fringe = STRIPE_COLORS[(part.stripes.length - 1) % STRIPE_COLORS.length];
  const height = stripes.length ? stripes[stripes.length - 1].top + stripes[stripes.length - 1].height : 0;
  return (
    <div className="scene au-scarf">
      <span className="au-peg" />
      <div className="au-scarf-hang" style={{ animationDelay: `${knitted}s` }}>
        <div className="au-knit">
          {part.stripes.map((stripe, i) => (
            <span key={stripe.name} style={{ height: stripes[i].height, background: `var(--au-knit), ${STRIPE_COLORS[i]}`,
                                             animationDelay: `${stripes[i].start}s`, animationDuration: `${stripes[i].seconds}s` }} />
          ))}
          <span className="au-needles" style={{ "--down": `${height - 10}px`, animationDuration: `${knitted - 0.5}s` } as CSSProperties}>
            <span /><span /><i />
          </span>
        </div>
        <div className="au-fringe">
          {Array.from({ length: 12 }, (_, k) => (
            <span key={k} style={{ height: 30 + (k % 3) * 6, background: fringe, animationDelay: `${knitted}s`,
                                   animationDuration: `${1.6 + (k % 4) * 0.2}s` }} />
          ))}
        </div>
      </div>
      {part.stripes.map((stripe, i) => (
        <span key={stripe.name} className="au-tag" style={{ top: 26 + stripes[i].top + stripes[i].height / 2 - 14,
                                                           animationDelay: `${stripes[i].start + stripes[i].seconds}s` }}>
          <i />
          <span>{stripe.name} <b style={{ color: STRIPE_COLORS[i] }}>{stripe.share}</b></span>
        </span>
      ))}
      <span className="au-yarn" style={{ top: 26 + height + 8, background: `repeating-linear-gradient(35deg, ${fringe} 0 5px, color-mix(in oklch, ${fringe}, white 25%) 5px 8px)`,
                                         animationDuration: `${knitted}s` }} />
    </div>
  );
}

function Letter({ part }: { part: Extract<AutumnPart, { type: "letter" }> }) {
  const open = useOpenDetail();
  const rows = (title: string, list: Row[], target: "artist_key" | "track_key") => (
    <div className="au-letter-list">
      <b>{title}</b>
      {list.map((row, i) => (
        <button key={row.key} className="clickable" onClick={() => open?.(target, row.key)}>{i + 1}. {row.name} {row.plays}</button>
      ))}
    </div>
  );
  return (
    <div className="scene au-letter">
      <div className="au-envelope">
        <span className="au-env-back" />
        <span className="au-flap-open" />
        {/* The letter comes up out of the envelope, never showing below it */}
        <div className="au-letter-room">
          <div className="au-paper">
            <span className="hand au-paper-title">{part.title}</span>
            <div className="au-letter-lists">
              {rows(part.artists_title, part.artists, "artist_key")}
              {rows(part.songs_title, part.songs, "track_key")}
            </div>
            <div className="au-paper-foot">
              <span><b>{part.minutes_caption}</b><b className="big">{part.minutes}</b></span>
              {part.genre && <span className="right"><b>{part.genre_caption}</b><b className="genre">{part.genre}</b></span>}
            </div>
          </div>
        </div>
        <span className="au-pocket" />
        <span className="au-flap-closed" />
        <span className="au-seal"><Leaf color="oklch(0.75 0.15 30)" size={30} /></span>
      </div>
      <p className="au-letter-line">{part.line}</p>
    </div>
  );
}

export default function AutumnPartView({ part }: { part: AutumnPart }) {
  switch (part.type) {
    case "leaf":
      return <DriftingLeaf part={part} />;
    case "drop":
      return <Drop part={part} />;
    case "maple":
      return <Maple part={part} />;
    case "pumpkins":
      return <Pumpkins part={part} />;
    case "books":
      return <Books part={part} />;
    case "acorns":
      return <Acorns part={part} />;
    case "window":
      return <RainyWindow part={part} />;
    case "library":
      return <Library part={part} />;
    case "scarf":
      return <Scarf part={part} />;
    case "letter":
      return <Letter part={part} />;
  }
}
