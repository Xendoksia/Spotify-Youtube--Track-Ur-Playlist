// The computer's way to buy and to manage a plan bought there. POST {period} makes a Paddle transaction for the
// signed-in user (their id in custom_data, their email filled in) and answers its checkout URL, which the app opens
// in the browser. The yearly price carries the 3 day trial in Paddle, so an account that already had a trial gets
// the yearly price without one. POST {portal: true} answers the customer portal's URL for cancelling or changing
// the card.
import { admin, json, userOf } from "../_shared/server.ts";
import { checkoutPrice, paddlePrices } from "../_shared/stores.ts";

const API = () => Deno.env.get("PADDLE_SANDBOX") === "1" ? "https://sandbox-api.paddle.com" : "https://api.paddle.com";

async function paddle(path: string, body: unknown): Promise<any> {
  const response = await fetch(`${API()}/${path}`, {
    method: "POST",
    headers: { Authorization: `Bearer ${Deno.env.get("PADDLE_API_KEY")}`, "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
  if (!response.ok) throw new Error(`Paddle ${path}: ${response.status} ${await response.text()}`);
  return (await response.json()).data;
}

Deno.serve(async (request) => {
  const user = await userOf(request);
  if (!user) return json({ error: "sign in" }, 401);
  const { period, portal } = await request.json().catch(() => ({}));
  try {
    if (portal) {
      const { data } = await admin.from("purchases").select("raw").eq("user_id", user.id).eq("store", "paddle")
        .order("updated_at", { ascending: false }).limit(1).maybeSingle();
      const customer = data?.raw?.customer_id;
      if (!customer) return json({ error: "no purchase" }, 404);
      const session = await paddle(`customers/${customer}/portal-sessions`, {});
      return json({ url: session.urls.general.overview });
    }
    const { count } = await admin.from("purchases").select("token", { count: "exact", head: true })
      .eq("user_id", user.id).not("trial_until", "is", null);
    const price = checkoutPrice(period, (count ?? 0) > 0, paddlePrices(Deno.env.toObject()));
    if (!price) return json({ error: "period" }, 400);
    const transaction = await paddle("transactions", {
      items: [{ price_id: price, quantity: 1 }],
      custom_data: { user_id: user.id },
    });
    return json({ url: transaction.checkout?.url });
  } catch (error) {
    console.error(error);
    return json({ error: "store" }, 502);
  }
});
