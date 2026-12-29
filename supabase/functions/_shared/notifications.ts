export const stages = {
  placed: {
    title: "Order placed",
    body: "We sent your order to the restaurant.",
    terminal: false,
  },
  accepted: {
    title: "Order accepted",
    body: "The restaurant confirmed your order.",
    terminal: false,
  },
  preparing: {
    title: "Your food is being prepared",
    body: "The kitchen is making your order.",
    terminal: false,
  },
  ready: {
    title: "Order ready for pickup",
    body: "Your food is packed and ready.",
    terminal: false,
  },
  waiting_for_delivery_person: {
    title: "Waiting for a delivery person",
    body: "We’re waiting for someone to pick up your order.",
    terminal: false,
  },
  out_for_delivery: {
    title: "Your order is on the way",
    body: "Your delivery person is on the way.",
    terminal: false,
  },
  delivered: {
    title: "Order delivered",
    body: "Your order has been delivered. Enjoy your meal!",
    terminal: true,
  },
  rejected: {
    title: "Order rejected",
    body: "The restaurant couldn’t accept your order.",
    terminal: true,
  },
  canceled: {
    title: "Order canceled",
    body: "You canceled this order.",
    terminal: true,
  },
} as const;

export type Status = keyof typeof stages;

export interface Job {
  job_id: number;
  lease_id: string;
  kind: "push" | "live" | "refund";
  attempt: number;
  event_id: number;
  order_id: string;
  status: Status;
  eta_at: string | null;
  latest: boolean;
  device_id: string | null;
  fcm_token: string | null;
  activity_token: string | null;
  payment_intent_id: string | null;
  refund_id: string | null;
  amount_cents: number;
}

export function message(job: Job, nowSeconds = Math.floor(Date.now() / 1000)) {
  if (!job.fcm_token || job.kind === "refund") return null;
  const state = stages[job.status];
  if (job.kind === "push") {
    return {
      token: job.fcm_token,
      notification: { title: state.title, body: state.body },
      data: {
        orderId: job.order_id,
        status: job.status,
        eventId: String(job.event_id),
      },
      android: {
        priority: "HIGH",
        notification: {
          channel_id: "foodie_orders",
          tag: `foodie-${job.event_id}`,
        },
      },
      apns: {
        headers: { "apns-collapse-id": `foodie-${job.event_id}` },
        payload: {
          aps: { sound: "default", "thread-id": `order-${job.order_id}` },
        },
      },
    };
  }
  if (!job.latest || !job.activity_token) return null;
  return {
    token: job.fcm_token,
    apns: {
      live_activity_token: job.activity_token,
      headers: { "apns-priority": "10" },
      payload: {
        aps: {
          timestamp: nowSeconds,
          event: state.terminal ? "end" : "update",
          "content-state": {
            status: job.status,
            etaEpochSeconds: job.eta_at
              ? Math.floor(Date.parse(job.eta_at) / 1000)
              : null,
          },
          ...(state.terminal ? { "dismissal-date": nowSeconds + 900 } : {}),
        },
      },
    },
  };
}
