import 'package:supabase_flutter/supabase_flutter.dart';
export 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, AuthState, PostgrestException;

typedef RowData = Map<String, dynamic>;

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

  Future<List<Dish>> menu(String venue) async {
    final rows = await client
        .from('menu_items')
        .select()
        .eq('restaurant_id', venue)
        .eq('available', true)
        .order('name');
    return rows.map(Dish.fromMap).toList();
  }

  Future<RowData?> profile() async {
    final id = userId;
    if (id == null) return null;
    return client
        .from('customer_profiles')
        .select()
        .eq('user_id', id)
        .maybeSingle();
  }

  Future<void> updateProfile(String name, String address) async {
    await client.from('customer_profiles').upsert({
      'user_id': userId!,
      'display_name': name,
      'delivery_address': address,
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
      await client.from('favorites').upsert({
        'user_id': id,
        'restaurant_id': venue,
      });
    } else {
      await client
          .from('favorites')
          .delete()
          .eq('user_id', id)
          .eq('restaurant_id', venue);
    }
  }

  Future<RowData> beginCheckout(RowData request) async {
    final response = await client.functions.invoke('checkout', body: request);
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Order>> customerOrders() async {
    final rows = await client
        .from('orders')
        .select('*, restaurants(name)')
        .eq('customer_id', userId!)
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

  Future<List<RowData>> orderItems(String id) async {
    return await client
        .from('order_items')
        .select()
        .eq('order_id', id)
        .order('line_no');
  }

  Future<List<Status>> orderHistory(String id) async {
    final rows = await client
        .from('order_events')
        .select('status')
        .eq('order_id', id)
        .order('id');
    return rows.map((row) => Status.parse(row['status'])).nonNulls.toList();
  }

  Stream<List<RowData>> orderChanges(String id) =>
      client.from('orders').stream(primaryKey: ['id']).eq('id', id);

  Future<List<RowData>> memberships() async {
    return await client
        .from('restaurant_members')
        .select('restaurant_id, restaurants(name)')
        .eq('user_id', userId!);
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

  Stream<List<RowData>> venueChanges(String venue) => client
      .from('orders')
      .stream(primaryKey: ['id'])
      .eq('restaurant_id', venue);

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

class Venue {
  const Venue(
    this.id,
    this.name,
    this.cuisine,
    this.address,
    this.minutes,
    this.fee,
    this.lat,
    this.lng,
  );
  factory Venue.fromMap(RowData row) => Venue(
    row['id'] as String,
    row['name'] as String,
    row['cuisine'] as String,
    row['address'] as String,
    row['delivery_minutes'] as int,
    row['delivery_fee_cents'] as int,
    (row['latitude'] as num?)?.toDouble(),
    (row['longitude'] as num?)?.toDouble(),
  );
  final String id, name, cuisine, address;
  final int minutes, fee;
  final double? lat, lng;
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
  factory Dish.fromMap(RowData row) => Dish(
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
  factory Order.fromMap(RowData row) => Order(
    id: row['id'] as String,
    number: row['order_number'] as int,
    status: Status.parse(row['status']),
    payment: row['payment_state'] as String,
    total: row['total_cents'] as int,
    address: row['delivery_address'] as String,
    note: row['courier_note'] as String,
    phone: row['phone'] as String,
    leaveAtDoor: row['leave_at_door'] as bool,
    utensils: row['utensils'] as int,
    created: DateTime.parse(row['created_at'] as String),
    eta: DateTime.tryParse(row['eta_at'] as String? ?? ''),
    venueName: (row['restaurants'] as Map?)?['name'] as String? ?? '',
  );
  final String id, payment, address, note, phone, venueName;
  final int number, total, utensils;
  final bool leaveAtDoor;
  final DateTime created;
  final DateTime? eta;
  final Status? status;
}

enum Status {
  placed('placed', 'Placed', 'Your order was sent to the restaurant.'),
  accepted('accepted', 'Accepted', 'The restaurant has confirmed your order.'),
  preparing('preparing', 'Preparing', 'The kitchen is making your food.'),
  ready('ready', 'Ready', 'Your food is packed and ready for pickup.'),
  waiting(
    'waiting_for_delivery_person',
    'Waiting for delivery person',
    'We’re waiting for a delivery person to pick up your order.',
  ),
  out(
    'out_for_delivery',
    'Out for delivery',
    'Your delivery person is on the way.',
  ),
  delivered('delivered', 'Delivered', 'Your order has been delivered.'),
  rejected(
    'rejected',
    'Rejected',
    'The restaurant couldn’t accept your order.',
  ),
  canceled('canceled', 'Canceled', 'You canceled this order.');

  const Status(this.code, this.label, this.message);
  final String code, label, message;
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
