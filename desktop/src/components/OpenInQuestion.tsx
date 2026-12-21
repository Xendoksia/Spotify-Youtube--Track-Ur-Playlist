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

/** Whether the question is still to be asked for the signed in account, with the apps offered; nothing until known */
export function useOpenInQuestion(userId: string | null) {
  const [services, setServices] = useState<Service[] | null>(null);
  useEffect(() => {
    setServices(null);
    if (!userId) return;
    get<{ ask: boolean; services: Service[] }>("/api/settings/open-in")
      .then((answer) => setServices(answer.ask ? answer.services : null), () => {});
  }, [userId]);
  return { services, done: () => setServices(null) };
}

export function OpenInQuestion({ services, onDone }: { services: Service[]; onDone: () => void }) {
  const { t } = useTexts();
  const [busy, setBusy] = useState(false);
  const answer = (id: string) => {
    setBusy(true);
    post<{ open_in: string }>("/api/settings/open-in", { open_in: id }).then((result) => {
      setOpenIn(result.open_in);
      onDone();
    }, () => setBusy(false));
  };
  return (
    <div className="login-screen consent-screen">
      <div className="login-card">
        <Logo size={56} />
        <h1>{t("open_ask.title")}</h1>
        <p className="muted">{t("open_ask.lead")}</p>
        <div className="open-ask-choices">
          {services.map((service) => (
            <button key={service.id} className="button large open-ask-choice" disabled={busy} onClick={() => answer(service.id)}>
              {service.label}
            </button>
          ))}
        </div>
      </div>
    </div>
  );
}
