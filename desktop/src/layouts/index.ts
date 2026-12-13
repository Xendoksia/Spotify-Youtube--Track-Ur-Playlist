/** The statistics' layouts (api/settings.py LAYOUTS, canvas "düzen temaları"): Classic as the app always looked, the
 * others dressing the statistics and the detail pages from their own stylesheets, scoped by the window's
 * data-layout. The Classic layout alone takes a backdrop (data-backdrop). The phone keeps the same list
 * (layouts/layouts.dart). */

import { useSyncExternalStore } from "react";

export const CLASSIC = "klasik";

const CHANGED = "layout-changed";
const root = document.documentElement;
// The backdrop chosen for Classic, put back when the window returns to it
let backdrop: string | undefined;

/** The previews shown in the settings, one for the light and one for the dark theme */
const previews = import.meta.glob("./previews/*.webp", { eager: true, query: "?url", import: "default" }) as
  Record<string, string>;

export function previewOf(layout: string, dark: boolean): string | undefined {
  return previews[`./previews/${layout}-${dark ? "dark" : "light"}.webp`];
}

function applyBackdrop() {
  if (backdrop && backdrop !== "a" && !root.dataset.layout) root.dataset.backdrop = backdrop;
  else delete root.dataset.backdrop;
}

/** Show the statistics in a layout at once */
export function showLayout(layout: string | undefined) {
  if (layout && layout !== CLASSIC) root.dataset.layout = layout;
  else delete root.dataset.layout;
  applyBackdrop();
  window.dispatchEvent(new Event(CHANGED));
}

/** Show the Classic layout's backdrop at once (the first, "a", is the stylesheet's default) */
export function showBackdrop(chosen: string | undefined) {
  backdrop = chosen;
  applyBackdrop();
}

function subscribe(changed: () => void) {
  window.addEventListener(CHANGED, changed);
  return () => window.removeEventListener(CHANGED, changed);
}

/** The layout the window shows, for the parts a layout draws in its own way */
export function useLayout(): string {
  return useSyncExternalStore(subscribe, () => root.dataset.layout ?? CLASSIC);
}
