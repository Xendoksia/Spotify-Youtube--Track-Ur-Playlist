// What Google Play and Paddle say of a purchase, turned into one row of public.purchases. No imports, so the
// functions (Deno) and the tests (node --test) both run it.

export type Period = "monthly" | "yearly" | "lifetime";
export type Status = "trial" | "active" | "grace" | "canceled" | "expired" | "refunded" | "pending";

export interface Purchase {
  store: "play" | "paddle";
  token: string;
  user_id: string | null;
  product: string;
  period: Period;
  status: Status;
  started_at: string;
  expires_at: string | null;
  trial_until: string | null;
  order_id: string | null;
}

// The products as set up in Play Console: one subscription with a monthly and a yearly base plan, the yearly one
// with a 3 day free trial offer, and lifetime as a one-time product
export const PLAY_SUBSCRIPTION = "songlog_premium";
export const PLAY_LIFETIME = "songlog_lifetime";
export const PLAY_TRIAL_OFFER = "trial-3d";
export const TRIAL_DAYS = 3;

const DAY = 24 * 60 * 60 * 1000;

// deno-lint-ignore no-explicit-any
type Json = any;

/** A subscription from Play's purchases.subscriptionsv2.get */
export function playSubscription(token: string, sub: Json, now = new Date()): Purchase {
  const item = sub.lineItems?.[0] ?? {};
  const plan = item.offerDetails?.basePlanId;
  const started = sub.startTime ?? now.toISOString();
  const trialOffer = item.offerDetails?.offerId === PLAY_TRIAL_OFFER;
  const trialEnd = trialOffer ? new Date(Date.parse(started) + TRIAL_DAYS * DAY) : null;
  // Play says whether the free phase is on now; older answers only name the offer, so its first days count
  const inTrial = item.offerPhase ? item.offerPhase.freeTrial != null : trialEnd != null && now < trialEnd;
  const state: Status = (() => {
    switch (sub.subscriptionState) {
      case "SUBSCRIPTION_STATE_ACTIVE":
        return inTrial ? "trial" : "active";
      case "SUBSCRIPTION_STATE_IN_GRACE_PERIOD":
        return "grace";
      case "SUBSCRIPTION_STATE_CANCELED":
        return "canceled";
      case "SUBSCRIPTION_STATE_PENDING":
        return "pending";
      // On hold and paused are unpaid: no Premium until the store says it is active again
      default:
        return "expired";
    }
  })();
  return {
    store: "play",
    token,
    user_id: sub.externalAccountIdentifiers?.obfuscatedExternalAccountId ?? null,
    product: `${item.productId ?? PLAY_SUBSCRIPTION}:${plan ?? ""}`,
    period: plan === "yearly" ? "yearly" : "monthly",
    status: state,
    started_at: started,
    expires_at: item.expiryTime ?? null,
    trial_until: trialEnd?.toISOString() ?? null,
    order_id: sub.latestOrderId ?? null,
  };
}

/** The lifetime one-time product from Play's purchases.products.get */
export function playProduct(token: string, product: string, bought: Json): Purchase {
  return {
    store: "play",
    token,
    user_id: bought.obfuscatedExternalAccountId ?? null,
    product,
    period: "lifetime",
    // purchaseState 0 bought, 1 canceled (refunded), 2 pending
    status: bought.purchaseState === 0 ? "active" : bought.purchaseState === 2 ? "pending" : "refunded",
    started_at: new Date(Number(bought.purchaseTimeMillis ?? Date.now())).toISOString(),
    expires_at: null,
    trial_until: null,
    order_id: bought.orderId ?? null,
  };
}

/** A Real-time developer notification (Pub/Sub push body): which purchase changed and what kind it is */
export function playNotice(body: Json): { token: string; kind: "subscription" | "product" | "voided"; product?: string } | null {
  const data = body?.message?.data;
  if (typeof data !== "string") return null;
  const notice = JSON.parse(atob(data));
  if (notice.subscriptionNotification) {
    return { token: notice.subscriptionNotification.purchaseToken, kind: "subscription" };
  }
  if (notice.oneTimeProductNotification) {
    const one = notice.oneTimeProductNotification;
    return { token: one.purchaseToken, kind: "product", product: one.sku };
  }
  if (notice.voidedPurchaseNotification) return { token: notice.voidedPurchaseNotification.purchaseToken, kind: "voided" };
  return null;
}

/** Paddle's price ids for each plan. The yearly one carries the 3 day trial, yearlyNoTrial is the same price
 * without it for an account that already had a trial */
export interface PaddlePrices {
  monthly?: string;
  yearly?: string;
  yearlyNoTrial?: string;
  lifetime?: string;
}

/** The price ids from the functions' secrets PADDLE_PRICE_MONTHLY, _YEARLY, _YEARLY_NO_TRIAL and _LIFETIME */
export function paddlePrices(env: Record<string, string | undefined>): PaddlePrices {
  return {
    monthly: env.PADDLE_PRICE_MONTHLY,
    yearly: env.PADDLE_PRICE_YEARLY,
    yearlyNoTrial: env.PADDLE_PRICE_YEARLY_NO_TRIAL,
    lifetime: env.PADDLE_PRICE_LIFETIME,
  };
}

/** The price a checkout sells for a plan: the trial is once per account, in either store */
export function checkoutPrice(period: unknown, hadTrial: boolean, prices: PaddlePrices): string | undefined {
  switch (period) {
    case "monthly":
      return prices.monthly;
    case "yearly":
      return hadTrial ? prices.yearlyNoTrial ?? prices.yearly : prices.yearly;
    case "lifetime":
      return prices.lifetime;
  }
  return undefined;
}

/** The prices a pricing preview gives, by plan: what is paid per period (a trial's free days not counted), in the
 * buyer's currency as Paddle writes it */
export function previewPrices(preview: Json, prices: PaddlePrices): Partial<Record<Period, string>> {
  const found: Partial<Record<Period, string>> = {};
  for (const line of preview?.details?.line_items ?? []) {
    const id = line?.price?.id;
    const total = line?.formatted_unit_totals?.total;
    if (!id || !total) continue;
    if (id === prices.monthly) found.monthly = total;
    else if (id === prices.yearly || (id === prices.yearlyNoTrial && !found.yearly)) found.yearly = total;
    else if (id === prices.lifetime) found.lifetime = total;
  }
  return found;
}

function paddlePeriod(item: Json, prices: PaddlePrices): Period {
  const id = item?.price?.id ?? item?.price_id;
  if (id && id === prices.monthly) return "monthly";
  if (id && (id === prices.yearly || id === prices.yearlyNoTrial)) return "yearly";
  if (id && id === prices.lifetime) return "lifetime";
  return item?.price?.billing_cycle?.interval === "year" ? "yearly" : item?.price?.billing_cycle ? "monthly" : "lifetime";
}

/** A Paddle webhook event as the purchase it changes, null for one that changes none */
export function paddleEvent(event: Json, prices: PaddlePrices): Purchase | null {
  const data = event?.data ?? {};
  const type: string = event?.event_type ?? "";
  if (type.startsWith("subscription.")) {
    const item = data.items?.[0];
    const ends = data.current_billing_period?.ends_at ?? null;
    const status: Status = (() => {
      switch (data.status) {
        case "trialing":
          return "trial";
        case "active":
          return data.scheduled_change?.action === "cancel" ? "canceled" : "active";
        case "past_due":
          return "grace";
        // Paddle's canceled is the end, a cancellation before it is a scheduled change on an active one
        default:
          return "expired";
      }
    })();
    return {
      store: "paddle",
      token: data.id,
      user_id: data.custom_data?.user_id ?? null,
      product: item?.price?.id ?? item?.price_id ?? "",
      period: paddlePeriod(item, prices),
      status,
      started_at: data.started_at ?? data.created_at ?? new Date().toISOString(),
      expires_at: ends,
      trial_until: item?.trial_dates?.ends_at ?? null,
      order_id: data.transaction_id ?? null,
    };
  }
  // Lifetime is a transaction with no subscription; a subscription's own transactions arrive as subscription events
  if (type === "transaction.completed" && !data.subscription_id) {
    const item = data.items?.[0];
    if (paddlePeriod(item, prices) !== "lifetime") return null;
    return {
      store: "paddle",
      token: data.id,
      user_id: data.custom_data?.user_id ?? null,
      product: item?.price?.id ?? item?.price_id ?? "",
      period: "lifetime",
      status: "active",
      started_at: data.billed_at ?? data.created_at ?? new Date().toISOString(),
      expires_at: null,
      trial_until: null,
      order_id: data.invoice_number ?? null,
    };
  }
  return null;
}

/** A refund Paddle approved: the transaction whose purchase ends (a lifetime one; subscriptions end by their own events) */
export function paddleRefund(event: Json): string | null {
  const data = event?.data ?? {};
  const type: string = event?.event_type ?? "";
  if (!type.startsWith("adjustment.") || data.action !== "refund" || data.status !== "approved") return null;
  return data.transaction_id ?? null;
}

const encoder = new TextEncoder();

function hex(bytes: ArrayBuffer): string {
  return [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

/** Whether a webhook came from Paddle: Paddle-Signature "ts=...;h1=..." is the HMAC-SHA256 of "ts:body", at most
 * five minutes old */
export async function paddleSigned(header: string | null, body: string, secret: string, now = Date.now()): Promise<boolean> {
  if (!header || !secret) return false;
  const parts = Object.fromEntries(header.split(";").map((part) => part.split("=", 2) as [string, string]));
  const ts = Number(parts.ts);
  if (!parts.h1 || !Number.isFinite(ts) || Math.abs(now / 1000 - ts) > 300) return false;
  const key = await crypto.subtle.importKey("raw", encoder.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const expected = hex(await crypto.subtle.sign("HMAC", key, encoder.encode(`${parts.ts}:${body}`)));
  if (expected.length !== parts.h1.length) return false;
  let diff = 0;
  for (let i = 0; i < expected.length; i++) diff |= expected.charCodeAt(i) ^ parts.h1.charCodeAt(i);
  return diff === 0;
}
