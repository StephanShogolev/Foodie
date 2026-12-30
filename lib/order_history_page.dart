import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';

import 'account.dart';
import 'food_widgets.dart';
import 'tracking_page.dart';

enum _Filter {
  all('All'),
  active('In progress'),
  delivered('Delivered'),
  canceled('Canceled');

  const _Filter(this.label);
  final String label;

  bool includes(Status? status) => switch (this) {
    all => true,
    active => status?.terminal != true,
    delivered => status == Status.delivered,
    canceled => status?.exception == true,
  };
}

class OrderHistoryPage extends StatefulWidget {
  const OrderHistoryPage({required this.api, this.visits = 0, super.key});
  final FoodieApi api;

  /// Changes when the tab is opened again.
  final int visits;

  @override
  State<OrderHistoryPage> createState() => _OrderHistoryPageState();
}

class _OrderHistoryPageState extends State<OrderHistoryPage> {
  late Future<List<Order>> orders = load();
  late final StreamSubscription<AuthState> auth;
  _Filter filter = _Filter.all;

  Future<List<Order>> load() async =>
      widget.api.userId == null ? const [] : await widget.api.customerOrders();

  void refresh() => setState(() {
    orders = load();
  });

  @override
  void initState() {
    super.initState();
    auth = widget.api.authChanges.listen((_) => refresh());
  }

  @override
  void didUpdateWidget(OrderHistoryPage old) {
    super.didUpdateWidget(old);
    if (old.visits != widget.visits) orders = load();
  }

  @override
  void dispose() {
    unawaited(auth.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppFrame(
    tone: Tone.butter,
    onRefresh: () async {
      refresh();
      await orders.then<void>((_) {}, onError: (Object _) {});
    },
    children: [
      const PageTitle('Your orders'),
      FutureBuilder(
        future: orders,
        builder: (context, snapshot) {
          if (widget.api.userId == null) {
            return EmptyState(
              seed: 'orders',
              message: 'Sign in to see your orders.',
              action: 'Sign in',
              onAction: () => open(context, AuthPage(api: widget.api)),
            );
          }
          if (snapshot.hasError) return failure(refresh);
          final all = snapshot.data;
          // Right after signing in, the empty list is still the signed-out one.
          if (all == null ||
              all.isEmpty &&
                  snapshot.connectionState == ConnectionState.waiting) {
            return const SkeletonList(count: 4);
          }
          if (all.isEmpty) {
            return const EmptyState(
              seed: 'orders',
              message: 'You haven’t placed an order yet.',
            );
          }
          final visible = all
              .where((order) => filter.includes(order.status))
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              PillTabs<_Filter>(
                values: _Filter.values,
                selected: filter,
                label: (value) => value.label,
                onSelected: (value) => setState(() => filter = value),
              ),
              if (visible.isEmpty)
                const EmptyState(
                  seed: 'order filter',
                  message: 'No orders match this filter.',
                ),
              for (final order in visible)
                _OrderCard(
                  order: order,
                  onTap: () async {
                    await open(
                      context,
                      TrackingPage(api: widget.api, orderId: order.id),
                    );
                    if (mounted) refresh();
                  },
                ),
            ],
          );
        },
      ),
    ],
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});
  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = order.status;
    final failed = status?.exception == true;
    final running = status != null && !status.terminal;
    final date = MaterialLocalizations.of(
      context,
    ).formatShortMonthDay(order.created.toLocal());
    return Panel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.venueName.isEmpty
                      ? 'Order #${order.number}'
                      : order.venueName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 190),
                child: Tag(
                  status?.label ?? 'Awaiting payment',
                  color: Tone.ofStatus(status).field,
                  ink: failed ? danger : brand,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Pairs('$date, order #${order.number}', money(order.total)),
          if (running) ...[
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
