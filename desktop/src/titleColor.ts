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

/** Keeps the window's buttons on the page's color; put after the pages' scroller, which it watches */
export function TitleColor() {
  useTitleColor();
  return null;
}

function useTitleColor() {
  useEffect(() => {
    let frame = 0;
    let sent: string | null | undefined;
    const update = () => {
      frame = 0;
      const color = cornerColor();
      if (color === sent) return;
      sent = color;
      window.tracker.titleColor(color);
    };
    const later = () => {
      frame ||= requestAnimationFrame(update);
    };
    // A page shown or hidden, a new cover's color, another backdrop or theme; the toolbars' moves on a scroll are not
    const observer = new MutationObserver((records) => {
      if (records.some((record) => !(record.target instanceof HTMLElement && record.target.classList.contains("toolbar")))) later();
    });
    observer.observe(document.documentElement, { attributes: true, attributeFilter: ["data-backdrop", "data-theme"] });
    const content = document.querySelector(".content");
    if (content) observer.observe(content, { subtree: true, childList: true, attributes: true, attributeFilter: ["hidden", "class", "style"] });
    const scheme = matchMedia("(prefers-color-scheme: dark)");
    scheme.addEventListener("change", later);
    later();
    return () => {
      observer.disconnect();
      scheme.removeEventListener("change", later);
      cancelAnimationFrame(frame);
    };
  }, []);
}
