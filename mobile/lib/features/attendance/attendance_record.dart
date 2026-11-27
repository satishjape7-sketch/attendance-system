import 'package:intl/intl.dart';
import 'attendance_status.dart';

class TodayAttendance {
  final AttendanceRecord? record;
  final DateTime date, serverTime;
  final AttendanceStatus? status;
  final int fullMinutes, halfMinutes;
  final String timezone;
  final Stopwatch _elapsed = Stopwatch()..start();

  TodayAttendance(
      {required this.date,
      this.record,
      this.status,
      this.fullMinutes = 480,
      this.halfMinutes = 240,
      this.timezone = 'Asia/Kolkata',
      DateTime? serverTime})
      : serverTime = serverTime ?? DateTime.now();

  DateTime get now => serverTime.add(_elapsed.elapsed);
  bool get isOpen => record != null && record!.checkOut == null;
  bool get isPreviousShift =>
      isOpen && record!.workDate != DateFormat('yyyy-MM-dd').format(date);
  Duration get worked {
    if (record == null) return Duration.zero;
    final duration = (record!.checkOut ?? now).difference(record!.checkIn);
    return duration.isNegative ? Duration.zero : duration;
  }

  AttendanceStatus get workedStatus => worked.inSeconds >= fullMinutes * 60
      ? AttendanceStatus.present
      : worked.inSeconds >= halfMinutes * 60
          ? AttendanceStatus.halfDay
          : AttendanceStatus.absent;
}

class AttendanceRecord {
  final String id, workDate;
  final String? name;
  final DateTime checkIn;
  final DateTime? checkOut;
  const AttendanceRecord(
      {required this.id,
      required this.workDate,
      required this.checkIn,
      this.checkOut,
      this.name});
  factory AttendanceRecord.fromJson(Map<String, dynamic> json) =>
      AttendanceRecord(
          id: json['id'] as String,
          workDate: (json['work_date'] as String).substring(0, 10),
          name: json['name'] as String?,
          checkIn: DateTime.parse(json['check_in'] as String),
          checkOut: json['check_out'] == null
              ? null
              : DateTime.parse(json['check_out'] as String));
  String get inTime => DateFormat('h:mm a').format(checkIn.toLocal());
  String get outTime => checkOut == null
      ? 'In progress'
      : DateFormat('h:mm a').format(checkOut!.toLocal());
  String get duration {
    if (checkOut == null) return 'Open shift';
    final minutes = checkOut!.difference(checkIn).inMinutes;
    return '${minutes ~/ 60}h ${minutes % 60}m';
  }
}
