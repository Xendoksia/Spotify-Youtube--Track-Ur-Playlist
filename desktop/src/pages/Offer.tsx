/** The Premium offer (chosen 2026-12-04, canvas "teklif sayfası" B): what the free plan and Premium each give, row by
 * row, with the row of the lock it was opened from marked, the three plans to pick from and the way to buy. Every
 * lock and the profile's Change plan open it (App.tsx showPremium). Buying comes with the store, so the button waits
 * until then and the prices are not set yet. */

import { useState } from "react";
import Icon from "../components/Icon";
import { usePlan } from "../components/Premium";
import { useTexts } from "../i18n";

// The rows in the order of the table, each the key a lock opens the page with
export const OFFER_ROWS = ["history", "discover", "lesser", "lists", "range", "import", "playlists", "wrapped", "past",
  "alike", "collage", "ads"] as const;
export type OfferRow = (typeof OFFER_ROWS)[number];

// The answers that are a plain yes or no, drawn in colour
const YES_NO = new Set(["lesser", "range", "import", "ads"]);

const PLANS = ["monthly", "yearly", "lifetime"] as const;
type PlanName = (typeof PLANS)[number];

export default function Offer({ feature, onClose }: { feature: string | null; onClose: () => void }) {
  const { t } = useTexts();
  const premium = usePlan()?.premium ?? false;
  const [chosen, setChosen] = useState<PlanName>("yearly");
  return (
    <div className="page offer">
      <header className="toolbar">
        <button className="icon-button" onClick={onClose} aria-label={t("offer.back")}><Icon name="back" /></button>
        <h1 className="period-title">{t("premium.title")}</h1>
      </header>
      <div className="offer-body">
        <section className="offer-intro">
          <h2>{t("offer.title")}</h2>
          <p className="muted">{premium ? t("offer.have") : t("offer.lead")}</p>
        </section>

        <section className="card offer-table" role="table">
          <div className="offer-row offer-head" role="row">
            <span role="columnheader">{t("offer.head.feature")}</span>
            <span role="columnheader">{t("offer.head.free")}</span>
            <span role="columnheader" className="offer-premium">{t("offer.head.premium")}</span>
          </div>
          {OFFER_ROWS.map((row) => (
            <div key={row} role="row" className={`offer-row${row === feature ? " marked" : ""}${YES_NO.has(row) ? " yes-no" : ""}`}>
              <span role="cell">{t(`offer.row.${row}`)}</span>
              <span role="cell" className="offer-free">{t(`offer.row.${row}.free`)}</span>
              <span role="cell" className="offer-paid">{t(`offer.row.${row}.premium`)}</span>
            </div>
          ))}
        </section>

        <section className="offer-buy">
          <div className="offer-choice">
            <div className="segmented" role="radiogroup">
              {PLANS.map((name) => (
                <button key={name} role="radio" aria-checked={chosen === name} className={chosen === name ? "selected" : ""}
                        onClick={() => setChosen(name)}>
                  {t(`offer.plan.${name}`)}
                </button>
              ))}
            </div>
            <span className="muted">{t("offer.price")}</span>
            {chosen === "yearly" && <span className="plan-badge">{t("offer.trial")}</span>}
          </div>
          <div className="offer-action">
            <button className="button primary large" disabled title={t("premium.soon")}>
              {t(chosen === "yearly" ? "offer.try" : "offer.buy")}
            </button>
            <p className="muted">{t(`offer.terms.${chosen}`)}</p>
          </div>
          <span className="muted offer-soon">{t("premium.soon")}</span>
          <button className="link-button offer-restore" disabled>{t("offer.restore")}</button>
        </section>
      </div>
    </div>
  );
}
