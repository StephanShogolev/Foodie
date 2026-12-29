import { createClient } from "npm:@supabase/supabase-js@2.49.1";
import Stripe from "npm:stripe@17.7.0";

export function env(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing configuration: ${name}`);
  return value;
}

function supabaseKey(modern: string, legacy: string) {
  const keyring = Deno.env.get(modern);
  if (keyring) {
    const keys = JSON.parse(keyring) as Record<string, string>;
    const key = keys.default ?? Object.values(keys)[0];
    if (key) return key;
  }
  return env(legacy);
}

const clientOptions = {
  auth: { autoRefreshToken: false, persistSession: false },
};

export function serviceClient() {
  return createClient(
    env("SUPABASE_URL"),
    supabaseKey("SUPABASE_SECRET_KEYS", "SUPABASE_SERVICE_ROLE_KEY"),
    clientOptions,
  );
}

export async function signedInUser(request: Request) {
  const header = request.headers.get("authorization") ?? "";
  if (!header.startsWith("Bearer ")) return null;
  const auth = createClient(
    env("SUPABASE_URL"),
    supabaseKey("SUPABASE_PUBLISHABLE_KEYS", "SUPABASE_ANON_KEY"),
    clientOptions,
  );
  const { data, error } = await auth.auth.getUser(header.slice(7));
  return error ? null : data.user;
}

export function testStripe() {
  const key = env("STRIPE_SECRET_KEY");
  if (!(key.startsWith("sk_test_") || key.startsWith("rk_test_"))) {
    throw new Error("Foodie requires a Stripe test-mode secret key");
  }
  return new Stripe(key, {
    httpClient: Stripe.createFetchHttpClient(),
    maxNetworkRetries: 1,
    timeout: 12_000,
  });
}

export function json(data: unknown, status = 200) {
  return Response.json(data, {
    status,
    headers: { "cache-control": "no-store" },
  });
}

export const uuid = /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i;
