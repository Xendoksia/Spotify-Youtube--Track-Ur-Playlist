/** The Wizard school layout's own parts (canvas "dört tema", Büyücülük okulu): a school's great hall. Its top is an
 * enchanted ceiling of stars with floating candles, the number one song a portrait in a gilt frame, the artist on the
 * front page of a newspaper, the days candles and the hours an astronomical clock. Its banners, frames and score
 * tubes are its stylesheet's (buyu.css). The phone draws the same (layouts/buyu.dart). */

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

/** The ceiling behind the page's top: stars, and candles floating with a glow round their flames, faded downwards.
 * Drawn once for its size and theme. */
export function HallGround() {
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
      const dark = getComputedStyle(element).getPropertyValue("--hall-dark").trim() === "1";
      const R = seeded(31);
      for (let k = 0; k < (w * h) / 1400; k++) {
        c.fillStyle = dark ? `rgba(255,240,210,${0.2 + R() * 0.6})` : `rgba(255,252,240,${0.35 + R() * 0.5})`;
        c.beginPath();
        c.arc(R() * w, R() * h * 0.8, R() * 1.1 + 0.3, 0, 7);
        c.fill();
      }
      for (let k = 0; k < Math.round(w / 34); k++) {
        const x = 12 + R() * (w - 24), y = 40 + R() * (h - 120), s = 0.7 + R() * 0.6;
        const glow = c.createRadialGradient(x, y - 10 * s, 0, x, y - 10 * s, 22 * s);
        glow.addColorStop(0, dark ? "rgba(255,200,110,.35)" : "rgba(255,200,110,.45)");
        glow.addColorStop(1, "rgba(255,200,110,0)");
        c.fillStyle = glow;
        c.beginPath();
        c.arc(x, y - 10 * s, 22 * s, 0, 7);
        c.fill();
        c.fillStyle = "rgba(250,242,222,.95)";
        c.fillRect(x - 2.5 * s, y - 4 * s, 5 * s, 18 * s);
        c.fillStyle = "#ffc857";
        c.beginPath();
        c.ellipse(x, y - 8 * s, 2 * s, 4 * s, 0, 0, 7);
        c.fill();
      }
      c.globalCompositeOperation = "destination-in";
      const fade = c.createLinearGradient(0, 0, 0, h);
      fade.addColorStop(0, "#000");
      fade.addColorStop(0.6, "rgba(0,0,0,.6)");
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
  return <canvas ref={canvas} className="bu-sky" aria-hidden />;
}

/** The number one song as a portrait in a thick gilt frame */
export function GiltPortrait({ image, title }: { image: string; title: string }) {
  return <div className="bu-frame"><Picture src={image} alt={title} className="hero-picture" /></div>;
}

/** The number one artist on the front page of the school's newspaper: its masthead, the photo, a headline */
export function NightPost({ image, title }: { image: string; title: string }) {
  const { t } = useTexts();
  return (
    <div className="bu-paper">
      <span className="mast">{t("layout.buyu.paper")}</span>
      <Picture src={image} alt={title} round className="hero-picture" />
      <span className="head">{t("layout.buyu.headline", { name: title })}</span>
    </div>
  );
}

/** The days as candles, as tall as the day's plays, the tallest lit brighter with its day and plays; days without
 * plays a burnt down stub, the days to come left bare */
export function Candles({ buckets }: { buckets: Bucket[] }) {
  const { number } = useTexts();
  const box = useRef<HTMLDivElement>(null);
  const [width, setWidth] = useState(0);
  const [id] = useState(() => `bu-${Math.random().toString(36).slice(2, 8)}`);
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
  const H = 168;
  const base = 146;
  const top = 44;
  const cw = W / values.length;
  const every = buckets.length > 16 ? Math.ceil(buckets.length / 12) : 1;
  return (
    <div className="bu-candles-box" ref={box}>
      {width > 0 && (
        <svg className="bu-candles" width={W} height={H} viewBox={`0 0 ${W} ${H}`} role="img"
             aria-label={buckets[peak] ? (buckets[peak].peak ?? `${buckets[peak].label} · ${number(values[peak])}`) : undefined}>
          <defs>
            <linearGradient id={`${id}f`} x1="0" y1="1" x2="0" y2="0">
              <stop offset="0" stopColor="#ff9a2e" />
              <stop offset=".6" stopColor="#ffd166" />
              <stop offset="1" stopColor="#fff4c2" />
            </linearGradient>
          </defs>
          <line className="gd" x1="0" y1={base} x2={W} y2={base} />
          {values.map((value, index) => {
            if (index > last) return null;
            const cx = (index + 0.5) * cw, w = Math.max(3, cw * 0.5);
            if (!value) return <rect key={index} className="stub" x={cx - w / 2} y={base - 4} width={w} height={4} rx={1} />;
            const h = Math.max(10, ((base - top) * value) / most), y = base - h, f = 5 + (5 * value) / most;
            const right = cx < W * 0.62;
            return (
              <g key={index}>
                <title>{buckets[index].tooltip}</title>
                <rect className={`wax${index === peak ? " pk" : ""}`} x={cx - w / 2} y={y} width={w} height={h} rx={1} />
                <line className="wick" x1={cx} y1={y} x2={cx} y2={y - 3} />
                {index === peak && <circle className="halo" cx={cx} cy={y - f} r={f * 2.4} />}
                <path className="flame" fill={`url(#${id}f)`}
                      d={`M${cx},${y - 2} c${-f * 0.45},0 ${-f * 0.4},${-f * 1.1} 0,${-f * 1.9} c${f * 0.4},${f * 0.8} ${f * 0.45},${f * 1.9} 0,${f * 1.9}z`} />
                {index === peak && (
                  <text className="tag" x={cx + (right ? 9 : -9)} y={y - f * 2} textAnchor={right ? "start" : "end"}>
                    {(buckets[index].peak ?? `${buckets[index].label} · ${number(value)}`)}
                  </text>
                )}
              </g>
            );
          })}
          {buckets.map((bucket, index) => index % every === 0 ? (
            <text key={`l${index}`} className="day" x={(index + 0.5) * cw} y={base + 17}>{bucket.label}</text>
          ) : null)}
        </svg>
      )}
    </div>
  );
}

/** The hours on an astronomical clock: gold rings round a band in the page's color, every other hour numbered, a ray
 * per hour as long as its plays, the busiest in the page's color, the moon in the middle */
export function AstroClock({ values }: { values: number[] }) {
  const { t, number } = useTexts();
  const c = 130;
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  const at = (r: number, a: number) => [c + r * Math.sin(a), c - r * Math.cos(a)];
  const f = (n: number) => n.toFixed(1);
  return (
    <>
      <svg className="bu-astro" viewBox="-14 -14 288 288" role="img" aria-label={`${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
        <circle className="rim" cx={c} cy={c} r="118" />
        <circle className="band" cx={c} cy={c} r="104" />
        <circle className="rim2" cx={c} cy={c} r="96" />
        {values.map((_, hour) => {
          if (hour % 2) return null;
          const [x, y] = at(104, (hour + 0.5) * step);
          return <text key={`n${hour}`} className="num" x={x} y={y}>{hour + 1}</text>;
        })}
        {values.map((value, hour) => {
          if (!value) return null;
          const a = (hour + 0.5) * step, [tx, ty] = at(46 + (64 * value) / most, a), [lx, ly] = at(40, a - 0.1), [rx, ry] = at(40, a + 0.1);
          return <path key={hour} className={`ray${hour === peak ? " pk" : ""}`} d={`M${f(lx)},${f(ly)} L${f(tx)},${f(ty)} L${f(rx)},${f(ry)}Z`} />;
        })}
        <circle className="hub" cx={c} cy={c} r="38" />
        <path className="moon" d={`M${c + 6},${c - 14} a15,15 0 1,0 0,28 a11,11 0 1,1 0,-28z`} />
        {[0, 6, 12, 18].map((hour) => {
          const [x, y] = at(132, hour * step);
          return <text key={hour} className="mk" x={x} y={y}>{String(hour).padStart(2, "0")}</text>;
        })}
      </svg>
      <p className="bu-note">{t("layout.fantazi.note", { hour: `${String(peak).padStart(2, "0")}:00`, count: number(most) })}</p>
    </>
  );
}
