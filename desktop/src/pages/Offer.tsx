/** The Premium offer (chosen 2026-12-05, canvas "teklif sayfası" D): three boxes side by side, the free plan, Premium
 * with its monthly or yearly price picked inside it, and lifetime, each with what it gives. The line of the lock the
 * page was opened from is marked in the Premium box. Every lock and the profile's Change plan open it (App.tsx
 * showPremium). The prices and the checkout come from Paddle (api/premium.py): a button opens the checkout in the
 * browser, and coming back to the window, or every few seconds while a checkout is open, reads the plan again until
 * the purchase is there. While Paddle has no prices (nothing set up, no connection) they say Soon and the buttons
 * wait. */

import { useCallback, useEffect, useState } from "react";
import { get, post } from "../api";
import Icon from "../components/Icon";
import { PLAN_CHANGED, usePlan } from "../components/Premium";
import { useTexts } from "../i18n";

// What the free plan gives, and what Premium adds, each line the key a lock opens the page with
const FREE_LINES = ["history", "discover", "lists", "releases", "wrapped", "alike", "friends"];
export const PREMIUM_LINES = ["history", "discover", "lesser", "lists", "range", "import", "releases", "wrapped", "past",
  "alike", "friends", "layouts", "ads"] as const;
const LIFETIME_LINES = ["all", "renews", "devices"];

type Billing = "monthly" | "yearly";

interface Prices {
  state: "ready" | "unavailable";
  monthly: string | null;
  yearly: string | null;
  lifetime: string | null;
  /** Whether the yearly plan still starts with the free days (the account never had them) */
  trial: boolean;
}

type Message = "opened" | "thanks" | "failed" | "restored" | "none";

// While a checkout is open in the browser the plan is read this often, and for this long at most
const WAIT_SECONDS = 8;
const WAIT_MINUTES = 20;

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
  const [prices, setPrices] = useState<Prices | null>(null);
  const [message, setMessage] = useState<Message | null>(null);
  const [waiting, setWaiting] = useState<number | null>(null);
  const [busy, setBusy] = useState(false);
  useEffect(() => {
    get<Prices>("/api/premium/prices").then(setPrices, () => setPrices(null));
  }, []);

  /** Reads the plan again; true when it is Premium now */
  const reread = useCallback(async () => {
    const found = await post<{ premium: boolean; changed: boolean }>("/api/premium/refresh", {});
    if (found.changed) window.dispatchEvent(new Event(PLAN_CHANGED));
    return found.premium;
  }, []);

  // Back from the browser, and every few seconds while a checkout is open (Paddle's webhook may come a little later)
  useEffect(() => {
    if (waiting === null) return;
    const check = () => {
      if (Date.now() - waiting > WAIT_MINUTES * 60_000) return setWaiting(null);
      reread().then((now) => {
        if (!now) return;
        setWaiting(null);
        setMessage("thanks");
      }, () => {});
    };
    const timer = window.setInterval(check, WAIT_SECONDS * 1000);
    window.addEventListener("focus", check);
    return () => {
      window.clearInterval(timer);
      window.removeEventListener("focus", check);
    };
  }, [waiting, reread]);

  const buy = (period: Billing | "lifetime") => {
    setBusy(true);
    setMessage(null);
    post<{ url?: string; error?: string }>("/api/premium/checkout", { period })
      .then(({ url }) => {
        if (!url) return setMessage("failed");
        window.open(url);
        setMessage("opened");
        setWaiting(Date.now());
      }, () => setMessage("failed"))
      .finally(() => setBusy(false));
  };

  const restore = () => {
    setBusy(true);
    setMessage(null);
    reread().then((now) => setMessage(now ? "restored" : "none"), () => setMessage("none")).finally(() => setBusy(false));
  };

  const ready = prices?.state === "ready";
  const price = (period: Billing | "lifetime") => (ready && prices?.[period]) || null;
  const canBuy = (period: Billing | "lifetime") => !premium && !busy && price(period) !== null;
  // Before the prices come the yearly plan is shown with its trial, as it is sold to an account that never had one
  const tryFree = billing === "yearly" && (prices?.trial ?? true);
  const terms = billing === "yearly" && !tryFree ? "yearly_paid" : billing;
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
                {name === "yearly" && (prices?.trial ?? true) && <small>{t("offer.trial")}</small>}
              </button>
            ))}
          </div>
          <div className="offer-price">
            <strong>{price(billing) ?? t("offer.soon")}</strong><span className="muted">{t(`offer.per.${billing}`)}</span>
          </div>
          <button className="button primary offer-button" disabled={!canBuy(billing)} onClick={() => buy(billing)}
                  title={ready ? undefined : t("premium.soon")}>
            {premium ? t("offer.current") : t(tryFree ? "offer.try" : "offer.subscribe")}
          </button>
          <span className="offer-and muted">{t("offer.and_more")}</span>
          <Lines prefix="offer.premium" lines={PREMIUM_LINES} marked={feature} open />
        </section>

        <section className="card offer-box">
          <div className="offer-name">
            <h3>{t("offer.lifetime.name")}</h3>
            <span className="muted">{t("offer.lifetime.about")}</span>
          </div>
          <div className="offer-price">
            <strong>{price("lifetime") ?? t("offer.soon")}</strong><span className="muted">{t("offer.once")}</span>
          </div>
          <button className="button offer-button" disabled={!canBuy("lifetime")} onClick={() => buy("lifetime")}
                  title={ready ? undefined : t("premium.soon")}>{t("offer.lifetime.buy")}</button>
          <Lines prefix="offer.lifetime" lines={LIFETIME_LINES} open />
        </section>
      </div>

      <Promo />

      <div className="offer-foot">
        <span className="offer-terms muted">
          <span>{t(`offer.terms.${terms}`)}</span>
          {prices?.state === "unavailable" && <span>{t("premium.soon")}</span>}
          {message && <strong className={`offer-message ${message === "failed" || message === "none" ? "" : "good"}`}>
            {t(`offer.${message}`)}
          </strong>}
        </span>
        <button className="link-button" disabled={busy} onClick={restore}>{t("offer.restore")}</button>
      </div>
    </div>
  );
}

/** "Have a code?": a promotion code from the admin panel (api/admin.py redeem), Premium at once for its months */
function Promo() {
  const { t } = useTexts();
  const [code, setCode] = useState("");
  const [busy, setBusy] = useState(false);
  const [answer, setAnswer] = useState<{ ok: boolean; message: string } | null>(null);
  const use = () => {
    if (!code.trim()) return;
    setBusy(true);
    setAnswer(null);
    post<{ ok: boolean; message: string; changed?: boolean }>("/api/promo/redeem", { code })
      .then((found) => {
        setAnswer(found);
        if (found.changed) window.dispatchEvent(new Event(PLAN_CHANGED));
      }, () => setAnswer({ ok: false, message: t("promo.failed") }))
      .finally(() => setBusy(false));
  };
  return (
    <section className="card offer-promo">
      <h3>{t("promo.title")}</h3>
      <form className="offer-promo-row" onSubmit={(event) => {
        event.preventDefault();
        use();
      }}>
        <input className="field mono" value={code} placeholder="SONG-XXXX-XXXX" spellCheck={false} autoComplete="off"
               aria-label={t("promo.title")} disabled={busy} onChange={(event) => setCode(event.target.value.toUpperCase())} />
        <button className="button primary" disabled={busy || !code.trim()}>{t("promo.use")}</button>
      </form>
      {answer && <strong className={`offer-message${answer.ok ? " good" : ""}`}>{answer.message}</strong>}
    </section>
  );
}
