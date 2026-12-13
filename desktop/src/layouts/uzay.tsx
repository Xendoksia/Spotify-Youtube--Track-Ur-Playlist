/** The Space opera layout's own parts (canvas "destan temaları", Uzay operası): the opening of a space saga. The
 * period's summary crawls away in yellow into the stars at the page's top, after a jump to light speed when the
 * period changes. The number one song floats over a hologram projector, the artist is a ringed planet, the tiles
 * have a row of console lights and the hours are a radar scope locked on the busiest hour. Its panels, blades of
 * light and the days' targeting display are its stylesheet's (uzay.css). The phone draws the same
 * (layouts/uzay.dart). */

import { useEffect, useRef } from "react";
import { useTexts } from "../i18n";
import Picture from "../components/Picture";
import type { RankChange } from "../components/Change";
import { roman } from "./fantazi";

/** The episode a period is: its month's number, its week of the year or its year, none for all time or picked days */
export function episodeOf(period: string, offset: number, today = new Date()): number | null {
  if (period === "month") return new Date(today.getFullYear(), today.getMonth() - offset, 1).getMonth() + 1;
  if (period === "year") return today.getFullYear() - offset;
  if (period !== "week") return null;
  const day = new Date(Date.UTC(today.getFullYear(), today.getMonth(), today.getDate() - 7 * offset));
  // The ISO week: the one holding that week's Thursday
  day.setUTCDate(day.getUTCDate() + 4 - (day.getUTCDay() || 7));
  const first = Date.UTC(day.getUTCFullYear(), 0, 1);
  return Math.ceil(((day.getTime() - first) / 86_400_000 + 1) / 7);
}

/** A song's name without its edition note, for the crawl ("Sad But True - Remastered 2021" → "Sad But True") */
export function shortTitle(title: string): string {
  return title.replace(/\s+-\s+((\d{4}\s+)?Remaster(ed)?|Live|Mono|Radio Edit|Single Version)\b.*$/i, "");
}

interface Star {
  x: number;
  y: number;
  r: number;
  a: number;
  tint: number;
}

/** The same stars every time: a small generator with a fixed seed */
function starsFor(width: number, height: number): Star[] {
  let seed = 5;
  const next = () => {
    seed = (seed * 16807) % 2147483647;
    return seed / 2147483647;
  };
  return Array.from({ length: Math.round((width * height) / 1300) }, () => ({
    x: next() * width, y: next() * height, r: next() < 0.07 ? 1.2 + next() * 0.7 : 0.4 + next() * 0.6,
    a: 0.3 + next() * 0.7, tint: next(),
  }));
}

/** The stars as dots, or stretched from the middle by `stretch` of their distance to it (the jump) */
function paintStars(canvas: HTMLCanvasElement, stars: Star[], stretch: number) {
  const ratio = Math.min(window.devicePixelRatio || 1, 2);
  const width = canvas.width / ratio;
  const height = canvas.height / ratio;
  const context = canvas.getContext("2d")!;
  context.setTransform(ratio, 0, 0, ratio, 0, 0);
  context.clearRect(0, 0, width, height);
  context.lineCap = "round";
  const cx = width / 2;
  const cy = height * 0.45;
  for (const star of stars) {
    const color = star.tint < 0.08 ? `rgba(255,232,186,${star.a})` : star.tint < 0.18 ? `rgba(186,220,255,${star.a})`
      : `rgba(236,243,255,${star.a})`;
    if (!stretch) {
      context.fillStyle = color;
      context.beginPath();
      context.arc(star.x, star.y, star.r, 0, 7);
      context.fill();
      continue;
    }
    context.strokeStyle = color;
    context.lineWidth = star.r * 1.3;
    context.beginPath();
    context.moveTo(star.x, star.y);
    context.lineTo(star.x + (star.x - cx) * stretch, star.y + (star.y - cy) * stretch);
    context.stroke();
  }
}

/** The crawl's sky: stars drawn once for its size, stretched into streaks and back each time `jump` changes */
function Sky({ jump }: { jump: string }) {
  const canvas = useRef<HTMLCanvasElement>(null);
  const stars = useRef<Star[]>([]);
  useEffect(() => {
    const element = canvas.current!;
    const draw = () => {
      const ratio = Math.min(window.devicePixelRatio || 1, 2);
      const { width, height } = element.getBoundingClientRect();
      if (!width || !height) return;
      element.width = Math.round(width * ratio);
      element.height = Math.round(height * ratio);
      stars.current = starsFor(width, height);
      paintStars(element, stars.current, 0);
    };
    draw();
    const watch = new ResizeObserver(draw);
    watch.observe(element);
    return () => watch.disconnect();
  }, []);
  useEffect(() => {
    const element = canvas.current!;
    if (!stars.current.length || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const start = performance.now();
    let frame = 0;
    const step = (now: number) => {
      const t = now - start;
      if (t < 430) paintStars(element, stars.current, 1.1 * (t / 430) ** 2);
      else if (t < 790) paintStars(element, stars.current, 1.1 * (1 - (t - 430) / 360) ** 2);
      else return paintStars(element, stars.current, 0);
      frame = requestAnimationFrame(step);
    };
    frame = requestAnimationFrame(step);
    return () => cancelAnimationFrame(frame);
  }, [jump]);
  return <canvas ref={canvas} className="uz-sky" aria-hidden />;
}

/** The period's summary crawling away into the stars: the episode, the number one song as its title, and what the
 * period's numbers say. It crawls in again when the period changes (`play`). */
export function Crawl({ play, episode, plays, tracks, artist, track }: {
  play: string;
  episode: number | null;
  plays: number;
  tracks: number;
  artist: { title: string; plays?: number } | null;
  track: { title: string; plays?: number; change?: RankChange | null } | null;
}) {
  const { t, number } = useTexts();
  if (!track || !artist) return null;
  const name = shortTitle(track.title);
  const moved = track.change;
  const last = moved?.kind === "up"
    ? t("layout.uzay.climb", { track: name, count: number(Number(moved.short.slice(1)) || 0) })
    : moved?.kind === "same"
      ? t("layout.uzay.kept", { track: name })
      : t("layout.uzay.first", { track: name, count: number(track.plays ?? 0) });
  return (
    <section className="uz-crawlbox" aria-label={t("layout.uzay.summary")}>
      <Sky jump={play} />
      <div className="uz-fade">
        {/* A new key starts its crawl again */}
        <div className="uz-crawl" key={play}>
          {episode !== null && <small>{t("layout.uzay.episode", { number: roman(episode) })}</small>}
          <b>{name.toUpperCase()}</b>
          <p>
            {t("layout.uzay.crawl", {
              plays: number(plays), tracks: number(tracks), artist: artist.title, count: number(artist.plays ?? 0),
            })}{" "}{last}
          </p>
        </div>
      </div>
    </section>
  );
}

/** Ten console lights, as many lit as the period reaches of the previous one, the last in yellow past it */
export function ConsoleLights({ share, label }: { share: number; label: string }) {
  const lit = Math.max(0, Math.min(10, Math.round(share * 10)));
  return (
    <span className="uz-bank" role="img" aria-label={label}>
      {Array.from({ length: 10 }, (_, k) => (
        <i key={k} className={k < lit ? (share > 1 && k === 9 ? "on over" : "on") : undefined} />
      ))}
    </span>
  );
}

/** The number one song over a hologram projector: its cover as it is, the cone of light under it */
export function Hologram({ image, title }: { image: string; title: string }) {
  return (
    <div className="uz-holo">
      <span className="uz-beam" />
      <span className="uz-emit" />
      <Picture src={image} alt={title} className="hero-picture" />
    </div>
  );
}

/** The ring round the planet: its back half behind the photo, its front half with a moon over it */
function Ring({ front }: { front: boolean }) {
  return (
    <svg className={`uz-ring${front ? " front" : ""}`} viewBox="-62 -58 124 116" aria-hidden>
      <g transform="rotate(-16)">
        <path d={front ? "M-58,0 A58,14 0 0 0 58,0" : "M-58,0 A58,14 0 0 1 58,0"} />
        {front && <circle className="moon" cx="35" cy="11.2" r="3.6" />}
      </g>
    </svg>
  );
}

/** The number one artist as a ringed planet */
export function Planet({ image, title }: { image: string; title: string }) {
  return (
    <div className="uz-planet">
      <Ring front={false} />
      <Picture src={image} alt={title} round className="hero-picture" />
      <Ring front />
    </div>
  );
}

const MIDDLE = 130;

function slice(r0: number, r1: number, a0: number, a1: number): string {
  const at = (r: number, a: number) => `${(MIDDLE + r * Math.sin(a)).toFixed(2)},${(MIDDLE - r * Math.cos(a)).toFixed(2)}`;
  return `M${at(r1, a0)} A${r1},${r1} 0 0 1 ${at(r1, a1)} L${at(r0, a1)} A${r0},${r0} 0 0 0 ${at(r0, a0)} Z`;
}

/** The hours on a radar scope: slices as long as their plays, the sweep arm locked on the busiest in yellow, its
 * hour and plays on the hub */
export function RadarClock({ values }: { values: number[] }) {
  const { t, number } = useTexts();
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  const at = (r: number, a: number) => [MIDDLE + r * Math.sin(a), MIDDLE - r * Math.cos(a)];
  const arm = (peak + 0.5) * step;
  const [ax, ay] = at(122, arm);
  return (
    <svg className="uz-radar" viewBox="-18 -18 296 296" role="img" aria-label={`${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
      <circle className="scope" cx={MIDDLE} cy={MIDDLE} r="124" />
      {[46, 74, 100, 122].map((r) => <circle key={r} className="rg" cx={MIDDLE} cy={MIDDLE} r={r} />)}
      {[0, 1, 2, 3].map((k) => {
        const [x1, y1] = at(32, (k * Math.PI) / 2);
        const [x2, y2] = at(122, (k * Math.PI) / 2);
        return <line key={k} className="rg" x1={x1} y1={y1} x2={x2} y2={y2} />;
      })}
      {values.map((_, hour) => {
        const [x1, y1] = at(117, hour * step);
        const [x2, y2] = at(124, hour * step);
        return <line key={hour} className="tk" x1={x1} y1={y1} x2={x2} y2={y2} />;
      })}
      <g className="sweep">
        {Array.from({ length: 12 }, (_, k) => (
          <path key={k} className="tr" style={{ opacity: 0.24 * (1 - k / 12) }} d={slice(0, 122, arm - (k + 1) * 0.075, arm - k * 0.075)} />
        ))}
        <line className="arm" x1={MIDDLE} y1={MIDDLE} x2={ax} y2={ay} />
      </g>
      {values.map((value, hour) => value ? (
        <path key={hour} className={`sl${hour === peak ? " pk" : ""}`}
              d={slice(34, 34 + (84 * value) / most, hour * step + 0.035, (hour + 1) * step - 0.035)} />
      ) : null)}
      <circle className="hub" cx={MIDDLE} cy={MIDDLE} r="30" />
      <text className="c1" x={MIDDLE} y={MIDDLE + 2}>{`${String(peak).padStart(2, "0")}:00`}</text>
      <text className="c2" x={MIDDLE} y={MIDDLE + 15}>{t("layout.bilet.stamp_plays", { count: number(most) }).toLocaleUpperCase()}</text>
      {[0, 6, 12, 18].map((hour) => {
        const [x, y] = at(138, hour * step);
        return <text key={hour} className="mk" x={x} y={y}>{String(hour).padStart(2, "0")}</text>;
      })}
    </svg>
  );
}
