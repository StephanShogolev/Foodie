import {
  json,
  serviceClient,
  signedInUser,
  testStripe,
  uuid,
} from "../_shared/config.ts";

interface CheckoutInput {
  checkoutKey: string;
  restaurantId: string;
  items: {
    menuItemId: string;
    quantity: number;
    removedIngredients: string[];
  }[];
  address: string;
  courierNote: string;
  phone: string;
  leaveAtDoor: boolean;
  utensils: number;
}

interface CheckoutOrder {
  id: string;
  status: string | null;
  total_cents: number;
  currency: string;
  created_at: string;
}

function valid(input: Partial<CheckoutInput> | null): input is CheckoutInput {
  return Boolean(
    input &&
      typeof input.checkoutKey === "string" && uuid.test(input.checkoutKey) &&
      typeof input.restaurantId === "string" && uuid.test(input.restaurantId) &&
      Array.isArray(input.items) && input.items.length >= 1 &&
      input.items.length <= 30 &&
      input.items.every((item) =>
        item && typeof item.menuItemId === "string" &&
        uuid.test(item.menuItemId) &&
        Number.isInteger(item.quantity) && item.quantity >= 1 &&
        item.quantity <= 20 &&
        Array.isArray(item.removedIngredients) &&
        item.removedIngredients.length <= 20 &&
        item.removedIngredients.every((ingredient) =>
          typeof ingredient === "string" && ingredient.length <= 120
        )
      ) &&
      typeof input.address === "string" && input.address.trim().length >= 4 &&
      input.address.length <= 240 &&
      typeof input.courierNote === "string" &&
      input.courierNote.length <= 500 &&
      typeof input.phone === "string" && input.phone.length <= 32 &&
      typeof input.leaveAtDoor === "boolean" &&
      typeof input.utensils === "number" && Number.isInteger(input.utensils) &&
      input.utensils >= 0 && input.utensils <= 20,
  );
}

Deno.serve(async (request) => {
  if (request.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }
  try {
    const user = await signedInUser(request);
    if (!user) return json({ error: "Sign in required" }, 401);
    const raw = await request.text();
    if (raw.length > 32_000) {
      return json({ error: "Checkout details too large" }, 413);
    }
    let input: Partial<CheckoutInput> | null;
    try {
      input = JSON.parse(raw);
    } catch {
      return json({ error: "Invalid checkout JSON" }, 400);
    }
    if (!valid(input)) return json({ error: "Invalid checkout details" }, 400);

    const backend = serviceClient();
    const stripe = testStripe();
    const { data: order, error: checkoutError } = await backend.rpc(
      "foodie_create_checkout",
      {
        customer: user.id,
        request_key: input.checkoutKey,
        restaurant: input.restaurantId,
        request_items: input.items.map((
          { menuItemId, quantity, removedIngredients },
        ) => ({
          menuItemId,
          quantity,
          removedIngredients: [...new Set(removedIngredients)].sort(),
        })),
        address: input.address,
        note: input.courierNote,
        contact_phone: input.phone,
        doorstep: input.leaveAtDoor,
        extras: input.utensils,
      },
    ).single<CheckoutOrder>();
    if (checkoutError?.code === "22023") {
      return json({ error: checkoutError.message }, 422);
    }
    if (checkoutError || !order) throw new Error("Could not save checkout");

    if (order.status) {
      return json({
        orderId: order.id,
        status: order.status,
        amountCents: order.total_cents,
        currency: order.currency,
      });
    }

    const { data: billing, error: billingError } = await backend.from("billing")
      .select("payment_intent_id").eq("order_id", order.id).single();
    if (billingError || !billing) {
      throw new Error("Could not load billing record");
    }
    if (
      !billing.payment_intent_id &&
      Date.now() - Date.parse(order.created_at) > 23 * 60 * 60 * 1000
    ) {
      return json({ error: "Checkout expired. Start a new checkout." }, 409);
    }

    const intent = billing.payment_intent_id
      ? await stripe.paymentIntents.retrieve(billing.payment_intent_id)
      : await stripe.paymentIntents.create({
        amount: order.total_cents,
        currency: order.currency,
        automatic_payment_methods: { enabled: true },
        metadata: { foodie_order_id: order.id },
      }, { idempotencyKey: `foodie-checkout-${order.id}` });

    const { data: bound, error: bindError } = await backend.rpc(
      "foodie_attach_payment",
      {
        order_uuid: order.id,
        intent: intent.id,
      },
    );
    if (bindError || !bound || intent.livemode) {
      throw new Error("Could not bind test payment");
    }
    if (intent.status === "canceled") {
      return json({ error: "Payment expired. Start a new checkout." }, 409);
    }
    const awaitingWebhook = intent.status === "succeeded" ||
      intent.status === "processing";
    return json({
      orderId: order.id,
      amountCents: order.total_cents,
      currency: order.currency,
      status: null,
      awaitingWebhook,
      ...(awaitingWebhook ? {} : { clientSecret: intent.client_secret }),
    });
  } catch (error) {
    if (error instanceof Error && error.name === "StripeIdempotencyError") {
      return json({
        error: "Checkout is being prepared. Retry with the same checkout key.",
      }, 409);
    }
    console.error(
      "checkout failed",
      error instanceof Error ? error.name : "unknown",
    );
    return json({ error: "Checkout is temporarily unavailable" }, 503);
  }
});
