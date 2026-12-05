import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import App from "./App";
import { ShareCardPage } from "./pages/Share";
import { WrappedStory } from "./pages/Wrapped";
import type { ShareDesign } from "./components/ShareCard";
import "./styles.css";

const SEARCH = new URLSearchParams(location.search);
const STORY = SEARCH.get("story");
const CARD = SEARCH.get("card") as ShareDesign | null;

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    {/* A hidden window drawing one summary slide as a story picture (electron/main.ts storyPicture) */}
    {STORY ? <WrappedStory id={STORY} slide={Number(SEARCH.get("slide") ?? 0)} mark={SEARCH.get("mark") !== "0"} />
      // Or a period's share card (electron/main.ts cardPicture)
      : CARD ? <ShareCardPage design={CARD} period={SEARCH.get("period") ?? "week"} offset={Number(SEARCH.get("offset") ?? 0)} />
      : <App />}
  </StrictMode>,
);
