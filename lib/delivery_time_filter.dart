import 'package:material_ui/material_ui.dart';

import 'food_widgets.dart';

enum DeliveryTimeFilter {
  tenToTwenty(10, 20),
  twentyToThirty(20, 30),
  thirtyToForty(30, 40),
  fortyToFifty(40, 50),
  all(null, null);

  const DeliveryTimeFilter(this.minimum, this.maximum);
  final int? minimum, maximum;

  String get label => this == all ? '1 hr +' : 'From $minimum to $maximum mins';
  bool includes(int minutes) =>
      this == all || (minutes >= minimum! && minutes <= maximum!);
}

class DeliveryTimePanel extends StatelessWidget {
  const DeliveryTimePanel({
    required this.selection,
    required this.onSelected,
    super.key,
  });
  final DeliveryTimeFilter selection;
  final ValueChanged<DeliveryTimeFilter> onSelected;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Delivery time',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in DeliveryTimeFilter.values)
              Pill(
                label: option.label,
                selected: option == selection,
                background: paper,
                onTap: () => onSelected(option),
              ),
          ],
        ),
      ],
    ),
  );
}
