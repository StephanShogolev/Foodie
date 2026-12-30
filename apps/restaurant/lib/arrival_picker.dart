import 'package:foodie_ui/foodie_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Minutes from [now] until [arrival] comes around next, or null when that
/// is outside the 1 to 120 minutes an order can take.
int? minutesUntil(DateTime arrival, DateTime now) {
  final clock = DateTime(
    now.year,
    now.month,
    now.day,
    arrival.hour,
    arrival.minute,
  );
  final next = clock.isAfter(now) ? clock : clock.add(const Duration(days: 1));
  final minutes = (next.difference(now).inSeconds / 60).ceil();
  return minutes <= 120 ? minutes : null;
}

/// Asks when the courier will arrive. Resolves to the minutes, 0 for no
/// estimate, or null when it is canceled.
Future<int?> pickArrival(BuildContext context) async {
  const custom = -1;
  final choice = await showFoodActions<int>(
    context,
    title: 'Estimated arrival',
    message: 'The customer sees this time.',
    choices: const [
      Choice('In 15 minutes', 15),
      Choice('In 30 minutes', 30),
      Choice('In 45 minutes', 45),
      Choice('Choose a time', custom),
      Choice('No estimate', 0),
    ],
  );
  if (choice != custom || !context.mounted) return choice;
  final now = DateTime.now();
  final arrival = await showFoodTimePicker(
    context,
    title: 'Estimated arrival',
    initial: now.add(const Duration(minutes: 20)),
  );
  if (arrival == null || !context.mounted) return null;
  final minutes = minutesUntil(arrival, DateTime.now());
  if (minutes == null) {
    showFoodMessage(context, 'Choose a time within the next two hours.');
  }
  return minutes;
}
