import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:foodie_ui/foodie_ui.dart';

import 'arrival_picker.dart';
import 'placed_ago.dart';

class StaffOrder extends StatefulWidget {
  const StaffOrder({required this.api, required this.initial, super.key});
  final FoodieApi api;
  final Order initial;

  @override
  State<StaffOrder> createState() => _StaffOrderState();
}

class _StaffOrderState extends State<StaffOrder> {
  late Order order = widget.initial;
  late Future<List<OrderLine>> items = widget.api.orderItems(order.id);
  StreamSubscription<void>? subscription;
  bool busy = false;
  String? message;
  bool stale = false;

  @override
  void initState() {
    super.initState();
    subscription = widget.api
        .orderChanges(order.id)
        .listen((_) => refresh(), onError: (Object _) {});
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    try {
      final result = await widget.api.order(order.id);
      if (!mounted) return;
      setState(() {
        order = result ?? order;
        stale = false;
      });
    } catch (_) {
      if (mounted) setState(() => stale = true);
    }
  }

  Future<void> update(Status status) async {
    int? eta;
    if (status == Status.rejected) {
      final accepted = await showFoodActions<bool>(
        context,
        title: 'Reject this order?',
        message: 'Foodie will start a refund for the customer.',
        cancelLabel: 'Keep order',
        choices: const [
          Choice(
            'Reject order',
            true,
            destructive: true,
            icon: FoodIcon(FoodIcons.close, color: tomato),
          ),
        ],
      );
      if (accepted != true) return;
    }
    if (status == Status.out && mounted) {
      final result = await pickArrival(context);
      if (result == null) return;
      eta = result == 0 ? null : result;
    }
    if (!mounted) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await widget.api.advance(order, status, eta: eta);
      Haptics.success();
    } catch (_) {
      Haptics.error();
      if (mounted) {
        setState(
          () => message = 'Couldn’t change the status. The order may have been updated elsewhere.',
        );
      }
    } finally {
      await refresh();
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = order.status;
    final next = status?.next;
    return AppFrame(
      kitchen: true,
      onRefresh: refresh,
      footer: next == null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                FilledButton(
                  onPressed: busy ? null : () => update(next),
                  child: Text(
                    next == Status.accepted
                        ? 'Accept order'
                        : 'Mark as ${next.label.toLowerCase()}',
                  ),
                ),
                if (status == Status.placed)
                  OutlinedButton(
                    onPressed: busy ? null : () => update(Status.rejected),
                    style: OutlinedButton.styleFrom(foregroundColor: tomato),
                    child: const Text('Reject order'),
                  ),
              ],
            ),
      children: [
        _OrderHead(order),
        if (message != null)
          Notice(message!, problem: true)
        else if (stale)
          const Notice(
            'Couldn’t refresh. Showing the last update.',
            problem: true,
          ),
        FutureBuilder(
          future: items,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return EmptyState(
                seed: 'offline',
                message: 'Couldn’t load items.',
                action: 'Try again',
                onAction: () => setState(() {
                  items = widget.api.orderItems(order.id);
                }),
              );
            }
            if (!snapshot.hasData) {
              return const SkeletonList(count: 1, height: 150);
            }
            return Receipt(
              children: [
                for (final (index, item) in snapshot.data!.indexed) ...[
                  if (index > 0) const Divider(),
                  _ItemLine(item),
                ],
                const Divider(),
                Pairs('Total', money(order.total), strong: true),
              ],
            );
          },
        ),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              if (order.note.isNotEmpty)
                LineTile(
                  icon: FoodIcons.note,
                  title: order.note,
                  subtitle: 'Note for the courier',
                ),
              LineTile(icon: FoodIcons.pin, title: order.address),
              if (order.phone.isNotEmpty)
                LineTile(icon: FoodIcons.phone, title: order.phone),
              if (order.leaveAtDoor)
                const LineTile(
                  icon: FoodIcons.door,
                  title: 'Leave at the door',
                ),
              if (order.utensils > 0)
                LineTile(
                  icon: FoodIcons.kitchen,
                  title: 'Utensil sets: ${order.utensils}',
                ),
            ],
          ),
        ),
        if (status != null)
          Panel(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                if (status.exception)
                  StageRow(
                    label: status.label,
                    active: true,
                    reached: false,
                    failed: true,
                    first: true,
                    last: true,
                  )
                else
                  for (final stage in Status.delivery)
                    StageRow(
                      label: stage.label,
                      highlight: Tone.ofStatus(status).field,
                      first: stage == Status.delivery.first,
                      last: stage == Status.delivery.last,
                      active: stage == status,
                      reached: stage.index < status.index,
                    ),
              ],
            ),
          ),
      ],
    );
  }
}

class _OrderHead extends StatelessWidget {
  const _OrderHead(this.order);
  final Order order;

  @override
  Widget build(BuildContext context) {
    final status = order.status;
    final failed = status?.exception == true;
    return Panel(
      color: Tone.ofStatus(status).field,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            'Order #${order.number}, ${placedAgo(order.created)}',
            style: TextStyle(
              color: failed ? danger : brand,
              fontWeight: FontWeight.w500,
            ),
          ),
          TitleAnchor(
            label: '#${order.number} ${status == Status.placed ? 'New order' : status?.label ?? ''}',
            child: Semantics(
              header: true,
              child: Text(
                status == Status.placed
                    ? 'New order'
                    : status?.label ?? 'Awaiting payment',
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  color: failed ? danger : brand,
                ),
              ),
            ),
          ),
          if (order.refundStatus case final refund?)
            Text(
              refund.label,
              style: TextStyle(
                color: failed ? danger : brand,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}

/// Quantity first and removals in red: the two things a cook must not miss.
class _ItemLine extends StatelessWidget {
  const _ItemLine(this.item);
  final OrderLine item;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 44,
        child: Text(
          '${item.quantity}×',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.name, style: Theme.of(context).textTheme.titleMedium),
            if (item.removed.isNotEmpty)
              Text(
                'Without ${item.removed.join(', ')}',
                style: const TextStyle(
                  color: tomato,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
      const SizedBox(width: 12),
      Text(money(item.total), style: const TextStyle(color: muted)),
    ],
  );
}
