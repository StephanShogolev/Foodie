import 'package:foodie_core/foodie_core.dart';
import 'package:foodie_ui/foodie_ui.dart';
import 'package:material_ui/material_ui.dart';

class MenuExclusions extends StatefulWidget {
  const MenuExclusions({required this.api, required this.venue, super.key});
  final FoodieApi api;
  final String venue;

  @override
  State<MenuExclusions> createState() => _MenuExclusionsState();
}

class _MenuExclusionsState extends State<MenuExclusions> {
  late Future<List<Dish>> menu = widget.api.menu(
    widget.venue,
    includeUnavailable: true,
  );

  Future<void> edit(Dish dish) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            _EditExclusions(api: widget.api, venue: widget.venue, dish: dish),
      ),
    );
    if (result == true && mounted) reload();
  }

  void reload() => setState(() {
    menu = widget.api.menu(widget.venue, includeUnavailable: true);
  });

  @override
  Widget build(BuildContext context) => AppFrame(
    kitchen: true,
    onRefresh: () async {
      reload();
      await menu.then<void>((_) {}, onError: (Object _) {});
    },
    children: [
      const PageTitle(
        'Removable ingredients',
        note: 'Customers can leave these out of a dish.',
      ),
      FutureBuilder<List<Dish>>(
        future: menu,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return EmptyState(
              seed: 'offline',
              message: 'Couldn’t load the menu.',
              action: 'Try again',
              onAction: reload,
            );
          }
          final dishes = snapshot.data;
          if (dishes == null) return const SkeletonList(count: 5, height: 92);
          if (dishes.isEmpty) {
            return const EmptyState(
              seed: 'menu',
              message: 'There are no dishes on this menu.',
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              for (final dish in dishes)
                _DishTile(dish: dish, onTap: () => edit(dish)),
            ],
          );
        },
      ),
    ],
  );
}

class _DishTile extends StatelessWidget {
  const _DishTile({required this.dish, required this.onTap});
  final Dish dish;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(dish.name, style: Theme.of(context).textTheme.titleMedium),
              Text(
                money(dish.price),
                style: const TextStyle(color: muted, fontSize: 14),
              ),
              const SizedBox(height: 10),
              if (dish.ingredients.isEmpty)
                const Text(
                  'No removable ingredients',
                  style: TextStyle(color: muted, fontSize: 14),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final ingredient in dish.ingredients)
                      Tag(ingredient, color: Tone.of(ingredient).field),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        const FoodIcon(FoodIcons.edit, size: 20, color: muted),
      ],
    ),
  );
}

class _EditExclusions extends StatefulWidget {
  const _EditExclusions({
    required this.api,
    required this.venue,
    required this.dish,
  });
  final FoodieApi api;
  final String venue;
  final Dish dish;

  @override
  State<_EditExclusions> createState() => _EditExclusionsState();
}

class _EditExclusionsState extends State<_EditExclusions> {
  late final input = TextEditingController(
    text: widget.dish.ingredients.join('\n'),
  );
  bool busy = false;
  String? error;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final names = input.text
        .split('\n')
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList();
    if (names.length > 20 || names.any((name) => name.runes.length > 120)) {
      setState(
        () =>
            error = 'Use up to 20 ingredients, with up to 120 characters each.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.updateMenuExclusions(
        widget.venue,
        widget.dish.id,
        names,
      );
      Haptics.success();
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Couldn’t save ingredients. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AppFrame(
      kitchen: true,
      footer: FilledButton(
        onPressed: busy ? null : save,
        child: Text(busy ? 'Saving…' : 'Save ingredients'),
      ),
      children: [
        PageTitle(
          widget.dish.name,
          note: 'Write one ingredient on each line. Customers can leave these out.',
        ),
        TextField(
          controller: input,
          enabled: !busy,
          minLines: 6,
          maxLines: 14,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'One ingredient per line',
            alignLabelWithHint: true,
          ),
        ),
        if (error != null) Notice(error!, problem: true),
      ],
    ),
  );
}
