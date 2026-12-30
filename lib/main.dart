import 'package:foodie_core/foodie_core.dart';
import 'package:material_ui/material_ui.dart';

import 'basket.dart';
import 'delivery_location.dart';
import 'home_shell.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FoodieApp(connect: FoodieApi.connect));
}

class FoodieApp extends StatefulWidget {
  const FoodieApp({super.key, required this.connect});
  final Future<FoodieApi> Function() connect;
  @override
  State<FoodieApp> createState() => _FoodieAppState();
}

class _FoodieAppState extends State<FoodieApp> {
  final basket = Basket();
  final location = DeliveryLocation();
  FoodieApi? api;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    connect();
  }

  Future<void> connect() async {
    if (failed) setState(() => failed = false);
    try {
      final result = await widget.connect();
      if (mounted) setState(() => api = result);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    basket.dispose();
    location.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Foodie',
    debugShowCheckedModeBanner: false,
    theme: foodieTheme(),
    builder: (_, child) =>
        DeliveryLocationScope(location: location, child: child!),
    home: LaunchScreen(
      ready: api != null,
      message: failed ? 'Foodie couldn’t connect.' : null,
      onRetry: connect,
      child: switch (api) {
        final api? => HomeShell(api: api, basket: basket),
        null => null,
      },
    ),
  );
}
