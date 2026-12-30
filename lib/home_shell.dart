import 'package:foodie_core/foodie_core.dart';
import 'package:material_ui/material_ui.dart';

import 'account.dart';
import 'basket.dart';
import 'cart_page.dart';
import 'catalog.dart';
import 'catalog_widgets.dart';
import 'food_widgets.dart';
import 'order_history_page.dart';
import 'search_page.dart';

/// The four places in the app, with the cart docked above the bar.
class HomeShell extends StatefulWidget {
  const HomeShell({required this.api, required this.basket, super.key});
  final FoodieApi api;
  final Basket basket;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final shell = GlobalKey<TabShellState>();

  static const _tabs = [
    FoodTab(
      label: 'Home',
      icon: FoodIcons.home,
      selectedIcon: FoodIcons.homeFilled,
      tone: Tone.lime,
      motion: TabMotion.hop,
    ),
    FoodTab(
      label: 'Search',
      icon: FoodIcons.search,
      selectedIcon: FoodIcons.searchFilled,
      tone: Tone.sky,
      motion: TabMotion.look,
    ),
    FoodTab(
      label: 'Orders',
      icon: FoodIcons.receipt,
      selectedIcon: FoodIcons.receiptFilled,
      tone: Tone.butter,
      motion: TabMotion.print,
    ),
    FoodTab(
      label: 'Account',
      icon: FoodIcons.user,
      selectedIcon: FoodIcons.userFilled,
      tone: Tone.lilac,
      motion: TabMotion.nod,
    ),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.basket,
    builder: (context, _) => TabShell(
      key: shell,
      tabs: _tabs,
      accessory: (index) => widget.basket.empty || index > 1
          ? null
          : CartBar(
              basket: widget.basket,
              onTap: () =>
                  open(context, CartPage(api: widget.api, basket: widget.basket)),
            ),
      builder: (context, index, visits) => switch (index) {
        0 => CatalogPage(
          api: widget.api,
          basket: widget.basket,
          visits: visits,
          onSearch: () => shell.currentState?.select(1),
        ),
        1 => SearchPage(
          api: widget.api,
          basket: widget.basket,
          visits: visits,
        ),
        2 => OrderHistoryPage(api: widget.api, visits: visits),
        _ => AccountPage(
          api: widget.api,
          basket: widget.basket,
          visits: visits,
        ),
      },
    ),
  );
}
