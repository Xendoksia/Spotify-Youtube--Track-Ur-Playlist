/** Asked once on this computer after signing in (api/settings.py open_in_question): which music app the songs and
 * artists tapped in Discover and the feed open in. The settings change it later. */

import { useEffect, useState } from "react";
import { get, post } from "../api";
import { useTexts } from "../i18n";
import { setOpenIn } from "../openIn";
import Logo from "./Logo";

interface Service {
  id: string;
  label: string;
}

/** Whether the question is still to be asked for the signed in account, with the apps offered and whether the
 * browser is recorded already; nothing until known (null: not asked) */
export function useOpenInQuestion(userId: string | null) {
  const [question, setQuestion] = useState<{ services: Service[]; browser: boolean } | null | undefined>(undefined);
  useEffect(() => {
    setQuestion(undefined);
    if (!userId) return;
    get<{ ask: boolean; services: Service[]; browser: boolean }>("/api/settings/open-in")
      .then((answer) => setQuestion(answer.ask ? answer : null), () => setQuestion(null));
  }, [userId]);
  return { question, known: question !== undefined, done: () => setQuestion(null) };
}

export function OpenInQuestion({ services, browser, onDone }: {
  services: Service[];
  /** Whether songs played in a web browser are recorded already */
  browser: boolean;
  onDone: () => void;
}) {
  const { t } = useTexts();
  const [busy, setBusy] = useState(false);
  // A service other than Spotify opens in the browser: while its plays are not recorded, asked next in this card
  const [browserFor, setBrowserFor] = useState<Service | null>(null);
  const answer = (service: Service) => {
    setBusy(true);
    post<{ open_in: string }>("/api/settings/open-in", { open_in: service.id }).then((result) => {
      setOpenIn(result.open_in);
      if (result.open_in !== "spotify" && !browser) {
        setBusy(false);
        setBrowserFor(service);
      } else onDone();
    }, () => setBusy(false));
  };
  // The answer also stands for the question about the browser asked after signing in, which is not asked again
  const answerBrowser = (on: boolean) => {
    setBusy(true);
    post("/api/settings/browser", { on }).then(onDone, () => setBusy(false));
  };
  if (browserFor) {
    return (
      <div className="login-screen consent-screen">
        <div className="login-card">
          <Logo size={56} />
          <h1>{t("open_ask.browser.title")}</h1>
          <p className="muted">{t("open_ask.browser.lead", { service: browserFor.label })}</p>
          <button className="button primary large" disabled={busy} onClick={() => answerBrowser(true)}>
            {t("open_ask.browser.yes")}
          </button>
          <button className="link-button consent-log-out" disabled={busy} onClick={() => answerBrowser(false)}>
            {t("open_ask.browser.no")}
          </button>
        </div>
      </div>
    );
  }
  return (
    <div className="login-screen consent-screen">
      <div className="login-card">
        <Logo size={56} />
        <h1>{t("open_ask.title")}</h1>
        <p className="muted">{t("open_ask.lead")}</p>
        <div className="open-ask-choices">
          {services.map((service) => (
            <button key={service.id} className="button large open-ask-choice" disabled={busy} onClick={() => answer(service)}>
              {service.label}
            </button>
          ))}
        </div>
      </div>
    </div>
  );
}
