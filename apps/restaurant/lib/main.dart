import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';

import 'staff_login.dart';
import 'staff_queue.dart';

export 'arrival_dialog.dart';

const brand = Color(0xff203e1b);
const background = Color(0xffeceae7);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(RestaurantApp(connection: FoodieApi.connect()));
}

class RestaurantApp extends StatelessWidget {
  const RestaurantApp({required this.connection, super.key});
  final Future<FoodieApi> connection;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Foodie Kitchen',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: brand,
        primary: brand,
        surface: background,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
      scaffoldBackgroundColor: background,
      cardTheme: const CardThemeData(margin: EdgeInsets.zero),
    ),
    home: FutureBuilder(
      future: connection,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(
              child: Text('Foodie couldn’t connect. Reopen the app to retry.'),
            ),
          );
        }
        final api = snapshot.data;
        if (api == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return StreamBuilder(
          stream: api.authChanges,
          builder: (context, _) {
            final user = api.userId;
            return user == null
                ? StaffLogin(api: api)
                : StaffQueue(key: ValueKey(user), api: api);
          },
        );
      },
    ),
  );
}
