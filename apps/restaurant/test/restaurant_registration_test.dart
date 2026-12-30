import 'package:flutter_test/flutter_test.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:foodie_restaurant/restaurant_registration.dart';
import 'package:foodie_restaurant/staff_login.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Sends the staff account through email confirmation', (
    tester,
  ) async {
    final api = RegistrationApi();
    await tester.pumpWidget(MaterialApp(home: StaffLogin(api: api)));
    final register = find.text('Register a restaurant');
    await tester.ensureVisible(register);
    await tester.tap(register);
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'owner@example.test');
    await tester.enterText(fields.at(1), 'test-password');
    final create = find.text('Create account');
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();

    expect(api.signUpEmail, 'owner@example.test');
    expect(find.textContaining('Check your email'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('Validates and submits trimmed restaurant details', (
    tester,
  ) async {
    final api = RegistrationApi();
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.push<String>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RestaurantRegistration(api: api),
                  ),
                );
              },
              child: const Text('Open registration'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open registration'));
    await tester.pumpAndSettle();

    final submit = find.widgetWithText(FilledButton, 'Register restaurant');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid restaurant name'), findsOneWidget);
    expect(api.registration, isNull);

    final fields = find.byType(TextFormField);
    for (final (index, value) in [
      (0, '  Test Kitchen  '),
      (1, 'Italian'),
      (2, '12 Test Street'),
      (3, '25'),
      (4, '3,25'),
    ]) {
      await tester.ensureVisible(fields.at(index));
      await tester.enterText(fields.at(index), value);
    }
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(api.registration, (
      'Test Kitchen',
      'Italian',
      '12 Test Street',
      25,
      325,
    ));
    expect(result, 'saved-restaurant');
  });
}

class RegistrationApi implements FoodieApi {
  String? signUpEmail;
  (String, String, String, int, int)? registration;

  @override
  Future<bool> signUp(String email, String password) async {
    signUpEmail = email;
    return false;
  }

  @override
  Future<String> registerRestaurant({
    required String name,
    required String cuisine,
    required String address,
    required int deliveryMinutes,
    required int deliveryFeeCents,
  }) async {
    registration = (name, cuisine, address, deliveryMinutes, deliveryFeeCents);
    return 'saved-restaurant';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
