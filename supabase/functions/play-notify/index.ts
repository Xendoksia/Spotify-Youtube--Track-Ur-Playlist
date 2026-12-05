// Google Play's Real-time developer notifications through a Pub/Sub push subscription: a renewal, a cancellation,
// a lapsed payment or a refund on the phone. The push URL carries a secret (?secret=PLAY_NOTIFY_SECRET), as Pub/Sub
// sends no signature of its own, and the notice only names the purchase, so Play is asked again for its state.
import { json, play, refund, save } from "../_shared/server.ts";
import { PLAY_LIFETIME, playNotice, playProduct, playSubscription } from "../_shared/stores.ts";

Deno.serve(async (request) => {
  const secret = Deno.env.get("PLAY_NOTIFY_SECRET");
  if (!secret || new URL(request.url).searchParams.get("secret") !== secret) return json({ error: "forbidden" }, 403);
  const notice = playNotice(await request.json().catch(() => null));
  // Test notices and unknown kinds are answered too, or Pub/Sub sends them again and again
  if (!notice) return json({ ok: true });
  try {
    if (notice.kind === "voided") {
      await refund("play", notice.token);
    } else if (notice.kind === "product") {
      const product = notice.product ?? PLAY_LIFETIME;
      const raw = await play(`purchases/products/${product}/tokens/${notice.token}`);
      await save(playProduct(notice.token, product, raw), raw);
    } else {
      const raw = await play(`purchases/subscriptionsv2/tokens/${notice.token}`);
      await save(playSubscription(notice.token, raw), raw);
    }
    return json({ ok: true });
  } catch (error) {
    console.error(error);
    return json({ error: "store" }, 500);
  }
});
