import 'package:foodie_ui/foodie_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

export 'package:foodie_ui/foodie_ui.dart';

/// A map marker exported from the Figma file.
class DesignIcon extends StatelessWidget {
  const DesignIcon(this.file, {super.key});
  final String file;
  @override
  Widget build(BuildContext context) => SvgPicture.asset('assets/design/$file');
}

void alert(BuildContext context, String message) {
  Haptics.error();
  showFoodMessage(context, message);
}

Widget failure(VoidCallback retry) => EmptyState(
  seed: 'offline',
  message: 'Foodie couldn’t load this right now.',
  action: 'Try again',
  onAction: retry,
);

Future<T?> open<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<T>(builder: (_) => page));
