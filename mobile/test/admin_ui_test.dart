import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:attendance_app/app/app_controller.dart';
import 'package:attendance_app/app/attendance_app.dart';
import 'package:attendance_app/core/api_client.dart';
import 'package:attendance_app/features/auth/user.dart';

void main() {
  for (final width in [320.0, 1440.0]) {
    testWidgets('admin reports, calendar and team work at $width pixels',
        (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = _AdminController();
      await tester.pumpWidget(AttendanceApp(controller: controller));
      await tester.pumpAndSettle();
      final nav = width >= 1000
          ? find.byType(NavigationRail)
          : find.byType(NavigationBar);
      expect(nav, findsOneWidget);

      Future<void> open(String label) async {
        await tester.tap(find.descendant(of: nav, matching: find.text(label)));
        await tester.pumpAndSettle();
      }

      await open('Reports');
      expect(find.text('Team attendance'), findsOneWidget);
      final search = find.widgetWithText(TextField, 'Search name or email');
      await tester.scrollUntilVisible(search, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.enterText(search, 'nobody');
      await tester.pumpAndSettle();
      expect(find.text('No matching attendance'), findsOneWidget);
      await tester.enterText(search, 'asha');
      await tester.pumpAndSettle();
      expect(find.text('1 of 2 users'), findsOneWidget);
      await tester.enterText(search, '');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('All statuses'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All statuses'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Absent').last);
      await tester.pumpAndSettle();
      expect(find.text('1 of 2 users'), findsOneWidget);
      expect(find.text('Ravi Shah'), findsOneWidget);

      await open('Calendar');
      final day = find.byTooltip('26 · Half Day');
      await tester.scrollUntilVisible(day, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(day);
      await tester.pumpAndSettle();
      final hours = find.descendant(
          of: find.byKey(const ValueKey('calendar-Working time')),
          matching: find.text('4h 0m'));
      await tester.scrollUntilVisible(hours, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(hours, findsOneWidget);

      await open('Team');
      final teamSearch = find.widgetWithText(TextField, 'Search team');
      await tester.scrollUntilVisible(teamSearch, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.enterText(teamSearch, 'ravi');
      await tester.pumpAndSettle();
      expect(find.text('1 of 3 loaded members'), findsOneWidget);
      await tester.enterText(teamSearch, '');
      await tester.pumpAndSettle();
      final inactive = find.widgetWithText(ChoiceChip, 'Inactive');
      await tester.ensureVisible(inactive);
      await tester.pumpAndSettle();
      await tester.tap(inactive);
      await tester.pumpAndSettle();
      expect(find.text('1 of 3 loaded members'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

      final add = find.widgetWithText(FilledButton, 'Add employee');
      await tester.scrollUntilVisible(add, -220,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create employee'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a name'), findsOneWidget);
      expect(find.text('Enter a valid email'), findsOneWidget);
      expect(controller.writes, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}

class _AdminController extends AppController {
  int writes = 0;
  _AdminController() : super(ApiClient()) {
    initializing = false;
    user = const AppUser(
        id: 'admin',
        name: 'Asha Patil',
        email: 'asha@example.com',
        role: 'admin');
  }

  @override
  Future<Map<String, dynamic>> call(String path,
      {String method = 'GET',
      Map<String, dynamic>? data,
      Map<String, dynamic>? query}) async {
    if (method != 'GET') writes++;
    if (path == '/attendance/today')
      return {'today': '2026-11-26', 'status': 'pending', 'data': null};
    if (path == '/users')
      return {
        'hasMore': false,
        'data': [
          {
            'id': 'admin',
            'name': 'Asha Patil',
            'email': 'asha@example.com',
            'role': 'admin',
            'active': true
          },
          {
            'id': 'ravi',
            'name': 'Ravi Shah',
            'email': 'ravi@example.com',
            'role': 'employee',
            'active': false
          },
          {
            'id': 'sara',
            'name': 'Sara Khan',
            'email': 'sara@example.com',
            'role': 'employee',
            'active': true
          },
        ]
      };
    return {
      'month': '2026-11',
      'today': '2026-11-26',
      'date': '2026-11-26',
      'data': [
        {
          'user_id': 'admin',
          'name': 'Asha Patil',
          'email': 'asha@example.com',
          'role': 'admin',
          'work_date': path.endsWith('calendar') ? '2026-11-25' : '2026-11-26',
          'status': 'present',
          'check_in': '2026-11-25T09:00:00Z',
          'check_out': '2026-11-25T17:00:00Z'
        },
        {
          'user_id': path.endsWith('calendar') ? 'admin' : 'ravi',
          'name': 'Ravi Shah',
          'email': 'ravi@example.com',
          'role': 'employee',
          'work_date': '2026-11-26',
          'status': path.endsWith('calendar') ? 'half_day' : 'absent',
          if (path.endsWith('calendar')) 'check_in': '2026-11-26T09:00:00Z',
          if (path.endsWith('calendar')) 'check_out': '2026-11-26T13:00:00Z'
        },
      ]
    };
  }
}
