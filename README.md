# Foodie

Foodie has two Flutter apps for Android and iOS. Both use the same hosted Supabase backend.

| App | Android Studio project directory |
| --- | --- |
| Customer ordering | This directory |
| Restaurant order management | `apps/restaurant` |

Open the app directory in Android Studio and run `flutter pub get`, then `flutter run` with an Android device or iOS simulator selected. The default configuration uses the Foodie Supabase project and Stripe test mode. The shared client is in `packages/foodie_core`. Both apps take their colors, type, icons and components from `packages/foodie_ui`. Colors, type, buttons, cards, empty states and the tab bar are the same on iOS and Android. `src/platform.dart` holds what follows the system: alerts, sheets, time pickers and haptics.

Customers can create an email account, browse, customize dishes, pay by test card, and track their order. Staff sign in with a Supabase account that has a row in `restaurant_members` for their restaurant. The queue only shows paid orders. Restaurant staff can accept or reject a new order and advance accepted orders. Customers can cancel while an order is placed or accepted.

## Test

Run `flutter analyze` and `flutter test` from each app directory. For an end-to-end sandbox check, use a separate customer account and restaurant staff account. Place an order with Stripe's test card `4242 4242 4242 4242`, any future expiration and any three-digit security code. Confirm the customer sees **Placed**, then advance the order in the restaurant app while tracking it in the customer app. Test rejection and cancellation on separate orders, so you can also check those paths and the refund state.

Order updates appear in an open app through Supabase Realtime. Device push notifications and Dynamic Island Live Activities are deferred.

See [FOODIE_BACKEND.md](FOODIE_BACKEND.md) for the backend schema, deployment and operational checks.
