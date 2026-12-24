/** The Woodblock print layout's own parts (canvas "çini ve baskı", Ahşap baskı): an Edo woodblock print and a street.
 * The page's top is a sky in the page's color over a snow-capped mountain, bands of mist, cherry branches in bloom and
 * a band of waves, the number one song a print with a cherry sprig and the seal 一番 (number one), the artist on an
 * open fan, the days waves breaking in white claws and the hours a janome umbrella seen from below. Its noren title,
 * shoji panels, kanji labels and kasuri bars are its stylesheet's (ukiyo.css). The phone draws the same
 * (layouts/ukiyo.dart). No copy of a known print, no flag, sun disc or rays, no real family crest. */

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

function resolved(element: HTMLElement, name: string): string {
  const probe = document.createElement("span");
  probe.style.color = `var(${name})`;
  element.parentElement!.appendChild(probe);
  const color = getComputedStyle(probe).color;
  probe.remove();
  return color;
}

/** The tiles' words in Japanese: plays, time, songs, singers, the first and the last time, the favourite */
export const KANJI: Record<string, string> = {
  plays: "再生", time: "時間", tracks: "曲", artists: "歌手", first: "初回", last: "最終", heard: "曲", favorite: "一番",
};

/** A five petalled cherry blossom, each petal notched at its tip, as SVG path data */
export function blossom(cx: number, cy: number, r: number, turn = 0): string {
  const f = (n: number) => n.toFixed(1);
  let d = "";
  for (let k = 0; k < 5; k++) {
    const a = turn + (k * Math.PI * 2) / 5;
    const point = (radius: number, angle: number) => [cx + radius * Math.cos(angle), cy + radius * Math.sin(angle)];
    const [x1, y1] = point(r * 0.9, a - 0.5), [x2, y2] = point(r, a - 0.12), [xn, yn] = point(r * 0.78, a), [x3, y3] = point(r, a + 0.12), [x4, y4] = point(r * 0.9, a + 0.5);
    d += `M${f(cx)},${f(cy)} Q${f(x1)},${f(y1)} ${f(x2)},${f(y2)} L${f(xn)},${f(yn)} L${f(x3)},${f(y3)} Q${f(x4)},${f(y4)} ${f(cx)},${f(cy)}Z `;
  }
  return d;
}

/** The print behind the page's top: a sky in the page's color fading to paper (bokashi), a snow-capped mountain over
 * bands of mist, cherry branches in full bloom with falling petals, a band of waves (seigaiha) and paper fibres. A moon
 * at night. Drawn once for its size and colors. */
export function PrintGround({ mood }: { mood: string }) {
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
      const dark = getComputedStyle(element).getPropertyValue("--uk-dark").trim() === "1";
      const [sky, ai, paper, sumi, sakura, shu] = ["--uk-mood", "--ai", "--washi", "--sumi", "--sakura", "--shu"].map((name) => resolved(element, name));
      const R = seeded(31);
      const glow = c.createLinearGradient(0, 0, 0, 190);
      glow.addColorStop(0, sky);
      glow.addColorStop(1, "rgba(0,0,0,0)");
      c.globalAlpha = dark ? 0.6 : 0.5;
      c.fillStyle = glow;
      c.fillRect(0, 0, w, 190);
      c.globalAlpha = 1;
      if (dark) {
        c.fillStyle = "rgba(246,239,223,.85)";
        c.beginPath();
        c.arc(w * 0.86, 46, 16, 0, 7);
        c.fill();
      }
      // The mountain, its snow cap ending in a ragged edge
      const px = w * (w > 600 ? 0.66 : 0.8), py = w > 600 ? 54 : 100, half = Math.min(w * 0.4, 300), base = 236;
      c.beginPath();
      c.moveTo(px - half, base);
      c.quadraticCurveTo(px - half * 0.45, base - 40, px - 22, py + 6);
      c.quadraticCurveTo(px, py - 4, px + 22, py + 6);
      c.quadraticCurveTo(px + half * 0.45, base - 40, px + half, base);
      c.closePath();
      c.fillStyle = ai;
      c.globalAlpha = dark ? 0.5 : 0.42;
      c.fill();
      c.globalAlpha = 1;
      c.beginPath();
      c.moveTo(px - 22, py + 6);
      c.quadraticCurveTo(px, py - 4, px + 22, py + 6);
      c.lineTo(px + 36, py + 30);
      for (let k = 0; k < 8; k++) c.lineTo(px + 36 - (k + 1) * 9, py + 30 + (k % 2 ? -8 : 4));
      c.closePath();
      c.fillStyle = dark ? "rgba(241,232,212,.9)" : "#fbf6ea";
      c.fill();
      for (const [y, alpha] of [[178, 0.55], [212, 0.45]]) {
        const mist = c.createLinearGradient(0, y - 10, 0, y + 10);
        mist.addColorStop(0, "rgba(251,246,234,0)");
        mist.addColorStop(0.5, `rgba(251,246,234,${dark ? alpha * 0.35 : alpha})`);
        mist.addColorStop(1, "rgba(251,246,234,0)");
        c.fillStyle = mist;
        c.fillRect(0, y - 10, w, 20);
      }
      // Cherry branches in full bloom: one from each top corner, only the right one on a narrow page
      const bark = dark ? "#b8936c" : "#4a2f1e", pale = dark ? "#f6c9d6" : "#fde4ec";
      const tree = (x0: number, y0: number, dir: number, len: number) => {
        const twigs = [
          [x0, y0, x0 + dir * len * 0.55, y0 + len * 0.22, 5], [x0 + dir * len * 0.3, y0 + len * 0.12, x0 + dir * len * 0.62, y0 + len * 0.02, 2.6],
          [x0 + dir * len * 0.55, y0 + len * 0.22, x0 + dir * len, y0 + len * 0.5, 3.2], [x0 + dir * len * 0.45, y0 + len * 0.18, x0 + dir * len * 0.58, y0 + len * 0.55, 2.2],
          [x0 + dir * len * 0.15, y0 + len * 0.06, x0 + dir * len * 0.22, y0 + len * 0.36, 1.8],
        ];
        c.strokeStyle = bark;
        c.lineCap = "round";
        for (const [x1, y1, x2, y2, width] of twigs) {
          c.lineWidth = width;
          c.beginPath();
          c.moveTo(x1, y1);
          c.quadraticCurveTo((x1 + x2) / 2 + dir * 4, Math.min(y1, y2) - 8, x2, y2);
          c.stroke();
        }
        for (let k = 0; k < Math.round(len / 7); k++) {
          const [x1, y1, x2, y2] = twigs[k % twigs.length], t = 0.15 + R() * 0.85;
          const bx = x1 + (x2 - x1) * t + (R() - 0.5) * 12, by = y1 + (y2 - y1) * t + (R() - 0.5) * 12;
          if (R() < 0.18) {
            c.fillStyle = shu;
            c.globalAlpha = 0.85;
            c.beginPath();
            c.ellipse(bx, by, 2.6, 3.6, R() * 3, 0, 7);
            c.fill();
            c.globalAlpha = 1;
            continue;
          }
          const r = 7 + R() * 6, petals = new Path2D(blossom(bx, by, r, R() * 6));
          c.fillStyle = R() < 0.5 ? sakura : pale;
          c.fill(petals);
          c.strokeStyle = dark ? "rgba(255,255,255,.35)" : "rgba(255,255,255,.9)";
          c.lineWidth = 0.8;
          c.stroke(petals);
          c.fillStyle = dark ? "#c94f6d" : "#d9708c";
          c.beginPath();
          c.arc(bx, by, r * 0.28, 0, 7);
          c.fill();
          c.fillStyle = shu;
          for (let s = 0; s < 5; s++) {
            const a = s * 1.26 + R();
            c.beginPath();
            c.arc(bx + r * 0.45 * Math.cos(a), by + r * 0.45 * Math.sin(a), 0.9, 0, 7);
            c.fill();
          }
        }
      };
      if (w > 600) {
        tree(-12, 14, 1, Math.min(w * 0.5, 300));
        tree(w + 12, 8, -1, Math.min(w * 0.3, 240));
      } else tree(w + 12, 10, -1, Math.min(w * 0.62, 300));
      for (let k = 0; k < Math.round(w / 11); k++) {
        const x = R() * w, y = 30 + R() * 250, s = 3.2 + R() * 3.4;
        c.save();
        c.translate(x, y);
        c.rotate(R() * 6);
        c.globalAlpha = 0.85;
        c.fillStyle = R() < 0.5 ? sakura : pale;
        c.beginPath();
        c.moveTo(0, -s);
        c.quadraticCurveTo(s * 0.9, -s * 0.1, 0, s);
        c.quadraticCurveTo(-s * 0.9, -s * 0.1, 0, -s);
        c.fill();
        c.restore();
      }
      c.globalAlpha = 1;
      // Seigaiha: rows of fans, each painted over the row above
      for (let row = 0; row < 10; row++) {
        const y = 254 + row * 7;
        for (let x = (row % 2) * 7 - 7; x < w + 14; x += 14) {
          c.beginPath();
          c.arc(x, y, 7, Math.PI, 0);
          c.closePath();
          c.fillStyle = paper;
          c.fill();
          c.strokeStyle = ai;
          c.globalAlpha = 0.55;
          c.lineWidth = 0.9;
          for (const r of [7, 5, 3]) {
            c.beginPath();
            c.arc(x, y, r, Math.PI, 0);
            c.stroke();
          }
          c.globalAlpha = 1;
        }
      }
      c.strokeStyle = sumi;
      c.lineWidth = 0.6;
      for (let k = 0; k < (w * h) / 900; k++) {
        const x = R() * w, y = R() * h, l = 4 + R() * 9;
        c.globalAlpha = 0.04 + R() * 0.05;
        c.beginPath();
        c.moveTo(x, y);
        c.quadraticCurveTo(x + l * 0.5, y + (R() - 0.5) * 4, x + l, y + (R() - 0.5) * 3);
        c.stroke();
      }
      c.globalAlpha = 1;
      c.globalCompositeOperation = "destination-in";
      const fade = c.createLinearGradient(0, 0, 0, h);
      fade.addColorStop(0, "#000");
      fade.addColorStop(0.66, "rgba(0,0,0,.6)");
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
  return <canvas ref={canvas} className="uk-sky" aria-hidden />;
}

/** A small cherry sprig in bloom, laid over a print's corner */
function Sprig() {
  return (
    <svg className="uk-sprig" viewBox="0 0 80 60" aria-hidden>
      <path className="br" d="M2 4 Q22 10 38 26 T76 54 M26 15 Q29 5 40 2 M44 32 Q56 26 62 14" />
      <path className="fl" d={blossom(38, 26, 11, 0.3)} />
      <circle className="ey" cx="38" cy="26" r="2.6" />
      <path className="fl b" d={blossom(17, 11, 8.5, 1)} />
      <circle className="ey" cx="17" cy="11" r="2" />
      <path className="fl" d={blossom(62, 44, 9, 0.6)} />
      <circle className="ey" cx="62" cy="44" r="2.1" />
      <path className="fl b" d={blossom(58, 15, 7, 2)} />
      <circle className="ey" cx="58" cy="15" r="1.7" />
      <ellipse className="bud" cx="41" cy="5" rx="2.4" ry="3.4" />
    </svg>
  );
}

/** The number one song as a print in its paper margin, a cherry sprig over its corner and the seal 一番 */
export function Print({ image, title }: { image: string; title: string }) {
  return (
    <div className="uk-print">
      <Sprig />
      <Picture src={image} alt={title} className="hero-picture" />
      <span className="uk-seal" aria-hidden>一番</span>
    </div>
  );
}

/** The number one artist on the paper of an open fan, its folds, guards and pin */
export function Fan({ image, title }: { image: string; title: string }) {
  const cx = 66, cy = 84, outer = 78, inner = 20, a1 = (-160 * Math.PI) / 180, a2 = (-20 * Math.PI) / 180;
  const f = (n: number) => n.toFixed(1);
  const at = (r: number, a: number) => [cx + r * Math.cos(a), cy + r * Math.sin(a)];
  const [i1x, i1y] = at(inner, a1), [o1x, o1y] = at(outer, a1), [o2x, o2y] = at(outer, a2), [i2x, i2y] = at(inner, a2);
  const shape = `M${f(i1x)},${f(i1y)} L${f(o1x)},${f(o1y)} A${outer},${outer} 0 0 1 ${f(o2x)},${f(o2y)} L${f(i2x)},${f(i2y)} A${inner},${inner} 0 0 0 ${f(i1x)},${f(i1y)}Z`;
  return (
    <div className="uk-fan">
      <span style={{ clipPath: `path('${shape}')` }}><Picture src={image} alt={title} className="hero-picture" /></span>
      <svg viewBox="0 0 132 90" aria-hidden>
        {Array.from({ length: 9 }, (_, k) => {
          const a = a1 + ((a2 - a1) * (k + 1)) / 10, [x1, y1] = at(inner, a), [x2, y2] = at(outer, a);
          return <line key={k} className="fold" x1={x1} y1={y1} x2={x2} y2={y2} />;
        })}
        <path className="edge" d={shape} />
        <line className="guard" x1={o1x} y1={o1y} x2={cx} y2={cy + 4} />
        <line className="guard" x1={o2x} y1={o2y} x2={cx} y2={cy + 4} />
        <circle className="pin" cx={cx} cy={cy} r="3.5" />
      </svg>
    </div>
  );
}

/** The days as waves, each as high as its day's plays, breaking in white claws, a snow-capped mountain far behind and
 * a band of seigaiha under them; the highest in the page's color with its day and plays */
export function Waves({ buckets }: { buckets: Bucket[] }) {
  const { number } = useTexts();
  const box = useRef<HTMLDivElement>(null);
  const [width, setWidth] = useState(0);
  const [id] = useState(() => `uk-${Math.random().toString(36).slice(2, 8)}`);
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
  const H = 164;
  const base = 128;
  const top = 34;
  const cw = W / values.length;
  const every = buckets.length > 16 ? Math.ceil(buckets.length / 12) : 1;
  const f = (n: number) => n.toFixed(1);
  const fx = W * 0.78, fw = Math.min(150, W * 0.42);
  return (
    <div className="uk-waves-box" ref={box}>
      {width > 0 && (
        <svg className="uk-waves" width={W} height={H} viewBox={`0 0 ${W} ${H}`} role="img"
             aria-label={buckets[peak] ? (buckets[peak].peak ?? `${buckets[peak].label} · ${number(values[peak])}`) : undefined}>
          <defs>
            <pattern id={id} width="14" height="7" patternUnits="userSpaceOnUse">
              <path className="sea" d="M0,7 a7,7 0 0 1 14,0Z M3,7 a4,4 0 0 1 8,0 M5.5,7 a1.5,1.5 0 0 1 3,0" />
            </pattern>
          </defs>
          <path className="mountain" d={`M${f(fx - fw / 2)},${base} L${f(fx - 14)},${base - 76} Q${f(fx)},${base - 82} ${f(fx + 14)},${base - 76} L${f(fx + fw / 2)},${base} Z`} />
          <path className="snow" d={`M${f(fx - 14)},${base - 76} Q${f(fx)},${base - 82} ${f(fx + 14)},${base - 76} L${f(fx + 22)},${base - 60} l-6,4 -5,-6 -6,7 -5,-7 -6,6 -5,-5 -6,4Z`} />
          {values.map((value, index) => {
            if (index > last) return null;
            const x0 = index * cw + 0.4, w = cw - 0.8;
            if (!value) return <path key={index} className="rip" d={`M${f(x0)},${base - 2} q${f(w / 4)},-3 ${f(w / 2)},0 t${f(w / 2)},0`} />;
            const h = Math.max(8, ((base - top) * value) / most), y = base - h, r = Math.min(w * 0.5, 7);
            const claws = w > 7 ? 3 : 2;
            const right = x0 + w / 2 < W * 0.62;
            return (
              <g key={index}>
                <title>{buckets[index].tooltip}</title>
                <path className={`wave${index === peak ? " pk" : ""}`}
                      d={`M${f(x0)},${base} V${f(y + r)} Q${f(x0)},${f(y)} ${f(x0 + w * 0.55)},${f(y)} Q${f(x0 + w * 1.08)},${f(y + r * 0.1)} ${f(x0 + w)},${f(y + r * 1.2)} V${base} Z`} />
                <path className="foam" d={`M${f(x0 + w * 0.15)},${f(y + r * 0.9)} Q${f(x0 + w * 0.55)},${f(y + r * 0.2)} ${f(x0 + w * 0.92)},${f(y + r * 1.1)}`} />
                {Array.from({ length: claws }, (_, k) => {
                  const cx = x0 + w * (0.38 + k * 0.26), cy = y - 0.5 + k * 1.2, s = Math.max(2, w * 0.13 * 1.35);
                  return <path key={k} className="claw" d={`M${f(cx - s)},${f(cy + s)} Q${f(cx - s)},${f(cy - s * 0.8)} ${f(cx + s * 0.6)},${f(cy - s)} Q${f(cx)},${f(cy - s * 0.2)} ${f(cx + s * 0.3)},${f(cy + s * 0.6)}Z`} />;
                })}
                {index === peak && (
                  <text className="tag" x={x0 + w / 2 + (right ? 9 : -9)} y={y - 7} textAnchor={right ? "start" : "end"}>
                    {(buckets[index].peak ?? `${buckets[index].label} · ${number(value)}`)}
                  </text>
                )}
              </g>
            );
          })}
          <rect x="0" y={base} width={W} height="14" fill={`url(#${id})`} />
          {buckets.map((bucket, index) => index % every === 0 ? (
            <text key={`l${index}`} className="day" x={(index + 0.5) * cw} y={base + 30}>{bucket.label}</text>
          ) : null)}
        </svg>
      )}
    </div>
  );
}

/** The hours as a janome umbrella seen from below: 24 panels, each as long as its hour's plays, indigo and ochre in
 * turn, the busiest in vermilion, the white snake's eye ring, the ribs and their tips, the hour in the middle */
export function Janome({ values }: { values: number[] }) {
  const { t, number } = useTexts();
  const c = 130;
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  const at = (r: number, a: number) => [c + r * Math.sin(a), c - r * Math.cos(a)];
  const f = (n: number) => n.toFixed(1);
  const pt = (r: number, a: number) => at(r, a).map(f).join(",");
  return (
    <svg className="uk-kasa" viewBox="-14 -14 288 288" role="img" aria-label={`${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
      <circle className="canopy" cx={c} cy={c} r="112" />
      {values.map((value, hour) => {
        if (!value) return null;
        const L = 38 + (72 * value) / most, a0 = hour * step + 0.012, a1 = (hour + 1) * step - 0.012;
        return <path key={hour} className={`pn ${hour % 2 ? "b" : "a"}${hour === peak ? " pk" : ""}`}
                     d={`M${pt(34, a0)} L${pt(L, a0)} A${f(L)},${f(L)} 0 0 1 ${pt(L, a1)} L${pt(34, a1)} A34,34 0 0 0 ${pt(34, a0)}Z`} />;
      })}
      <circle className="janome" cx={c} cy={c} r="96" />
      {values.map((_, k) => {
        const [x1, y1] = at(34, k * step), [x2, y2] = at(112, k * step), [tx, ty] = at(114, k * step);
        return (
          <g key={`r${k}`}>
            <line className="rib" x1={x1} y1={y1} x2={x2} y2={y2} />
            <circle className="tip" cx={tx} cy={ty} r="1.6" />
          </g>
        );
      })}
      <circle className="hub" cx={c} cy={c} r="34" />
      <text className="c1" x={c} y={c + 4}>{`${String(peak).padStart(2, "0")}:00`}</text>
      <text className="c2" x={c} y={c + 17}>{t("layout.bilet.stamp_plays", { count: number(most) })}</text>
      {[0, 6, 12, 18].map((hour) => {
        const [x, y] = at(131, hour * step);
        return <text key={hour} className="mk" x={x} y={y}>{String(hour).padStart(2, "0")}</text>;
      })}
    </svg>
  );
}
