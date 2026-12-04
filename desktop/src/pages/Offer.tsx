/** The Premium offer (chosen 2026-12-05, canvas "teklif sayfası" D): three boxes side by side, the free plan, Premium
 * with its monthly or yearly price picked inside it, and lifetime, each with what it gives. The line of the lock the
 * page was opened from is marked in the Premium box. Every lock and the profile's Change plan open it (App.tsx
 * showPremium). Buying comes with the store, so the buttons wait until then and the prices are not set yet. */

import { useState } from "react";
import Icon from "../components/Icon";
import { usePlan } from "../components/Premium";
import { useTexts } from "../i18n";

// What the free plan gives, and what Premium adds, each line the key a lock opens the page with
const FREE_LINES = ["history", "discover", "lists", "playlists", "wrapped", "alike"];
export const PREMIUM_LINES = ["history", "discover", "lesser", "lists", "range", "import", "playlists", "wrapped", "past",
  "alike", "collage", "ads"] as const;
const LIFETIME_LINES = ["all", "renews", "devices"];

type Billing = "monthly" | "yearly";

function Lines({ prefix, lines, marked, open }: { prefix: string; lines: readonly string[]; marked?: string | null; open?: boolean }) {
  const { t } = useTexts();
  return (
    <ul className="offer-lines">
      {lines.map((line) => (
        <li key={line} className={`${line === marked ? "marked" : ""}${open ? " open" : ""}`}>
          <Icon name="check" />{t(`${prefix}.${line}`)}
        </li>
      ))}
    </ul>
  );
}

export default function Offer({ feature, onClose }: { feature: string | null; onClose: () => void }) {
  const { t } = useTexts();
  const premium = usePlan()?.premium ?? false;
  const [billing, setBilling] = useState<Billing>("yearly");
  return (
    <div className="page offer">
      <header className="toolbar">
        <button className="icon-button" onClick={onClose} aria-label={t("offer.back")}><Icon name="back" /></button>
        <h1 className="period-title">{t("premium.title")}</h1>
      </header>
      <section className="offer-intro">
        <h2>{t("offer.choose")}</h2>
        <p className="muted">{premium ? t("offer.have") : t("offer.lead")}</p>
      </section>

      <div className="offer-boxes">
        <section className="card offer-box">
          <div className="offer-name">
            <h3>{t("offer.free.name")}</h3>
            <span className="muted">{t("offer.free.about")}</span>
          </div>
          <div className="offer-price"><strong>{t("offer.free.price")}</strong><span className="muted">{t("offer.free.always")}</span></div>
          <button className="button offer-button" disabled>{premium ? t("offer.free.name") : t("offer.current")}</button>
          <Lines prefix="offer.free" lines={FREE_LINES} />
        </section>

        <section className="card offer-box premium">
          <span className="offer-recommended">{t("offer.recommended")}</span>
          <div className="offer-name">
            <h3>{t("offer.premium.name")}</h3>
            <span className="muted">{t("offer.premium.about")}</span>
          </div>
          <div className="offer-billing" role="radiogroup">
            {(["monthly", "yearly"] as Billing[]).map((name) => (
              <button key={name} role="radio" aria-checked={billing === name} className={billing === name ? "selected" : ""}
                      onClick={() => setBilling(name)}>
                {t(`offer.${name}`)}
                {name === "yearly" && <small>{t("offer.trial")}</small>}
              </button>
            ))}
          </div>
          <div className="offer-price"><strong>{t("offer.soon")}</strong><span className="muted">{t(`offer.per.${billing}`)}</span></div>
          <button className="button primary offer-button" disabled title={t("premium.soon")}>
            {premium ? t("offer.current") : t(billing === "yearly" ? "offer.try" : "offer.subscribe")}
          </button>
          <span className="offer-and muted">{t("offer.and_more")}</span>
          <Lines prefix="offer.premium" lines={PREMIUM_LINES} marked={feature} open />
        </section>

        <section className="card offer-box">
          <div className="offer-name">
            <h3>{t("offer.lifetime.name")}</h3>
            <span className="muted">{t("offer.lifetime.about")}</span>
          </div>
          <div className="offer-price"><strong>{t("offer.soon")}</strong><span className="muted">{t("offer.once")}</span></div>
          <button className="button offer-button" disabled title={t("premium.soon")}>{t("offer.lifetime.buy")}</button>
          <Lines prefix="offer.lifetime" lines={LIFETIME_LINES} open />
        </section>
      </div>

      <div className="offer-foot">
        <span className="offer-terms muted">
          <span>{t(`offer.terms.${billing}`)}</span>
          <span>{t("premium.soon")}</span>
        </span>
        <button className="link-button" disabled>{t("offer.restore")}</button>
      </div>
    </div>
  );
}
