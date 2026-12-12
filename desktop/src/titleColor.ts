/** The window's buttons on the page's own color: while the statistics show, the color of their backdrop at the top
 * right (styles.css --wash-corner) goes to electron/main.ts for the buttons' background, else the background's. */

import { useEffect } from "react";

const VISIBLE_STATS = ".content > div:not([hidden]) > .stats-page:not([hidden])";

/** A CSS color as #rrggbb, through a canvas, which takes the color() and oklch() forms the styles resolve to */
function hex(color: string): string | null {
  const context = document.createElement("canvas").getContext("2d");
  if (!context) return null;
  context.fillStyle = color;
  context.fillRect(0, 0, 1, 1);
  const [r, g, b] = context.getImageData(0, 0, 1, 1).data;
  return `#${[r, g, b].map((value) => value.toString(16).padStart(2, "0")).join("")}`;
}

function cornerColor(): string | null {
  const page = document.querySelector<HTMLElement>(VISIBLE_STATS);
  if (!page) return null;
  const probe = document.createElement("div");
  probe.style.cssText = "position:absolute;width:0;height:0;background-color:var(--wash-corner)";
  page.appendChild(probe);
  const color = getComputedStyle(probe).backgroundColor;
  probe.remove();
  return hex(color);
}

let frame = 0;
let sent: string | null | undefined;

/** Look at the color again on the next frame: called when the statistics are shown or hidden or take a new cover's
 * color (Overview.tsx, Listening.tsx, App.tsx); only then, as watching the pages for every change made the period
 * changes stutter */
export function refreshTitleColor() {
  frame ||= requestAnimationFrame(() => {
    frame = 0;
    const color = cornerColor();
    if (color === sent) return;
    sent = color;
    window.tracker.titleColor(color);
  });
}

/** Keeps the window's buttons on the page's color while the backdrop or the theme changes */
export function TitleColor() {
  useEffect(() => {
    const observer = new MutationObserver(refreshTitleColor);
    observer.observe(document.documentElement, { attributes: true, attributeFilter: ["data-backdrop", "data-theme"] });
    const scheme = matchMedia("(prefers-color-scheme: dark)");
    scheme.addEventListener("change", refreshTitleColor);
    refreshTitleColor();
    return () => {
      observer.disconnect();
      scheme.removeEventListener("change", refreshTitleColor);
    };
  }, []);
  return null;
}
