// Paddle's webhooks for the computer's purchases: a subscription starting, renewing, failing, ending, a lifetime
// purchase and a refund. Only signed ones count (PADDLE_WEBHOOK_SECRET), and the user is the custom_data.user_id the
// checkout was opened with (paddle-checkout).
import { json, refund, save } from "../_shared/server.ts";
import { paddleEvent, paddlePrices, paddleRefund, paddleSigned } from "../_shared/stores.ts";

Deno.serve(async (request) => {
  const body = await request.text();
  if (!(await paddleSigned(request.headers.get("Paddle-Signature"), body, Deno.env.get("PADDLE_WEBHOOK_SECRET") ?? ""))) {
    return json({ error: "signature" }, 401);
  }
  const event = JSON.parse(body);
  try {
    const refunded = paddleRefund(event);
    if (refunded) await refund("paddle", refunded);
    const purchase = paddleEvent(event, paddlePrices(Deno.env.toObject()));
    if (purchase) await save(purchase, event.data);
    return json({ ok: true });
  } catch (error) {
    console.error(error);
    return json({ error: "save" }, 500);
  }
});
