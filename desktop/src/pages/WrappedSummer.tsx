/** The summary's summer theme (api/wrapped_summer.py), June's summary on the first of July: a day at the sea in sunny
 * yellow, coral and turquoise, glints twinkling on the water. The sun rises from the sea on the month's minutes, the
 * song is the pearl in a shell, the artist is the lighthouse, the top songs are the scoops of an ice cream cone, the
 * top artists glow as fireflies, the new artists swim as a school of fish, the hours rise and fall as a tide with the
 * sound of the waves, the music age is a message in a bottle, the genres fill an ice cream stand and a holiday
 * postcard closes the month. Drawn at the phone's size (wrapped_summer.dart) and scaled up, so both apps show one
 * layout. Only small parts move, by transform and opacity. */

import { CSSProperties, useEffect, useState } from "react";
import Picture from "../components/Picture";
import { useCountUp } from "../components/motion";
import { useTexts } from "../i18n";
import { useOpenDetail } from "../navigation";
import { FLAKE_SPOTS, seasonRandom } from "./WrappedNewYear";

interface Row { name: string; plays: string; key: string }

export type SummerPart =
  | { type: "sunrise"; value: number; kind: "minutes" | "plays" }
  | { type: "shell"; cover: string; name: string; artist: string; line: string }
  | { type: "lighthouse"; photo: string; name: string; line: string }
  | { type: "cone"; scoops: { n: number; title: string; plays: string; cover: string; size: number }[] }
  | { type: "fireflies"; flies: { name: string; plays: string; photo: string; glow: number }[] }
  | { type: "fish"; small: number; fish: { name: string; gold: boolean }[]; foot: string }
  | { type: "tide"; hours: number[]; peak: number }
  | { type: "bottle"; dear: string; text: string; year: number; bars: { label: string; share: string; value: number; top: boolean }[] }
  | { type: "stand"; board: string; genre: string; share: string; tubs: { name: string; share: string; size: number }[] }
  | { type: "vacation"; from: string; love: string; artists_title: string; songs_title: string; artists: Row[]; songs: Row[];
      minutes_caption: string; minutes: string; genre_caption: string; genre: string; line: string };

export const SUMMER_PARTS = new Set(["sunrise", "shell", "lighthouse", "cone", "fireflies", "fish", "tide", "bottle", "stand",
  "vacation"]);

/** The theme's colors, as the phone's */
export const SU_SUN = "oklch(0.9 0.15 90)";
export const SU_CORAL = "oklch(0.72 0.16 35)";
export const SU_TURQ = "oklch(0.78 0.12 195)";
const SU_FIREFLY = "oklch(0.92 0.18 110)";
/** The scoops' and the tubs' flavours */
export const FLAVOURS = ["oklch(0.82 0.1 350)", "oklch(0.76 0.14 140)", "oklch(0.9 0.09 88)", "oklch(0.56 0.09 45)", "oklch(0.85 0.06 250)"];
const FLAVOUR_LIGHT = ["oklch(0.9 0.06 350)", "oklch(0.86 0.09 140)", "oklch(0.95 0.05 88)", "oklch(0.68 0.07 45)"];

const later = (ms: number): CSSProperties => ({ animationDelay: `${ms}ms` });

/** The glints twinkling on a slide's water: where, how long a twinkle takes and when it starts, the same on the
 * phone (summerGlints) */
export function summerGlints(count: number, seed: number) {
  const draw = seasonRandom(seed);
  return Array.from({ length: count }, () => ({ x: draw(), y: draw(), seconds: 2 + draw() * 2, start: draw() }));
}

const GLINTS = summerGlints(20, 5);
const SU_LOOKS = ["sea", "sunset", "night", "deep"];

/** The summer sky behind every slide, the slide's own fading in over the one before, glints twinkling on it */
export function SummerBackdrop({ look, glints }: { look: string; glints: number }) {
  return (
    <div className="ny-backdrop" aria-hidden="true">
      {SU_LOOKS.map((name) => <span key={name} className={`ny-sky su-${name}${name === look ? " on" : ""}`} />)}
      <span className="su-glints">
        {GLINTS.map((glint, i) => (
          <span key={i} className={i < glints ? "" : "off"}
                style={{ left: `${glint.x * 100}%`, top: `${glint.y * 100}%`, animationDuration: `${glint.seconds}s`,
                         animationDelay: `${-glint.start * glint.seconds}s` }} />
        ))}
      </span>
    </div>
  );
}

/** Waves along the bottom of a box, swaying sideways */
export const WAVE_PATH = `M0 20 ${Array.from({ length: 8 }, (_, i) => `Q${i * 100 + 25} AMP ${i * 100 + 50} 20 T${i * 100 + 100} 20`).join(" ")} V200 H0Z`;

function Waves({ color, top, amp, seconds }: { color: string; top: number; amp: number; seconds: number }) {
  return (
    <span className="su-waves" style={{ top }}>
      <svg viewBox="0 0 800 200" preserveAspectRatio="none" width="800" height="100%" style={{ animationDuration: `${seconds}s` }}>
        <path d={WAVE_PATH.replace(/AMP/g, String(20 - amp))} fill={color} />
      </svg>
    </span>
  );
}

/** The intro: the sun rising from the sea, the month's minutes on it */
function Sunrise({ part }: { part: Extract<SummerPart, { type: "sunrise" }> }) {
  const { t, number } = useTexts();
  const [counting, setCounting] = useState(() => !!document.querySelector(".page.wrapped.story"));
  useEffect(() => {
    const timer = window.setTimeout(() => setCounting(true), 2000);
    return () => window.clearTimeout(timer);
  }, []);
  const value = Math.round(useCountUp(counting ? part.value : 0));
  return (
    <div className="scene su-sunrise">
      <div className="su-sun">
        <span className="su-rays">{Array.from({ length: 18 }, (_, i) => <span key={i} style={{ rotate: `${i * 20}deg` }} />)}</span>
        <span className="su-disc" />
        <span className="su-sun-number">{number(value)}<span>{t(part.kind === "minutes" ? "wrapped.bloom.minutes" : "wrapped.bloom.plays")}</span></span>
      </div>
      <Waves color="oklch(0.5 0.12 220 / 0.9)" top={230} amp={12} seconds={7} />
      <Waves color="oklch(0.4 0.1 225)" top={262} amp={8} seconds={5} />
    </div>
  );
}

/** The shell's ridges: on its bowl from the hinge to the rim, as the phone's */
const BOWL_RIDGES = Array.from({ length: 11 }, (_, k) => {
  const a = ((195 + k * 15) * Math.PI) / 180;
  return `M150 128 L${(150 + 140 * Math.cos(a)).toFixed(0)} ${(20 + 10 * Math.sin(a)).toFixed(0)}`;
}).join(" ");

function Shell({ part }: { part: Extract<SummerPart, { type: "shell" }> }) {
  const ridges = (from: number, to: number, cx: number, cy: number, r: number, ry: number) =>
    Array.from({ length: Math.floor((to - from) / 15) + 1 }, (_, k) => {
      const a = ((from + k * 15) * Math.PI) / 180;
      return `M${cx} ${cy} L${(cx + r * Math.cos(a)).toFixed(0)} ${(cy - ry * Math.sin(a)).toFixed(0)}`;
    }).join(" ");
  return (
    <div className="scene su-shell">
      <div className="su-clam">
        <svg className="su-bowl-back" viewBox="0 0 300 120" width="300" height="120" aria-hidden="true"><path d="M10 20 Q150 0 290 20 Q150 40 10 20Z" /></svg>
        <span className="su-pearl"><Picture src={part.cover} alt="" round /></span>
        <svg className="su-bowl" viewBox="0 0 300 140" width="300" height="140" aria-hidden="true">
          <path d="M10 10 Q150 30 290 10 Q280 120 150 130 Q20 120 10 10Z" />
          <path className="ridge" d={BOWL_RIDGES} />
        </svg>
        <svg className="su-lid" viewBox="0 0 300 180" width="300" height="180" aria-hidden="true">
          <clipPath id="su-lidcut"><path d="M10 170 Q20 40 150 30 Q280 40 290 170 Q150 150 10 170Z" /></clipPath>
          <path d="M10 170 Q20 40 150 30 Q280 40 290 170 Q150 150 10 170Z" />
          <path className="ridge" clipPath="url(#su-lidcut)" d={ridges(15, 165, 150, 165, 150, 150)} />
          <path className="rim" d="M10 170 Q150 150 290 170" />
        </svg>
      </div>
      <span className="su-name">{part.name}</span>
      <span className="su-by">{part.artist}</span>
      <span className="su-line">{part.line}</span>
    </div>
  );
}

function Lighthouse({ part }: { part: Extract<SummerPart, { type: "lighthouse" }> }) {
  return (
    <div className="scene su-lighthouse">
      <div className="su-tower-box">
        <span className="su-beam"><span className="right" /><span className="left" /></span>
        <svg className="su-tower" viewBox="0 0 160 360" width="160" height="360" aria-hidden="true">
          <path d="M40 360 L55 110 H105 L120 360Z" fill="#fff" />
          {[150, 230, 310].map((y) => (
            <path key={y} fill={SU_CORAL} d={`M${(40 + (y - 110) * 0.06).toFixed(1)} ${y} L${(120 - (y - 110) * 0.06).toFixed(1)} ${y} L${(120 - (y - 70) * 0.06).toFixed(1)} ${y + 40} L${(40 + (y - 70) * 0.06).toFixed(1)} ${y + 40}Z`} />
          ))}
          <rect x="45" y="96" width="70" height="14" fill="oklch(0.3 0.03 260)" />
          <rect x="52" y="30" width="56" height="66" rx="6" fill="oklch(0.25 0.03 260)" />
          <path d="M46 30 L80 0 L114 30Z" fill="oklch(0.6 0.16 30)" />
        </svg>
        <Picture src={part.photo} alt="" className="su-lamp" />
      </div>
      <span className="su-name">{part.name}</span>
      <span className="su-line">{part.line}</span>
    </div>
  );
}

/** Where each scoop sits on the cone in the middle of the box, the first at the bottom, as the phone's: its left,
 * its top and its width */
export function scoopSpots(sizes: number[]): [number, number, number][] {
  let y = 330;
  return sizes.map((size) => {
    const width = 62 + 40 * size;
    y -= width * 0.74;
    return [179 - width / 2, y, width];
  });
}

function Cone({ part }: { part: Extract<SummerPart, { type: "cone" }> }) {
  const spots = scoopSpots(part.scoops.map((scoop) => scoop.size));
  return (
    <div className="scene su-cone">
      <span className="su-wafer" />
      {part.scoops.map((scoop, i) => {
        const [x, y, width] = spots[i];
        return (
          <span key={scoop.n} style={later(300 + i * 300)} className="su-scoop-spot">
            <span className="su-scoop" style={{ left: x, top: y, width, height: width * 0.86, boxShadow: `0 0 0 4px ${FLAVOURS[i]}` }}>
              <Picture src={scoop.cover} alt="" />
            </span>
            {/* The names on either side in turn, so the cone stands in the middle */}
            <span className={`su-scoop-name${i % 2 ? " left" : ""}`}
                  style={i % 2 ? { right: 358 - x + 10, top: y + width * 0.3 } : { left: x + width + 10, top: y + width * 0.3 }}>
              <span>{scoop.n}. {scoop.title}</span><b>{scoop.plays}</b>
            </span>
          </span>
        );
      })}
    </div>
  );
}

/** Where the fireflies glow in their 358 by 450 box, as the phone's */
export const FIREFLY_SPOTS: [number, number][] = [[134, 90], [34, 200], [234, 215], [64, 340], [224, 350]];

function Fireflies({ part }: { part: Extract<SummerPart, { type: "fireflies" }> }) {
  const draw = seasonRandom(4);
  const small = Array.from({ length: 30 }, () => ({ x: draw() * 340, y: draw() * 430, blink: 1.5 + draw() * 1.5, wander: 4 + draw() * 4, start: draw() }));
  return (
    <div className="scene su-fireflies">
      {small.map((fly, i) => (
        <span key={i} className="su-firefly-small" style={{ left: fly.x, top: fly.y,
          animationDuration: `${fly.blink}s, ${fly.wander}s`, animationDelay: `${-fly.start * fly.blink}s, ${-fly.start * fly.wander}s` }} />
      ))}
      {part.flies.map((fly, i) => {
        const [x, y] = FIREFLY_SPOTS[i];
        const glow = 20 + 40 * fly.glow;
        return (
          <span key={fly.name} className="su-firefly" style={{ left: x, top: y, animationDuration: `${5 + i}s, 1000ms`, animationDelay: `0ms, ${500 + i * 400}ms` }}>
            <Picture src={fly.photo} alt="" round className="su-firefly-photo" />
            <span className="su-firefly-glow" style={{ boxShadow: `0 0 0 3px ${SU_FIREFLY}, 0 0 ${glow}px ${glow / 2}px oklch(0.9 0.2 110 / 0.7)` }} />
            <span className="su-firefly-name">{fly.name}</span>
            <span className="su-firefly-plays">{fly.plays}</span>
          </span>
        );
      })}
      <svg className="su-grass" viewBox="0 0 358 60" width="358" height="60" aria-hidden="true">
        {Array.from({ length: 60 }, (_, k) => {
          const x = k * 6;
          return <path key={k} d={`M${x} 60 Q${x + 4} 30 ${x + (k % 3 ? 8 : -6)} ${15 + ((x * 7) % 25)}`} />;
        })}
      </svg>
    </div>
  );
}

/** A fish facing left in a 40 by 24 box */
function Fish({ color, size }: { color: string; size: number }) {
  return (
    <svg viewBox="0 0 40 24" width={size} height={size * 0.6} aria-hidden="true">
      <ellipse cx="16" cy="12" rx="14" ry="9" fill={color} /><path d="M28 12 L40 2 V22Z" fill={color} />
      <circle cx="9" cy="10" r="2" fill="oklch(0.2 0.02 260)" />
    </svg>
  );
}

const FISH_COLORS = [SU_TURQ, SU_SUN, "oklch(0.8 0.08 250)"];

function School({ part }: { part: Extract<SummerPart, { type: "fish" }> }) {
  const draw = seasonRandom(7);
  const small = Array.from({ length: part.small }, () => ({ x: draw() * 420 - 40, y: draw() * 440, color: Math.floor(draw() * 3), seconds: 8 + draw() * 6, start: draw() }));
  const bubbles = Array.from({ length: 20 }, () => ({ x: draw() * 358, size: [4, 6, 8][Math.floor(draw() * 3)], seconds: 5 + draw() * 4, start: draw() }));
  return (
    <div className="scene su-school">
      <span className="su-sea-life">
        {small.map((fish, i) => (
          <span key={i} className="su-fish-small" style={{ left: fish.x, top: fish.y, animationDuration: `${fish.seconds}s`, animationDelay: `${-fish.start * fish.seconds}s` }}>
            <Fish color={FISH_COLORS[fish.color]} size={18} />
          </span>
        ))}
        {bubbles.map((bubble, i) => (
          <span key={`b${i}`} className="su-bubble" style={{ left: bubble.x, width: bubble.size, height: bubble.size, animationDuration: `${bubble.seconds}s`, animationDelay: `${-bubble.start * bubble.seconds}s` }} />
        ))}
      </span>
      {part.fish.map((fish, i) => {
        const [x, y] = FLAKE_SPOTS[i];
        return (
          <span key={fish.name} className={`su-fish${fish.gold ? " gold" : ""}`}
                style={{ left: x + 5, top: y, animationDelay: `${300 + i * 250}ms, 0ms`, animationDuration: `1400ms, ${4000 + (i % 3) * 1000}ms` }}>
            <Fish color={fish.gold ? SU_SUN : [SU_CORAL, SU_TURQ, "oklch(0.8 0.12 330)"][i % 3]} size={60} />
            <span>{fish.name}</span>
          </span>
        );
      })}
      {part.foot && <span className="su-school-foot">{part.foot}</span>}
    </div>
  );
}

function Tide({ part }: { part: Extract<SummerPart, { type: "tide" }> }) {
  const most = Math.max(1, ...part.hours);
  return (
    <div className="scene su-tide">
      <div className="su-columns">
        {part.hours.map((plays, h) => (
          <span key={h} className="su-column">
            <span className="su-water" style={{ height: 6 + (240 * plays) / most, animationDelay: `${300 + h * 50}ms, ${1800 + h * 50}ms`,
                                                  animationDuration: `1400ms, ${2000 + (h % 4) * 300}ms` }} />
          </span>
        ))}
      </div>
      <div className="su-tide-scale"><span>00</span><span>06</span><span>12</span><span>18</span><span>23</span></div>
    </div>
  );
}

function Bottle({ part }: { part: Extract<SummerPart, { type: "bottle" }> }) {
  return (
    <div className="scene su-bottle">
      <div className="su-letter">
        <span className="su-roll" />
        <p className="hand su-dear">{part.dear}</p>
        <p className="hand su-letter-text">{part.text}</p>
        <div className="su-letter-bars">
          {part.bars.map((bar, i) => (
            <span key={bar.label}>
              <span className="su-letter-label">{bar.label}</span>
              <span className={`su-letter-bar${bar.top ? " top" : ""}`} style={{ width: 4 + bar.value * 110, ...later(1200 + i * 150) }} />
              <b>{bar.share}</b>
            </span>
          ))}
        </div>
        <p className="hand su-sign">{part.year}</p>
      </div>
    </div>
  );
}

function Stand({ part }: { part: Extract<SummerPart, { type: "stand" }> }) {
  return (
    <div className="scene su-stand">
      <span className="su-awning" />
      <div className="su-board-row">
        <span className="su-board">
          <span className="hand small">{part.board}</span>
          <span className="hand big">{part.genre}</span>
          <span className="hand">{part.share}</span>
        </span>
        <span className="su-served"><span className="scoop" /><span className="wafer" /></span>
      </div>
      <div className="su-case">
        {part.tubs.map((tub, i) => {
          const width = 70 + 60 * tub.size;
          return (
            <span key={tub.name} className="su-tub-spot" style={later(600 + i * 200)}>
              <span className="su-tub" style={{ width, height: width * 0.5 }}>
                <span style={{ background: `repeating-radial-gradient(ellipse at 40% 45%, ${FLAVOURS[i]} 0 8px, ${FLAVOUR_LIGHT[i]} 8px 11px)` }} />
                <i />
              </span>
              <span className="su-tub-name">{tub.name} {tub.share}</span>
            </span>
          );
        })}
      </div>
      <div className="su-counter">{part.tubs.map((tub, i) => <span key={tub.name} style={{ background: FLAVOURS[i] }} />)}</div>
    </div>
  );
}

function Vacation({ part }: { part: Extract<SummerPart, { type: "vacation" }> }) {
  const open = useOpenDetail();
  const rows = (title: string, list: Row[], target: "artist_key" | "track_key") => (
    <>
      <b className="su-card-title">{title}</b>
      {list.map((row, i) => (
        <button key={row.key} className="clickable" onClick={() => open?.(target, row.key)}>{i + 1}. {row.name} <b>{row.plays}</b></button>
      ))}
    </>
  );
  return (
    <div className="scene su-vacation">
      <div className="su-card">
        <div className="su-card-front">
          <span className="su-card-sun" />
          <Waves color="oklch(0.5 0.11 220)" top={110} amp={8} seconds={6} />
          <span className="su-card-from">{part.from}</span>
          <span className="hand su-card-love">{part.love}</span>
        </div>
        <div className="su-card-back">
          <div className="su-card-lists">
            {rows(part.artists_title, part.artists, "artist_key")}
            {rows(part.songs_title, part.songs, "track_key")}
          </div>
          <div className="su-card-side">
            <span className="su-card-stamp"><b>{part.minutes}</b><span>{part.minutes_caption}</span></span>
            {part.genre && <span className="su-card-genre"><span>{part.genre_caption}</span><b>{part.genre}</b></span>}
          </div>
        </div>
        <p className="su-card-line">{part.line}</p>
      </div>
    </div>
  );
}

export default function SummerPartView({ part }: { part: SummerPart }) {
  switch (part.type) {
    case "sunrise":
      return <Sunrise part={part} />;
    case "shell":
      return <Shell part={part} />;
    case "lighthouse":
      return <Lighthouse part={part} />;
    case "cone":
      return <Cone part={part} />;
    case "fireflies":
      return <Fireflies part={part} />;
    case "fish":
      return <School part={part} />;
    case "tide":
      return <Tide part={part} />;
    case "bottle":
      return <Bottle part={part} />;
    case "stand":
      return <Stand part={part} />;
    case "vacation":
      return <Vacation part={part} />;
  }
}
