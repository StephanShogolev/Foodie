import 'package:foodie_core/foodie_core.dart';
import 'package:foodie_ui/foodie_ui.dart';
import 'package:material_ui/material_ui.dart';

class RestaurantRegistration extends StatefulWidget {
  const RestaurantRegistration({required this.api, super.key});

  final FoodieApi api;

  @override
  State<RestaurantRegistration> createState() => _RestaurantRegistrationState();
}

class _RestaurantRegistrationState extends State<RestaurantRegistration> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final cuisine = TextEditingController();
  final address = TextEditingController();
  final deliveryTime = TextEditingController(text: '30');
  final deliveryFee = TextEditingController(text: '0.00');
  bool saving = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    cuisine.dispose();
    address.dispose();
    deliveryTime.dispose();
    deliveryFee.dispose();
    super.dispose();
  }

  int? feeInCents(String input) {
    final match = RegExp(r'^([0-9]{1,3})(?:[.,]([0-9]{1,2}))?$')
        .firstMatch(input.trim());
    if (match == null) return null;
    final dollars = int.parse(match[1]!);
    final cents = int.parse((match[2] ?? '').padRight(2, '0'));
    return dollars * 100 + cents;
  }

  Future<void> submit() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final id = await widget.api.registerRestaurant(
        name: name.text.trim(),
        cuisine: cuisine.text.trim(),
        address: address.text.trim(),
        deliveryMinutes: int.parse(deliveryTime.text.trim()),
        deliveryFeeCents: feeInCents(deliveryFee.text)!,
      );
      if (mounted) Navigator.pop(context, id);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'Couldn’t register the restaurant. Try again.';
        });
      }
    }
  }

  Widget detailsField(
    TextEditingController controller,
    String label, {
    required int maxLength,
    int minLength = 1,
  }) => TextFormField(
    controller: controller,
    enabled: !saving,
    textInputAction: TextInputAction.next,
    textCapitalization: TextCapitalization.words,
    decoration: InputDecoration(labelText: label),
    validator: (value) {
      final length = (value ?? '').trim().runes.length;
      if (length < minLength) return 'Enter a valid ${label.toLowerCase()}';
      if (length > maxLength) return 'Use at most $maxLength characters';
      return null;
    },
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: AppFrame(
      kitchen: true,
      footer: FilledButton(
        onPressed: saving ? null : submit,
        child: Text(saving ? 'Registering…' : 'Register restaurant'),
      ),
      children: [
        const PageTitle(
          'Register a restaurant',
          note: 'Your restaurant will be saved as a draft, visible to your staff account.',
        ),
        Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              detailsField(name, 'Restaurant name', maxLength: 120),
              detailsField(cuisine, 'Cuisine', maxLength: 80),
              detailsField(
                address,
                'Restaurant address',
                minLength: 4,
                maxLength: 240,
              ),
              TextFormField(
                controller: deliveryTime,
                enabled: !saving,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Delivery time (minutes)',
                ),
                validator: (value) {
                  final minutes = int.tryParse((value ?? '').trim(), radix: 10);
                  return minutes == null || minutes < 1 || minutes > 240
                      ? 'Enter 1 to 240 minutes'
                      : null;
                },
              ),
              TextFormField(
                controller: deliveryFee,
                enabled: !saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Delivery fee (USD)',
                ),
                validator: (value) {
                  final cents = feeInCents(value ?? '');
                  return cents == null || cents > 10000
                      ? 'Enter an amount from 0 to 100.00'
                      : null;
                },
              ),
            ],
          ),
        ),
        if (error != null) Notice(error!, problem: true),
      ],
    ),
  );
}
