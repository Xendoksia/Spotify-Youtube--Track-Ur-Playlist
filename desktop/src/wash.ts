/** The statistics pages' backdrop under their toolbar (styles.css --wash), for the overview and the detail pages. */

import { useEffect, useRef } from "react";

/** The toolbar stays at the top while the page scrolls under it: it is told how far down the page it is
 * (--wash-y), so it shows the very part of the page's color wash under it instead of a band of the wash's top.
 * Only the toolbar repaints on a scroll. */
export function useWashUnder() {
  const toolbar = useRef<HTMLElement>(null);
  useEffect(() => {
    const bar = toolbar.current;
    const page = bar?.parentElement;
    const scroller = bar?.closest(".content");
    if (!bar || !page || !scroller) return;
    let frame = 0;
    const place = () => {
      frame = 0;
      const y = bar.getBoundingClientRect().top - page.getBoundingClientRect().top;
      bar.style.setProperty("--wash-y", `${y}px`);
      // Stuck once it has moved down the page: then it covers what scrolls under it
      bar.classList.toggle("stuck", y > 1);
    };
    const scrolled = () => {
      frame ||= requestAnimationFrame(place);
    };
    scroller.addEventListener("scroll", scrolled, { passive: true });
    window.addEventListener("resize", scrolled);
    place();
    return () => {
      scroller.removeEventListener("scroll", scrolled);
      window.removeEventListener("resize", scrolled);
      cancelAnimationFrame(frame);
    };
  }, []);
  return toolbar;
}
