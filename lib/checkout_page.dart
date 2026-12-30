import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:uuid/uuid.dart';

import 'basket.dart';
import 'catalog_widgets.dart';
import 'delivery_location.dart';
import 'delivery_address_page.dart';
import 'food_widgets.dart';
import 'payment_success_page.dart';
import 'tracking_page.dart';

const _stripeKey = String.fromEnvironment(
  'FOODIE_STRIPE_PUBLISHABLE_KEY',
  defaultValue: 'pk_test_51UoU1xHQZrloD9PfD2lzfFo60zwkRzmJIVkmfqq5h8wUxUI1uPXvSP2G39Awdu8YJ9DTevcD2ACMOMPe2Vi2ANGT00HMweY528',
);

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({required this.api, required this.basket, super.key});
  final FoodieApi api;
  final Basket basket;

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final form = GlobalKey<FormState>();
  final address = TextEditingController();
  final phone = TextEditingController();
  final courierNote = TextEditingController();
  bool leaveAtDoor = false;
  bool busy = false;
  String? message;
  String? _request;
  String? _checkoutKey;

  @override
  void initState() {
    super.initState();
    unawaited(_fillAddress());
  }

  Future<void> _fillAddress() async {
    try {
      final profile = await widget.api.profile();
      if (mounted && address.text.isEmpty && !busy) {
        address.text = profile?.address ?? '';
      }
    } catch (_) {
      // Checkout can proceed with a manually entered address.
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final selected = DeliveryLocationScope.of(context)?.selected;
    if (address.text.isEmpty && selected != null) {
      address.text = selected.label;
    }
  }

  Future<void> pickAddress() async {
    final location = DeliveryLocationScope.of(context);
    final result = await open<DeliveryAddress>(
      context,
      DeliveryAddressPage(previous: address.text),
    );
    if (result == null || !mounted) return;
    address.text = result.label;
    location?.select(result);
  }

  @override
  void dispose() {
    address.dispose();
    phone.dispose();
    courierNote.dispose();
    super.dispose();
  }

  Future<void> pay() async {
    if (busy || !form.currentState!.validate()) return;
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform)) {
      setState(() => message = 'Open Foodie on iOS or Android to pay.');
      return;
    }
    final basket = widget.basket;
    final shownTotal = basket.total;
    final request = CheckoutDetails(
      restaurantId: basket.venue!.id,
      items: basket.lines.map((line) => line.toCheckoutLine()).toList(),
      address: address.text.trim(),
      phone: phone.text.trim(),
      courierNote: courierNote.text.trim(),
      leaveAtDoor: leaveAtDoor,
      utensils: basket.utensils,
    );
    final encoded = jsonEncode(request.toJson());
    if (_request != encoded) {
      _request = encoded;
      _checkoutKey = const Uuid().v4();
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final result = await widget.api.beginCheckout(
        request,
        checkoutKey: _checkoutKey!,
      );
      if (!mounted) return;
      final orderId = result.orderId;
      final secret = result.clientSecret;
      if (secret != null) {
        final amount = result.amountCents;
        if (amount != shownTotal && !await _confirmTotal(shownTotal, amount)) {
          _request = null;
          return;
        }
        if (!mounted) return;
        Stripe.publishableKey = _stripeKey;
        await Stripe.instance.applySettings();
        await Stripe.instance.initPaymentSheet(
          paymentSheetParameters: SetupPaymentSheetParameters(
            paymentIntentClientSecret: secret,
            merchantDisplayName: 'Foodie',
            appearance: const PaymentSheetAppearance(
              colors: PaymentSheetAppearanceColors(primary: brand),
            ),
          ),
        );
        if (!mounted) return;
        await Stripe.instance.presentPaymentSheet();
      }
      Order? paid;
      for (var attempt = 0; attempt < 6 && mounted; attempt++) {
        try {
          paid = await widget.api.order(orderId);
          if (paid?.status != null) break;
        } catch (_) {
          // Keep the paid order accessible while the connection recovers.
        }
        await Future<void>.delayed(const Duration(milliseconds: 450));
      }
      if (!mounted) return;
      basket.clear();
      final Widget destination =
          paid?.status != null && !paid!.status!.exception
          ? PaymentSuccessPage(api: widget.api, order: paid)
          : TrackingPage(api: widget.api, orderId: orderId);
      Navigator.of(context).pushAndRemoveUntil<void>(
        MaterialPageRoute(builder: (_) => destination),
        (route) => route.isFirst,
      );
    } on FunctionException catch (error) {
      final details = error.details;
      final serverMessage = details is Map && details['error'] is String
          ? details['error'] as String
          : null;
      final expired =
          error.status == 409 &&
          (details is Map && details['code'] == 'checkout_expired' ||
              (serverMessage?.startsWith('Checkout expired.') ?? false) ||
              (serverMessage?.startsWith('Payment expired.') ?? false));
      if (expired || error.status == 422) _request = null;
      Haptics.error();
      if (mounted) {
        setState(
          () =>
              message = serverMessage ?? 'Couldn’t reach checkout. Try again.',
        );
      }
    } on StripeException catch (error) {
      if (mounted && error.error.code != FailureCode.Canceled) {
        setState(
          () => message =
              error.error.localizedMessage ?? 'Payment couldn’t be completed.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message = 'Couldn’t complete checkout. Try again to resume the same payment.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> _confirmTotal(int shownTotal, int serverTotal) async {
    Haptics.warning();
    return await showFoodAlert<bool>(
          context,
          title: 'Your total changed',
          message:
              'Your cart showed ${money(shownTotal)}. The new total is ${money(serverTotal)}.',
          choices: [
            const Choice('Go back', false),
            Choice('Pay ${money(serverTotal)}', true),
          ],
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AppFrame(
      tone: switch (widget.basket.venue) {
        final venue? => venueTone(venue),
        null => null,
      },
      footer: FilledButton(
        onPressed: busy ? null : pay,
        child: Text(busy ? 'Processing…' : 'Pay ${money(widget.basket.total)}'),
      ),
      children: [
        PageTitle('Checkout', note: widget.basket.venue?.name),
        Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              TextFormField(
                controller: address,
                enabled: !busy,
                readOnly: true,
                minLines: 1,
                maxLines: 3,
                onTap: pickAddress,
                decoration: const InputDecoration(
                  labelText: 'Delivery address',
                  suffixIcon: _FieldIcon(FoodIcons.chevronRight),
                ),
                validator: (value) => (value ?? '').trim().length < 4
                    ? 'Enter a delivery address'
                    : null,
              ),
              TextFormField(
                controller: phone,
                enabled: !busy,
                maxLength: 32,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: const InputDecoration(
                  labelText: 'Phone number (optional)',
                  counterText: '',
                ),
              ),
              TextFormField(
                controller: courierNote,
                enabled: !busy,
                maxLength: 500,
                minLines: 1,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Note for the courier (optional)',
                  counterText: '',
                ),
              ),
              Panel(
                padding: EdgeInsets.zero,
                child: MergeSemantics(
                  child: LineTile(
                    icon: FoodIcons.door,
                    title: 'Leave at the door',
                    onTap: busy
                        ? null
                        : () => setState(() => leaveAtDoor = !leaveAtDoor),
                    trailing: Switch.adaptive(
                      activeTrackColor: brand,
                      value: leaveAtDoor,
                      onChanged: busy
                          ? null
                          : (value) => setState(() => leaveAtDoor = value),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        const SectionTitle('Payment'),
        const Panel(
          padding: EdgeInsets.zero,
          child: LineTile(
            icon: FoodIcons.creditCard,
            title: 'Pay by card',
            subtitle: 'Test checkout, no real charge',
          ),
        ),
        Receipt(
          children: [
            Pairs('Items', money(widget.basket.subtotal)),
            const SizedBox(height: 10),
            Pairs('Delivery', money(widget.basket.fee)),
            const Divider(),
            Pairs('Total', money(widget.basket.total), strong: true),
          ],
        ),
        if (message != null) Notice(message!, problem: true),
      ],
    ),
  );
}

class _FieldIcon extends StatelessWidget {
  const _FieldIcon(this.icon);
  final FoodIcons icon;

  @override
  Widget build(BuildContext context) => Center(
    widthFactor: 1,
    heightFactor: 1,
    child: FoodIcon(icon, size: 20, color: muted),
  );
}
