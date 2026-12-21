/** The music app songs open in from Discover, the feed and a page's alike songs (music/services.py): chosen on this
 * computer, asked once after signing in and changed in the settings. The backend opens it, the buttons are named
 * after it. */

import { useSyncExternalStore } from "react";
import { useTexts } from "./i18n";

const CHANGED = "open-in-changed";
let service = "spotify";

export function setOpenIn(chosen: string | undefined) {
  if (!chosen) return;
  // The open buttons and the play marks take the app's own color (styles.css [data-open-in])
  document.documentElement.dataset.openIn = chosen;
  if (chosen === service) return;
  service = chosen;
  window.dispatchEvent(new Event(CHANGED));
}

function subscribe(changed: () => void) {
  window.addEventListener(CHANGED, changed);
  return () => window.removeEventListener(CHANGED, changed);
}

/** The app chosen */
export function useOpenIn(): string {
  return useSyncExternalStore(subscribe, () => service);
}

/** "Open in Spotify", "Apple Music'te aç": the open buttons' name for the app chosen */
export function useOpenLabel(): string {
  const { t } = useTexts();
  return t(`discover.open.${useOpenIn()}`);
}
