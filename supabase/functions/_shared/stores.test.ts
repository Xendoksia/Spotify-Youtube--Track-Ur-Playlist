// node --test supabase/functions/_shared/stores.test.ts
import assert from "node:assert/strict";
import { createHmac } from "node:crypto";
import { test } from "node:test";
import {
  checkoutPrice,
  paddleEvent,
  paddlePrices,
  paddleRefund,
  paddleSigned,
  playNotice,
  playProduct,
  playSubscription,
  previewPrices,
} from "./stores.ts";

const USER = "8b0f7a52-0000-4000-8000-000000000001";

function sub(state: string, extra: Record<string, unknown> = {}, item: Record<string, unknown> = {}) {
  return {
    subscriptionState: state,
    startTime: "2026-12-01T10:00:00Z",
    latestOrderId: "GPA.1",
    externalAccountIdentifiers: { obfuscatedExternalAccountId: USER },
    acknowledgementState: "ACKNOWLEDGEMENT_STATE_PENDING",
    lineItems: [{
      productId: "songlog_premium",
      expiryTime: "2027-12-04T10:00:00Z",
      offerDetails: { basePlanId: "yearly", offerId: "trial-3d" },
      ...item,
    }],
    ...extra,
  };
}

test("a yearly Play subscription in its first days is a trial ending three days after it began", () => {
  const purchase = playSubscription("tok", sub("SUBSCRIPTION_STATE_ACTIVE"), new Date("2026-12-02T10:00:00Z"));
  assert.equal(purchase.status, "trial");
  assert.equal(purchase.period, "yearly");
  assert.equal(purchase.user_id, USER);
  assert.equal(purchase.trial_until, "2026-12-04T10:00:00.000Z");
  assert.equal(purchase.expires_at, "2027-12-04T10:00:00Z");
});

test("after the trial or when Play names the phase, the subscription is active", () => {
  assert.equal(playSubscription("tok", sub("SUBSCRIPTION_STATE_ACTIVE"), new Date("2026-12-05T10:00:00Z")).status, "active");
  const paid = sub("SUBSCRIPTION_STATE_ACTIVE", {}, { offerPhase: { basePrice: {} } });
  assert.equal(playSubscription("tok", paid, new Date("2026-12-02T10:00:00Z")).status, "active");
  const free = sub("SUBSCRIPTION_STATE_ACTIVE", {}, { offerPhase: { freeTrial: {} } });
  assert.equal(playSubscription("tok", free, new Date("2026-12-09T10:00:00Z")).status, "trial");
});

test("Play's other states: grace keeps Premium, canceled keeps it until the end, on hold and paused end it", () => {
  const monthly = { offerDetails: { basePlanId: "monthly" } };
  const of = (state: string) => playSubscription("tok", sub(state, {}, monthly));
  assert.equal(of("SUBSCRIPTION_STATE_IN_GRACE_PERIOD").status, "grace");
  assert.equal(of("SUBSCRIPTION_STATE_CANCELED").status, "canceled");
  assert.equal(of("SUBSCRIPTION_STATE_ON_HOLD").status, "expired");
  assert.equal(of("SUBSCRIPTION_STATE_PAUSED").status, "expired");
  assert.equal(of("SUBSCRIPTION_STATE_EXPIRED").status, "expired");
  assert.equal(of("SUBSCRIPTION_STATE_PENDING").status, "pending");
  assert.equal(of("SUBSCRIPTION_STATE_CANCELED").period, "monthly");
  assert.equal(of("SUBSCRIPTION_STATE_CANCELED").trial_until, null);
});

test("Play's lifetime product: bought, pending or refunded", () => {
  const bought = { purchaseState: 0, purchaseTimeMillis: "1764928800000", orderId: "GPA.2", obfuscatedExternalAccountId: USER };
  const purchase = playProduct("tok", "songlog_lifetime", bought);
  assert.equal(purchase.period, "lifetime");
  assert.equal(purchase.status, "active");
  assert.equal(purchase.expires_at, null);
  assert.equal(purchase.started_at, new Date(1764928800000).toISOString());
  assert.equal(playProduct("tok", "songlog_lifetime", { ...bought, purchaseState: 2 }).status, "pending");
  assert.equal(playProduct("tok", "songlog_lifetime", { ...bought, purchaseState: 1 }).status, "refunded");
});

test("a Pub/Sub push names the purchase and its kind", () => {
  const push = (notice: unknown) => ({ message: { data: Buffer.from(JSON.stringify(notice)).toString("base64") } });
  assert.deepEqual(playNotice(push({ subscriptionNotification: { purchaseToken: "a", notificationType: 2 } })), {
    token: "a",
    kind: "subscription",
  });
  assert.deepEqual(playNotice(push({ oneTimeProductNotification: { purchaseToken: "b", sku: "songlog_lifetime" } })), {
    token: "b",
    kind: "product",
    product: "songlog_lifetime",
  });
  assert.deepEqual(playNotice(push({ voidedPurchaseNotification: { purchaseToken: "c" } })), { token: "c", kind: "voided" });
  assert.equal(playNotice(push({ testNotification: { version: "1.0" } })), null);
  assert.equal(playNotice({}), null);
});

const prices = paddlePrices({
  PADDLE_PRICE_MONTHLY: "pri_m",
  PADDLE_PRICE_YEARLY: "pri_y",
  PADDLE_PRICE_YEARLY_NO_TRIAL: "pri_y2",
  PADDLE_PRICE_LIFETIME: "pri_l",
});

function paddleSub(status: string, extra: Record<string, unknown> = {}) {
  return {
    event_type: "subscription.updated",
    data: {
      id: "sub_1",
      status,
      custom_data: { user_id: USER },
      customer_id: "ctm_1",
      started_at: "2026-12-01T10:00:00Z",
      current_billing_period: { starts_at: "2026-12-01T10:00:00Z", ends_at: "2026-12-04T10:00:00Z" },
      items: [{ price: { id: "pri_y", billing_cycle: { interval: "year", frequency: 1 } }, trial_dates: { ends_at: "2026-12-04T10:00:00Z" } }],
      ...extra,
    },
  };
}

test("a Paddle subscription: trialing, active, cancelled at the period's end, past due, ended", () => {
  const trial = paddleEvent(paddleSub("trialing"), prices)!;
  assert.equal(trial.status, "trial");
  assert.equal(trial.period, "yearly");
  assert.equal(trial.user_id, USER);
  assert.equal(trial.token, "sub_1");
  assert.equal(trial.trial_until, "2026-12-04T10:00:00Z");
  assert.equal(trial.expires_at, "2026-12-04T10:00:00Z");
  assert.equal(paddleEvent(paddleSub("active"), prices)!.status, "active");
  assert.equal(paddleEvent(paddleSub("active", { scheduled_change: { action: "cancel" } }), prices)!.status, "canceled");
  assert.equal(paddleEvent(paddleSub("past_due"), prices)!.status, "grace");
  assert.equal(paddleEvent(paddleSub("canceled"), prices)!.status, "expired");
  assert.equal(paddleEvent(paddleSub("paused"), prices)!.status, "expired");
});

test("Paddle's lifetime is a completed transaction with no subscription, a subscription's own ones are skipped", () => {
  const lifetime = {
    event_type: "transaction.completed",
    data: { id: "txn_1", custom_data: { user_id: USER }, billed_at: "2026-12-05T10:00:00Z", items: [{ price: { id: "pri_l" } }] },
  };
  const purchase = paddleEvent(lifetime, prices)!;
  assert.equal(purchase.period, "lifetime");
  assert.equal(purchase.status, "active");
  assert.equal(purchase.token, "txn_1");
  assert.equal(purchase.expires_at, null);
  assert.equal(paddleEvent({ ...lifetime, data: { ...lifetime.data, subscription_id: "sub_1" } }, prices), null);
  assert.equal(paddleEvent({ event_type: "customer.updated", data: {} }, prices), null);
});

test("only an approved Paddle refund ends a purchase", () => {
  const adjustment = (status: string, action = "refund") => ({
    event_type: "adjustment.updated",
    data: { action, status, transaction_id: "txn_1" },
  });
  assert.equal(paddleRefund(adjustment("approved")), "txn_1");
  assert.equal(paddleRefund(adjustment("pending_approval")), null);
  assert.equal(paddleRefund(adjustment("approved", "credit")), null);
});

test("the trial is once per account: a second yearly checkout sells the price without it", () => {
  assert.equal(checkoutPrice("yearly", false, prices), "pri_y");
  assert.equal(checkoutPrice("yearly", true, prices), "pri_y2");
  assert.equal(checkoutPrice("monthly", true, prices), "pri_m");
  assert.equal(checkoutPrice("lifetime", false, prices), "pri_l");
  assert.equal(checkoutPrice("weekly", false, prices), undefined);
  assert.equal(paddleEvent(paddleSub("active", { items: [{ price: { id: "pri_y2" } }] }), prices)!.period, "yearly");
});

test("Paddle's signature: the HMAC of ts:body, refused when altered, stale or missing", async () => {
  const body = '{"event_type":"subscription.created"}';
  const ts = 1765000000;
  const h1 = createHmac("sha256", "pdl_secret").update(`${ts}:${body}`).digest("hex");
  const now = ts * 1000 + 10_000;
  assert.equal(await paddleSigned(`ts=${ts};h1=${h1}`, body, "pdl_secret", now), true);
  assert.equal(await paddleSigned(`ts=${ts};h1=${h1}`, body + " ", "pdl_secret", now), false);
  assert.equal(await paddleSigned(`ts=${ts};h1=${h1}`, body, "other", now), false);
  assert.equal(await paddleSigned(`ts=${ts};h1=${h1}`, body, "pdl_secret", now + 600_000), false);
  assert.equal(await paddleSigned(null, body, "pdl_secret", now), false);
});

test("a pricing preview's prices by plan, in the buyer's currency", () => {
  const preview = {
    details: {
      line_items: [
        { price: { id: "pri_m" }, formatted_unit_totals: { total: "₺49,00" } },
        { price: { id: "pri_y" }, formatted_unit_totals: { total: "₺399,00" } },
        { price: { id: "pri_l" }, formatted_unit_totals: { total: "₺999,00" } },
        { price: { id: "pri_other" }, formatted_unit_totals: { total: "₺1,00" } },
      ],
    },
  };
  assert.deepEqual(previewPrices(preview, prices), { monthly: "₺49,00", yearly: "₺399,00", lifetime: "₺999,00" });
  assert.deepEqual(previewPrices({}, prices), {});
});
