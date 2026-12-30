import 'package:supabase_flutter/supabase_flutter.dart';

import 'src/checkout_types.dart';
import 'src/database_types.dart';

export 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, AuthState, FunctionException, PostgrestException;

export 'retained_refresh.dart';

export 'src/checkout_types.dart';
export 'src/database_types.dart' show OrderStatus, PaymentState;

const _url = String.fromEnvironment(
  'FOODIE_SUPABASE_URL',
  defaultValue: 'https://oiuhldahrjkbobcmeogm.supabase.co',
);
const _key = String.fromEnvironment(
  'FOODIE_SUPABASE_PUBLISHABLE_KEY',
  defaultValue: 'sb_publishable_-NrhFxiyrIjo958QaqKXFw_fpdpVNkl',
);

class FoodieApi {
  FoodieApi(this.client);
  final SupabaseClient client;
  static Future<FoodieApi> connect() async {
    await Supabase.initialize(url: _url, publishableKey: _key);
    return FoodieApi(Supabase.instance.client);
  }

  String? get userId => client.auth.currentUser?.id;
  String? get email => client.auth.currentUser?.email;
  Stream<AuthState> get authChanges => client.auth.onAuthStateChange;
  Future<void> signIn(String email, String password) async {
    await client.auth.signInWithPassword(email: email, password: password);
  }

  Future<bool> signUp(String email, String password) async {
    final result = await client.auth.signUp(email: email, password: password);
    return result.session != null;
  }

  Future<void> signOut() => client.auth.signOut();
  Future<List<Venue>> restaurants() async {
    final rows = await client
        .from('restaurants')
        .select()
        .eq('active', true)
        .order('delivery_minutes')
        .order('name');
    return rows.map(Venue.fromMap).toList();
  }

  Future<List<Dish>> menu(
    String venue, {
    bool includeUnavailable = false,
  }) async {
    final query = client.from('menu_items').select().eq('restaurant_id', venue);
    final rows =
        await (includeUnavailable ? query : query.eq('available', true)).order(
          'name',
        );
    return rows.map(Dish.fromMap).toList();
  }

  Future<void> updateMenuExclusions(
    String venue,
    String dish,
    List<String> exclusions,
  ) async {
    await client.rpc(
      'foodie_update_menu_exclusions',
      params: {
        'restaurant_uuid': venue,
        'item_uuid': dish,
        'exclusions': exclusions,
      },
    );
  }

  Future<CustomerProfile?> profile() async {
    final id = userId;
    if (id == null) return null;
    final row = await client
        .from('customer_profiles')
        .select('display_name, delivery_address')
        .eq('user_id', id)
        .maybeSingle();
    return row == null ? null : CustomerProfile.fromMap(row);
  }

  Future<void> updateProfile(CustomerProfile profile) async {
    await client.from('customer_profiles').upsert({
      'user_id': userId!,
      'display_name': profile.name,
      'delivery_address': profile.address,
    });
  }

  Future<Set<String>> favoriteIds() async {
    final id = userId;
    if (id == null) return {};
    final rows = await client
        .from('favorites')
        .select('restaurant_id')
        .eq('user_id', id);
    return rows.map((row) => row['restaurant_id'] as String).toSet();
  }

  Future<void> setFavorite(String venue, bool value) async {
    final id = userId!;
    if (value) {
      // Customers may add and remove favorites, not update them, so an
      // existing row has to be skipped rather than overwritten.
      await client.from('favorites').upsert({
        'user_id': id,
        'restaurant_id': venue,
      }, ignoreDuplicates: true);
    } else {
      await client
          .from('favorites')
          .delete()
          .eq('user_id', id)
          .eq('restaurant_id', venue);
    }
  }

  Future<CheckoutResult> beginCheckout(
    CheckoutDetails details, {
    required String checkoutKey,
  }) async {
    final response = await client.functions.invoke(
      'checkout',
      body: details.toRequestJson(checkoutKey: checkoutKey),
    );
    return CheckoutResult.fromJson(response.data as Map<String, dynamic>);
  }

  Future<List<Order>> customerOrders() async {
    final rows = await client
        .from('orders')
        .select('*, restaurants(name)')
        .eq('customer_id', userId!)
        .not('status', 'is', null)
        .order('created_at', ascending: false);
    return rows.map(Order.fromMap).toList();
  }

  Future<Order?> order(String id) async {
    final row = await client
        .from('orders')
        .select('*, restaurants(name)')
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : Order.fromMap(row);
  }

  Future<List<OrderLine>> orderItems(String id) async {
    final rows = await client
        .from('order_items')
        .select()
        .eq('order_id', id)
        .order('line_no');
    return rows.map(OrderLine.fromMap).toList();
  }

  Future<List<Status>> orderHistory(String id) async {
    final rows = await client
        .from('order_events')
        .select('status')
        .eq('order_id', id)
        .order('id');
    return rows.map((row) => Status.parse(row['status'])).nonNulls.toList();
  }

  Stream<void> orderChanges(String id) =>
      client.from('orders').stream(primaryKey: ['id']).eq('id', id).map((_) {});

  Future<String> registerRestaurant({
    required String name,
    required String cuisine,
    required String address,
    required int deliveryMinutes,
    required int deliveryFeeCents,
  }) async => await client.rpc<String>(
    'foodie_register_restaurant',
    params: {
      'restaurant_name': name,
      'restaurant_cuisine': cuisine,
      'restaurant_address': address,
      'delivery_minutes': deliveryMinutes,
      'delivery_fee_cents': deliveryFeeCents,
    },
  );

  Future<List<RestaurantMembership>> memberships() async {
    final rows = await client
        .from('restaurant_members')
        .select('restaurant_id, restaurants(name)')
        .eq('user_id', userId!);
    return rows.map(RestaurantMembership.fromMap).toList();
  }

  Future<List<Order>> venueOrders(String venue) async {
    final rows = await client
        .from('orders')
        .select()
        .eq('restaurant_id', venue)
        .not('status', 'is', null)
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(Order.fromMap).toList();
  }

  Stream<void> venueChanges(String venue) => client
      .from('orders')
      .stream(primaryKey: ['id'])
      .eq('restaurant_id', venue)
      .map((_) {});

  Future<void> advance(Order order, Status target, {int? eta}) async {
    await client.rpc(
      'foodie_next_status',
      params: {
        'order_uuid': order.id,
        'expected': order.status!.code,
        'next_status': target.code,
        'arrival_minutes': ?eta,
      },
    );
  }
}

class CustomerProfile {
  const CustomerProfile({required this.name, required this.address});
  factory CustomerProfile.fromMap(PostgrestMap row) => CustomerProfile(
    name: row['display_name'] as String,
    address: row['delivery_address'] as String,
  );
  final String name, address;
}

class RestaurantMembership {
  const RestaurantMembership({required this.restaurantId, required this.name});
  factory RestaurantMembership.fromMap(PostgrestMap row) =>
      RestaurantMembership(
        restaurantId: row['restaurant_id'] as String,
        name:
            (row['restaurants'] as PostgrestMap?)?['name'] as String? ??
            'Restaurant',
      );
  final String restaurantId, name;
}

class OrderLine {
  const OrderLine({
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.removed,
  });
  factory OrderLine.fromMap(PostgrestMap row) => OrderLine(
    name: row['name'] as String,
    quantity: row['quantity'] as int,
    unitPrice: row['unit_cents'] as int,
    removed: List<String>.from(row['removed_ingredients'] as List),
  );
  final String name;
  final int quantity, unitPrice;
  final List<String> removed;
  int get total => quantity * unitPrice;
}

class Venue {
  const Venue(
    this.id,
    this.name,
    this.cuisine,
    this.address,
    this.minutes,
    this.fee,
    this.lat,
    this.lng, {
    this.image,
  });
  factory Venue.fromMap(PostgrestMap row) => Venue(
    row['id'] as String,
    row['name'] as String,
    row['cuisine'] as String,
    row['address'] as String,
    row['delivery_minutes'] as int,
    row['delivery_fee_cents'] as int,
    (row['latitude'] as num?)?.toDouble(),
    (row['longitude'] as num?)?.toDouble(),
    image: row['image_url'] as String?,
  );
  final String id, name, cuisine, address;
  final int minutes, fee;
  final double? lat, lng;
  final String? image;
}

class Dish {
  const Dish(
    this.id,
    this.name,
    this.details,
    this.category,
    this.price,
    this.weight,
    this.calories,
    this.ingredients,
    this.image,
  );
  factory Dish.fromMap(PostgrestMap row) => Dish(
    row['id'] as String,
    row['name'] as String,
    row['description'] as String,
    row['category'] as String,
    row['price_cents'] as int,
    row['weight_grams'] as int?,
    row['calories'] as int?,
    List<String>.from(row['removable_ingredients'] ?? []),
    row['image_url'] as String?,
  );
  final String id, name, details, category;
  final int price;
  final int? weight, calories;
  final List<String> ingredients;
  final String? image;
  String get nutrition => [
    if (weight != null) '$weight g',
    if (calories != null) '$calories kcal',
  ].join(' · ');
}

class Order {
  const Order({
    required this.id,
    required this.number,
    required this.status,
    required this.payment,
    this.refundNeedsAttention = false,
    required this.total,
    required this.address,
    required this.note,
    required this.phone,
    required this.leaveAtDoor,
    required this.utensils,
    required this.created,
    required this.eta,
    required this.venueName,
  });
  factory Order.fromMap(PostgrestMap row) => Order(
    id: row['id'] as String,
    number: row['order_number'] as int,
    status: Status.parse(row['status']),
    payment: PaymentState.parse(row['payment_state']),
    refundNeedsAttention: row['refund_needs_attention'] == true,
    total: row['total_cents'] as int,
    address: row['delivery_address'] as String,
    note: row['courier_note'] as String,
    phone: row['phone'] as String,
    leaveAtDoor: row['leave_at_door'] as bool,
    utensils: row['utensils'] as int,
    created: DateTime.parse(row['created_at'] as String),
    eta: DateTime.tryParse(row['eta_at'] as String? ?? ''),
    venueName: (row['restaurants'] as PostgrestMap?)?['name'] as String? ?? '',
  );
  final String id, address, note, phone, venueName;
  final PaymentState? payment;
  final bool refundNeedsAttention;
  final int number, total, utensils;
  final bool leaveAtDoor;
  final DateTime created;
  final DateTime? eta;
  final Status? status;
  RefundStatus? get refundStatus => switch (payment) {
    PaymentState.refundPending =>
      refundNeedsAttention ? RefundStatus.needsAttention : RefundStatus.pending,
    PaymentState.refunded => RefundStatus.issued,
    _ => null,
  };
}

enum RefundStatus {
  needsAttention('Refund needs attention. Contact support.'),
  pending('Refund in progress'),
  issued('Refund issued');

  const RefundStatus(this.label);
  final String label;
}

enum Status {
  placed(
    OrderStatus.placed,
    'Placed',
    'Your order was sent to the restaurant.',
  ),
  accepted(
    OrderStatus.accepted,
    'Accepted',
    'The restaurant has confirmed your order.',
  ),
  preparing(
    OrderStatus.preparing,
    'Preparing',
    'The kitchen is making your food.',
  ),
  ready(
    OrderStatus.ready,
    'Ready',
    'Your food is packed and ready for pickup.',
  ),
  waiting(
    OrderStatus.waitingForDeliveryPerson,
    'Waiting for delivery person',
    'We’re waiting for a delivery person to pick up your order.',
  ),
  out(
    OrderStatus.outForDelivery,
    'Out for delivery',
    'Your delivery person is on the way.',
  ),
  delivered(
    OrderStatus.delivered,
    'Delivered',
    'Your order has been delivered.',
  ),
  rejected(
    OrderStatus.rejected,
    'Rejected',
    'The restaurant couldn’t accept your order.',
  ),
  canceled(OrderStatus.canceled, 'Canceled', 'You canceled this order.');

  const Status(this.wireStatus, this.label, this.message);
  final OrderStatus wireStatus;
  final String label, message;
  String get code => wireStatus.code;
  static Status? parse(Object? code) =>
      values.where((status) => status.code == code).firstOrNull;
  bool get exception => this == rejected || this == canceled;
  bool get terminal => this == delivered || exception;
  bool get canCancel => this == placed || this == accepted;
  Status? get next => terminal ? null : values[index + 1];
  static const delivery = [
    placed,
    accepted,
    preparing,
    ready,
    waiting,
    out,
    delivered,
  ];
}

String money(int cents) => '\$${(cents / 100).toStringAsFixed(2)}';
