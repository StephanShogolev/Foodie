import 'package:flutter_test/flutter_test.dart';
import 'package:foodie/account.dart';
import 'package:foodie/basket.dart';
import 'package:foodie/catalog.dart';
import 'package:foodie/menu_page.dart';
import 'package:foodie/theme.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:material_ui/material_ui.dart';

const nearby = Venue(
  'near',
  'Thirty Five',
  'Pasta',
  'Test Street',
  35,
  100,
  null,
  null,
);
const distant = Venue(
  'far',
  'Eighty',
  'Burgers',
  'Test Street',
  80,
  100,
  null,
  null,
);

class _CatalogApi implements FoodieApi {
  final saved = <String>{};

  @override
  String? get userId => 'test-user';
  @override
  String get email => 'test@example.test';
  @override
  Stream<AuthState> get authChanges => const Stream.empty();
  @override
  Future<CustomerProfile?> profile() async => null;
  @override
  Future<List<Venue>> restaurants() async => [nearby, distant];
  @override
  Future<Set<String>> favoriteIds() async => saved;
  @override
  Future<void> setFavorite(String venue, bool value) async {
    if (value) {
      saved.add(venue);
    } else {
      saved.remove(venue);
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _OfflineApi extends _CatalogApi {
  bool offline = true;
  @override
  Future<List<Venue>> restaurants() async =>
      offline ? throw StateError('offline') : [nearby, distant];
}

class _GuestApi extends _CatalogApi {
  String? user;
  @override
  String? get userId => user;
  @override
  Future<Set<String>> favoriteIds() async => user == null ? {} : saved;
  @override
  Future<void> signIn(String email, String password) async => user = 'guest';
  @override
  Future<List<Dish>> menu(
    String venue, {
    bool includeUnavailable = false,
  }) async => [];
}

void main() {
  testWidgets('Foodie filters results and 1 hr + restores all restaurants', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final basket = Basket();
    addTearDown(basket.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: foodieTheme(),
        home: CatalogPage(api: _CatalogApi(), basket: basket),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(nearby.name), findsOneWidget);
    expect(find.text(distant.name), findsOneWidget);
    await tester.tap(find.byTooltip('Filter by delivery time'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('From 30 to 40 mins'));
    await tester.pumpAndSettle();
    expect(find.text(nearby.name), findsOneWidget);
    expect(find.text(distant.name), findsNothing);
    await tester.tap(find.text('1 hr +'));
    await tester.pumpAndSettle();
    expect(find.text(distant.name), findsOneWidget);
  });

  testWidgets('Account opens favorites, and removal updates the saved list', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final basket = Basket();
    addTearDown(basket.dispose);
    final api = _CatalogApi()..saved.add(nearby.id);
    await tester.pumpWidget(
      MaterialApp(
        theme: foodieTheme(),
        home: AccountPage(api: api, basket: basket),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.text(nearby.name), findsOneWidget);
    await tester.tap(find.byTooltip('Remove Thirty Five from favorites'));
    await tester.pumpAndSettle();
    expect(find.text('Save a restaurant to find it here.'), findsOneWidget);
    expect(api.saved, isEmpty);
  });

  testWidgets('Try again reloads the restaurants', (tester) async {
    final basket = Basket();
    addTearDown(basket.dispose);
    final api = _OfflineApi();
    await tester.pumpWidget(
      MaterialApp(
        theme: foodieTheme(),
        home: CatalogPage(api: api, basket: basket),
      ),
    );
    await tester.pumpAndSettle();
    api.offline = false;
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text(nearby.name), findsOneWidget);
  });

  testWidgets('Signing in to save a restaurant never removes it', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final basket = Basket();
    addTearDown(basket.dispose);
    final api = _GuestApi()..saved.add(nearby.id);
    await tester.pumpWidget(
      MaterialApp(
        theme: foodieTheme(),
        home: MenuPage(api: api, basket: basket, venue: nearby),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save favorite'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'a@example.test');
    await tester.enterText(find.byType(TextFormField).last, 'password');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(api.saved, {nearby.id});
    expect(find.byTooltip('Remove favorite'), findsOneWidget);
  });
}
