/** Asked once on this computer after signing in (api/settings.py browser_question): whether songs played in a web
 * browser are recorded too. Windows lets any browser's music be read without a permission, so a yes only turns the
 * browser on, as its switch in the settings does. */

import { useEffect, useState } from "react";
import { get, post } from "../api";
import { useTexts } from "../i18n";
import Logo from "./Logo";

/** Whether the question is still to be asked for the signed in account; false until known */
export function useBrowserQuestion(userId: string | null) {
  const [ask, setAsk] = useState(false);
  const [version, setVersion] = useState(0);
  useEffect(() => {
    setAsk(false);
    if (!userId) return;
    get<{ ask: boolean }>("/api/settings/browser").then((answer) => setAsk(answer.ask), () => {});
  }, [userId, version]);
  // Asked again after the question about where songs open, which may have answered it already
  return { ask, done: () => setAsk(false), recheck: () => setVersion((value) => value + 1) };
}

export function BrowserQuestion({ onDone }: { onDone: () => void }) {
  const { t } = useTexts();
  const [busy, setBusy] = useState(false);
  const answer = (on: boolean) => {
    setBusy(true);
    post("/api/settings/browser", { on }).then(onDone, () => setBusy(false));
  };
  return (
    <div className="login-screen consent-screen">
      <div className="login-card">
        <Logo size={56} />
        <h1>{t("browser_ask.title")}</h1>
        <p className="muted">{t("browser_ask.lead")}</p>
        <button className="button primary large" disabled={busy} onClick={() => answer(true)}>{t("browser_ask.yes")}</button>
        <button className="link-button consent-log-out" disabled={busy} onClick={() => answer(false)}>
          {t("browser_ask.no")}
        </button>
        <p className="muted browser-ask-note">{t("browser_ask.note")}</p>
      </div>
    </div>
  );
}
