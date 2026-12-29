import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:foodie_core/foodie_core.dart';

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
    title: 'Foodie Restaurants',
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

class StaffLogin extends StatefulWidget {
  const StaffLogin({required this.api, super.key});
  final FoodieApi api;

  @override
  State<StaffLogin> createState() => _StaffLoginState();
}

class _StaffLoginState extends State<StaffLogin> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> signIn() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.signIn(email.text.trim(), password.text);
    } on AuthException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Couldn’t sign in. Try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Foodie',
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  color: brand,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Restaurant sign-in',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text('Use the email for your restaurant staff account.'),
              const SizedBox(height: 24),
              AutofillGroup(
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: email,
                        decoration: const InputDecoration(labelText: 'Email'),
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        validator: (value) =>
                            value?.trim().contains('@') == true
                            ? null
                            : 'Enter a valid email address',
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: password,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                        ),
                        obscureText: true,
                        autofillHints: const [AutofillHints.password],
                        onFieldSubmitted: (_) => signIn(),
                        validator: (value) => value?.isNotEmpty == true
                            ? null
                            : 'Enter your password',
                      ),
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(error!),
                        ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: busy ? null : signIn,
                        child: Text(busy ? 'Signing in…' : 'Sign in'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class StaffQueue extends StatefulWidget {
  const StaffQueue({required this.api, super.key});
  final FoodieApi api;

  @override
  State<StaffQueue> createState() => _StaffQueueState();
}

class _StaffQueueState extends State<StaffQueue> {
  late Future<List<RowData>> memberships = widget.api.memberships();
  String? selection;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Foodie Restaurants'),
      actions: [
        IconButton(
          tooltip: 'Sign out',
          icon: const Icon(Icons.logout),
          onPressed: () async {
            try {
              await widget.api.signOut();
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Couldn’t sign out.')),
                );
              }
            }
          },
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: FutureBuilder(
            future: memberships,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: () =>
                        setState(() => memberships = widget.api.memberships()),
                    child: const Text('Couldn’t load your restaurants. Retry'),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final rows = snapshot.data!;
              if (rows.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'This account has no restaurant assignment.',
                        ),
                        TextButton(
                          onPressed: () => setState(
                            () => memberships = widget.api.memberships(),
                          ),
                          child: const Text('Refresh'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              final ids = rows
                  .map((row) => row['restaurant_id'] as String)
                  .toSet();
              final active = ids.contains(selection) ? selection! : ids.first;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: DropdownButton<String>(
                      value: active,
                      isExpanded: true,
                      onChanged: rows.length < 2
                          ? null
                          : (value) => setState(() => selection = value),
                      items: [
                        for (final row in rows)
                          DropdownMenuItem(
                            value: row['restaurant_id'] as String,
                            child: Text(
                              (row['restaurants'] as Map?)?['name']
                                      as String? ??
                                  'Restaurant',
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: VenueQueue(
                      key: ValueKey(active),
                      api: widget.api,
                      venue: active,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class VenueQueue extends StatefulWidget {
  const VenueQueue({required this.api, required this.venue, super.key});
  final FoodieApi api;
  final String venue;

  @override
  State<VenueQueue> createState() => _VenueQueueState();
}

class _VenueQueueState extends State<VenueQueue> {
  late Future<List<Order>> orders;
  StreamSubscription<List<RowData>>? subscription;
  Timer? retry;
  bool completed = false;

  @override
  void initState() {
    super.initState();
    orders = widget.api.venueOrders(widget.venue);
    subscription = widget.api
        .venueChanges(widget.venue)
        .listen((_) => refresh(), onError: (Object _) {});
    retry = Timer.periodic(const Duration(seconds: 15), (_) => refresh());
  }

  Future<void> refresh() async {
    if (!mounted) return;
    final result = widget.api.venueOrders(widget.venue);
    setState(() => orders = result);
    try {
      await result;
    } catch (_) {
      // The order list presents the loading error.
    }
  }

  @override
  void dispose() {
    subscription?.cancel();
    retry?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('Active')),
          ButtonSegment(value: true, label: Text('Completed')),
        ],
        selected: {completed},
        onSelectionChanged: (value) => setState(() => completed = value.single),
      ),
      Expanded(
        child: FutureBuilder(
          future: orders,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: refresh,
                  child: const Text('Couldn’t load orders. Retry'),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final visible = snapshot.data!
                .where((order) => order.status?.terminal == completed)
                .toList();
            if (!completed) {
              visible.sort((a, b) => a.created.compareTo(b.created));
            }
            return RefreshIndicator(
              onRefresh: refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (visible.isEmpty)
                    Center(
                      child: Text(
                        completed
                            ? 'No completed orders.'
                            : 'No active orders.',
                      ),
                    ),
                  for (final order in visible)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          title: Text('Order #${order.number}'),
                          subtitle: Text(
                            '${order.status!.label} · ${order.address}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    StaffOrder(api: widget.api, initial: order),
                              ),
                            );
                            await refresh();
                          },
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    ],
  );
}

class StaffOrder extends StatefulWidget {
  const StaffOrder({required this.api, required this.initial, super.key});
  final FoodieApi api;
  final Order initial;

  @override
  State<StaffOrder> createState() => _StaffOrderState();
}

class _StaffOrderState extends State<StaffOrder> {
  late Order order = widget.initial;
  late Future<List<RowData>> items = widget.api.orderItems(order.id);
  StreamSubscription<List<RowData>>? subscription;
  bool busy = false;
  String? message;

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
      if (mounted && result != null) setState(() => order = result);
    } catch (_) {
      if (mounted) setState(() => message = 'Couldn’t refresh the order.');
    }
  }

  Future<void> update(Status status) async {
    int? eta;
    if (status == Status.rejected) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Reject this order?'),
          content: const Text('Foodie will start a refund for the customer.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep order'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Reject order'),
            ),
          ],
        ),
      );
      if (accepted != true) return;
    }
    if (status == Status.out && mounted) {
      final result = await showDialog<int>(
        context: context,
        builder: (_) => const ArrivalDialog(),
      );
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
    } catch (_) {
      if (mounted) {
        setState(
          () => message =
              'Couldn’t change the status. The order may have been updated elsewhere.',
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
    return Scaffold(
      appBar: AppBar(
        title: Text('Order #${order.number}'),
        actions: [
          IconButton(
            onPressed: refresh,
            tooltip: 'Refresh order',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                status?.label ?? 'Awaiting payment',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(order.address),
                      if (order.phone.isNotEmpty) Text(order.phone),
                      if (order.note.isNotEmpty) Text(order.note),
                      if (order.leaveAtDoor) const Text('Leave at the door'),
                      if (order.utensils > 0)
                        Text('Utensil sets: ${order.utensils}'),
                      if (order.payment == 'refund_pending')
                        const Text('Refund in progress'),
                      if (order.payment == 'refunded')
                        const Text('Refund issued'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FutureBuilder(
                future: items,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return TextButton(
                      onPressed: () => setState(
                        () => items = widget.api.orderItems(order.id),
                      ),
                      child: const Text('Couldn’t load items. Retry'),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return Card(
                    child: Column(
                      children: [
                        for (final item in snapshot.data!)
                          ListTile(
                            title: Text(
                              '${item['quantity']} × ${item['name']}',
                            ),
                            subtitle:
                                (item['removed_ingredients'] as List?)
                                        ?.isNotEmpty ==
                                    true
                                ? Text(
                                    'Without ${(item['removed_ingredients'] as List).join(', ')}',
                                  )
                                : null,
                            trailing: Text(
                              money(
                                (item['unit_cents'] as int) *
                                    (item['quantity'] as int),
                              ),
                            ),
                          ),
                        ListTile(
                          title: const Text('Total'),
                          trailing: Text(money(order.total)),
                        ),
                      ],
                    ),
                  );
                },
              ),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(message!),
                ),
              if (next != null) ...[
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy ? null : () => update(next),
                  child: Text(
                    next == Status.accepted
                        ? 'Accept order'
                        : 'Mark as ${next.label.toLowerCase()}',
                  ),
                ),
              ],
              if (status == Status.placed)
                OutlinedButton(
                  onPressed: busy ? null : () => update(Status.rejected),
                  child: const Text('Reject order'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ArrivalDialog extends StatefulWidget {
  const ArrivalDialog({super.key});
  @override
  State<ArrivalDialog> createState() => _ArrivalDialogState();
}

class _ArrivalDialogState extends State<ArrivalDialog> {
  final form = GlobalKey<FormState>();
  final minutes = TextEditingController();

  @override
  void dispose() {
    minutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Estimated arrival'),
    content: Form(
      key: form,
      child: TextFormField(
        controller: minutes,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(labelText: 'Minutes (optional)'),
        validator: (value) {
          if (value == null || value.isEmpty) return null;
          final entered = int.tryParse(value);
          return entered != null && entered >= 1 && entered <= 120
              ? null
              : 'Enter 1 to 120 minutes';
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, int.tryParse(minutes.text) ?? 0);
          }
        },
        child: const Text('Confirm'),
      ),
    ],
  );
}
