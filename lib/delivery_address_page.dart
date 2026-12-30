import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

import 'delivery_location.dart';
import 'food_map.dart';
import 'food_widgets.dart';

class DeliveryAddressPage extends StatefulWidget {
  const DeliveryAddressPage({this.previous = '', super.key});
  final String previous;

  @override
  State<DeliveryAddressPage> createState() => _DeliveryAddressPageState();
}

class _DeliveryAddressPageState extends State<DeliveryAddressPage> {
  final form = GlobalKey<FormState>();
  final fields = List.generate(6, (_) => TextEditingController());
  bool initialized = false, saving = false, locating = false;
  String? error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    final location = DeliveryLocationScope.of(context);
    final selected = location?.selected;
    if (selected != null &&
        (widget.previous.isEmpty || selected.label == widget.previous)) {
      fill(selected);
    } else if (widget.previous.isNotEmpty) {
      final parts = widget.previous.split(', ');
      fields[2].text = parts.first;
      if (parts.length >= 3) {
        final trailingHouse = RegExp(
          r'^(.+?) ([0-9]+[a-zA-Z]?(?:[-/][0-9]+)?)$',
        ).firstMatch(parts.first);
        if (trailingHouse != null) {
          fields[2].text = trailingHouse[1]!;
          fields[4].text = trailingHouse[2]!;
        }
        fields[0].text = parts.last;
        fields[1].text = parts[parts.length - 2];
        for (final part in parts.skip(1).take(parts.length - 3)) {
          if (part.startsWith('Flat ')) {
            fields[5].text = part.substring(5);
          } else {
            fields[3].text = part;
          }
        }
      }
    } else if (location?.detected case final detected?) {
      fill(detected);
    }
  }

  void fill(DeliveryAddress address) {
    final parts = [
      address.country,
      address.city,
      address.street,
      address.district,
      address.house,
      address.flat,
    ];
    for (var index = 0; index < fields.length; index++) {
      fields[index].text = parts[index];
    }
  }

  Future<void> locate(DeliveryLocation location) async {
    setState(() {
      locating = true;
      error = null;
    });
    try {
      await location.detect(retry: true);
      if (!mounted) return;
      if (location.detected case final detected?) {
        fill(detected);
      } else {
        setState(
          () => error =
              'Street location is unavailable. Enter your address below.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              error = 'Couldn’t locate your street. Enter your address below.',
        );
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    final values = fields.map((field) => field.text.trim()).toList();
    final draft = DeliveryAddress(
      country: values[0],
      city: values[1],
      street: values[2],
      district: values[3],
      house: values[4],
      flat: values[5],
    );
    if (draft.label.length > 240) {
      setState(() => error = 'Use a shorter address.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final verified = await draft.verify();
      if (!mounted) return;
      if (verified == null) {
        setState(
          () => error = 'No matching address found. Check the street, city, and house number.',
        );
      } else {
        Navigator.pop(context, verified);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Couldn’t verify this address. Check the details and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() {
    for (final field in fields) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final location = DeliveryLocationScope.of(context);
    final point = location?.point;
    const labels = [
      'Country',
      'City',
      'Street',
      'District',
      'House number',
      'Flat number',
    ];
    final busy = saving || locating;
    return AppFrame(
      footer: FilledButton(
        onPressed: busy ? null : save,
        child: Text(saving ? 'Checking address…' : 'Save address'),
      ),
      children: [
        const PageTitle('Delivery address'),
        FoodMap(
          height: 190,
          center: point,
          markers: [
            if (point != null)
              Marker(
                point: point,
                width: 44,
                height: 44,
                child: const DesignIcon('3a41900d8b805071.svg'),
              ),
          ],
        ),
        if (location != null)
          OutlinedButton.icon(
            onPressed: busy ? null : () => locate(location),
            icon: const FoodIcon(FoodIcons.locate),
            label: Text(
              locating ? 'Finding your street…' : 'Use my street location',
            ),
          ),
        if (error != null) Notice(error!, problem: true),
        Form(
          key: form,
          child: Column(
            spacing: 12,
            children: [
              for (var index = 0; index < labels.length; index++)
                TextFormField(
                  controller: fields[index],
                  enabled: !busy,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: index == labels.length - 1
                      ? TextInputAction.done
                      : TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: index >= 3
                        ? '${labels[index]} (optional)'
                        : labels[index],
                  ),
                  validator: index >= 3
                      ? null
                      : (value) => value?.trim().isNotEmpty == true
                            ? null
                            : 'Enter this field',
                ),
            ],
          ),
        ),
      ],
    );
  }
}
