// Widget tests for the operator app.
//
// They cover the screens that come before the MQTT connection (login and
// operator registration), so they run without a broker. A successful login
// opens SchedulerScreen, which connects to the broker; that path needs a
// broker and is not exercised here.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:robot_scheduler/main.dart';

/// Starts the app the way main() does, with [stored] as the device's saved
/// preferences (the operator list lives under 'operator_users').
Future<void> startApp(WidgetTester tester, [Map<String, Object> stored = const {}]) async {
  SharedPreferences.setMockInitialValues(stored);
  MockDatabase.users.clear();
  await MockDatabase.init();
  await tester.pumpWidget(const RobotFleetApp());
  await tester.pumpAndSettle();
}

const storedOperator = {'operator_users': '{"op1": {"name": "Test Operator", "password": "pw-1"}}'};

void main() {
  testWidgets('app opens on the operator login screen', (tester) async {
    await startApp(tester);

    expect(find.text('Operator Login'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Username'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Password'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Register New Operator'), findsOneWidget);
  });

  testWidgets('unknown operator is refused and stays on the login screen', (tester) async {
    await startApp(tester);

    await tester.enterText(find.widgetWithText(TextField, 'Username'), 'nobody');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'wrong');
    await tester.tap(find.text('Login'));
    await tester.pump();

    expect(find.text('Invalid Username or Password'), findsOneWidget);
    expect(find.text('Operator Login'), findsOneWidget);
  });

  testWidgets('wrong password for a stored operator is refused', (tester) async {
    await startApp(tester, storedOperator);

    await tester.enterText(find.widgetWithText(TextField, 'Username'), 'op1');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'not-the-password');
    await tester.tap(find.text('Login'));
    await tester.pump();

    expect(find.text('Invalid Username or Password'), findsOneWidget);
    expect(find.text('Operator Login'), findsOneWidget);
  });

  test('operators saved on the device are loaded at start-up', () async {
    SharedPreferences.setMockInitialValues(storedOperator);
    MockDatabase.users.clear();
    await MockDatabase.init();

    expect(MockDatabase.users.keys, ['op1']);
    expect(MockDatabase.users['op1']!['name'], 'Test Operator');
  });

  test('a corrupt operator store is ignored instead of crashing start-up', () async {
    SharedPreferences.setMockInitialValues({'operator_users': 'not json'});
    MockDatabase.users.clear();
    await MockDatabase.init();

    expect(MockDatabase.users, isEmpty);
  });

  testWidgets('registration refuses empty required fields', (tester) async {
    await startApp(tester);

    await tester.tap(find.text('Register New Operator'));
    await tester.pumpAndSettle();
    expect(find.text('New Operator Registration'), findsOneWidget);

    await tester.tap(find.text('Next: Admin Authorization'));
    await tester.pump();

    expect(find.text('Please fill all required fields.'), findsOneWidget);
    expect(find.text('Admin Authorization'), findsNothing);
  });

  testWidgets('registration refuses a username that already exists', (tester) async {
    await startApp(tester, storedOperator);

    await tester.tap(find.text('Register New Operator'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Full Name'), 'Second Operator');
    await tester.enterText(find.widgetWithText(TextField, 'Username'), 'op1');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'pw-2');
    await tester.tap(find.text('Next: Admin Authorization'));
    await tester.pump();

    expect(find.text('Username exists! Choose another.'), findsOneWidget);
    expect(find.text('Admin Authorization'), findsNothing);
  });

  testWidgets('a complete registration form moves on to admin authorization', (tester) async {
    await startApp(tester);

    await tester.tap(find.text('Register New Operator'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Full Name'), 'New Operator');
    await tester.enterText(find.widgetWithText(TextField, 'Username'), 'op2');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'pw-2');
    await tester.tap(find.text('Next: Admin Authorization'));
    await tester.pumpAndSettle();

    expect(find.text('Admin Authorization'), findsOneWidget);
    expect(find.text('Hand device to Admin.'), findsOneWidget);
    // Nothing is stored until the admin code is accepted.
    expect(MockDatabase.users.containsKey('op2'), isFalse);
  });
}
