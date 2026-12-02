/** The summary's "sky" theme (api/wrapped_sky.py): the song of the month as the moon's phases over its days, the
 * artist as a flower of its songs, the top songs as cover bubbles, the top artists in orbit round the first, the
 * new songs as a night garden, the hours on a day and night clock, the music age as a birthday cake and the genres
 * as a weather report. Drawn at the phone's size (wrapped_sky.dart) and scaled up. Each comes in its own way: the
 * moons wax, the petals open, the bubbles pop and float, the planets fly out to their rings, the flowers grow and
 * sway, the sun goes round to the busiest hour, the tiers stack up under flickering candles and the weather moves. */

import { CSSProperties, useEffect, useRef } from "react";
import { imageUrl } from "../api";
import Picture from "../components/Picture";

export type SkyPart =
  | { type: "moons"; cover: string; name: string; by: string; title: string; text: string; columns: number;
      blank: number; headers: string[]; full: number; cells: { label: string; count: number; value: number }[] }
  | { type: "flower"; photo: string; name: string; title: string;
      petals: { value: number; tone: number; rank: number }[]; songs: { n: number; title: string; plays: string }[];
      albums: { name: string; tone: number }[] }
  | { type: "bubbles"; ties: [number, number][];
      bubbles: { n: number; title: string; artist: string; plays: string; cover: string; size: number; x: number;
        y: number }[] }
  | { type: "orbit"; photo: string; name: string;
      planets: { photo: string; name: string; radius: number; x: number; y: number; gap: string }[] }
  | { type: "garden"; flowers: { cover: string; plays: string; date: string; height: number; bright: boolean }[] }
  | { type: "skyclock"; hours: number[]; peak: number; counts: number[]; columns: number; blank: number;
      busiest: number }
  | { type: "cake"; age: number; tiers: { label: string; share: string; value: number; top: boolean }[] }
  | { type: "weather"; main: Report & { say: string }; others: Report[] };

interface Report {
  icon: string;
  name: string;
  share: string;
  word: string;
}

export const SKY_PARTS = new Set(["moons", "flower", "bubbles", "orbit", "garden", "skyclock", "cake", "weather"]);

const later = (ms: number): CSSProperties => ({ animationDelay: `${ms}ms` });

/** The orbit's turn: once the planets are out on their rings they all go round the first together, so they keep
 * their places to each other, one turn in this long (as the phone's) */
export const ORBIT_TURN_MS = 48000;
/** When they set off, after the last one is out, and how long they take to come up to speed */
export const ORBIT_START_MS = 2000;
export const ORBIT_RAMP_MS = 2000;

/** How far round the planets have turned this long after the slide came, in radians: speeding up smoothly at first */
export function orbitTurn(ms: number): number {
  const going = Math.max(0, ms - ORBIT_START_MS);
  const along = going < ORBIT_RAMP_MS ? (going * going) / (2 * ORBIT_RAMP_MS) : going - ORBIT_RAMP_MS / 2;
  return (along / ORBIT_TURN_MS) * 2 * Math.PI;
}

type Planet = Extract<SkyPart, { type: "orbit" }>["planets"][number];

/** Where a planet's label sits: inside the slide, its photo on its ring */
function planetPlace(x: number, y: number) {
  const left = Math.min(Math.max(x - 60, 0), 358 - 120);
  return { left, top: y - 23, spot: x - left - 23 };
}

/** The top artists in orbit round the first, flying out to their rings and then going round, the labels upright.
 * The story picture keeps them where they came out */
function Orbit({ part }: { part: Extract<SkyPart, { type: "orbit" }> }) {
  const planets = useRef<(HTMLSpanElement | null)[]>([]);
  useEffect(() => {
    if (document.querySelector(".page.wrapped.story") || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const started = performance.now();
    let frame = requestAnimationFrame(function move(now) {
      const turn = orbitTurn(now - started);
      if (turn > 0) {
        part.planets.forEach((p: Planet, i) => {
          const element = planets.current[i];
          if (!element) return;
          const angle = Math.atan2(p.y - 205, p.x - 179) + turn;
          const place = planetPlace(179 + Math.cos(angle) * p.radius, 205 + Math.sin(angle) * p.radius);
          element.style.left = `${place.left}px`;
          element.style.top = `${place.top}px`;
          (element.firstElementChild as HTMLElement).style.marginLeft = `${place.spot}px`;
        });
      }
      frame = requestAnimationFrame(move);
    });
    return () => cancelAnimationFrame(frame);
  }, [part]);
  return (
    <div className="scene scene-orbit">
      {part.planets.map((p, i) => (
        <span key={`r${i}`} className="orbit-ring" style={{ width: p.radius * 2, height: p.radius * 2, left: 179 - p.radius, top: 205 - p.radius, ...later(i * 120) }} />
      ))}
      <span className="orbit-glow" />
      <Picture src={part.photo} alt="" round className="orbit-sun" />
      {part.planets.map((p, i) => {
        const place = planetPlace(p.x, p.y);
        return (
          <span key={p.name} ref={(element) => { planets.current[i] = element; }} className="orbit-planet"
                style={{ left: place.left, top: place.top, "--dx": `${179 - p.x}px`, "--dy": `${205 - p.y}px`, ...later(500 + i * 180) } as CSSProperties}>
            <span className="orbit-photo-spot" style={{ marginLeft: place.spot }}>
              <Picture src={p.photo} alt="" round className="orbit-photo" />
            </span>
            <span className="orbit-name">{p.name}</span>
            <span className="orbit-gap">{p.gap}</span>
          </span>
        );
      })}
    </div>
  );
}

/** The colors of the flower's albums, the garden's flowers and the cake's tiers, as on the phone */
export const SKY_TONES = ["oklch(0.72 0.16 25)", "oklch(0.82 0.13 85)", "oklch(0.7 0.13 250)", "oklch(0.72 0.12 160)",
  "oklch(0.78 0.12 320)"];
const OTHER_TONE = "oklch(0.7 0.04 260)";

const polar = (radius: number, degrees: number): [number, number] => {
  const a = (degrees * Math.PI) / 180;
  return [Math.sin(a) * radius, -Math.cos(a) * radius];
};
const point = ([x, y]: [number, number]) => `${x.toFixed(1)},${y.toFixed(1)}`;

/** A petal from the ring round the photo out to its tip, as on the phone's _petal */
function petal(angle: number, half: number, inner: number, outer: number): string {
  const shoulder = inner + (outer - inner) * 0.72;
  return [
    `M${point(polar(inner, angle - half))}`,
    `L${point(polar(shoulder, angle - half * 1.1))}`,
    `Q${point(polar(outer + 4, angle - half * 0.9))} ${point(polar(outer, angle))}`,
    `Q${point(polar(outer + 4, angle + half * 0.9))} ${point(polar(shoulder, angle + half * 1.1))}`,
    `L${point(polar(inner, angle + half))}`,
    `A${inner} ${inner} 0 0 0 ${point(polar(inner, angle - half))}Z`,
  ].join(" ");
}

/** A moon as full as its day's plays: the dark side slides off as it waxes */
function Moon({ value, label, delay }: { value: number; label: string | null; delay: number }) {
  return (
    <span className={`moon${value > 0 ? "" : " new"}`} style={{ "--glow": value, ...later(delay) } as CSSProperties}>
      <span className="moon-shade" style={{ "--shade": 1 - value, ...later(delay) } as CSSProperties} />
      {label && <span className="moon-count">{label}</span>}
    </span>
  );
}

/** The weather's pictures on a 54 square, drawn alike on the phone (wrapped_sky.dart _WeatherPainter) */
function Cloud({ dx = 0, dy = 0, className = "" }: { dx?: number; dy?: number; className?: string }) {
  return (
    <g className={`w-cloud ${className}`} transform={`translate(${dx} ${dy})`}>
      <circle cx="18" cy="31" r="8" /><circle cx="28" cy="25" r="11" /><circle cx="38" cy="31" r="8" />
      <rect x="18" y="29" width="20" height="10" />
    </g>
  );
}

function Sun({ cx, cy, r, ray, rays, color }: { cx: number; cy: number; r: number; ray: [number, number]; rays: number; color: string }) {
  return (
    <g className="w-sun" style={{ transformOrigin: `${cx}px ${cy}px`, color }}>
      <circle cx={cx} cy={cy} r={r} fill="currentColor" />
      {Array.from({ length: rays }, (_, i) => {
        const a = (i * 360) / rays;
        const [x1, y1] = polar(ray[0], a);
        const [x2, y2] = polar(ray[1], a);
        return <line key={i} x1={cx + x1} y1={cy + y1} x2={cx + x2} y2={cy + y2} stroke="currentColor" strokeWidth="3" strokeLinecap="round" />;
      })}
    </g>
  );
}

const BOLT = "27,36 21,46 28,46 24,54 35,41 28,41 32,36";

export function WeatherIcon({ kind, size }: { kind: string; size: number }) {
  const gold = "oklch(0.88 0.16 85)";
  const drop = "oklch(0.8 0.1 240)";
  let picture;
  switch (kind) {
    case "storm":
      picture = <><Cloud /><polygon className="w-bolt" points={BOLT} fill={gold} /></>;
      break;
    case "lightning":
      picture = <polygon className="w-bolt" points="30,4 16,30 26,30 20,50 40,22 29,22 36,4" fill={gold} />;
      break;
    case "rain":
    case "drizzle":
      picture = (
        <>
          <Cloud />
          <g className="w-drops" stroke={drop} strokeWidth="3" strokeLinecap="round">
            {(kind === "rain" ? [18, 28, 38] : [21, 33]).map((x) => (
              <line key={x} x1={x} y1="43" x2={x - (kind === "rain" ? 3 : 2)} y2={kind === "rain" ? 50 : 48} />
            ))}
          </g>
        </>
      );
      break;
    case "snow":
      picture = <><Cloud /><g className="w-drops" fill="#ffffff">{[[18, 45], [28, 48], [38, 45]].map(([x, y]) => <circle key={x} cx={x} cy={y} r="2.4" />)}</g></>;
      break;
    case "wind":
      picture = (
        <g className="w-wind" stroke="currentColor" strokeWidth="3.5" strokeLinecap="round">
          <line x1="6" y1="18" x2="36" y2="18" /><line x1="6" y1="28" x2="46" y2="28" /><line x1="6" y1="38" x2="28" y2="38" />
          <circle cx="40" cy="14" r="4" fill="none" /><circle cx="44" cy="40" r="4" fill="none" />
        </g>
      );
      break;
    case "fog":
      picture = (
        <g className="w-fog" stroke="currentColor" strokeWidth="3.5" strokeLinecap="round">
          <line x1="8" y1="16" x2="46" y2="16" /><line x1="4" y1="25" x2="50" y2="25" />
          <line x1="10" y1="34" x2="44" y2="34" /><line x1="16" y1="43" x2="38" y2="43" />
        </g>
      );
      break;
    case "sun":
      picture = <Sun cx={27} cy={27} r={10} ray={[15, 21]} rays={8} color={gold} />;
      break;
    case "hot":
      picture = <Sun cx={27} cy={27} r={12} ray={[16, 25]} rays={12} color="oklch(0.78 0.17 55)" />;
      break;
    case "mild":
    case "change":
      picture = (
        <>
          <Sun cx={kind === "mild" ? 36 : 17} cy={17} r={7} ray={[10, 14]} rays={8} color={gold} />
          <Cloud dy={4} />
        </>
      );
      break;
    case "clear":
      picture = (
        <>
          <mask id="w-crescent"><rect width="54" height="54" fill="#fff" /><circle cx="33" cy="21" r="11" fill="#000" /></mask>
          <circle cx="25" cy="28" r="14" fill={gold} mask="url(#w-crescent)" />
          {[[44, 12], [47, 34], [36, 46]].map(([x, y], i) => <circle key={i} className="w-star" cx={x} cy={y} r="1.8" fill="#fff" style={later(i * 500)} />)}
        </>
      );
      break;
    default:
      picture = <><Cloud dx={6} dy={-8} className="back" /><Cloud /></>;
  }
  return <svg className="weather-icon" viewBox="0 0 54 54" width={size} height={size} aria-hidden="true">{picture}</svg>;
}

// The garden's stars, the same on the phone
const GARDEN_STARS: [number, number, number][] = [
  [8, 8, 1], [81, 49, 1.6], [154, 90, 1], [227, 41, 1.6], [300, 92, 1], [33, 33, 1.6], [106, 74, 1], [179, 25, 1.6],
  [252, 66, 1], [58, 58, 1], [131, 9, 1.6], [204, 50, 1], [277, 18, 1.6], [340, 110, 1],
];

export default function SkyPartView({ part }: { part: SkyPart }) {
  switch (part.type) {
    case "moons":
      return (
        <div className="scene scene-moons">
          <div className="moons-head">
            <Picture src={part.cover} alt="" round className="moons-cover" />
            <span className="moons-name"><strong>{part.name}</strong><span>{part.by}</span></span>
          </div>
          <span className="moons-title">{part.title}</span>
          <span className="moons-text">{part.text}</span>
          <div className="moons-grid" style={{ gridTemplateColumns: `repeat(${part.columns}, minmax(0, 1fr))` }}>
            {part.headers.map((header, i) => <span key={`h${i}`} className="moons-day">{header}</span>)}
            {Array.from({ length: part.blank }, (_, i) => <span key={`b${i}`} />)}
            {part.cells.map((cell, i) => (
              <span key={i} className="moon-cell">
                <Moon value={cell.value} label={i === part.full ? String(cell.count) : null} delay={300 + i * 35} />
                <span className="moon-label">{cell.label}</span>
              </span>
            ))}
          </div>
        </div>
      );
    case "flower": {
      const step = 360 / part.petals.length;
      const half = Math.min(step * 0.42, 40);
      return (
        <div className="scene scene-flower">
          <span className="flower-name">{part.name}</span>
          <span className="flower-title">{part.title}</span>
          <div className="flower-bloom">
            <svg viewBox="-179 -179 358 358" role="img" aria-label={part.title}>
              <circle r="70" className="flower-ring" />
              {part.petals.map((p, i) => (
                <path key={i} d={petal(i * step, half, 72, 92 + p.value * 62)} className="flower-petal"
                      fill={p.tone >= 0 ? SKY_TONES[p.tone] : OTHER_TONE} style={later(200 + i * 50)} />
              ))}
              {part.petals.map((p, i) => {
                if (!p.rank) return null;
                const [x, y] = polar(92 + p.value * 62 + 13, i * step);
                return (
                  <g key={`r${i}`} className="flower-rank" style={later(900 + i * 50)}>
                    <circle cx={x} cy={y} r="11" />
                    <text x={x} y={y}>{p.rank}</text>
                  </g>
                );
              })}
            </svg>
            <Picture src={part.photo} alt="" round className="flower-photo" />
          </div>
          <ol className="bubbles-list flower-songs">
            {part.songs.map((song) => <li key={song.n}><strong>{song.n}</strong> {song.title} <span>{song.plays}</span></li>)}
          </ol>
          <div className="flower-albums">
            {part.albums.map((album) => (
              <span key={album.name} className={album.tone === 0 ? "first" : ""}>
                <i style={{ background: album.tone >= 0 ? SKY_TONES[album.tone] : OTHER_TONE }} />{album.name}
              </span>
            ))}
          </div>
        </div>
      );
    }
    case "bubbles":
      return (
        <div className="scene scene-bubbles">
          <div className="bubbles-sky">
            {part.bubbles.map((b, i) => (
              <span key={b.n} className="bubble-spot"
                    style={{ left: b.x - b.size / 2, top: b.y - b.size / 2, width: b.size, height: b.size, ...later(200 + i * 180) }}>
                <span className="bubble" style={{ animationDelay: `${-i * 0.7}s` }}>
                  <Picture src={b.cover} alt="" round className="bubble-cover" />
                  <span className="bubble-pill">{b.n} · {b.plays}</span>
                </span>
              </span>
            ))}
            {part.ties.map(([x, y], i) => <span key={i} className="bubble-tie" style={{ left: x - 14, top: y - 14 }}>=</span>)}
          </div>
          <ol className="bubbles-list">
            {part.bubbles.map((b) => <li key={b.n}><strong>{b.n}</strong> {b.title} <span>{b.artist}</span></li>)}
          </ol>
        </div>
      );
    case "orbit":
      return (
        <Orbit part={part} />
      );
    case "garden": {
      const n = part.flowers.length;
      return (
        <div className="scene scene-garden">
          <svg viewBox="0 0 358 380" role="img" aria-label="">
            {GARDEN_STARS.map(([x, y, r], i) => <circle key={i} cx={x} cy={y} r={r} className="garden-star" style={later((i % 5) * 400)} />)}
            <mask id="garden-moon"><rect width="358" height="380" fill="#fff" /><circle cx="306" cy="48" r="24" fill="#000" /></mask>
            <circle cx="318" cy="56" r="26" className="garden-moon" mask="url(#garden-moon)" />
            <rect x="0" y="330" width="358" height="50" className="garden-ground" />
            {Array.from({ length: 40 }, (_, i) => (
              <line key={i} x1={4 + i * 9} y1="330" x2={4 + i * 9 + (i % 2 ? -3 : 3)} y2={330 - (8 + ((i * 7) % 7))} className="garden-grass" />
            ))}
            {part.flowers.map((f, i) => {
              const x = n > 1 ? 40 + (i * 278) / (n - 1) : 179;
              const head = 330 - (90 + 180 * f.height);
              const bend = i % 2 ? -14 : 14;
              const tone = SKY_TONES[i % SKY_TONES.length];
              return (
                <g key={i} className="garden-grow" style={{ transformOrigin: `${x}px 330px`, ...later(200 + i * 200) }}>
                  <g className="garden-sway" style={{ transformOrigin: `${x}px 330px`, animationDelay: `${-i * 0.8}s` }}>
                    <path d={`M${x} 330 Q${x + bend} ${(330 + head) / 2} ${x} ${head}`} className="garden-stem" />
                    <path d={`M${x + bend / 2} ${head + (330 - head) * 0.6} q 18 -14 30 -4 q -14 10 -30 4z`} className="garden-leaf" />
                    {Array.from({ length: 8 }, (_, k) => {
                      const [px, py] = polar(30, k * 45);
                      return <ellipse key={k} cx={x + px * 0.75} cy={head + py * 0.75} rx="13" ry="9" fill={tone}
                                      transform={`rotate(${k * 45 + 90} ${x + px * 0.75} ${head + py * 0.75})`} />;
                    })}
                    <clipPath id={`garden-cover-${i}`}><circle cx={x} cy={head} r="20" /></clipPath>
                    <circle cx={x} cy={head} r="22" className={f.bright ? "garden-eye bright" : "garden-eye"} />
                    <image href={imageUrl(f.cover)} x={x - 20} y={head - 20} width="40" height="40" clipPath={`url(#garden-cover-${i})`} preserveAspectRatio="xMidYMid slice" />
                  </g>
                </g>
              );
            })}
          </svg>
          {part.flowers.map((f, i) => (
            <span key={i} className={`garden-tag${f.bright ? " bright" : ""}`} style={{ left: (n > 1 ? 40 + (i * 278) / (n - 1) : 179) - 40 }}>
              <strong>{f.plays}</strong>{f.date}
            </span>
          ))}
        </div>
      );
    }
    case "skyclock": {
      const most = Math.max(1, ...part.hours);
      const angle = (hour: number) => (hour / 24) * 360 + 7.5;
      const days = Math.max(1, ...part.counts);
      return (
        <div className="scene scene-skyclock">
          <div className="skyclock-face">
            <span className="skyclock-sky" />
            <svg viewBox="-140 -140 280 280" role="img" aria-label="">
              {part.hours.map((n, h) => (
                <line key={h} x1="0" y1="-64" x2="0" y2={-(68 + (n / most) * 50)} pathLength={1} transform={`rotate(${angle(h)})`}
                      className={h === part.peak ? "skyclock-bar peak" : "skyclock-bar"} style={later(200 + h * 30)} />
              ))}
              <g className="skyclock-sun" style={{ "--turn": `${angle(part.peak)}deg` } as CSSProperties}>
                <circle cx="0" cy="-130" r="9" />
              </g>
              {[["00", 0, -40], ["06", 46, 4], ["12", 0, 48], ["18", -46, 4]].map(([label, x, y]) => (
                <text key={label as string} x={x} y={y} className={`skyclock-hour h${label}`}>{label}</text>
              ))}
            </svg>
          </div>
          <div className="skyclock-days" style={{ gridTemplateColumns: `repeat(${part.columns}, 30px)` }}>
            {Array.from({ length: part.blank }, (_, i) => <span key={`b${i}`} />)}
            {part.counts.map((n, i) => (
              <span key={i} className={`skyclock-day${i === part.busiest ? " busiest" : ""}`}>
                <span style={{ width: n ? 6 + Math.sqrt(n / days) * 16 : 4, height: n ? 6 + Math.sqrt(n / days) * 16 : 4,
                               opacity: n ? 0.4 + (0.6 * n) / days : 0.25, ...later(900 + i * 25) }} />
              </span>
            ))}
          </div>
        </div>
      );
    }
    case "cake": {
      // The cake stands left of the middle, its tiers' tags on the right
      const cx = 140;
      const widths = [280, 236, 192, 148, 110];
      let bottom = 362;
      const tiers = part.tiers.map((tier, i) => {
        const height = 18 + tier.value * 220;
        const y = bottom - height;
        bottom = y;
        return { ...tier, width: widths[i], y, height };
      });
      const crown = tiers[tiers.length - 1].y;
      const digits = String(part.age).split("");
      return (
        <div className="scene scene-cake">
          <svg viewBox="0 -80 400 470" role="img" aria-label="">
            {[[30, 40], [300, 20], [20, 160], [340, 120], [90, -20]].map(([x, y], i) => (
              <path key={i} d={`M${x} ${y} l2 6 6 2 -6 2 -2 6 -2 -6 -6 -2 6 -2z`} className="cake-spark" style={later(i * 300)} />
            ))}
            <ellipse cx={cx} cy="372" rx="160" ry="18" className="cake-plate" />
            {tiers.map((tier, i) => {
              const left = cx - tier.width / 2;
              const body = `oklch(${0.5 + i * 0.08} ${0.09 + (i % 2) * 0.06} ${[40, 60, 10, 90, 300][i]})`;
              const cream = `oklch(${0.86 + i * 0.02} 0.05 ${[50, 70, 10, 90, 300][i]})`;
              return (
                <g key={i} className="cake-tier" style={later(200 + i * 220)}>
                  <rect x={left} y={tier.y} width={tier.width} height={tier.height} fill={body} />
                  <ellipse cx={cx} cy={tier.y + tier.height} rx={tier.width / 2} ry="12" fill={body} />
                  <ellipse cx={cx} cy={tier.y} rx={tier.width / 2} ry="12" fill={cream} />
                  {Array.from({ length: Math.floor(tier.width / 26) }, (_, k) => (
                    <path key={k} d={`M${left + 10 + k * 26} ${tier.y} v ${k % 2 ? 16 : 9} a 5 5 0 0 0 10 0 v -${k % 2 ? 16 : 9}z`} fill={cream} />
                  ))}
                  <line x1={cx + tier.width / 2} y1={tier.y + tier.height / 2} x2={cx + tier.width / 2 + 24} y2={tier.y + tier.height / 2 - 10} className="cake-pin" />
                  <rect x={cx + tier.width / 2 + 22} y={tier.y + tier.height / 2 - 22} width="96" height="22" rx="4" className="cake-tag" />
                  <text x={cx + tier.width / 2 + 30} y={tier.y + tier.height / 2 - 7} className={tier.top ? "cake-tag-text top" : "cake-tag-text"}>
                    {tier.label} {tier.share}
                  </text>
                </g>
              );
            })}
            {digits.map((digit, i) => {
              const x = cx + (i - (digits.length - 1) / 2) * 40;
              return (
                <g key={i} className="cake-candle" style={later(200 + tiers.length * 220 + i * 150)}>
                  <rect x={x - 9} y={crown - 70} width="18" height="64" rx="4" fill={i % 2 ? "oklch(0.8 0.13 340)" : "oklch(0.75 0.13 250)"} />
                  <text x={x} y={crown - 24} className="cake-digit">{digit}</text>
                  <path d={`M${x} ${crown - 98} q 9 14 0 22 q -9 -8 0 -22z`} className="cake-flame" style={{ transformOrigin: `${x}px ${crown - 76}px`, animationDelay: `${-i * 0.4}s` }} />
                </g>
              );
            })}
          </svg>
        </div>
      );
    }
    case "weather":
      return (
        <div className="scene scene-weather">
          <div className="weather-main">
            <WeatherIcon kind={part.main.icon} size={92} />
            <span className="weather-main-text">
              <span className="weather-share">{part.main.share}</span>
              <strong>{part.main.name}</strong>
              <span className="weather-say">{part.main.say}</span>
            </span>
          </div>
          <div className="weather-days" style={{ gridTemplateColumns: `repeat(${Math.max(part.others.length, 1)}, minmax(0, 1fr))` }}>
            {part.others.map((other, i) => (
              <div key={other.name} className="weather-day" style={later(500 + i * 150)}>
                <WeatherIcon kind={other.icon} size={40} />
                <span className="weather-day-share">{other.share}</span>
                <span className="weather-day-name">{other.name}</span>
                <span className="weather-day-word">{other.word}</span>
              </div>
            ))}
          </div>
        </div>
      );
  }
}
