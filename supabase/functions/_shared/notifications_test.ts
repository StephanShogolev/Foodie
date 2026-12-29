import { deepStrictEqual, equal, ok } from "node:assert/strict";
import { type Job, message, stages, type Status } from "./notifications.ts";

const base: Job = {
  job_id: 1,
  lease_id: "lease",
  kind: "push",
  attempt: 1,
  event_id: 7,
  order_id: "order",
  status: "placed",
  eta_at: null,
  latest: true,
  device_id: "device",
  fcm_token: "fcm-registration",
  activity_token: "activity-token",
  payment_intent_id: null,
  refund_id: null,
  amount_cents: 0,
};

Deno.test("every order status sends a distinct customer push with the tracking route", () => {
  equal(Object.keys(stages).length, 9);
  const titles = new Set<string>();
  for (const status of Object.keys(stages) as Status[]) {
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
