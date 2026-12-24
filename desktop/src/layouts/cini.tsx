/** The Tiles and marbling layout's own parts (canvas "çini ve baskı", Çini ve Ebru): Iznik tiles and ebru paper. The
 * page's top is ebru marbled in the page's color, the number one song in a pointed window arch, the artist in a
 * shemse of twelve lobes, the days a wall of tiles with a tulip on the highest and the hours a shemse of 24 petals.
 * Its glazed tiles, zencerek borders and cartouches are its stylesheet's (cini.css). The phone draws the same
 * (layouts/cini.dart). */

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

/** Ebru behind the page's top: paint dropped on size, each drop pushing every earlier one outward
 * (p' = C + (p − C)·√(1 + r²/|p − C|²)), then the tray combed in waves (gel-git), faded downwards. The same pattern
 * every time, drawn once for its size and colors. */
export function EbruGround({ mood }: { mood: string }) {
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
      const dark = getComputedStyle(element).getPropertyValue("--ci-dark").trim() === "1";
      const [page, cobalt, glaze, turq, coral, gold, paper] =
        ["--ci-mood", "--cobalt", "--glaze-2", "--turq", "--coral", "--gold", "--ebru-paper"].map((name) => resolved(element, name));
      const colors = [page, cobalt, glaze, turq, page, cobalt, glaze];
      const R = seeded(31);
      const drops: { points: number[][]; color: string }[] = [];
      const count = Math.round((w * h) / 7000) + 16;
      for (let k = 0; k < count; k++) {
        const cx = R() * w, cy = R() * h * 0.85, r = (12 + R() * 40) * (w > 600 ? 1.35 : 1);
        for (const drop of drops) {
          for (const p of drop.points) {
            const dx = p[0] - cx, dy = p[1] - cy, f = Math.sqrt(1 + (r * r) / (dx * dx + dy * dy || 1e-6));
            p[0] = cx + dx * f;
            p[1] = cy + dy * f;
          }
        }
        const points = Array.from({ length: 64 }, (_, j) => {
          const a = (j / 64) * Math.PI * 2;
          return [cx + r * Math.cos(a), cy + r * Math.sin(a)];
        });
        drops.push({ points, color: R() < 0.08 ? (k % 2 ? gold : coral) : colors[k % colors.length] });
      }
      for (const drop of drops) {
        for (const p of drop.points) {
          p[0] += 11 * Math.sin(p[1] / 23);
          p[1] += 4 * Math.sin(p[0] / 37);
        }
      }
      c.fillStyle = paper;
      c.fillRect(0, 0, w, h);
      c.lineWidth = 0.6;
      for (const drop of drops) {
        c.beginPath();
        drop.points.forEach(([x, y], j) => (j ? c.lineTo(x, y) : c.moveTo(x, y)));
        c.closePath();
        c.globalAlpha = 0.92;
        c.fillStyle = drop.color;
        c.fill();
        c.globalAlpha = dark ? 0.22 : 0.14;
        c.strokeStyle = dark ? "#000" : "#1c2433";
        c.stroke();
      }
      c.globalAlpha = 1;
      c.globalCompositeOperation = "destination-in";
      const fade = c.createLinearGradient(0, 0, 0, h);
      fade.addColorStop(0, "#000");
      fade.addColorStop(0.55, "rgba(0,0,0,.6)");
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
  return <canvas ref={canvas} className="ci-ebru" aria-hidden />;
}

/** A pointed window arch the size of its box, as a clip path */
function arch(w: number, h: number): string {
  const f = (n: number) => n.toFixed(1);
  return `path('M0,${h} V${f(h * 0.42)} C0,${f(h * 0.2)} ${f(w * 0.32)},${f(h * 0.08)} ${w / 2},0 C${f(w * 0.68)},${f(h * 0.08)} ${w},${f(h * 0.2)} ${w},${f(h * 0.42)} V${h} Z')`;
}

/** The number one song in a pointed window arch edged in gold and cobalt */
export function ArchWindow({ image, title }: { image: string; title: string }) {
  return (
    <div className="ci-arch" style={{ clipPath: arch(88, 110) }}>
      <i style={{ clipPath: arch(82, 104) }} />
      <span style={{ clipPath: arch(74, 96) }}><Picture src={image} alt={title} className="hero-picture" /></span>
    </div>
  );
}

/** The number one artist in a shemse: twelve gold lobes round a cobalt ring */
export function Shemse({ image, title }: { image: string; title: string }) {
  const c = 54;
  return (
    <div className="ci-shemse">
      <svg viewBox="0 0 108 108" aria-hidden>
        {Array.from({ length: 12 }, (_, k) => {
          const a = (k / 12) * Math.PI * 2;
          return <circle key={k} className="lobe" cx={c + 45 * Math.cos(a)} cy={c + 45 * Math.sin(a)} r="9" />;
        })}
        <circle className="ring" cx={c} cy={c} r="46" />
        <circle className="edge" cx={c} cy={c} r="41" />
      </svg>
      <Picture src={image} alt={title} round className="hero-picture" />
    </div>
  );
}

/** A tulip, its foot at 0,0, one unit tall */
const TULIP = "M0,0 C-.48,-.06 -.5,-.58 -.34,-.92 L-.16,-.6 L0,-1 L.16,-.6 L.34,-.92 C.5,-.58 .48,-.06 0,0Z";

/** The days as a wall of glazed tiles, a column a day as high as its plays, a coral tulip on the highest with its day
 * and plays; days without plays a line of grout, the days to come left bare */
export function TileWall({ buckets }: { buckets: Bucket[] }) {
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
  const most = Math.max(...values, 1);
  const peak = values.indexOf(Math.max(...values));
  let last = values.length - 1;
  while (last >= 0 && !values[last]) last--;
  const W = width || 480;
  const H = 150;
  const base = 126;
  const top = 32;
  const cw = W / values.length;
  const s = Math.max(5, Math.min(cw - 2.5, 12));
  const every = buckets.length > 16 ? Math.ceil(buckets.length / 12) : 1;
  return (
    <div className="ci-wall-box" ref={box}>
      {width > 0 && (
        <svg className="ci-wall" width={W} height={H} viewBox={`0 0 ${W} ${H}`} role="img"
             aria-label={buckets[peak] ? (buckets[peak].peak ?? `${buckets[peak].label} · ${number(values[peak])}`) : undefined}>
          <line className="gd" x1="0" y1={base + 0.75} x2={W} y2={base + 0.75} />
          {values.map((value, index) => {
            if (index > last) return null;
            const x0 = index * cw + (cw - s) / 2;
            if (!value) return <rect key={index} className="grout" x={x0} y={base - 2} width={s} height={2} />;
            const tiles = Math.max(1, Math.round(((base - top) * value) / most / (s + 1)));
            const cx = x0 + s / 2, ty = base - tiles * (s + 1) - 1, size = Math.max(12, s * 1.5), right = cx < W * 0.62;
            return (
              <g key={index}>
                <title>{buckets[index].tooltip}</title>
                {Array.from({ length: tiles }, (_, k) => {
                  const y = base - (k + 1) * (s + 1);
                  return (
                    <g key={k}>
                      <rect className={`tl ${k % 2 ? "b" : "a"}${index === peak ? " pk" : ""}`} x={x0} y={y} width={s} height={s} rx={0.8} />
                      <circle className="dt" cx={x0 + s / 2} cy={y + s / 2} r={s * 0.17} />
                    </g>
                  );
                })}
                {index === peak && (
                  <>
                    <path className="tulip" transform={`translate(${cx} ${ty}) scale(${size})`} d={TULIP} />
                    <text className="tag" x={cx + (right ? size * 0.55 + 4 : -size * 0.55 - 4)} y={ty - size * 0.45} textAnchor={right ? "start" : "end"}>
                      {(buckets[index].peak ?? `${buckets[index].label} · ${number(value)}`)}
                    </text>
                  </>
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

/** The hours as a shemse of 24 petals, each as long as its hour's plays, cobalt and turquoise in turn, the busiest in
 * coral, round a hub of twelve gold lobes that holds the hour */
export function ShemseClock({ values }: { values: number[] }) {
  const { t, number } = useTexts();
  const c = 130;
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  const at = (r: number, a: number) => [c + r * Math.sin(a), c - r * Math.cos(a)];
  const f = (n: number) => n.toFixed(1);
  return (
    <svg className="ci-rose" viewBox="-14 -14 288 288" role="img" aria-label={`${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
      <circle className="rim" cx={c} cy={c} r="116" />
      {values.map((_, k) => {
        const [x, y] = at(121, k * step);
        return <circle key={`b${k}`} className="bead" cx={x} cy={y} r="1.7" />;
      })}
      {values.map((value, hour) => {
        const a = (hour + 0.5) * step;
        if (!value) {
          const [x, y] = at(52, a);
          return <circle key={hour} className="z" cx={x} cy={y} r="2.2" />;
        }
        const L = 52 + (58 * value) / most, mid = (46 + L) / 2;
        const [px, py] = at(46, a), [tx, ty] = at(L, a), [lx, ly] = at(mid, a - 0.13), [rx, ry] = at(mid, a + 0.13);
        return <path key={hour} className={`pt ${hour % 2 ? "b" : "a"}${hour === peak ? " pk" : ""}`}
                     d={`M${f(px)},${f(py)} Q${f(lx)},${f(ly)} ${f(tx)},${f(ty)} Q${f(rx)},${f(ry)} ${f(px)},${f(py)}Z`} />;
      })}
      {Array.from({ length: 12 }, (_, k) => {
        const [x, y] = at(40, (k / 12) * Math.PI * 2);
        return <circle key={`l${k}`} className="lobe" cx={x} cy={y} r="7" />;
      })}
      <circle className="hub" cx={c} cy={c} r="40" />
      <text className="c1" x={c} y={c + 4}>{`${String(peak).padStart(2, "0")}:00`}</text>
      <text className="c2" x={c} y={c + 19}>{t("layout.bilet.stamp_plays", { count: number(most) })}</text>
      {[0, 6, 12, 18].map((hour) => {
        const [x, y] = at(134, hour * step);
        return <text key={hour} className="mk" x={x} y={y}>{String(hour).padStart(2, "0")}</text>;
      })}
    </svg>
  );
}
