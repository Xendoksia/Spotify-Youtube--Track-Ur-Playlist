/** The Cyberpunk layout's own parts (canvas "dört tema", Siberpunk): a rainy neon city. The page's top is a city at
 * night with neon signs and rain, the number one song a neon sign mirrored on the wet street, the artist an ID card
 * with a chip and a barcode, the days towers mirrored on the street and the hours a ring of neon tubes. Its glass
 * panels, glitched numbers and data bars are its stylesheet's (siber.css). The phone draws the same
 * (layouts/siber.dart). */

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

/** A color variable as the browser resolves it, which the canvas can take */
function resolved(element: HTMLElement, name: string): string {
  const probe = document.createElement("span");
  probe.style.color = `var(${name})`;
  element.parentElement!.appendChild(probe);
  const color = getComputedStyle(probe).color;
  probe.remove();
  return color;
}

/** The city behind the page's top: colored haze, two rows of towers with lit windows and upright neon signs, rain,
 * faded downwards. Drawn once for its size and colors. */
export function CityGround({ mood }: { mood: string }) {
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
      const dark = getComputedStyle(element).getPropertyValue("--city-dark").trim() === "1";
      const [pink, cyan, acid, sign] = ["--neon-a", "--neon-b", "--acid", "--sign"].map((name) => resolved(element, name));
      const R = seeded(31);
      for (const [x, color] of [[w * 0.15, pink], [w * 0.85, cyan], [w * 0.5, sign]] as const) {
        const haze = c.createRadialGradient(x, 150, 10, x, 150, 240);
        haze.addColorStop(0, color);
        haze.addColorStop(1, "transparent");
        c.globalAlpha = dark ? 0.35 : 0.25;
        c.fillStyle = haze;
        c.fillRect(0, 0, w, h);
      }
      c.globalAlpha = 1;
      for (const [layer, low, high] of [[0, 90, 190], [1, 50, 140]]) {
        let x = -10;
        while (x < w) {
          const bw = 16 + R() * 36, bh = low + R() * (high - low), y = 280 - bh + layer * 40;
          c.fillStyle = dark ? (layer ? "#140a28" : "#1f1240") : (layer ? "#3b2c5c" : "#6a5b8e");
          c.globalAlpha = dark ? 1 : 0.55;
          c.fillRect(x, y, bw, h - y);
          for (let wy = y + 5; wy < h - 4; wy += 7) {
            for (let wx = x + 3; wx < x + bw - 3; wx += 5) {
              if (R() < (dark ? 0.25 : 0.16)) {
                c.fillStyle = R() < 0.5 ? pink : acid;
                c.globalAlpha = dark ? 0.6 : 0.45;
                c.fillRect(wx, wy, 2, 3);
              }
            }
          }
          if (R() < 0.3) {
            const color = R() < 0.5 ? pink : cyan;
            c.globalAlpha = 1;
            c.shadowColor = color;
            c.shadowBlur = dark ? 10 : 4;
            c.fillStyle = color;
            c.fillRect(x + 3, y + 8, 4, 30 + R() * 30);
            c.shadowBlur = 0;
          }
          x += bw + 2;
        }
      }
      c.globalAlpha = 1;
      c.strokeStyle = dark ? "rgba(170,200,255,.2)" : "rgba(40,30,80,.14)";
      c.lineWidth = 1;
      for (let k = 0; k < (w * h) / 700; k++) {
        const x0 = R() * w, y0 = R() * h, l = 8 + R() * 16;
        c.beginPath();
        c.moveTo(x0, y0);
        c.lineTo(x0 - l * 0.25, y0 + l);
        c.stroke();
      }
      c.globalCompositeOperation = "destination-in";
      const fade = c.createLinearGradient(0, 0, 0, h);
      fade.addColorStop(0, "#000");
      fade.addColorStop(0.7, "rgba(0,0,0,.6)");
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
  }, [mood]);
  return <canvas ref={canvas} className="sb-city" aria-hidden />;
}

/** A number as a machine reads it, in hexadecimal (436 → 0x1B4) */
export function hexOf(value: number): string {
  return `0x${Math.round(value).toString(16).toUpperCase().padStart(3, "0")}`;
}

/** The number one song on a neon sign, its picture mirrored on the wet street under it */
export function NeonSign({ image, title }: { image: string; title: string }) {
  return <div className="sb-sign"><Picture src={image} alt={title} className="hero-picture" /></div>;
}

/** The number one artist on an ID card: the photo, a chip, a barcode from their name and a number */
export function IdCard({ image, title }: { image: string; title: string }) {
  const key = [...title].reduce((h, c) => Math.imul(h ^ c.charCodeAt(0), 16777619), 2166136261) >>> 0;
  const narrow = 1 + (key % 3);
  const wide = narrow + 2 + ((key >> 3) % 3);
  return (
    <div className="sb-id">
      <span className="chip" />
      <Picture src={image} alt={title} round className="hero-picture" />
      <span className="bars" style={{ ["--w1" as string]: `${narrow}px`, ["--w2" as string]: `${wide}px` }} />
      <small>ID {String(key % 100000).padStart(5, "0")}</small>
    </div>
  );
}

/** The days as towers with lit windows, mirrored on the wet street; the highest with an antenna and its day and plays,
 * the empty days at the end bare lots */
export function Skyline({ buckets }: { buckets: Bucket[] }) {
  const { number } = useTexts();
  const box = useRef<HTMLDivElement>(null);
  const [width, setWidth] = useState(0);
  const [id] = useState(() => `sb-${Math.random().toString(36).slice(2, 8)}`);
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
  const H = 160;
  const base = 118;
  const top = 24;
  const cw = W / values.length;
  const R = seeded(9);
  const every = buckets.length > 16 ? Math.ceil(buckets.length / 12) : 1;
  const towers = values.map((value, index) => {
    const x0 = index * cw + 1, w = cw - 2;
    if (index > last) return <rect key={index} className="lot" x={x0} y={base - 2} width={w} height={2} />;
    const h = value ? Math.max(8, ((base - top) * value) / most) : 4;
    const y = base - h;
    const windows = [];
    for (let wy = y + 4; wy < base - 4; wy += 6) {
      for (let wx = x0 + 2; wx < x0 + w - 2.5; wx += 4) {
        windows.push(<rect key={`${wx},${wy}`} className={`win${R() < 0.38 ? " off" : ""}`} x={wx} y={wy} width={1.8} height={2.4} />);
      }
    }
    return (
      <g key={index}>
        <title>{buckets[index].tooltip}</title>
        <rect className={`bld${index === peak ? " pk" : ""}`} x={x0} y={y} width={w} height={h} />
        {windows}
      </g>
    );
  });
  const peakH = Math.max(8, ((base - top) * values[peak]) / most);
  const px = peak * cw + cw / 2;
  const right = px < W * 0.62;
  return (
    <div className="sb-skyline-box" ref={box}>
      {width > 0 && (
        <svg className="sb-skyline" width={W} height={H + 6} viewBox={`0 -6 ${W} ${H + 6}`} role="img"
             aria-label={buckets[peak] ? (buckets[peak].peak ?? `${buckets[peak].label} · ${number(values[peak])}`) : undefined}>
          <defs>
            <clipPath id={`${id}c`}><rect x="0" y={base} width={W} height={24} /></clipPath>
            <linearGradient id={`${id}g`} x1="0" y1="0" x2="0" y2="1">
              <stop offset="0" stopColor="#fff" />
              <stop offset="1" stopColor="#fff" stopOpacity="0" />
            </linearGradient>
            <mask id={`${id}m`}><rect x="0" y={base} width={W} height={24} fill={`url(#${id}g)`} /></mask>
          </defs>
          {towers}
          {/* The wet street mirrors the towers under the line */}
          <g className="wet" clipPath={`url(#${id}c)`} mask={`url(#${id}m)`}>
            <g transform={`translate(0 ${2 * base}) scale(1 -1)`}>{towers}</g>
          </g>
          <line className="gd" x1="0" y1={base} x2={W} y2={base} />
          {values[peak] > 0 && (
            <>
              <line className="ant" x1={px} y1={base - peakH} x2={px} y2={base - peakH - 12} />
              <circle className="blink" cx={px} cy={base - peakH - 13} r="2.2" />
              <text className="tag" x={px + (right ? 8 : -8)} y={base - peakH - 8} textAnchor={right ? "start" : "end"}>
                {(buckets[peak].peak ?? `${buckets[peak].label} · ${number(values[peak])}`)}
              </text>
            </>
          )}
          {buckets.map((bucket, index) => index % every === 0 ? (
            <text key={`l${index}`} className="day" x={(index + 0.5) * cw} y={base + 36}>{bucket.label}</text>
          ) : null)}
        </svg>
      )}
    </div>
  );
}

/** The hours as a ring of neon tubes, pink and cyan in turn, thicker and further out the busier, the busiest in acid
 * yellow, its hour on a neon sign in the middle */
export function NeonRing({ values }: { values: number[] }) {
  const { t, number } = useTexts();
  const c = 130;
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  const at = (r: number, a: number) => [c + r * Math.sin(a), c - r * Math.cos(a)];
  return (
    <svg className="sb-ring" viewBox="-14 -14 288 288" role="img" aria-label={`${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
      <circle className="rim" cx={c} cy={c} r="62" />
      <circle className="dash" cx={c} cy={c} r="56" />
      <circle className="rim" cx={c} cy={c} r="120" />
      {values.map((value, hour) => {
        const r = 70 + 44 * (value / most);
        const width = value ? 3 + (7 * value) / most : 1.2;
        const [x0, y0] = at(r, hour * step + 0.06);
        const [x1, y1] = at(r, (hour + 1) * step - 0.06);
        const d = `M${x0.toFixed(1)},${y0.toFixed(1)} A${r.toFixed(1)},${r.toFixed(1)} 0 0 1 ${x1.toFixed(1)},${y1.toFixed(1)}`;
        const tone = `${hour % 2 ? "a" : "b"}${hour === peak ? " pk" : ""}`;
        return (
          <g key={hour}>
            {value > 0 && <path className={`glow ${tone}`} style={{ strokeWidth: width + 7 }} d={d} />}
            <path className={`tube ${tone}`} style={{ strokeWidth: width, opacity: value ? 1 : 0.3 }} d={d} />
          </g>
        );
      })}
      <text className="c1" x={c} y={c + 6}>{`${String(peak).padStart(2, "0")}:00`}</text>
      <text className="c2" x={c} y={c + 24}>{t("layout.bilet.stamp_plays", { count: number(most) }).toLocaleUpperCase()}</text>
      {[0, 6, 12, 18].map((hour) => {
        const [x, y] = at(134, hour * step);
        return <text key={hour} className="mk" x={x} y={y}>{String(hour).padStart(2, "0")}</text>;
      })}
    </svg>
  );
}
