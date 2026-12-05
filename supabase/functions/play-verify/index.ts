// The phone's purchase, sent right after Google Play's sheet closes: Play is asked about it with the service
// account, the purchase is acknowledged (or Play refunds it after three days) and the user's plan worked out again.
// The phone buys with its user's id as the obfuscated account id, so a token cannot be claimed by another account.
import { json, play, save, userOf } from "../_shared/server.ts";
import { PLAY_LIFETIME, playProduct, playSubscription } from "../_shared/stores.ts";

Deno.serve(async (request) => {
  const user = await userOf(request);
  if (!user) return json({ error: "sign in" }, 401);
  const { product, token } = await request.json().catch(() => ({}));
  if (typeof product !== "string" || typeof token !== "string") return json({ error: "product and token" }, 400);
  try {
    const lifetime = product === PLAY_LIFETIME;
    const raw = lifetime
      ? await play(`purchases/products/${product}/tokens/${token}`)
      : await play(`purchases/subscriptionsv2/tokens/${token}`);
    const purchase = lifetime ? playProduct(token, product, raw) : playSubscription(token, raw);
    if (purchase.user_id && purchase.user_id !== user.id) return json({ error: "another account" }, 403);
    purchase.user_id = user.id;
    const unacknowledged = lifetime
      ? raw.acknowledgementState === 0 && raw.purchaseState === 0
      : raw.acknowledgementState === "ACKNOWLEDGEMENT_STATE_PENDING" && purchase.status !== "pending";
    if (unacknowledged) {
      await play(
        lifetime
          ? `purchases/products/${product}/tokens/${token}:acknowledge`
          : `purchases/subscriptions/${raw.lineItems[0].productId}/tokens/${token}:acknowledge`,
        {},
      );
    }
    await save(purchase, raw);
    return json({ status: purchase.status, period: purchase.period });
  } catch (error) {
    console.error(error);
    return json({ error: "store" }, 502);
  }
});
