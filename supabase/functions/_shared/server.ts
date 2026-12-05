// What the payment functions share on the server: the database with the service role, the signed-in user of a
// request, and Google Play's API with the service account.
import { createClient } from "npm:@supabase/supabase-js@2";
import type { Purchase } from "./stores.ts";

export const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});

export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}

/** The user whose token the request carries (the apps send their session's), null without a valid one */
export async function userOf(request: Request): Promise<{ id: string; email?: string } | null> {
  const token = request.headers.get("Authorization")?.replace(/^Bearer /, "");
  if (!token) return null;
  const { data } = await admin.auth.getUser(token);
  return data.user ? { id: data.user.id, email: data.user.email } : null;
}

/** Saves what the store said of a purchase and works out its user's plan again. A purchase with no user of its own
 * keeps the one saved before (a store's notice names only the token) */
export async function save(purchase: Purchase, raw: unknown): Promise<string | null> {
  let user = purchase.user_id;
  if (!user) {
    const { data } = await admin.from("purchases").select("user_id").eq("store", purchase.store)
      .eq("token", purchase.token).maybeSingle();
    user = data?.user_id ?? null;
  }
  if (!user) return null;
  const { error } = await admin.from("purchases").upsert({ ...purchase, user_id: user, raw });
  if (error) throw error;
  const applied = await admin.rpc("apply_purchases", { uid: user });
  if (applied.error) throw applied.error;
  return user;
}

/** Marks a saved purchase refunded (a voided Play purchase, a Paddle refund) and works out its user's plan again */
export async function refund(store: "play" | "paddle", token: string): Promise<void> {
  const { data } = await admin.from("purchases").update({ status: "refunded" }).eq("store", store).eq("token", token)
    .select("user_id").maybeSingle();
  if (data?.user_id) await admin.rpc("apply_purchases", { uid: data.user_id });
}

let google: { token: string; until: number } | null = null;

/** An access token for the Play Developer API from the service account's key (secret PLAY_SERVICE_ACCOUNT, the
 * JSON file Google Cloud gives), kept until shortly before it runs out */
async function googleToken(): Promise<string> {
  if (google && google.until > Date.now() + 60_000) return google.token;
  const account = JSON.parse(Deno.env.get("PLAY_SERVICE_ACCOUNT")!);
  const now = Math.floor(Date.now() / 1000);
  const encode = (value: unknown) =>
    btoa(typeof value === "string" ? value : JSON.stringify(value)).replace(/=+$/, "").replace(/\+/g, "-")
      .replace(/\//g, "_");
  const unsigned = `${encode({ alg: "RS256", typ: "JWT" })}.${encode({
    iss: account.client_email,
    scope: "https://www.googleapis.com/auth/androidpublisher",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  })}`;
  const pem = account.private_key.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const key = await crypto.subtle.importKey(
    "pkcs8",
    Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned)));
  const jwt = `${unsigned}.${encode(String.fromCharCode(...signature))}`;
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: jwt }),
  });
  if (!response.ok) throw new Error(`Google token: ${response.status} ${await response.text()}`);
  const body = await response.json();
  google = { token: body.access_token, until: Date.now() + body.expires_in * 1000 };
  return google.token;
}

const PACKAGE = () => Deno.env.get("PLAY_PACKAGE") ?? "io.github.xendoksia.playlist_tracker";
const API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications";

/** Calls the Play Developer API for this app: GET when there is no body, POST otherwise */
export async function play(path: string, body?: unknown): Promise<any> {
  const response = await fetch(`${API}/${PACKAGE()}/${path}`, {
    method: body === undefined ? "GET" : "POST",
    headers: { Authorization: `Bearer ${await googleToken()}`, "Content-Type": "application/json" },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  if (!response.ok) throw new Error(`Play ${path}: ${response.status} ${await response.text()}`);
  const text = await response.text();
  return text ? JSON.parse(text) : {};
}
