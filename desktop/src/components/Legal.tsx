/** The legal texts in the window (api/legal.py): a text to read over the window, the boxes the login asks to tick
 * (the terms and the consent to keep data abroad, with the privacy notice only linked, as KVKK asks it not to be
 * agreed to) and the page that asks a signed in account again when its agreement is missing or older than the texts.
 * As the phone's screens/legal_screen.dart. */

import { CSSProperties, useEffect, useState } from "react";
import { get, post } from "../api";
import { useTexts } from "../i18n";
import Logo from "./Logo";

type LegalDocument = "terms" | "transfer" | "privacy";

interface LegalText {
  version: string;
  title: string;
  updated: string;
  sections: { h: string; p: string[] }[];
}

/** One text over the window, closed with its button, Escape or a click beside it */
export function LegalView({ document, onClose }: { document: LegalDocument; onClose: () => void }) {
  const { t } = useTexts();
  const [text, setText] = useState<LegalText | null>(null);
  useEffect(() => {
    get<LegalText>("/api/legal", { document }).then(setText, () => {});
  }, [document]);
  useEffect(() => {
    const key = (event: KeyboardEvent) => event.key === "Escape" && onClose();
    window.addEventListener("keydown", key);
    return () => window.removeEventListener("keydown", key);
  }, [onClose]);
  return (
    <div className="dialog-backdrop legal-backdrop" onMouseDown={(event) => event.target === event.currentTarget && onClose()}>
      <article className="dialog legal-view" role="dialog" aria-modal="true" aria-label={text?.title}>
        {text && (
          <div className="legal-body">
            <h2>{text.title}</h2>
            <p className="muted legal-updated">{text.updated}</p>
            {text.sections.map((section) => (
              <section key={section.h}>
                <h3>{section.h}</h3>
                {section.p.map((paragraph) => <p key={paragraph}>{paragraph}</p>)}
              </section>
            ))}
          </div>
        )}
        <div className="dialog-buttons">
          <button className="button primary" autoFocus onClick={onClose}>{t("consent.close")}</button>
        </div>
      </article>
    </div>
  );
}

/** A sentence whose {link} placeholder opens a text */
function LinkedText({ sentence, link, document, open }: {
  sentence: string; link: string; document: LegalDocument; open: (document: LegalDocument) => void;
}) {
  const [before, after = ""] = sentence.split("{link}");
  return (
    <span>
      {before}
      <button type="button" className="link-button legal-link" onClick={(event) => {
        // Inside a label: open the text without ticking the box
        event.preventDefault();
        open(document);
      }}>{link}</button>
      {after}
    </span>
  );
}

/** The two boxes to tick before an account is made or opened, and the privacy notice to read. Each change is kept
 * by the backend, which a login asks for (api/legal.py remember). */
export function ConsentChecks({ onChange, keep = true, style }: {
  onChange: (agreed: boolean) => void;
  /** False on the page asking a signed in account, where nothing waits for a login */
  keep?: boolean;
  style?: CSSProperties;
}) {
  const { t } = useTexts();
  const [terms, setTerms] = useState(false);
  const [transfer, setTransfer] = useState(false);
  const [open, setOpen] = useState<LegalDocument | null>(null);
  const tick = (nextTerms: boolean, nextTransfer: boolean) => {
    setTerms(nextTerms);
    setTransfer(nextTransfer);
    const agreed = nextTerms && nextTransfer;
    onChange(agreed);
    if (keep) post("/api/legal/remember", { agreed }).catch(() => {});
  };
  return (
    <div className="consent-checks" style={style}>
      <label className="consent-check">
        <input type="checkbox" checked={terms} onChange={(event) => tick(event.target.checked, transfer)} />
        <LinkedText sentence={t("consent.terms")} link={t("consent.terms_link")} document="terms" open={setOpen} />
      </label>
      <label className="consent-check">
        <input type="checkbox" checked={transfer} onChange={(event) => tick(terms, event.target.checked)} />
        <LinkedText sentence={t("consent.transfer")} link={t("consent.transfer_link")} document="transfer" open={setOpen} />
      </label>
      <p className="consent-privacy muted">
        <LinkedText sentence={t("consent.privacy")} link={t("consent.privacy_link")} document="privacy" open={setOpen} />
      </p>
      {open && <LegalView document={open} onClose={() => setOpen(null)} />}
    </div>
  );
}

/** Asked of a signed in account that has not agreed to the current texts, over the whole window */
export function ConsentScreen({ again, onDone }: { again: boolean; onDone: () => void }) {
  const { t } = useTexts();
  const [agreed, setAgreed] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const accept = () => {
    setBusy(true);
    setError(null);
    post<{ missing?: string[]; error?: string }>("/api/legal/accept", {})
      .then((answer) => (answer.error ? setError(answer.error) : onDone()), () => {})
      .finally(() => setBusy(false));
  };
  return (
    <div className="login-screen consent-screen">
      <div className="login-card">
        <Logo size={56} />
        <h1>{t(again ? "consent.changed_title" : "consent.title")}</h1>
        <p className="muted">{t(again ? "consent.changed_lead" : "consent.lead")}</p>
        <ConsentChecks onChange={setAgreed} keep={false} />
        <button className="button primary large" disabled={!agreed || busy} onClick={accept}>{t("consent.accept")}</button>
        <button className="link-button consent-log-out" disabled={busy} onClick={() => post("/api/account/logout", {})}>
          {t("consent.log_out")}
        </button>
        {error && <p className="account-message error">{error}</p>}
      </div>
    </div>
  );
}

/** Whether the signed in account still has to agree, asked once per account; null while asking */
export function useConsentState(userId: string | null) {
  const [state, setState] = useState<{ missing: string[]; before: boolean } | null>(null);
  useEffect(() => {
    setState(null);
    if (!userId) return;
    get<{ missing: string[]; before: boolean }>("/api/legal/state").then(setState, () => setState({ missing: [], before: false }));
  }, [userId]);
  return { state, done: () => setState({ missing: [], before: true }) };
}
