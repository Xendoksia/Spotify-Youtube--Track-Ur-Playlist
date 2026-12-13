/** The High fantasy layout's own parts (canvas "destan temaları", Yüksek fantazi): an epic fantasy book's map. The
 * statistics open over a hand drawn map whose seas take the page's color and whose places are named after the
 * period's songs and artists, the number one song sits in a gilt frame under a wax seal, the artist in a medallion
 * lettered in runes, the days are a mountain range and the hours a compass rose. Its cartouches, pennants and Roman
 * numerals are its stylesheet's (fantazi.css). The phone draws the same (layouts/fantazi.dart). */

import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { useTexts } from "../i18n";
import Picture from "../components/Picture";
import type { Bucket, Comparison } from "../components/ColumnChart";

const ROMAN: [number, string][] = [[1000, "M"], [900, "CM"], [500, "D"], [400, "CD"], [100, "C"], [90, "XC"], [50, "L"],
  [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]];

/** A number in Roman numerals (12 → XII) */
export function roman(n: number): string {
  let out = "";
  for (const [value, letters] of ROMAN) {
    while (n >= value) {
      out += letters;
      n -= value;
    }
  }
  return out;
}

/** The ranks shown in Roman numerals, longer ones in digits as they grow too wide */
export const ROMAN_RANKS = 39;

// Elder Futhark, the historical runes, letter by letter; decoration only
const RUNES: Record<string, string> = {
  a: "ᚨ", b: "ᛒ", c: "ᚲ", ç: "ᚲ", d: "ᛞ", e: "ᛖ", f: "ᚠ", g: "ᚷ", ğ: "ᚷ", h: "ᚺ", ı: "ᛁ", i: "ᛁ", j: "ᛃ", k: "ᚲ",
  l: "ᛚ", m: "ᛗ", n: "ᚾ", o: "ᛟ", ö: "ᛟ", p: "ᛈ", q: "ᚲ", r: "ᚱ", s: "ᛊ", ş: "ᛊ", t: "ᛏ", u: "ᚢ", ü: "ᚢ", v: "ᚹ",
  w: "ᚹ", x: "ᚲᛊ", y: "ᛃ", z: "ᛉ",
};

/** A name in runes, letter by letter, words parted by the runic dot */
export function toRunes(text: string): string {
  return text.toLowerCase().replace(/th/g, "ᚦ").replace(/ng/g, "ᛜ").split("")
    .map((letter) => RUNES[letter] ?? (/\s/.test(letter) ? "᛫" : /[ᚦᛜ]/.test(letter) ? letter : ""))
    .join("").replace(/᛫+/g, "᛫").replace(/^᛫|᛫$/g, "");
}

/** The same numbers every time: a small generator with a fixed seed */
function seeded(seed: number) {
  return () => {
    seed = (seed * 16807) % 2147483647;
    return seed / 2147483647;
  };
}

/** Repaints when the window's theme changes (data-theme, or the system's while it follows it) */
function useThemeChange(): number {
  const [turn, setTurn] = useState(0);
  useEffect(() => {
    const again = () => setTurn((n) => n + 1);
    const dark = matchMedia("(prefers-color-scheme: dark)");
    dark.addEventListener("change", again);
    const watch = new MutationObserver(again);
    watch.observe(document.documentElement, { attributes: true, attributeFilter: ["data-theme"] });
    return () => {
      dark.removeEventListener("change", again);
      watch.disconnect();
    };
  }, []);
  return turn;
}

/** The map, the window tall, behind the statistics: grained paper with stains, a sea at the top right and one at the
 * bottom left in the page's color, a lake, two mountain ranges, forests, a river and a dotted road with towers.
 * `places` names the sea, the range, a forest, the lake and the coast. Drawn once for its size and colors. */
export function MapGround({ places, mood }: { places: string[]; mood: string }) {
  const canvas = useRef<HTMLCanvasElement>(null);
  const turn = useThemeChange();
  const { t } = useTexts();
  const names = [
    t("layout.fantazi.sea", { name: places[0] ?? "" }), t("layout.fantazi.mountains", { name: places[1] ?? "" }),
    t("layout.fantazi.forest", { name: places[2] ?? "" }), t("layout.fantazi.lake", { name: places[3] ?? "" }),
    t("layout.fantazi.coast", { name: places[4] ?? "" }),
  ].map((name, k) => (places[k] ? name : ""));
  const key = names.join("|");
  useEffect(() => {
    const element = canvas.current!;
    const draw = () => drawMap(element, key.split("|"));
    // After the page's colors for the new mood are in place
    const frame = requestAnimationFrame(draw);
    const watch = new ResizeObserver(draw);
    watch.observe(element);
    return () => {
      cancelAnimationFrame(frame);
      watch.disconnect();
    };
  }, [key, mood, turn]);
  return <canvas ref={canvas} className="fz-map" aria-hidden />;
}

/** A color variable as the browser resolves it (mixes and all), which the canvas can take */
function resolved(element: HTMLElement, name: string): string {
  const probe = document.createElement("span");
  probe.style.color = `var(${name})`;
  element.parentElement!.appendChild(probe);
  const color = getComputedStyle(probe).color;
  probe.remove();
  return color;
}

function drawMap(canvas: HTMLCanvasElement, names: string[]) {
  const { width: w, height: H } = canvas.getBoundingClientRect();
  if (!w || !H) return;
  const ratio = Math.min(window.devicePixelRatio || 1, 2);
  canvas.width = Math.round(w * ratio);
  canvas.height = Math.round(H * ratio);
  const c = canvas.getContext("2d")!;
  c.setTransform(ratio, 0, 0, ratio, 0, 0);
  const style = getComputedStyle(canvas);
  const ink = resolved(canvas, "--map-ink");
  const fill = resolved(canvas, "--map-fill");
  const wash = resolved(canvas, "--map-wash");
  const hand = style.getPropertyValue("--hand").trim();
  const caps = style.getPropertyValue("--sc").trim();
  const R = seeded(23);
  const u = Math.min(1.5, w / 360);
  c.lineCap = "round";
  c.lineJoin = "round";
  c.strokeStyle = ink;
  c.fillStyle = ink;
  const poly = (points: number[][]) => {
    c.beginPath();
    points.forEach(([x, y], k) => (k ? c.lineTo(x, y) : c.moveTo(x, y)));
  };
  const smooth = (points: number[][]) => {
    c.beginPath();
    c.moveTo(points[0][0], points[0][1]);
    for (let k = 1; k < points.length - 1; k++) {
      c.quadraticCurveTo(points[k][0], points[k][1], (points[k][0] + points[k + 1][0]) / 2, (points[k][1] + points[k + 1][1]) / 2);
    }
    c.lineTo(points[points.length - 1][0], points[points.length - 1][1]);
  };
  // Paper: grain and a few stains
  for (let k = 0, n = (w * H) / 700; k < n; k++) {
    c.globalAlpha = 0.04 + R() * 0.08;
    c.fillRect(R() * w, R() * H, 0.9, 0.9);
  }
  for (let k = 0; k < 6; k++) {
    const x = R() * w, y = R() * H, r = (50 + R() * 110) * u;
    const stain = c.createRadialGradient(x, y, r * 0.2, x, y, r);
    stain.addColorStop(0, ink);
    stain.addColorStop(1, "transparent");
    c.globalAlpha = 0.035;
    c.fillStyle = stain;
    c.beginPath();
    c.arc(x, y, r, 0, 7);
    c.fill();
  }
  c.fillStyle = ink;
  // A coast: the sea side washed, then the shore line and its echoes out to sea
  const coast = (points: number[][], corner: number[][], dx: number, dy: number) => {
    c.globalAlpha = 1;
    c.fillStyle = wash;
    poly([...points, ...corner]);
    c.closePath();
    c.fill();
    for (const [o, a, lw] of [[0, 0.62, 1.3], [1, 0.32, 0.9], [2, 0.2, 0.8], [3, 0.12, 0.7]]) {
      c.globalAlpha = a;
      c.lineWidth = lw;
      poly(points.map(([x, y]) => [x + o * dx, y + o * dy]));
      c.stroke();
    }
    c.fillStyle = ink;
  };
  const wobble = (t: number, f: number, a: number) => a * u * (Math.sin(t * 17 + f) + 0.45 * Math.sin(t * 43 + f * 2));
  const fA = R() * 6;
  const topSea = Array.from({ length: 45 }, (_, k) => {
    const t = k / 44;
    return [w * (0.64 + 0.44 * t ** 1.5) + wobble(t, fA, 10), -10 + 440 * u * t];
  });
  coast(topSea, [[w + 10, 440 * u], [w + 10, -10]], 6 * u, 2 * u);
  const fB = R() * 6;
  const lowSea = Array.from({ length: 45 }, (_, k) => {
    const t = k / 44;
    return [-10 + w * 0.46 * t ** 1.2 + wobble(t, fB, 9), H * 0.64 + (H * 0.36 + 10) * t ** 0.8];
  });
  coast(lowSea, [[-10, H + 10]], -6 * u, 2 * u);
  const waves = (n: number, at: () => number[]) => {
    c.globalAlpha = 0.4;
    c.lineWidth = 0.9;
    for (let k = 0; k < n; k++) {
      const [x, y] = at();
      if (x < 6 || x > w - 6) continue;
      c.beginPath();
      c.arc(x, y, 4 * u, Math.PI * 1.1, Math.PI * 1.9);
      c.arc(x + 7 * u, y, 4 * u, Math.PI * 1.1, Math.PI * 1.9);
      c.stroke();
    }
  };
  waves(8, () => {
    const [x, y] = topSea[4 + Math.floor(R() * 30)];
    return [x + (34 + R() * 60) * u, y - 6 + R() * 12];
  });
  waves(8, () => {
    const [x, y] = lowSea[6 + Math.floor(R() * 34)];
    return [x - (30 + R() * 70) * u, y + 10 + R() * 30];
  });
  // A lake
  const lx = w * 0.74, ly = H * 0.43;
  const lake = Array.from({ length: 24 }, (_, k) => {
    const a = (k / 24) * Math.PI * 2, r = 1 + 0.18 * Math.sin(a * 3 + 1);
    return [lx + 36 * u * r * Math.cos(a), ly + 17 * u * r * Math.sin(a)];
  });
  c.globalAlpha = 1;
  c.fillStyle = wash;
  poly(lake);
  c.closePath();
  c.fill();
  c.fillStyle = ink;
  c.globalAlpha = 0.6;
  c.lineWidth = 1.1;
  poly(lake);
  c.closePath();
  c.stroke();
  // Mountains, back to front, each shaded on its right side
  const hill = (x: number, y: number, s: number) => {
    c.beginPath();
    c.moveTo(x - s, y);
    c.quadraticCurveTo(x - s * 0.55, y - s * 1.05, x, y - s * 1.15);
    c.quadraticCurveTo(x + s * 0.55, y - s, x + s, y);
    c.globalAlpha = 0.9;
    c.fillStyle = fill;
    c.fill();
    c.globalAlpha = 0.62;
    c.lineWidth = 1;
    c.stroke();
    c.globalAlpha = 0.45;
    c.lineWidth = 0.8;
    c.beginPath();
    for (let k = 1; k <= 3; k++) {
      const f = k / 4, sx = x + s * 0.75 * f, sy = y - s * 1.1 * (1 - f) + 1;
      c.moveTo(sx, sy);
      c.lineTo(sx - 2.5 * u, sy + 4 * u);
    }
    c.stroke();
    c.fillStyle = ink;
  };
  const range = (n: number, x0: number, y0: number, x1: number, y1: number, jitter: number, s0: number, s1: number) =>
    Array.from({ length: n }, (_, k) => {
      const t = k / (n - 1);
      return { x: x0 + (x1 - x0) * t + (R() - 0.5) * jitter, y: y0 + (y1 - y0) * t + (R() - 0.5) * jitter, s: (s0 + R() * (s1 - s0)) * u };
    }).sort((a, b) => a.y - b.y).forEach((m) => hill(m.x, m.y, m.s));
  range(16, w * 0.05, H * 0.19, w * 0.52, H * 0.12, 26 * u, 9, 19);
  range(11, w * 0.6, H * 0.7, w * 0.95, H * 0.64, 22 * u, 8, 16);
  // Forests
  const forest = (n: number, x0: number, y0: number, sw: number, sh: number) => {
    for (let k = 0; k < n; k++) {
      const x = x0 + sw * R(), y = y0 + sh * R(), r = (2.2 + R() * 1.4) * u;
      c.globalAlpha = 0.5;
      c.lineWidth = 0.9;
      c.beginPath();
      c.moveTo(x, y + r);
      c.lineTo(x, y + r + 3 * u);
      c.stroke();
      c.beginPath();
      c.arc(x, y, r, 0, 7);
      c.globalAlpha = 0.7;
      c.fillStyle = fill;
      c.fill();
      c.globalAlpha = 0.55;
      c.stroke();
      c.fillStyle = ink;
    }
  };
  forest(30, w * 0.4, H * 0.22, w * 0.22, H * 0.05);
  forest(24, w * 0.1, H * 0.44, w * 0.22, H * 0.05);
  // A river from the upper range to the sea
  const [rx, ry] = topSea[30];
  c.globalAlpha = 0.5;
  c.lineWidth = 1.2;
  smooth([[w * 0.3, H * 0.13], [w * 0.4, H * 0.17], [w * 0.5, H * 0.1], [w * 0.62, H * 0.14], [rx - 20 * u, ry + 6], [rx, ry]]);
  c.stroke();
  // The road, dotted, down the whole map, with two towers on it
  const road = [[w * 0.03, H * 0.27], [w * 0.3, H * 0.31], [w * 0.2, H * 0.52], [w * 0.55, H * 0.55], [w * 0.42, H * 0.8],
    [w * 0.8, H * 0.93], [w * 0.9, H + 20]];
  c.globalAlpha = 0.55;
  c.lineWidth = 1.1;
  c.setLineDash([3 * u, 4 * u]);
  smooth(road);
  c.stroke();
  c.setLineDash([]);
  const tower = (x: number, y: number) => {
    c.globalAlpha = 0.9;
    c.fillStyle = fill;
    c.fillRect(x - 4 * u, y - 11 * u, 8 * u, 11 * u);
    c.fillStyle = ink;
    c.globalAlpha = 0.65;
    c.lineWidth = 1;
    poly([[x - 4 * u, y], [x - 4 * u, y - 13 * u], [x - 2 * u, y - 13 * u], [x - 2 * u, y - 11 * u], [x + 2 * u, y - 11 * u],
      [x + 2 * u, y - 13 * u], [x + 4 * u, y - 13 * u], [x + 4 * u, y]]);
    c.stroke();
    poly([[x, y - 11 * u], [x, y - 18 * u], [x + 5 * u, y - 16.5 * u], [x, y - 15 * u]]);
    c.stroke();
  };
  tower(road[2][0], road[2][1]);
  tower(road[4][0], road[4][1]);
  // The places' names
  const label = (text: string, x: number, y: number, size: number, turn: number, capitals: boolean) => {
    if (!text) return;
    c.save();
    c.translate(x, y);
    c.rotate(turn);
    c.globalAlpha = 0.62;
    c.fillStyle = ink;
    c.textAlign = "center";
    c.font = capitals ? `500 ${size * u}px ${caps}` : `italic ${size * u}px ${hand}`;
    if (capitals && "letterSpacing" in c) (c as unknown as { letterSpacing: string }).letterSpacing = `${(0.18 * size * u).toFixed(1)}px`;
    c.fillText(text, 0, 0);
    c.restore();
  };
  label(names[0], (topSea[8][0] + w) / 2 + 6 * u, w > 600 ? 72 : 90, 11.5, 0.05, true);
  label(names[1], w * 0.3, H * 0.1, 12.5, -0.12, false);
  label(names[2], w * 0.52, H * 0.3, 12, 0.04, false);
  label(names[3], lx, ly + 34 * u, 11.5, 0, false);
  label(names[4], w * 0.2, H * 0.9, 12, -0.1, false);
}

/** A blob of wax, its edge a little uneven, pressed with "I" */
export function Seal() {
  const R = seeded(41);
  const points = Array.from({ length: 18 }, (_, k) => {
    const a = (k / 18) * Math.PI * 2, r = 17 + (R() - 0.5) * 3.2 + (k === 5 ? 2.6 : 0);
    return [20 + r * Math.cos(a), 20 + r * Math.sin(a)];
  });
  let d = `M${((points[17][0] + points[0][0]) / 2).toFixed(1)},${((points[17][1] + points[0][1]) / 2).toFixed(1)}`;
  points.forEach(([x, y], k) => {
    const [nx, ny] = points[(k + 1) % 18];
    d += ` Q${x.toFixed(1)},${y.toFixed(1)} ${((x + nx) / 2).toFixed(1)},${((y + ny) / 2).toFixed(1)}`;
  });
  return (
    <svg className="fz-seal" viewBox="0 0 40 40" aria-hidden>
      <path className="wax" d={`${d}Z`} />
      <ellipse className="hi" cx="15" cy="13" rx="7" ry="4.5" transform="rotate(-30 15 13)" />
      <circle className="rim" cx="20" cy="20" r="11.5" />
      <text x="20" y="20.5">I</text>
    </svg>
  );
}

/** The number one song in a gilt frame, sealed */
export function GiltFrame({ image, title }: { image: string; title: string }) {
  return (
    <div className="fz-gilt">
      <Picture src={image} alt={title} className="hero-picture" />
      <Seal />
    </div>
  );
}

let medals = 0;

/** The number one artist in a medallion, their name in runes round it */
export function Medallion({ image, title }: { image: string; title: string }) {
  const [id] = useState(() => `fz-ring-${++medals}`);
  const r = 49;
  const length = 2 * Math.PI * r;
  const word = `${toRunes(title)}᛭`;
  const text = word.repeat(Math.max(2, Math.round(length / (word.length * 7.2))));
  return (
    <div className="fz-medal">
      <svg viewBox="0 0 120 120" aria-hidden>
        <defs><path id={id} d={`M60,60 m-${r},0 a${r},${r} 0 1,1 ${2 * r},0 a${r},${r} 0 1,1 -${2 * r},0`} /></defs>
        <circle className="band" cx="60" cy="60" r={r} />
        <circle className="o" cx="60" cy="60" r="57" />
        <circle className="i" cx="60" cy="60" r="41" />
        <text className="rn"><textPath href={`#${id}`} textLength={(length - 3).toFixed(1)} lengthAdjust="spacing">{text}</textPath></text>
      </svg>
      <Picture src={image} alt={title} round className="hero-picture" />
    </div>
  );
}

/** The days as a mountain range on the map, each later day in front: as high as its plays, the highest flagged with
 * its day and plays, days without plays a tuft of grass and the empty days at the end a dotted road. The previous
 * period's range is a faint dashed ridge behind. */
export function MountainRange({ buckets, comparison }: { buckets: Bucket[]; comparison?: Comparison | null }) {
  const { number } = useTexts();
  const box = useRef<HTMLDivElement>(null);
  const [width, setWidth] = useState(0);
  useLayoutEffect(() => {
    const element = box.current!;
    const measure = () => setWidth(element.clientWidth);
    measure();
    const watch = new ResizeObserver(measure);
    watch.observe(element);
    return () => watch.disconnect();
  }, []);
  const values = buckets.map((bucket) => bucket.value);
  const before = comparison?.previous.map((bucket) => bucket?.value ?? 0) ?? [];
  const most = Math.max(...values, ...before, 1);
  const peak = values.indexOf(Math.max(...values));
  // The empty days after the last played one are the road ahead
  let last = values.length - 1;
  while (last >= 0 && !values[last]) last--;
  const W = width || 480;
  const H = 150;
  const base = 124;
  const top = 34;
  const cw = W / values.length;
  const R = seeded(7);
  const every = buckets.length > 16 ? Math.ceil(buckets.length / 12) : 1;
  const ridge = (value: number, cx: number, jitter: number) => {
    const h = ((base - top) * value) / most, bw = cw * (1.15 + (1.05 * value) / most), px = cx + jitter, py = base - h;
    return {
      d: `M${(cx - bw).toFixed(1)},${base} Q${(cx - bw * 0.62).toFixed(1)},${(base - h * 0.86).toFixed(1)} ${px.toFixed(1)},${py.toFixed(1)} `
        + `Q${(cx + bw * 0.6).toFixed(1)},${(base - h * 0.8).toFixed(1)} ${(cx + bw).toFixed(1)},${base}`,
      h, bw, px, py,
    };
  };
  return (
    <div className="fz-range-box" ref={box}>
      {width > 0 && (
        <svg className="fz-range" key={buckets.map((bucket) => bucket.label).join()} width={W} height={H + 8}
             viewBox={`0 -8 ${W} ${H + 8}`} role="img"
             aria-label={buckets[peak] ? `${buckets[peak].label} · ${number(values[peak])}` : undefined}>
          {before.map((value, index) => value ? (
            <path key={`b${index}`} className="before" d={ridge(value, (index + 0.5) * cw, 0).d} />
          ) : null)}
          <line className="gd" x1="0" y1={base} x2={W} y2={base} />
          {values.map((value, index) => {
            const cx = (index + 0.5) * cw;
            const jitter = (R() - 0.5) * cw * 0.4;
            if (index > last) return <circle key={index} className="road" cx={cx} cy={base - 3} r="0.95" />;
            if (!value) {
              return <path key={index} className="tuft" d={`M${cx - 2.6},${base} l-.8,-3.6 M${cx},${base} l0,-4.6 M${cx + 2.6},${base} l.8,-3.6`} />;
            }
            const { d, h, bw, px, py } = ridge(value, cx, jitter);
            const strokes = Math.max(1, Math.round(h / 9));
            let hatch = "";
            for (let k = 1; k <= strokes; k++) {
              const f = k / (strokes + 1), sx = px + (cx + bw - px) * (1 - (1 - f) ** 1.6) * 0.82, sy = py + (base - py) * f * 0.92;
              hatch += `M${sx.toFixed(1)},${sy.toFixed(1)} l${(-3 - 3 * f).toFixed(1)},${Math.min(8, base - sy - 1).toFixed(1)} `;
            }
            const flagged = index === peak;
            const right = px < W * 0.62;
            return (
              <g key={index}>
                <path className={`mt${flagged ? " pk" : ""}`} pathLength={1} style={{ ["--k" as string]: index }} d={`${d} Z`}>
                  <title>{buckets[index].tooltip}</title>
                </path>
                <path className="ht" d={hatch} />
                {flagged && (
                  <>
                    <line className="pole" x1={px} y1={py} x2={px} y2={py - 15} />
                    <path className="flag" d={`M${px.toFixed(1)},${(py - 15).toFixed(1)} l10,2.6 l-3,2.2 l3,2.4 l-10,.4 Z`} />
                    <text className="note" x={px + (right ? 15 : -6)} y={py - 10} textAnchor={right ? "start" : "end"}>
                      {`${buckets[index].label} · ${number(value)}`}
                    </text>
                  </>
                )}
              </g>
            );
          })}
          {buckets.map((bucket, index) => index % every === 0 ? (
            <text key={`l${index}`} className="day" x={(index + 0.5) * cw} y={base + 18}>{bucket.label}</text>
          ) : null)}
        </svg>
      )}
    </div>
  );
}

/** The hours as a compass rose: a fixed star of four and eight points under 24 points as long as their hours' plays,
 * each half ink and half paper, the busiest in red, midnight at north */
export function CompassRose({ values }: { values: number[] }) {
  const { t, number } = useTexts();
  const c = 130;
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  const at = (r: number, a: number) => [c + r * Math.sin(a), c - r * Math.cos(a)];
  const f = (p: number[]) => `${p[0].toFixed(1)},${p[1].toFixed(1)}`;
  const star = (n: number, length: number, half: number, name: string) => Array.from({ length: n }, (_, k) => {
    const a = (k * 2 * Math.PI) / n;
    const tip = at(length, a), left = at(half, a - Math.PI / n), right = at(half, a + Math.PI / n);
    return (
      <g key={`${name}${k}`} className={name}>
        <path d={`M${c},${c} L${f(left)} L${f(tip)} Z`} />
        <path className="lt4" d={`M${c},${c} L${f(tip)} L${f(right)} Z`} />
      </g>
    );
  });
  return (
    <>
      <svg className="fz-rose" viewBox="-16 -16 292 292" role="img" aria-label={`${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
        <circle className="rim" cx={c} cy={c} r="118" />
        <circle className="rim2" cx={c} cy={c} r="112" />
        {Array.from({ length: 72 }, (_, k) => {
          const a = (k * Math.PI) / 36;
          const [x1, y1] = at(k % 3 ? 114.5 : 112, a);
          const [x2, y2] = at(118, a);
          return <line key={k} className="deg" x1={x1} y1={y1} x2={x2} y2={y2} />;
        })}
        {star(8, 74, 13, "card8")}
        {star(4, 108, 19, "card4")}
        <circle className="ring" cx={c} cy={c} r="26" />
        {values.map((value, hour) => {
          const a = (hour + 0.5) * step;
          const length = value ? 30 + (76 * value) / most : 22;
          const dir = [Math.sin(a), -Math.cos(a)], side = [Math.cos(a), Math.sin(a)];
          const b = [c + 12 * dir[0], c + 12 * dir[1]];
          const left = [b[0] - side[0] * 5.6, b[1] - side[1] * 5.6], right = [b[0] + side[0] * 5.6, b[1] + side[1] * 5.6];
          const tip = at(length, a);
          return (
            <g key={hour} className={`pt${hour === peak ? " pk" : ""}`} style={{ ["--k" as string]: hour }}>
              <path className="lt" d={`M${c},${c} L${f(tip)} L${f(right)} Z`} />
              <path className="dk" d={`M${c},${c} L${f(left)} L${f(tip)} Z`} />
            </g>
          );
        })}
        <circle className="hub" cx={c} cy={c} r="9" />
        <circle className="dot" cx={c} cy={c} r="2.4" />
        {[0, 6, 12, 18].map((hour) => {
          const [x, y] = at(132, hour * step);
          return <text key={hour} className="mk" x={x} y={y}>{String(hour).padStart(2, "0")}</text>;
        })}
      </svg>
      <p className="fz-note">{t("layout.fantazi.note", { hour: `${String(peak).padStart(2, "0")}:00`, count: number(most) })}</p>
    </>
  );
}
