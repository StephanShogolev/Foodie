import 'package:foodie_core/foodie_core.dart';
import 'package:foodie_ui/foodie_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Everything about the restaurant that is not today's orders or the menu.
class KitchenPage extends StatelessWidget {
  const KitchenPage({
    required this.api,
    required this.name,
    required this.several,
    required this.onSwitch,
    required this.onRegister,
    required this.onSignOut,
    super.key,
  });
  final FoodieApi api;
  final String name;

  /// Whether the account can switch to another restaurant.
  final bool several;
  final VoidCallback onSwitch, onRegister, onSignOut;

  @override
  Widget build(BuildContext context) => AppFrame(
    kitchen: true,
    children: [
      PageTitle(name, note: api.email),
      ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: SizedBox(
          height: 120,
          child: PlatePattern(seed: name, tone: Tone.of(name)),
        ),
      ),
      Panel(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            if (several) ...[
              LineTile(
                icon: FoodIcons.store,
                title: 'Switch restaurant',
                onTap: onSwitch,
              ),
              const Divider(height: 1, indent: 54),
            ],
            LineTile(
              icon: FoodIcons.plus,
              title: 'Register a restaurant',
              onTap: onRegister,
            ),
          ],
        ),
      ),
      Panel(
        padding: EdgeInsets.zero,
        child: LineTile(
          icon: FoodIcons.logout,
          title: 'Sign out',
          ink: tomato,
          trailing: const SizedBox.shrink(),
          onTap: onSignOut,
        ),
      ),
    ],
  );
}
