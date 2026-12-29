import Stripe from "npm:stripe@17.7.0";
import {
  env,
  json,
  serviceClient,
  testStripe,
  uuid,
} from "../_shared/config.ts";

Deno.serve(async (request) => {
  if (request.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }
  const signature = request.headers.get("stripe-signature");
  if (!signature) return json({ error: "Stripe signature missing" }, 400);

  let stripe: Stripe;
  let webhookSecret: string;
  try {
    stripe = testStripe();
    webhookSecret = env("STRIPE_WEBHOOK_SECRET");
  } catch {
    return json({ error: "Webhook configuration unavailable" }, 503);
  }
  let event: Stripe.Event;
  try {
    event = await stripe.webhooks.constructEventAsync(
      await request.text(),
      signature,
      webhookSecret,
      undefined,
      Stripe.createSubtleCryptoProvider(),
    );
  } catch {
    return json({ error: "Invalid webhook signature" }, 400);
  }
  if (event.livemode) return json({ error: "Test events only" }, 400);
  if (event.type !== "payment_intent.succeeded") {
    return json({ received: true });
  }

  const intent = event.data.object;
  const orderId = intent.metadata.foodie_order_id;
  if (!orderId || !uuid.test(orderId)) return json({ received: true });
  try {
    const { data, error } = await serviceClient().rpc(
      "foodie_confirm_payment",
      {
        order_uuid: orderId,
        intent: intent.id,
        received: intent.amount_received,
        currency_code: intent.currency,
      },
    );
    if (error) throw new Error("Could not record payment");
    if (!data) {
      console.error("Payment did not match Foodie billing data", event.id);
      return json({ error: "Payment reconciliation pending" }, 409);
    }
    return json({ received: true });
  } catch {
    return json({ error: "Webhook temporarily unavailable" }, 503);
  }
});
