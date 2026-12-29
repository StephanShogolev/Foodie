import { timingSafeEqual } from "node:crypto";
import { GoogleAuth } from "npm:google-auth-library@9.15.1";
import { env, json, serviceClient, testStripe } from "../_shared/config.ts";
import { message } from "../_shared/notifications.ts";

import type {
  ClaimedJobRow,
  JobKind,
  JobOutcome,
} from "../_shared/database_types.ts";

type DispatchJob<K extends JobKind = JobKind> = {
  [Kind in K]: Omit<ClaimedJobRow, "kind"> & { kind: Kind };
}[K];

type Client = ReturnType<typeof serviceClient>;
type Outcome = { state: JobOutcome; detail?: string };

let firebase: { auth: GoogleAuth; project: string } | undefined;

function fcm() {
  if (firebase) return firebase;
  const credentials = JSON.parse(env("FCM_SERVICE_ACCOUNT_JSON"));
  const project = credentials.project_id;
  if (
    typeof project !== "string" || !/^[a-z0-9][a-z0-9-]{2,61}$/.test(project)
  ) {
    throw new Error("Invalid Firebase project ID");
  }
  firebase = {
    project,
    auth: new GoogleAuth({
      credentials,
      scopes: ["https://www.googleapis.com/auth/firebase.messaging"],
    }),
  };
  return firebase;
}

function authorized(request: Request) {
  const secret = env("FOODIE_DISPATCH_SECRET");
  if (secret.length < 32) throw new Error("Invalid dispatch secret");
  const encoder = new TextEncoder();
  const actual = encoder.encode(request.headers.get("authorization") ?? "");
  const expected = encoder.encode(`Bearer ${secret}`);
  return actual.length === expected.length && timingSafeEqual(actual, expected);
}

async function send(
  job: DispatchJob<Exclude<JobKind, "refund">>,
  database: Client,
): Promise<Outcome> {
  const data = message(job);
  if (!data) return { state: "ok" };
  const { project, auth } = fcm();
  const accessToken = await auth.getAccessToken();
  if (!accessToken) {
    return { state: "retry", detail: "Firebase access token unavailable" };
  }

  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${project}/messages:send`,
    {
      method: "POST",
      headers: {
        authorization: `Bearer ${accessToken}`,
        "content-type": "application/json",
      },
      body: JSON.stringify({ message: data }),
      signal: AbortSignal.timeout(12_000),
    },
  );
  if (response.ok) return { state: "ok" };
  const body = await response.json().catch(() => ({}));
  const code = body.error?.details?.find((detail: { errorCode?: string }) =>
    detail.errorCode
  )?.errorCode;
  if (code === "UNREGISTERED" && job.kind === "push") {
    const { error } = await database.from("push_devices").update({
      enabled: false,
    })
      .eq("id", job.device_id).eq("token", job.fcm_token);
    if (error) {
      return { state: "retry", detail: "Could not disable expired FCM token" };
    }
    return { state: "failed", detail: "Expired FCM token" };
  }
  if (code === "UNREGISTERED" && job.kind === "live") {
    return { state: "failed", detail: "Expired Live Activity registration" };
  }
  return { state: "retry", detail: `FCM HTTP ${response.status}` };
}

async function refund(
  job: DispatchJob<"refund">,
  database: Client,
): Promise<Outcome> {
  if (!job.payment_intent_id) {
    return { state: "failed", detail: "No payment intent attached" };
  }
  const stripe = testStripe();
  let result;
  if (job.refund_id) {
    result = await stripe.refunds.retrieve(job.refund_id);
  } else {
    // Stripe may expire idempotency keys. Check for an already created Foodie refund before retrying.
    const existing = await stripe.refunds.list({
      payment_intent: job.payment_intent_id,
      limit: 100,
    });
    result = existing.data.find((item) =>
      item.metadata?.foodie_order_id === job.order_id
    );
    result ??= await stripe.refunds.create({
      payment_intent: job.payment_intent_id,
      amount: job.amount_cents,
      metadata: { foodie_order_id: job.order_id },
    }, { idempotencyKey: `foodie-refund-${job.order_id}` });
  }
  const refundIntent = typeof result.payment_intent === "string"
    ? result.payment_intent
    : result.payment_intent?.id;
  if (
    refundIntent !== job.payment_intent_id ||
    result.amount !== job.amount_cents || result.currency !== "usd"
  ) {
    return { state: "failed", detail: "Refund does not match test order" };
  }
  const { data, error } = await database.rpc("foodie_store_refund", {
    order_uuid: job.order_id,
    intent: job.payment_intent_id,
    refund: result.id,
    amount: result.amount,
    succeeded: result.status === "succeeded",
  });
  if (error || !data) {
    return { state: "retry", detail: "Could not record Stripe refund" };
  }
  if (result.status === "succeeded") return { state: "ok" };
  if (result.status === "failed" || result.status === "canceled") {
    return { state: "failed", detail: `Stripe refund ${result.status}` };
  }
  return { state: "retry", detail: "Waiting for Stripe refund" };
}

Deno.serve(async (request) => {
  if (request.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }
  try {
    if (!authorized(request)) return json({ error: "Unauthorized" }, 401);
    const database = serviceClient();
    const { data, error } = await database.rpc("foodie_claim_jobs", {
      batch_size: 12,
    });
    if (error || !Array.isArray(data)) {
      throw new Error("Could not claim dispatch jobs");
    }

    const jobs = data as DispatchJob[];
    const results = await Promise.all(jobs.map(async (job) => {
      let outcome: Outcome;
      try {
        outcome = await (job.kind === "refund"
          ? refund(job, database)
          : send(job, database));
      } catch {
        outcome = {
          state: "retry",
          detail: `${job.kind} provider request failed`,
        };
      }
      const { data: finished, error: finishError } = await database.rpc(
        "foodie_finish_job",
        {
          job: job.job_id,
          lease: job.lease_id,
          outcome: outcome.state,
          detail: outcome.detail ?? null,
        },
      );
      return finishError || !finished ? "unacknowledged" : outcome.state;
    }));
    return json({
      claimed: results.length,
      sentOrSkipped: results.filter((result) => result === "ok").length,
      retrying: results.filter((result) => result === "retry").length,
      failed: results.filter((result) => result === "failed").length,
      unacknowledged: results.filter((result) =>
        result === "unacknowledged"
      ).length,
    });
  } catch {
    return json({ error: "Dispatcher temporarily unavailable" }, 503);
  }
});
