# Foodie shared backend

The customer app and restaurant app share one Supabase project. This folder contains a PostgreSQL schema, Supabase Auth access rules, three Edge Functions, and a test fixture. It uses Stripe test mode and Firebase Cloud Messaging HTTP v1. The iOS app will request its own ActivityKit Live Activity, then this backend will update and end it through Firebase and APNs.

## Hosted test deployment

- Supabase development project `oiuhldahrjkbobcmeogm` (Foodie, West Europe). The initial SQL migration and Basil Kitchen seed were applied from the dashboard. The checkout and refund follow-up migration was applied from the dashboard. Both migration versions are recorded in the hosted migration history.
- Hosted checkout retains gateway JWT verification and validates the user with Supabase Auth. The Stripe webhook validates Stripe’s signature, and dispatch validates a dedicated server credential. Those two use in-function authentication without the legacy JWT gate.
- The Stripe sandbox destination is **Foodie Supabase test payments** and listens for `payment_intent.succeeded`. The real sandbox smoke test used synthetic order #4 at USD 17.99 and confirmed a paid order with exactly one Placed status event.
- The hosted rollback-only database test passed for account isolation, all nine order statuses, queueing, and refund state. Supabase Cron ran the dispatch function and completed the same USD 17.99 sandbox order’s full Stripe refund on its first attempt without an error.
- Firebase Cloud Messaging HTTP v1 is enabled in Foodie (`foodie-18db0`). The dedicated `foodie-push-dispatcher` service account has the Firebase Cloud Messaging API Admin role. Its replacement credential is saved in Foodie Edge Function Secrets as `FCM_SERVICE_ACCOUNT_JSON`, and the saved digest matches the credential that passed Google OAuth and an HTTP 200 FCM validation-only request. The downloaded-key attempt was retired. The replacement certificate expires in December 2027. Apple APNs configuration and device delivery remain unverified.

## Access and fulfillment

- Customers use Supabase email/password Auth. Their own profile, favorites, orders, items, and order history are available under row-level security. Public catalog access does not require sign-in.
- Restaurant staff use the same Auth system. An operator invites or creates their Auth account and adds a row to `restaurant_members`. Membership is scoped to one restaurant per row. Staff can read paid orders for their restaurants and advance them using the status RPC. Regular users cannot grant themselves membership.
- Stripe's signed `payment_intent.succeeded` webhook is the only client-facing path that can mark an order **Placed**. Checkout uses the database's price, validates customization and quantity, and snapshots the cart.
- Restaurant progression is **Placed → Accepted → Preparing → Ready → Waiting for delivery person → Out for delivery → Delivered**. The restaurant can choose **Rejected** while an order is Placed. The customer can choose **Canceled** while it is Placed or Accepted. Both outcomes queue a full test refund.
- A transaction writes each status event and queues customer push jobs for registered iOS and Android devices. The dispatcher retries provider failures. iOS devices with a registered ActivityKit token also receive the latest Live Activity update, with an end event for Delivered, Rejected, or Canceled. Push is best effort. Each status has a durable record in `order_events`.

## Deploy and connect the providers

1. Create a Supabase project on its free plan or use the chosen existing project. Run `supabase link --project-ref PROJECT_REF` and `supabase db push` from the Flutter project root. For a local instance, run `supabase start` with the CLI and its local runtime. The sample Basil Kitchen catalog seeds a local reset. Apply `supabase/seed.sql` separately to a hosted project only if you want those sample rows.
2. Keep email/password Auth enabled and choose the production email confirmation policy in the Supabase dashboard. Invite each restaurant operator through **Authentication → Users**, then add their staff membership from the SQL Editor. Replace both example UUIDs below with actual IDs. A customer registers directly using Supabase Auth.
3. Save a private configuration file from `supabase/.env.example`. Set a **Stripe test** secret key, the signing secret from the Stripe webhook endpoint, a dedicated random dispatch secret of at least 32 characters, and a Firebase service account JSON on one line. The service account needs permission to send FCM messages. Set the values with `supabase secrets set --env-file PATH_TO_PRIVATE_ENV`. Keep the file out of Git and out of mobile builds. Supabase supplies its own URL and keys to Edge Functions.
4. Deploy `checkout`, `stripe-webhook`, and `dispatch` using `supabase functions deploy FUNCTION_NAME` for each one. The function configuration delegates authentication to Supabase Auth, Stripe signature verification, or the private dispatch secret respectively.
5. In Stripe test mode, configure the endpoint `https://PROJECT_REF.supabase.co/functions/v1/stripe-webhook` for `payment_intent.succeeded`. Use the endpoint's own signing secret. Use test card details only.
6. In Firebase, enable Cloud Messaging for the customer Android and iOS app registrations. Upload the Apple APNs authentication key to the Firebase iOS app. The iOS app target will need push capability and an ActivityKit widget extension. Keep the Apple key in Firebase's console.
7. In Supabase Vault create `foodie_project_url` with the HTTPS project URL and `foodie_dispatch_secret` with the same value configured as `FOODIE_DISPATCH_SECRET` on the Edge Function. Run `supabase/ops/schedule-dispatch.sql` in the SQL Editor. It starts the dispatcher once a minute. For a manual smoke test, POST to `/functions/v1/dispatch` with its bearer secret.

```sql
insert into public.restaurant_members (restaurant_id, user_id)
values ('RESTAURANT_UUID', 'AUTH_USER_UUID')
on conflict do nothing;
```

[Supabase access rules](https://supabase.com/docs/guides/database/postgres/row-level-security) · [Scheduling the dispatcher](https://supabase.com/docs/guides/functions/schedule-functions)

[Stripe webhook setup](https://docs.stripe.com/webhooks) · [Firebase push setup](https://firebase.google.com/docs/cloud-messaging/send/v1-api) · [Firebase Live Activities](https://firebase.google.com/docs/cloud-messaging/customize-messages/live-activity)

## API contract for the Flutter apps

| Operation | Endpoint or table |
| --- | --- |
| Sign in / sign up | Supabase Auth email and password. Restaurant accounts also require verified membership. |
| Profile and saved places | `customer_profiles` and `favorites` with the authenticated user ID. |
| Catalog and map data | Select `restaurants` and `menu_items`. Coordinates are optional and must be populated for map pins. |
| Create payment | POST `checkout` with a signed-in user's access token and the payload below. Pass the returned `clientSecret` to Stripe PaymentSheet. |
| Verify checkout | Watch the order for `status = placed` or a later status. A null status represents an unpaid draft. `awaitingWebhook` means Stripe is processing or has reported success to checkout and the trusted webhook still needs to reconcile it. |
| Order details and history | Select `orders`, `order_items`, and `order_events` under RLS. Realtime publishes order and event changes. Refresh on screen resume or notification tap. |
| Restaurant progress / customer cancel | RPC `foodie_next_status` with `order_uuid`, `expected`, `next_status`, and optional `arrival_minutes` on dispatch. If the order has changed, refresh it. |
| Push registration | RPC `foodie_register_device` with `installation` (persisted UUID), `device_platform` (`ios` or `android`), and `fcm_token`. Register after sign-in, permission, and token refresh. Call `foodie_unregister_device` with `installation` before sign-out. |
| Push routing | The FCM data fields are `orderId`, `status`, and `eventId`. Open the order by its ID on a tap. Create the Android notification channel with ID `foodie_orders`. |
| iOS Live Activity | After payment, request the activity using ActivityKit with push type `token`. When its push token changes, call `foodie_register_activity` with `order_uuid`, the same `installation` UUID, and the hexadecimal ActivityKit `push_token`. Swift `ContentState` needs `status: String` and `etaEpochSeconds: Int?`. The backend queues the latest state at registration so it catches up with recent transitions. |

Checkout example. On a network retry use the same new `checkoutKey` and same checkout details. For an edited basket create a new key.

```json
{
  "checkoutKey": "a71cb8da-339f-4568-9d81-5ab5fbe98344",
  "restaurantId": "7c819d92-ea01-4405-a404-c502de590aa1",
  "items": [
    {
      "menuItemId": "74247270-b515-493f-b0b7-dc9af21f1351",
      "quantity": 1,
      "removedIngredients": ["Pine nuts"]
    }
  ],
  "address": "24 Market Street",
  "courierNote": "",
  "phone": "",
  "leaveAtDoor": false,
  "utensils": 0
}
```

## Verification and operations

- Local SQL regression suite with a disposable DB and the seed catalog applied. Run `psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/tests/lifecycle.sql` as the local administrator. The fixture rolls back. The migration and test passed on embedded PostgreSQL with the Supabase auth roles and publication emulated.
- Run `deno test supabase/functions/_shared/notifications_test.ts` to check all nine FCM payloads, Android routing, stale activity handling, and iOS end payloads.
- On configured devices, place a test order using the customer app, advance it as the assigned restaurant operator, and check push permission, notification taps and all three ActivityKit endings. For a rejected or canceled order, check the Stripe test Dashboard and the order's `payment_state`.
- For failed work, review `public.delivery_jobs` as an administrator. A finished job with `last_error` needs review. Fix configuration errors before requeuing. Reconcile any failed refund directly in Stripe before enqueuing a replacement. Broad provider delivery and device behavior require deployed credentials and physical-device verification.
