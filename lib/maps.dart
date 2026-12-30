import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:url_launcher/url_launcher.dart';

import 'food_widgets.dart';

Future<void> showMaps(BuildContext context, Venue v) async {
  final place = v.lat != null && v.lng != null
      ? '${v.lat},${v.lng}'
      : '${v.name}, ${v.address}';
  final google = Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': place,
  });
  if (defaultTargetPlatform != TargetPlatform.iOS) {
    if (!await launchUrl(google, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      alert(context, 'Maps is unavailable.');
    }
    return;
  }
  if (!context.mounted) return;
  final chosen = await showFoodActions<Uri>(
    context,
    title: 'Open in',
    choices: [
      Choice('Apple Maps', Uri.https('maps.apple.com', '/', {'q': place})),
      Choice('Google Maps', google),
    ],
  );
  if (chosen != null &&
      !await launchUrl(chosen, mode: LaunchMode.externalApplication) &&
      context.mounted) {
    alert(context, 'Maps is unavailable.');
  }
}
