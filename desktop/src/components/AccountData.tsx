/** The account's data and the account itself, opened under its link on the account page: the legal texts, a copy of
 * the data to take away (api/data.py) and the account's deletion (api/account.py delete_account), as the phone's
 * screens/account_data_screen.dart. */

import { useState } from "react";
import { get, post } from "../api";
import { useTexts } from "../i18n";
import { LegalView } from "./Legal";

type LegalDocument = "terms" | "transfer" | "privacy";

export default function AccountData({ busy, premium, manage }: { busy: boolean; premium: boolean; manage: () => void }) {
  const { t } = useTexts();
  const [open, setOpen] = useState<LegalDocument | null>(null);
  const [exporting, setExporting] = useState(false);
  const [saved, setSaved] = useState<{ text: string; error: boolean } | null>(null);
  const [sure, setSure] = useState(false);

  const download = async () => {
    const { name } = await get<{ name: string }>("/api/account/export-name");
    const path = await window.tracker.savePath(name, "ZIP");
    if (!path) return;
    setExporting(true);
    setSaved(null);
    post<{ saved?: string; error?: string }>("/api/account/export", { path })
      .then((answer) => setSaved({ text: answer.saved ?? answer.error ?? "", error: !answer.saved }), () => {})
      .finally(() => setExporting(false));
  };

  return (
    <div className="account-data">
      <div className="account-data-texts">
        {([["terms", "consent.terms_link"], ["privacy", "consent.privacy_link"], ["transfer", "consent.transfer_link"]] as const)
          .map(([document, key]) => (
            <button key={document} className="link-button" onClick={() => setOpen(document)}>{t(key)}</button>
          ))}
      </div>

      <h3>{t("data.export_title")}</h3>
      <p className="muted">{t("data.export_lead")}</p>
      <button className="button" disabled={exporting || busy} onClick={download}>
        {t(exporting ? "data.exporting" : "data.export")}
      </button>
      {saved && <p className={saved.error ? "account-message error" : "account-message muted"}>{saved.text}</p>}

      <h3 className="danger-title">{t("data.delete_title")}</h3>
      <p className="muted">{t("data.delete_lead")}</p>
      <p className="muted">{t("data.local")}</p>
      {premium && (
        <p className="event-removed">
          {t("data.subscription")} <button className="link-button" onClick={manage}>{t("data.manage")}</button>
        </p>
      )}
      <label className="consent-check">
        <input type="checkbox" checked={sure} onChange={(event) => setSure(event.target.checked)} />
        <span>{t("data.confirm_check")}</span>
      </label>
      <button className="button danger" disabled={!sure || busy || exporting} onClick={() => post("/api/account/delete", {})}>
        {t("data.delete")}
      </button>
      {open && <LegalView document={open} onClose={() => setOpen(null)} />}
    </div>
  );
}
