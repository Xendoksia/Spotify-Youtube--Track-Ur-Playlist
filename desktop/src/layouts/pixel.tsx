/** The Pixel layout's own drawings (canvas "düzen temaları", Piksel): the tiles'
 * bar of ten squares against the previous period, and the hours as rays of blocks round a pixel clock face. The
 * rest of the layout is its stylesheet (pixel.css). The phone draws the same (layouts/pixel.dart). */

import { useEffect, useRef } from "react";
import { useTexts } from "../i18n";

/** A tile's change against the previous period ("▼ 3%" or "▲ %12") as how full the period is of the previous one */
export function previousShare(text: string, kind: string): number | null {
  const found = text.match(/(\d+(?:[.,]\d+)?)\s*%|%\s*(\d+(?:[.,]\d+)?)/);
  if (kind === "same") return 1;
  if (!found) return null;
  const percent = Number((found[1] ?? found[2]).replace(",", ".")) / 100;
  return kind === "down" ? 1 - percent : 1 + percent;
}

/** Ten squares, as many lit as the period reaches of the previous one, all of them past it */
export function PixelMeter({ share, label }: { share: number; label: string }) {
  const lit = Math.max(0, Math.min(10, Math.round(share * 10)));
  return (
    <span className="px-meter" role="img" aria-label={label}>
      {Array.from({ length: 10 }, (_, index) => <i key={index} className={index < lit ? "on" : ""} style={{ ["--k" as string]: index }} />)}
    </span>
  );
}

const GRID = 64;

/** The hours as a pixel clock face: a clean rim and hub, and for each hour a ray of five 2×2 blocks from the hub,
 * lit as far as its plays reach, the busiest in the page's color. The middle names the busiest hour. */
export function PixelClock({ values, peakLabel }: { values: number[]; peakLabel: string }) {
  const canvas = useRef<HTMLCanvasElement>(null);
  const { number } = useTexts();
  const most = Math.max(...values, 0);
  const peak = values.indexOf(most);
  useEffect(() => {
    const target = canvas.current;
    const context = target?.getContext("2d");
    if (!target || !context) return;
    const style = getComputedStyle(target);
    const color = (name: string) => style.getPropertyValue(name).trim();
    const [lit, mid, dim, rim] = [color("--px-peak"), color("--px-mid"), color("--px-dim"), color("--px-edge")];
    const middle = GRID / 2;
    const step = (2 * Math.PI) / values.length;
    const dot = (x: number, y: number, size: number, fill: string) => {
      context.fillStyle = fill;
      context.fillRect(x, y, size, size);
    };
    context.clearRect(0, 0, GRID, GRID);
    for (let y = 0; y < GRID; y++) {
      for (let x = 0; x < GRID; x++) {
        const distance = Math.hypot(x + 0.5 - middle, y + 0.5 - middle);
        if (Math.abs(distance - 30) < 0.5 || Math.abs(distance - 9) < 0.5) dot(x, y, 1, rim);
      }
    }
    for (let hour = 0; hour < values.length; hour += 6) {
      const angle = hour * step;
      for (const r of [27.5, 28.5]) dot(Math.floor(middle + r * Math.sin(angle)), Math.floor(middle - r * Math.cos(angle)), 1, rim);
    }
    values.forEach((value, hour) => {
      const angle = (hour + 0.5) * step;
      const on = value && most ? Math.max(1, Math.ceil((5 * value) / most)) : 0;
      for (let k = 0; k < 5; k++) {
        const r = 12.2 + k * 3.3;
        dot(Math.round(middle + r * Math.sin(angle) - 1), Math.round(middle - r * Math.cos(angle) - 1), 2,
          k < on ? (hour === peak ? lit : mid) : dim);
      }
    });
  }, [values, most, peak]);
  const hour = `${String(peak).padStart(2, "0")}:00`;
  return (
    <div className="px-clock" role="img" aria-label={`${peakLabel}: ${hour}, ${number(most)}`}>
      <canvas ref={canvas} width={GRID} height={GRID} />
      <span className="px-clock-middle"><b>{hour}</b><small>{peakLabel}</small></span>
      {[0, 6, 12, 18].map((mark) => (
        <span key={mark} className={`px-clock-mark at-${mark}`}>{String(mark).padStart(2, "0")}</span>
      ))}
    </div>
  );
}

/** The navigation's icons drawn on a 12×12 grid ("#" a lit pixel), the same as the phone's (layouts/pixel.dart) */
const PIXEL_ICONS: Record<string, string[]> = {
  stats: ["............", "..........##", "..........##", "......##..##", "......##..##", "..##..##..##",
    "..##..##..##", "..##..##..##", "..##..##..##", "..##..##..##", "############", "............"],
  disc: ["....####....", "..##....##..", ".#........#.", ".#..####..#.", "#..#....#..#", "#..#.##.#..#",
    "#..#.##.#..#", "#..#....#..#", ".#..####..#.", ".#........#.", "..##....##..", "....####...."],
  discover: [".....##.....", ".....##.....", ".....##.....", "....####....", "..########..", "############",
    "############", "..########..", "....####....", ".....##.....", ".....##.....", ".....##....."],
  friends: ["............", "..##.....##.", ".####...####", ".####...####", "..##.....##.", "............",
    ".####...####", "######.#####", "######.#####", "######.#####", "............", "............"],
  account: ["....####....", "...######...", "...######...", "...######...", "....####....", "............",
    "..########..", ".##########.", "############", "############", "############", "............"],
  help: ["...######...", "..##....##..", "..##....##..", "........##..", ".......##...", "......##....",
    ".....##.....", ".....##.....", "............", ".....##.....", ".....##.....", "............"],
  settings: [".....##.....", ".##..##..##.", ".##########.", "..###..###..", ".###....###.", "####....####",
    "####....####", ".###....###.", "..###..###..", ".##########.", ".##..##..##.", ".....##....."],
};

/** A navigation icon as pixels, or null for a name without one */
export function PixelIcon({ name }: { name: string }) {
  const rows = PIXEL_ICONS[name];
  if (!rows) return null;
  const path = rows.flatMap((row, y) => [...row].map((cell, x) => (cell === "#" ? `M${x} ${y}h1v1h-1z` : ""))).join("");
  return (
    <svg className="icon pixel-icon" viewBox="0 0 12 12" shapeRendering="crispEdges" aria-hidden>
      <path d={path} />
    </svg>
  );
}
