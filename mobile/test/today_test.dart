import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:attendance_app/app/app_controller.dart';
import 'package:attendance_app/core/api_client.dart';
import 'package:attendance_app/features/auth/user.dart';
import 'package:attendance_app/features/attendance/attendance_record.dart';
import 'package:attendance_app/features/attendance/attendance_status.dart';
import 'package:attendance_app/features/attendance/today_screen.dart';

void main() {
  for (final entry in [
    (14399, AttendanceStatus.absent),
    (14400, AttendanceStatus.halfDay),
    (28799, AttendanceStatus.halfDay),
    (28800, AttendanceStatus.present),
  ]) {
    test('attendance at ${entry.$1} seconds is ${entry.$2.label}', () {
      final start = DateTime.utc(2026, 11, 26, 9);
      final day = TodayAttendance(
          date: start,
          record: AttendanceRecord(
              id: 'shift',
              workDate: '2026-11-26',
              checkIn: start,
              checkOut: start.add(Duration(seconds: entry.$1))));
      expect(day.workedStatus, entry.$2);
      expect(day.worked.inSeconds, entry.$1);
    });
  }

  test('open shift uses server time and organization thresholds', () {
    final day = TodayAttendance(
        date: DateTime(2026, 11, 26),
        serverTime: DateTime.utc(2026, 11, 26, 15),
        fullMinutes: 360,
        halfMinutes: 180,
        record: AttendanceRecord(
            id: 'shift',
            workDate: '2026-11-25',
            checkIn: DateTime.utc(2026, 11, 26, 9)));
    expect(day.worked.inMinutes, 360);
    expect(day.workedStatus, AttendanceStatus.present);
    expect(day.isPreviousShift, isTrue);
  });

  for (final width in [320.0, 1100.0]) {
    testWidgets('punch workflow and full-day result at $width pixels',
        (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = _TodayController();
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: TodayScreen(controller: controller))));
      await tester.pumpAndSettle();
      final punchIn = find.byKey(const ValueKey('punch-in'));
      final punchOut = find.byKey(const ValueKey('punch-out'));
      expect(tester.widget<FilledButton>(punchIn).onPressed, isNotNull);
      expect(tester.widget<FilledButton>(punchOut).onPressed, isNull);
      await tester.ensureVisible(punchIn);
      await tester.pumpAndSettle();
      await tester.tap(punchIn);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(punchIn).onPressed, isNull);
      expect(tester.widget<FilledButton>(punchOut).onPressed, isNotNull);
      expect(find.text('08:00:00'), findsOneWidget);
      await tester.ensureVisible(punchOut);
      await tester.pumpAndSettle();
      await tester.tap(punchOut);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(punchOut).onPressed, isNull);
      expect(find.text('Final attendance: Present'), findsOneWidget);
      expect(controller.punches, [false, true]);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}

class _TodayController extends AppController {
  final List<bool> punches = [];
  bool started = false, ended = false;
  _TodayController() : super(ApiClient()) {
    user = const AppUser(
        id: 'employee',
        name: 'Asha Patil',
        email: 'asha@example.com',
        role: 'employee');
  }
  @override
  Future<void> markAttendance(bool checkout) async {
    punches.add(checkout);
    started = true;
    ended = checkout;
  }

  @override
  Future<Map<String, dynamic>> call(String path,
          {String method = 'GET',
          Map<String, dynamic>? data,
          Map<String, dynamic>? query}) async =>
      {
        'today': '2026-11-26',
        'timezone': 'Asia/Kolkata',
        'serverTime': '2026-11-26T17:00:00Z',
        'policy': {'fullDayMinutes': 480, 'halfDayMinutes': 240},
        'status': ended
            ? 'present'
            : started
                ? 'checked_in'
                : 'pending',
        'data': started
            ? {
                'id': 'shift',
                'work_date': '2026-11-26',
                'check_in': '2026-11-26T09:00:00Z',
                'check_out': ended ? '2026-11-26T17:00:00Z' : null
              }
            : null,
      };
}
