import { deepStrictEqual, equal, ok } from "node:assert/strict";
import { message, stages } from "./notifications.ts";
import type { OrderStatus } from "./database_types.ts";

const base = {
  kind: "push",
  event_id: 7,
  order_id: "order",
  status: "placed",
  eta_at: null,
  latest: true,
  fcm_token: "fcm-registration",
  activity_token: "activity-token",
} satisfies Parameters<typeof message>[0];

Deno.test("every order status sends a distinct customer push with the tracking route", () => {
  equal(Object.keys(stages).length, 9);
  const titles = new Set<string>();
  for (const status of Object.keys(stages) as OrderStatus[]) {
    const payload = message({ ...base, status });
    ok(payload?.notification);
    titles.add(payload.notification.title);
    deepStrictEqual(payload.data, { orderId: "order", status, eventId: "7" });
    equal(payload.android.notification.channel_id, "foodie_orders");
    equal(payload.apns.headers["apns-collapse-id"], "foodie-7");
  }
  equal(titles.size, 9);
});

Deno.test("only current iOS activity updates are sent and terminal events end the activity", () => {
  const active = {
    ...base,
    kind: "live",
    status: "out_for_delivery",
    eta_at: "2026-12-29T20:00:00Z",
  } as const;
  const now = 1798574100;
  const update = message(active, now);
  ok(update?.apns?.live_activity_token);
  equal(update.apns.payload.aps.event, "update");
  equal(
    update.apns.payload.aps["content-state"].etaEpochSeconds,
    Date.parse(active.eta_at) / 1000,
  );
  equal(message({ ...active, latest: false }, now), null);
  equal(message({ ...active, activity_token: null }, now), null);
  for (const status of ["delivered", "rejected", "canceled"] as const) {
    const result = message({ ...active, status, eta_at: null }, now);
    ok(result?.apns?.live_activity_token);
    equal(result.apns.payload.aps.event, "end");
    equal(result.apns.payload.aps["dismissal-date"], now + 900);
  }
});
