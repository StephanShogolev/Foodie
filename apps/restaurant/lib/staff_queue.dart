import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:foodie_ui/foodie_ui.dart';

import 'kitchen_page.dart';
import 'menu_exclusions.dart';
import 'placed_ago.dart';
import 'restaurant_registration.dart';
import 'staff_order.dart';

class StaffQueue extends StatefulWidget {
  const StaffQueue({required this.api, super.key});
  final FoodieApi api;

  @override
  State<StaffQueue> createState() => _StaffQueueState();
}

class _StaffQueueState extends State<StaffQueue> {
  late Future<List<RestaurantMembership>> memberships = widget.api
      .memberships();
  String? selection;
  int incoming = 0;

  Future<void> registerRestaurant() async {
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => RestaurantRegistration(api: widget.api),
      ),
    );
    if (!mounted || id == null) return;
    setState(() {
      memberships = widget.api.memberships();
      selection = id;
    });
  }

  Future<void> signOut() async {
    final sure = await showFoodActions<bool>(
      context,
      title: 'Sign out of Foodie Kitchen?',
      message: 'New orders won’t appear on this device.',
      choices: const [
        Choice(
          'Sign out',
          true,
          destructive: true,
          icon: FoodIcon(FoodIcons.logout, color: tomato),
        ),
      ],
    );
    if (sure != true || !mounted) return;
    try {
      await widget.api.signOut();
    } catch (_) {
      if (mounted) showFoodMessage(context, 'Couldn’t sign out.');
    }
  }

  Future<void> switchVenue(
    List<RestaurantMembership> rows,
    String active,
  ) async {
    final id = await showFoodActions<String>(
      context,
      title: 'Switch restaurant',
      choices: [
        for (final row in rows)
          Choice(
            row.name,
            row.restaurantId,
            icon: FoodIcon(
              row.restaurantId == active ? FoodIcons.check : FoodIcons.store,
            ),
          ),
      ],
    );
    if (id != null && mounted) setState(() => selection = id);
  }

  void reload() => setState(() {
    memberships = widget.api.memberships();
  });

  List<Widget> get actions => [
    RoundAction(
      icon: FoodIcons.store,
      label: 'Register a restaurant',
      onTap: registerRestaurant,
    ),
    RoundAction(icon: FoodIcons.logout, label: 'Sign out', onTap: signOut),
  ];

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: memberships,
    builder: (context, snapshot) {
      final rows = snapshot.data;
      if (snapshot.hasError || rows == null || rows.isEmpty) {
        return AppFrame(
          kitchen: true,
          actions: actions,
          children: [
            if (snapshot.hasError)
              EmptyState(
                seed: 'offline',
                message: 'Couldn’t load your restaurants.',
                action: 'Try again',
                onAction: reload,
              )
            else if (rows == null)
              const SkeletonList(count: 4)
            else ...[
              EmptyState(
                seed: 'kitchen',
                message: 'This account has no restaurant assignment.',
                action: 'Refresh',
                onAction: reload,
              ),
              FilledButton(
                onPressed: registerRestaurant,
                child: const Text('Register a restaurant'),
              ),
            ],
          ],
        );
      }
      final ids = rows.map((row) => row.restaurantId).toSet();
      final active = ids.contains(selection) ? selection! : ids.first;
      final name = rows.firstWhere((row) => row.restaurantId == active).name;
      final several = rows.length > 1;
      return TabShell(
        tabs: [
          FoodTab(
            label: 'Orders',
            icon: FoodIcons.receipt,
            selectedIcon: FoodIcons.receiptFilled,
            tone: Tone.butter,
            motion: TabMotion.print,
            badge: incoming,
          ),
          const FoodTab(
            label: 'Menu',
            icon: FoodIcons.chef,
            selectedIcon: FoodIcons.chefFilled,
            tone: Tone.mint,
            motion: TabMotion.hop,
          ),
          const FoodTab(
            label: 'Restaurant',
            icon: FoodIcons.store,
            selectedIcon: FoodIcons.store,
            tone: Tone.coral,
            motion: TabMotion.nod,
          ),
        ],
        builder: (context, index, visits) => switch (index) {
          0 => VenueQueue(
            key: ValueKey(active),
            api: widget.api,
            venue: active,
            name: name,
            onSwitch: several ? () => switchVenue(rows, active) : null,
            onIncoming: (count) {
              if (mounted && count != incoming) {
                setState(() => incoming = count);
              }
            },
          ),
          1 => MenuExclusions(
            key: ValueKey(active),
            api: widget.api,
            venue: active,
          ),
          _ => KitchenPage(
            api: widget.api,
            name: name,
            several: several,
            onSwitch: () => switchVenue(rows, active),
            onRegister: registerRestaurant,
            onSignOut: signOut,
          ),
        },
      );
    },
  );
}

/// The current restaurant, above its orders.
class _VenueBar extends StatelessWidget {
  const _VenueBar({required this.name, required this.onSwitch});
  final String name;
  final VoidCallback? onSwitch;

  @override
  Widget build(BuildContext context) => Pressable(
    radius: 18,
    color: brandSoft,
    onTap: onSwitch,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        spacing: 12,
        children: [
          FoodIcon(FoodIcons.store, color: Tone.butter.field),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: card, fontWeight: FontWeight.w600),
            ),
          ),
          if (onSwitch != null)
            const FoodIcon(FoodIcons.chevronDown, size: 20, color: card),
        ],
      ),
    ),
  );
}

/// The columns of a kitchen rail, from the ticket coming in to it leaving.
enum _Lane {
  incoming('New', 'No new orders right now.'),
  preparing('Preparing', 'Nothing is being prepared.'),
  ready('Ready', 'Nothing is waiting to leave the kitchen.'),
  done('Done', 'No completed orders.');

  const _Lane(this.label, this.empty);
  final String label, empty;

  static _Lane? of(Status? status) => switch (status) {
    null => null,
    Status.placed => incoming,
    Status.accepted || Status.preparing => preparing,
    Status.ready || Status.waiting || Status.out => ready,
    Status.delivered || Status.rejected || Status.canceled => done,
  };
}

class VenueQueue extends StatefulWidget {
  const VenueQueue({
    required this.api,
    required this.venue,
    required this.name,
    required this.onSwitch,
    required this.onIncoming,
    super.key,
  });
  final FoodieApi api;
  final String venue, name;
  final VoidCallback? onSwitch;

  /// Reports how many orders are waiting for an answer.
  final ValueChanged<int> onIncoming;

  @override
  State<VenueQueue> createState() => _VenueQueueState();
}

class _VenueQueueState extends State<VenueQueue> {
  late final orders = RetainedRefresh(
    () => widget.api.venueOrders(widget.venue),
  );
  StreamSubscription<void>? subscription;
  Timer? retry;
  _Lane lane = _Lane.incoming;

  @override
  void initState() {
    super.initState();
    orders.addListener(report);
    refresh();
    subscription = widget.api
        .venueChanges(widget.venue)
        .listen((_) => refresh(), onError: (Object _) {});
    retry = Timer.periodic(const Duration(seconds: 15), (_) => refresh());
  }

  Future<void> refresh() => orders.refresh();

  void report() => widget.onIncoming(
    orders.value?.where((order) => order.status == Status.placed).length ?? 0,
  );

  @override
  void dispose() {
    subscription?.cancel();
    retry?.cancel();
    orders.dispose();
    super.dispose();
  }

  Future<void> openOrder(Order order) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => StaffOrder(api: widget.api, initial: order),
      ),
    );
    if (mounted) await refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: orders,
    builder: (context, _) {
      final all = orders.value;
      List<Order> inLane(_Lane lane) =>
          all?.where((order) => _Lane.of(order.status) == lane).toList() ?? [];
      final visible = inLane(lane);
      // Oldest first, so the longest wait is always on top.
      if (lane != _Lane.done) {
        visible.sort((a, b) => a.created.compareTo(b.created));
      }
      return AppFrame(
        kitchen: true,
        below: _VenueBar(name: widget.name, onSwitch: widget.onSwitch),
        compactBelow: widget.name,
        onRefresh: refresh,
        children: [
          if (all == null && orders.failed)
            EmptyState(
              seed: 'offline',
              message: 'Couldn’t load orders.',
              action: 'Try again',
              onAction: refresh,
            )
          else if (all == null)
            const SkeletonList(count: 4)
          else ...[
            _QueueHead(waiting: inLane(_Lane.incoming)),
            PillTabs<_Lane>(
              values: _Lane.values,
              selected: lane,
              label: (value) => value == _Lane.done
                  ? value.label
                  : '${value.label} ${inLane(value).length}',
              onSelected: (value) => setState(() => lane = value),
            ),
            if (orders.failed)
              const Notice(
                'Couldn’t refresh. Showing the last update.',
                problem: true,
              ),
            if (visible.isEmpty) EmptyState(seed: lane.name, message: lane.empty),
            for (final order in visible)
              _Ticket(order: order, onTap: () => openOrder(order)),
          ],
        ],
      );
    },
  );
}

/// How many orders need an answer, and how long the first one has waited.
class _QueueHead extends StatelessWidget {
  const _QueueHead({required this.waiting});
  final List<Order> waiting;

  @override
  Widget build(BuildContext context) {
    final count = waiting.length;
    final oldest = waiting
        .map((order) => order.created)
        .fold<DateTime?>(
          null,
          (first, created) =>
              first == null || created.isBefore(first) ? created : first,
        );
    return PageTitle(
      count == 0
          ? 'All caught up'
          : count == 1
          ? '1 new order'
          : '$count new orders',
      note: oldest == null
          ? 'New orders appear here on their own.'
          : 'The first one came in ${placedAgo(oldest)}.',
    );
  }
}

class _Ticket extends StatelessWidget {
  const _Ticket({required this.order, required this.onTap});
  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = order.status!;
    final incoming = status == Status.placed;
    final overdue =
        incoming && DateTime.now().difference(order.created).inMinutes >= 5;
    return Panel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '#${order.number}',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 190),
                child: Tag(
                  incoming ? 'New' : status.label,
                  color: Tone.ofStatus(status).field,
                  ink: status.exception ? danger : brand,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            order.address,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              FoodIcon(
                FoodIcons.clock,
                size: 18,
                color: overdue ? tomato : muted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  placedAgo(order.created),
                  style: TextStyle(
                    color: overdue ? tomato : muted,
                    fontWeight: overdue ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              Text(
                money(order.total),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          if (!status.terminal) ...[
            const SizedBox(height: 14),
            StageBar(
              total: Status.delivery.length,
              reached: Status.delivery.indexOf(status) + 1,
              color: brand,
            ),
          ],
        ],
      ),
    );
  }
}
