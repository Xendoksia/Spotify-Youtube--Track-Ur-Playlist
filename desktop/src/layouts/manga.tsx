/** The Manga layout's own parts (canvas "dört tema", Manga): a manga page. Its top has focus lines and a band of
 * screen tone, the number ones are drawn at with focus lines and real sound effects (ドン! for the song, ゴゴゴゴ for
 * the artist), the days are screen toned columns with a burst balloon over the busiest and the hours speed lines
 * round a shout balloon. Its ink panels, tone and caption boxes are its stylesheet's (manga.css). The phone draws the
 * same (layouts/manga.dart). */

import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { useTexts } from "../i18n";
import Picture from "../components/Picture";
import type { Bucket } from "../components/ColumnChart";

function seeded(seed: number) {
  return () => {
    seed = (seed * 16807) % 2147483647;
    return seed / 2147483647;
  };
}

/** The ink's color as the browser resolves it, which the canvas can take */
function resolved(element: HTMLElement, name: string): string {
  const probe = document.createElement("span");
  probe.style.color = `var(${name})`;
  element.parentElement!.appendChild(probe);
  const color = getComputedStyle(probe).color;
  probe.remove();
  return color;
}

/** Focus lines from past the top right corner and a band of screen tone behind the page's top, faded downwards.
 * Drawn once for its size and theme. */
export function LinesGround() {
  const canvas = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    const element = canvas.current!;
    const draw = () => {
      const { width: w, height: h } = element.getBoundingClientRect();
      if (!w || !h) return;
      const ratio = Math.min(window.devicePixelRatio || 1, 2);
      element.width = Math.round(w * ratio);
      element.height = Math.round(h * ratio);
      const c = element.getContext("2d")!;
      c.setTransform(ratio, 0, 0, ratio, 0, 0);
      const ink = resolved(element, "--ink");
      const R = seeded(31);
      const cx = w * 0.92, cy = -20;
      c.strokeStyle = ink;
      for (let k = 0; k < 150; k++) {
        const a = Math.PI * (0.5 + R() * 0.62), r0 = 70 + R() * 60, r1 = Math.max(520, w);
        c.globalAlpha = 0.1 + R() * 0.25;
        c.lineWidth = 0.4 + R() * 1.6;
        c.beginPath();
        c.moveTo(cx + r0 * Math.cos(a), cy + r0 * Math.sin(a));
        c.lineTo(cx + r1 * Math.cos(a), cy + r1 * Math.sin(a));
        c.stroke();
      }
      c.globalAlpha = 0.22;
      c.fillStyle = ink;
      for (let y = 0; y < 90; y += 5) {
        for (let x = (y / 5) % 2 ? 2.5 : 0; x < w * 0.55; x += 5) {
          const r = 1.3 * (1 - x / (w * 0.55));
          if (r > 0.2) {
            c.beginPath();
            c.arc(x, y, r, 0, 7);
            c.fill();
          }
        }
      }
      c.globalAlpha = 1;
      c.globalCompositeOperation = "destination-in";
      const fade = c.createLinearGradient(0, 0, 0, h);
      fade.addColorStop(0, "#000");
      fade.addColorStop(0.5, "rgba(0,0,0,.6)");
      fade.addColorStop(1, "rgba(0,0,0,0)");
      c.fillStyle = fade;
      c.fillRect(0, 0, w, h);
      c.globalCompositeOperation = "source-over";
    };
    const frame = requestAnimationFrame(draw);
    const watch = new ResizeObserver(draw);
    watch.observe(element);
    const dark = matchMedia("(prefers-color-scheme: dark)");
    dark.addEventListener("change", draw);
    const theme = new MutationObserver(draw);
    theme.observe(document.documentElement, { attributes: true, attributeFilter: ["data-theme"] });
    return () => {
      cancelAnimationFrame(frame);
      watch.disconnect();
      dark.removeEventListener("change", draw);
      theme.disconnect();
    };
  }, []);
  return <canvas ref={canvas} className="mg-lines" aria-hidden />;
}

/** Focus lines round a point: thin wedges from far out toward it, the way a page points at its hero */
export function FocusLines({ seed, cx, cy, inner }: { seed: number; cx: number; cy: number; inner: number }) {
  const R = seeded(seed);
  const lines = Array.from({ length: 90 }, (_, k) => {
    const a = R() * Math.PI * 2, r0 = inner + R() * 26, r1 = 400;
    return (
      <line key={k} x1={cx + r0 * Math.cos(a)} y1={cy + r0 * Math.sin(a)} x2={cx + r1 * Math.cos(a)} y2={cy + r1 * Math.sin(a)}
            style={{ strokeWidth: 0.4 + R() * 1.6, opacity: 0.25 + R() * 0.55 }} />
    );
  });
  return <svg className="mg-burst" viewBox="0 0 400 160" preserveAspectRatio="xMinYMid slice" aria-hidden>{lines}</svg>;
}

/** A number one's picture in a thick ink border with its sound effect: ドン! over the song, ゴゴゴゴ down the artist's
 * side */
export function MangaPicture({ image, title, round }: { image: string; title: string; round: boolean }) {
  return (
    <div className={`mg-pic${round ? " round" : ""}`}>
      <Picture src={image} alt={title} round={round} className="hero-picture" />
      <span className={`mg-sfx ${round ? "go" : "don"}`} aria-hidden>{round ? "ゴゴゴゴ" : "ドン!"}</span>
    </div>
  );
}

/** The days as screen toned columns in ink, the busiest in the page's color under a burst balloon with its plays, the
 * days to come dots on the ground */
export function MangaColumns({ buckets }: { buckets: Bucket[] }) {
  const { number } = useTexts();
  const box = useRef<HTMLDivElement>(null);
  const [width, setWidth] = useState(0);
  const [id] = useState(() => `mg-${Math.random().toString(36).slice(2, 8)}`);
  useLayoutEffect(() => {
    const element = box.current!;
    const measure = () => setWidth(element.clientWidth);
    measure();
    const watch = new ResizeObserver(measure);
    watch.observe(element);
    return () => watch.disconnect();
  }, []);
  const values = buckets.map((bucket) => bucket.value);
  const most = Math.max(...values, 1);
  const peak = values.indexOf(Math.max(...values));
  let last = values.length - 1;
  while (last >= 0 && !values[last]) last--;
  const W = width || 480;
  const H = 156;
  const base = 136;
  const top = 34;
  const cw = W / values.length;
  const every = buckets.length > 16 ? Math.ceil(buckets.length / 12) : 1;
  let boom = null;
  const columns = values.map((value, index) => {
    const x0 = index * cw + 1.5, w = cw - 3;
    if (index > last) return <circle key={index} className="dot" cx={x0 + w / 2} cy={base - 2} r={0.9} />;
    const h = value ? Math.max(3, ((base - top) * value) / most) : 2;
    if (index === peak && value) {
      const cx = Math.min(Math.max(x0 + w / 2, 30), W - 30), cy = base - h - 18;
      const points = Array.from({ length: 16 }, (_, k) => {
        const a = (k / 16) * Math.PI * 2, r = k % 2 ? 11 : 20;
        return `${(cx + r * 1.5 * Math.cos(a)).toFixed(1)},${(cy + r * Math.sin(a)).toFixed(1)}`;
      }).join(" ");
      boom = (
        <>
          <polygon className="boom" points={points} />
          <text className="boomt" x={cx} y={cy + 4}>{`${number(value)}!`}</text>
        </>
      );
    }
    return (
      <rect key={index} className={`col${index === peak ? " pk" : ""}`} x={x0} y={base - h} width={w} height={h}
            fill={index === peak ? undefined : `url(#${id})`}>
        <title>{buckets[index].tooltip}</title>
      </rect>
    );
  });
  return (
    <div className="mg-cols-box" ref={box}>
      {width > 0 && (
        <svg className="mg-cols" width={W} height={H} viewBox={`0 0 ${W} ${H}`} role="img"
             aria-label={buckets[peak] ? (buckets[peak].peak ?? `${buckets[peak].label} · ${number(values[peak])}`) : undefined}>
          <defs>
            <pattern id={id} width="4" height="4" patternUnits="userSpaceOnUse">
              <rect className="paper" width="4" height="4" />
              <circle className="tone" cx="2" cy="2" r="1.1" />
            </pattern>
          </defs>
          {columns}
          <line className="gd" x1="0" y1={base} x2={W} y2={base} />
          {boom}
          {buckets.map((bucket, index) => index % every === 0 ? (
            <text key={`l${index}`} className="day" x={(index + 0.5) * cw} y={base + 16}>{bucket.label}</text>
          ) : null)}
        </svg>
      )}
    </div>
  );
}

/** The hours as speed lines out from the middle, thicker and longer the busier, the busiest in the page's color, its
 * hour shouted in a balloon */
export function SpeedClock({ values }: { values: number[] }) {
  const { t, number } = useTexts();
  const c = 130;
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  const at = (r: number, a: number) => [c + r * Math.sin(a), c - r * Math.cos(a)];
  // The balloon wide enough that the hour and its words stay inside its points
  const shout = Array.from({ length: 24 }, (_, k) => {
    const a = (k / 24) * Math.PI * 2, r = k % 2 ? 42 : 53;
    return `${(c + r * Math.cos(a)).toFixed(1)},${(c + r * 0.82 * Math.sin(a)).toFixed(1)}`;
  }).join(" ");
  return (
    <svg className="mg-clock" viewBox="-14 -14 288 288" role="img" aria-label={`${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
      {values.map((value, hour) => {
        const a = (hour + 0.5) * step, [x0, y0] = at(58, a), [x1, y1] = at(58 + (value ? (54 * value) / most : 6), a);
        return <line key={hour} className={`ln${hour === peak ? " pk" : ""}`} x1={x0} y1={y0} x2={x1} y2={y1}
                     style={{ strokeWidth: value ? 2 + (7 * value) / most : 1.2 }} />;
      })}
      <polygon className="shout" points={shout} />
      <text className="c1" x={c} y={c + 4}>{`${String(peak).padStart(2, "0")}:00`}</text>
      <text className="c2" x={c} y={c + 18}>{`${t("layout.bilet.stamp_plays", { count: number(most) })}!`}</text>
      {[0, 6, 12, 18].map((hour) => {
        const [x, y] = at(130, hour * step);
        return <text key={hour} className="mk" x={x} y={y}>{String(hour).padStart(2, "0")}</text>;
      })}
    </svg>
  );
}
