import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:attendance_app/app/app_controller.dart';
import 'package:attendance_app/core/api_client.dart';
import 'package:attendance_app/features/auth/account_screen.dart';
import 'package:attendance_app/features/auth/user.dart';

void main() {
  for (final width in [320.0, 1100.0]) {
    testWidgets(
        'profile loads account details and password form at $width pixels',
        (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
        body: AccountScreen(controller: _ProfileController()),
      )));
      await tester.pumpAndSettle();
      expect(find.text('My profile'), findsOneWidget);
      expect(find.text('Asha Patil'), findsNWidgets(2));
      await tester.ensureVisible(find.text('22 November 2026'));
      await tester.pumpAndSettle();
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('d019f96f-78e1-4993-96ba-43a33c3af770'), findsOneWidget);
      await tester.ensureVisible(find.text('Change password'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Update password'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Update password'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your password'), findsOneWidget);
      expect(find.text('Use at least 12 characters and at most 72 bytes'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

class _ProfileController extends AppController {
  _ProfileController() : super(ApiClient()) {
    user = const AppUser(
        id: 'saved-user',
        name: 'Saved name',
        email: 'asha@example.com',
        role: 'employee');
  }

  @override
  Future<Map<String, dynamic>> call(String path,
          {String method = 'GET',
          Map<String, dynamic>? data,
          Map<String, dynamic>? query}) async =>
      {
        'data': {
          'id': 'd019f96f-78e1-4993-96ba-43a33c3af770',
          'name': 'Asha Patil',
          'email': 'asha@example.com',
          'role': 'employee',
          'active': true,
          'created_at': '2026-11-22T09:00:00Z',
        },
      };
}
