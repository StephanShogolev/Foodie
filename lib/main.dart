import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';

import 'basket.dart';
import 'catalog.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = await FoodieApi.connect();
  runApp(FoodieApp(api: api));
}

class FoodieApp extends StatefulWidget {
  const FoodieApp({super.key, required this.api});
  final FoodieApi api;
  @override
  State<FoodieApp> createState() => _FoodieAppState();
}

class _FoodieAppState extends State<FoodieApp> {
  final basket = Basket();
  @override
  void dispose() {
    basket.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Foodie',
    debugShowCheckedModeBanner: false,
    theme: foodieTheme(),
    home: CatalogPage(api: widget.api, basket: basket),
  );
}
