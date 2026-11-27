import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:attendance_app/app/app_controller.dart';
import 'package:attendance_app/core/api_client.dart';
import 'package:attendance_app/features/leave/leave_screen.dart';

void main() {
  test('leave duration includes both dates across months and DST changes', () {
    expect(
        leaveCalendarDays(DateTime(2026, 11, 26), DateTime(2026, 11, 26)), 1);
    expect(leaveCalendarDays(DateTime(2026, 3, 7), DateTime(2026, 3, 9)), 3);
    expect(leaveCalendarDays(DateTime(2026, 12, 31), DateTime(2027, 1, 2)), 3);
  });

  for (final width in [320.0, 1100.0]) {
    testWidgets(
        'employee validates and retries a request without losing input at $width',
        (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = _LeaveController()..failNextSubmission = true;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: LeaveScreen(controller: controller, admin: false))));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Request leave'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Send request'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter a reason'), findsOneWidget);
      expect(controller.submissions, 0);
      final reason = find.widgetWithText(TextFormField, 'Reason for leave');
      await tester.ensureVisible(reason);
      await tester.pumpAndSettle();
      await tester.enterText(reason, 'Personal appointment');
      await tester.tap(find.widgetWithText(FilledButton, 'Send request'));
      await tester.pumpAndSettle();
      expect(find.text('Connection lost. Please retry.'), findsOneWidget);
      expect(tester.widget<TextFormField>(reason).controller!.text,
          'Personal appointment');
      await tester.tap(find.widgetWithText(FilledButton, 'Send request'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(controller.submissions, 2);
      expect(controller.lastSubmission!['reason'], 'Personal appointment');
      expect(controller.lastSubmission!['startDate'],
          controller.lastSubmission!['endDate']);
      await tester.scrollUntilVisible(find.text('Personal appointment'), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(find.text('Personal appointment'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('admin filters and approves requests at $width',
        (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = _LeaveController();
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: LeaveScreen(controller: controller, admin: true))));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Review pending'));
      await tester.pumpAndSettle();
      final approve = find.widgetWithText(FilledButton, 'Approve');
      await tester.scrollUntilVisible(approve, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(approve);
      await tester.pumpAndSettle();
      expect(controller.decisions, ['approved']);
      await tester.scrollUntilVisible(find.text('No pending requests'), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('No pending requests'), findsOneWidget);
      final approved = find.widgetWithText(ChoiceChip, 'Approved');
      await tester.scrollUntilVisible(approved, -180,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(approved);
      await tester.pumpAndSettle();
      final search = find.widgetWithText(TextField, 'Search requests');
      await tester.ensureVisible(search);
      await tester.pumpAndSettle();
      await tester.enterText(search, 'WELLNESS');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Annual wellness check'), 180,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Annual wellness check'), findsOneWidget);
      expect(find.byKey(const ValueKey('leave-pending-001')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('admin can reject a pending request', (tester) async {
    final controller = _LeaveController();
    await tester.pumpWidget(MaterialApp(
        home:
            Scaffold(body: LeaveScreen(controller: controller, admin: true))));
    await tester.pumpAndSettle();
    final reject = find.widgetWithText(OutlinedButton, 'Reject');
    await tester.scrollUntilVisible(reject, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(reject);
    await tester.pumpAndSettle();
    expect(controller.decisions, ['rejected']);
    expect(controller.requests.first['status'], 'rejected');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _LeaveController extends AppController {
  bool failNextSubmission = false;
  int submissions = 0;
  Map<String, dynamic>? lastSubmission;
  final List<String> decisions = [];
  final requests = <Map<String, dynamic>>[
    for (final entry in [
      ('pending-001', 'pending', 'Family event'),
      ('approved-001', 'approved', 'Annual wellness check'),
      ('rejected-001', 'rejected', 'Personal errands')
    ])
      {
        'id': entry.$1,
        'employee_name': 'Asha Patil',
        'employee_email': 'asha@example.com',
        'start_date': '2026-12-03',
        'end_date': '2026-12-05',
        'days': 3,
        'reason': entry.$3,
        'status': entry.$2,
        'created_at': '2026-11-26T10:00:00Z',
        if (entry.$2 != 'pending') 'reviewed_at': '2026-11-26T11:00:00Z',
        if (entry.$2 != 'pending') 'reviewed_by_name': 'Administrator'
      },
  ];
  _LeaveController() : super(ApiClient());
  @override
  Future<Map<String, dynamic>> call(String path,
      {String method = 'GET',
      Map<String, dynamic>? data,
      Map<String, dynamic>? query}) async {
    if (method == 'POST') {
      submissions++;
      lastSubmission = data;
      if (failNextSubmission) {
        failNextSubmission = false;
        throw const ApiException('Connection lost. Please retry.');
      }
      requests.insert(0, {
        'id': 'new-001',
        'status': 'pending',
        'employee_name': 'Asha Patil',
        'start_date': data!['startDate'],
        'end_date': data['endDate'],
        'reason': data['reason'],
        'days': 1
      });
      return {
        'data': {'id': 'new-001', 'status': 'pending'}
      };
    }
    if (method == 'PATCH') {
      decisions.add(data!['status'] as String);
      requests.firstWhere(
              (request) => path.endsWith(request['id'] as String))['status'] =
          data['status'];
      return {'data': data};
    }
    final search = (query?['search'] as String? ?? '').toLowerCase();
    final filtered = requests
        .where((request) =>
            (query?['status'] == null ||
                request['status'] == query!['status']) &&
            ('${request['employee_name']} ${request['reason']}'
                .toLowerCase()
                .contains(search)))
        .toList();
    return {
      'data': filtered,
      'hasMore': false,
      'page': 1,
      'summary': {
        'total': requests.length,
        for (final status in ['pending', 'approved', 'rejected'])
          status:
              requests.where((request) => request['status'] == status).length,
      }
    };
  }
}
