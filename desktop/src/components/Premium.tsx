/** The plans: what this account may use (core/plan.py), the card that stands in for what opens with Premium, and the
 * Premium card of the account page. The phone draws the same (widgets/premium.dart). */

import { createContext, useCallback, useContext, useEffect, useState } from "react";
import { get } from "../api";
import { useTexts } from "../i18n";
import Icon from "./Icon";

/** What each plan may use, as core/plan.py LIMITS: null means no limit */
export interface Limits {
  discover_days: number;
  discover_artists: number;
  discover_songs: number;
  fame: string[];
  alike: number;
  collage_layouts: boolean;
  top_rows: number | null;
  history_days: number | null;
  custom_range: boolean;
  import_history: boolean;
  release_artists: number | null;
  release_ahead_days: number;
  release_alerts: boolean;
  wrapped_mark: boolean;
  wrapped_scale: number;
  wrapped_all: boolean;
  wrapped_again: number;
  ads: boolean;
  ai_days: number;
  friends: number | null;
  friend_periods: string[];
  friend_discover: boolean;
  /** The statistics' layouts other than Classic */
  layouts: boolean;
  /** The Classic layout's backgrounds */
  backdrops: string[];
}

export interface Plan {
  plan: "free" | "premium";
  premium: boolean;
  limits: Limits;
}

export interface PlanCardData {
  title: string;
  premium: boolean;
  state: string;
  benefits: string[];
  upgrade: string;
  soon: string;
}

/** Sent on the window when the plan was read again outside a sync */
export const PLAN_CHANGED = "plan-changed";

/** The plan, read again after each sync (it may have changed on the account) */
export function usePlanState(): Plan | null {
  const [plan, setPlan] = useState<Plan | null>(null);
  const load = useCallback(() => {
    get<Plan>("/api/plan").then(setPlan, () => {});
  }, []);
  useEffect(load, [load]);
  useEffect(() => window.tracker.onEvent((event) => {
    if (event.event === "synced" || event.event === "account") load();
  }), [load]);
  // A purchase read on the offer page (Offer.tsx)
  useEffect(() => {
    window.addEventListener(PLAN_CHANGED, load);
    return () => window.removeEventListener(PLAN_CHANGED, load);
  }, [load]);
  return plan;
}

export const PlanContext = createContext<Plan | null>(null);

export const usePlan = () => useContext(PlanContext);

/** Opens the offer page (pages/Offer.tsx), with the line of what was locked marked (its PREMIUM_LINES key) */
export const ShowPremiumContext = createContext<(feature?: unknown) => void>(() => {});

/** Stands in for what opens with Premium: what it is, and the way to the Premium card */
export function PremiumLock({ text, feature }: { text: string; feature?: string }) {
  const { t } = useTexts();
  const showPremium = useContext(ShowPremiumContext);
  return (
    <div className="premium-lock">
      <span className="premium-lock-icon"><Icon name="lock" /></span>
      <div className="premium-lock-text">
        <strong>{t("premium.lock.title")}</strong>
        <span className="muted">{text}</span>
      </div>
      <button className="button primary" onClick={() => showPremium(feature)}>{t("premium.lock.more")}</button>
    </div>
  );
}

/** The account page's card: the plan, what Premium adds, and the way to it */
export function PlanCard({ card }: { card: PlanCardData }) {
  return (
    <section className={`card account-card plan-card${card.premium ? " premium" : ""}`}>
      <h2 className="card-title">
        <Icon name="star" />{card.title}
        {card.premium && <span className="plan-badge">{card.title}</span>}
      </h2>
      <span className="account-state">{card.state}</span>
      <ul className="plan-benefits">
        {card.benefits.map((benefit) => (
          <li key={benefit}><Icon name="check" />{benefit}</li>
        ))}
      </ul>
      {!card.premium && (
        <div className="card-buttons">
          <button className="button primary" disabled title={card.soon}>{card.upgrade}</button>
          <span className="muted">{card.soon}</span>
        </div>
      )}
    </section>
  );
}
