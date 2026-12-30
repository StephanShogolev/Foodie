import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:foodie_ui/foodie_ui.dart';

import 'staff_login.dart';
import 'staff_queue.dart';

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
    theme: foodieTheme(),
    home: FutureBuilder(
      future: connection,
      builder: (context, snapshot) {
        final api = snapshot.data;
        return LaunchScreen(
          kitchen: true,
          ready: api != null,
          message: snapshot.hasError
              ? 'Foodie couldn’t connect. Reopen the app to retry.'
              : null,
          child: api == null
              ? null
              : StreamBuilder(
                  stream: api.authChanges,
                  builder: (context, _) {
                    final user = api.userId;
                    return user == null
                        ? StaffLogin(api: api)
                        : StaffQueue(key: ValueKey(user), api: api);
                  },
                ),
        );
      },
    ),
  );
}
