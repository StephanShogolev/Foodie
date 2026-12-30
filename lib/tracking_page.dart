import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';

import 'food_widgets.dart';

class TrackingPage extends StatefulWidget {
  const TrackingPage({required this.api, required this.orderId, super.key});
  final FoodieApi api;
  final String orderId;

  @override
  State<TrackingPage> createState() => _TrackingPageState();
}

class _TrackingPageState extends State<TrackingPage> {
  late final data = RetainedRefresh(_load);
  StreamSubscription<void>? updates;
  Timer? retry;
  bool busy = false;

  Future<(Order?, List<Status>)> _load() async {
    final order = await widget.api.order(widget.orderId);
    final history = order == null
        ? <Status>[]
        : await widget.api.orderHistory(order.id);
    return (order, history);
  }

  @override
  void initState() {
    super.initState();
    data.refresh();
    updates = widget.api
        .orderChanges(widget.orderId)
        .listen((_) => refresh(), onError: (Object _) {});
    retry = Timer.periodic(const Duration(seconds: 15), (_) => refresh());
  }

  void refresh() {
    data.refresh();
  }

  @override
  void dispose() {
    updates?.cancel();
    retry?.cancel();
    data.dispose();
    super.dispose();
  }

  Future<void> cancel(Order order) async {
    final confirmation = await showFoodActions<bool>(
      context,
      title: 'Cancel this order?',
      message: 'We’ll start a refund if the order can still be canceled.',
      cancelLabel: 'Keep order',
      choices: const [
        Choice(
          'Cancel order',
          true,
          destructive: true,
          icon: FoodIcon(FoodIcons.trash, color: tomato),
        ),
      ],
    );
    if (confirmation != true || !mounted) return;
    setState(() => busy = true);
    try {
      await widget.api.advance(order, Status.canceled);
      Haptics.success();
    } catch (_) {
      if (mounted) {
        alert(
          context,
          'Couldn’t cancel the order. The status may have changed.',
        );
      }
    } finally {
      if (mounted) {
        busy = false;
        refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: data,
    builder: (context, _) => AppFrame(
      tone: Tone.ofStatus(data.value?.$1?.status),
      onRefresh: data.refresh,
      children: [_content(context)],
    ),
  );

  Widget _content(BuildContext context) {
    if (data.value == null && data.failed) return failure(refresh);
    if (data.value == null) {
      return const SkeletonList(count: 2, height: 170);
    }
    final (order, history) = data.value!;
    if (order == null) {
      return const EmptyState(
        seed: 'order',
        message: 'This order couldn’t be found.',
      );
    }
    final status = order.status;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        if (data.failed)
          const Notice(
            'Couldn’t refresh. Showing the last update.',
            problem: true,
          ),
        _StatusCard(order),
        Panel(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              // A stopped order only shows the steps it went through.
              for (final stage in Status.delivery.where(
                (stage) =>
                    status?.exception != true || history.contains(stage),
              ))
                StageRow(
                  label: stage.label,
                  highlight: Tone.ofStatus(status).field,
                  first: stage == Status.delivery.first,
                  last:
                      stage == Status.delivery.last &&
                      status?.exception != true,
                  active: stage == status,
                  reached:
                      history.contains(stage) ||
                      (status != null &&
                          !status.exception &&
                          stage.index < status.index),
                ),
              if (status?.exception == true)
                StageRow(
                  label: status!.label,
                  active: true,
                  reached: false,
                  failed: true,
                  last: true,
                ),
            ],
          ),
        ),
        Receipt(
          children: [
            if (order.venueName.isNotEmpty) ...[
              Text(
                order.venueName,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
            ],
            if (order.address.isNotEmpty)
              Text(order.address, style: const TextStyle(color: muted)),
            const Divider(),
            Pairs('Order #${order.number}', money(order.total)),
          ],
        ),
        if (status?.canCancel == true)
          TextButton(
            onPressed: busy ? null : () => cancel(order),
            style: TextButton.styleFrom(foregroundColor: tomato),
            child: const Text('Cancel order'),
          ),
      ],
    );
  }
}

/// What is happening right now, readable at arm's length.
class _StatusCard extends StatelessWidget {
  const _StatusCard(this.order);
  final Order order;

  @override
  Widget build(BuildContext context) {
    final status = order.status;
    final tone = Tone.ofStatus(status);
    final eta = order.eta;
    final failed = status?.exception == true;
    final ink = failed ? danger : card;
    return Panel(
      color: failed ? rose : brand,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TitleAnchor(
            label: status?.label ?? 'Awaiting payment',
            child: Semantics(
              header: true,
              child: AnimatedSwitcher(
                duration: Duration(milliseconds: reduceMotion(context) ? 0 : 300),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topLeft,
                  children: [...previous, ?current],
                ),
                child: Text(
                  status?.label ?? 'Awaiting payment confirmation',
                  key: ValueKey(status),
                  style: Theme.of(
                    context,
                  ).textTheme.headlineLarge?.copyWith(color: ink),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            status?.message ??
                'This page will update once Stripe confirms payment.',
            style: TextStyle(color: ink.withValues(alpha: .86)),
          ),
          if (eta != null && status == Status.out) ...[
            const SizedBox(height: 14),
            Row(
              spacing: 10,
              children: [
                FoodIcon(FoodIcons.bike, color: tone.field),
                Expanded(
                  child: Text(
                    'Arriving about ${TimeOfDay.fromDateTime(eta.toLocal()).format(context)}',
                    style: TextStyle(
                      color: tone.field,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (order.refundStatus case final refund?) ...[
            const SizedBox(height: 14),
            Text(
              refund.label,
              style: TextStyle(color: ink, fontWeight: FontWeight.w700),
            ),
          ],
          if (!failed) ...[
            const SizedBox(height: 22),
            StageBar(
              color: tone.field,
              total: Status.delivery.length,
              reached: status == null
                  ? 0
                  : Status.delivery.indexOf(status) + 1,
            ),
          ],
        ],
      ),
    );
  }
}
