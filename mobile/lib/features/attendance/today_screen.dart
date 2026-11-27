import 'dart:async';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../app/app_controller.dart';
import '../../shared/widgets.dart';
import 'attendance_record.dart';
import 'attendance_status.dart';

const _green = Color(0xFF1D6048);
const _ink = Color(0xFF183C31);
const _muted = Color(0xFF68786F);

class TodayScreen extends StatefulWidget {
  final AppController controller;
  const TodayScreen({super.key, required this.controller});
  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> with WidgetsBindingObserver {
  late Future<TodayAttendance> _future;
  late final Timer _timer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reload();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        if (timer.tick % 60 == 0 && !_busy) _reload();
      });
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) setState(_reload);
  }

  void _reload() {
    _future = widget.controller.today();
  }

  Future<void> _refresh() async {
    setState(_reload);
    try {
      await _future;
    } catch (_) {/* The page displays the error. */}
  }

  Future<void> _mark(bool checkout) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.controller.markAttendance(checkout);
      if (!mounted) return;
      setState(_reload);
      await _future;
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(checkout
                ? 'Punch-out recorded. Your attendance is updated.'
                : 'Punch-in recorded. Have a productive day!')));
    } catch (error) {
      if (mounted) {
        showFailure(context, error);
        setState(_reload);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<TodayAttendance>(
        future: _future,
        builder: (context, snapshot) {
          if (!snapshot.hasData &&
              snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) return ErrorPanel(retry: _refresh);
          final day = snapshot.requireData;
          final record = day.record;
          final status = day.isPreviousShift
              ? AttendanceStatus.missingCheckout
              : day.status ??
                  (day.isOpen
                      ? AttendanceStatus.checkedIn
                      : record != null
                          ? day.workedStatus
                          : AttendanceStatus.pending);
          final refreshing = snapshot.connectionState != ConnectionState.done;
          return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  Row(children: [
                    const Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text('YOUR WORKDAY',
                              style: TextStyle(
                                  color: _muted,
                                  fontSize: 11,
                                  letterSpacing: 1.8,
                                  fontWeight: FontWeight.w700)),
                          SizedBox(height: 5),
                          Text('Today’s attendance',
                              style: TextStyle(
                                  color: _ink,
                                  fontSize: 27,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.7)),
                        ])),
                    IconButton(
                        tooltip: 'Refresh attendance',
                        onPressed: _busy || refreshing ? null : _refresh,
                        icon: const Icon(Icons.refresh, color: _green)),
                  ]),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: const LinearGradient(
                            colors: [Color(0xFF163E32), Color(0xFF2A6A51)])),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Hello, ${widget.controller.user!.name}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 7),
                          Text(DateFormat('EEEE, d MMMM yyyy').format(day.date),
                              style: const TextStyle(
                                  color: Color(0xFFD7EBDD), height: 1.5)),
                          const SizedBox(height: 16),
                          StatusChip(status),
                        ]),
                  ),
                  if (refreshing) const LinearProgressIndicator(minHeight: 2),
                  if (day.isPreviousShift)
                    Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: _notice(
                            Icons.warning_amber,
                            'Open shift from ${record!.workDate}',
                            'Punch out of your previous shift before starting today’s attendance.',
                            const Color(0xFF935018))),
                  const SizedBox(height: 18),
                  LayoutBuilder(builder: (context, constraints) {
                    final work = _workCard(day);
                    final summary = Column(children: [
                      _punches(day),
                      const SizedBox(height: 16),
                      _result(day, status)
                    ]);
                    if (constraints.maxWidth < 760)
                      return Column(children: [
                        work,
                        const SizedBox(height: 16),
                        summary
                      ]);
                    return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: work),
                          const SizedBox(width: 18),
                          Expanded(flex: 5, child: summary),
                        ]);
                  }),
                  const SizedBox(height: 18),
                  _rules(day),
                  const SizedBox(height: 18),
                  Text(
                      'Attendance date: ${day.timezone}. Punch times are shown in your device timezone.',
                      style: const TextStyle(
                          color: _muted, fontSize: 12, height: 1.5)),
                ],
              ));
        },
      );

  Widget _workCard(TodayAttendance day) {
    final worked = day.worked;
    final remaining = Duration(
        seconds: (day.fullMinutes * 60 - worked.inSeconds)
            .clamp(0, day.fullMinutes * 60)
            .toInt());
    final progress =
        (worked.inSeconds / (day.fullMinutes * 60)).clamp(0.0, 1.0).toDouble();
    final complete = day.record?.checkOut != null;
    return _Panel(
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: const Color(0xFFECF5EF),
                borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.timer_outlined, color: _green)),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              day.isOpen
                  ? 'You’re on the clock'
                  : complete
                      ? 'Workday completed'
                      : 'Ready for your workday?',
              style: const TextStyle(
                  color: _ink, fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 3),
          Text(
              day.isOpen
                  ? 'Working time updates live'
                  : complete
                      ? 'Your punch-out has been recorded'
                      : 'Punch in when you start work',
              style: const TextStyle(color: _muted, fontSize: 12, height: 1.4)),
        ])),
      ]),
      const SizedBox(height: 28),
      const Text('TOTAL WORKING TIME',
          textAlign: TextAlign.center,
          style: TextStyle(
              color: _muted,
              fontSize: 10,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(_clock(worked),
              style: const TextStyle(
                  color: _ink,
                  fontSize: 47,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  fontFeatures: [FontFeature.tabularFigures()]))),
      const SizedBox(height: 7),
      Text('Daily target · ${_hours(day.fullMinutes)}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, fontSize: 13)),
      const SizedBox(height: 24),
      ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              color: _green,
              backgroundColor: const Color(0xFFECF0ED))),
      const SizedBox(height: 9),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const Text('0h', style: TextStyle(color: _muted, fontSize: 11)),
        Text('${_hours(day.halfMinutes)} · Half Day',
            style: const TextStyle(color: _muted, fontSize: 11)),
        Text(_hours(day.fullMinutes),
            style: const TextStyle(color: _muted, fontSize: 11)),
      ]),
      const SizedBox(height: 18),
      Text(
          progress >= 1
              ? 'Full-day working hours completed'
              : complete
                  ? '${_duration(worked)} worked this shift'
                  : '${_duration(remaining)} to reach a full day',
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: _green, fontSize: 13, fontWeight: FontWeight.w600)),
      const SizedBox(height: 24),
      Row(children: [
        Expanded(
            child: FilledButton.icon(
                key: const ValueKey('punch-in'),
                style: FilledButton.styleFrom(
                    backgroundColor: _green,
                    minimumSize: const Size(0, 52),
                    padding: const EdgeInsets.symmetric(horizontal: 8)),
                onPressed:
                    _busy || day.record != null ? null : () => _mark(false),
                icon: const Icon(Icons.login, size: 18),
                label: const Text('Punch in'))),
        const SizedBox(width: 10),
        Expanded(
            child: FilledButton.icon(
                key: const ValueKey('punch-out'),
                style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFA64737),
                    minimumSize: const Size(0, 52),
                    padding: const EdgeInsets.symmetric(horizontal: 8)),
                onPressed: _busy || !day.isOpen ? null : () => _mark(true),
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Punch out'))),
      ]),
      if (_busy)
        const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(minHeight: 2)),
      const SizedBox(height: 14),
      Text(
          complete
              ? 'Your attendance for this shift is saved.'
              : 'One punch-in and punch-out per attendance day.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, fontSize: 11, height: 1.5)),
    ]));
  }

  Widget _punches(TodayAttendance day) => _Panel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Shift details',
            style: TextStyle(
                color: _ink, fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),
        _detail(Icons.login, 'Punch-in time',
            day.record?.inTime ?? 'Not punched in', _green),
        const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: Color(0xFFE5ECE7))),
        _detail(
            Icons.logout,
            'Punch-out time',
            day.record == null
                ? 'Not punched out'
                : day.isOpen
                    ? 'Shift in progress'
                    : day.record!.outTime,
            const Color(0xFFA64737)),
        const SizedBox(height: 18),
        Text(
            'Shift date · ${day.record?.workDate ?? DateFormat('yyyy-MM-dd').format(day.date)}',
            style: const TextStyle(color: _muted, fontSize: 12)),
      ]));

  Widget _detail(IconData icon, String label, String value, Color color) =>
      Row(children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
          const SizedBox(height: 5),
          Text(value,
              style: const TextStyle(
                  color: _ink, fontSize: 17, fontWeight: FontWeight.w700)),
        ])),
      ]);

  Widget _result(TodayAttendance day, AttendanceStatus status) {
    final projected = day.workedStatus;
    final text = day.isPreviousShift
        ? 'Previous shift needs punch-out'
        : day.isOpen
            ? 'If you punch out now: ${projected.label}'
            : day.record != null
                ? 'Final attendance: ${status.label}'
                : 'Today’s status: ${status.label}';
    final description = day.isPreviousShift
        ? 'Close the open shift to continue with today.'
        : day.isOpen
            ? 'Based on ${_duration(day.worked)} worked. Your final status is recorded after punch-out.'
            : day.record != null
                ? '${_duration(day.worked)} recorded. Calendar and reports use the same attendance result.'
                : status == AttendanceStatus.pending
                    ? 'Your workday has not started. Punch in to begin tracking your hours.'
                    : 'Your calendar reflects the recorded attendance status for today.';
    final color = day.isOpen ? projected.color : status.color;
    return _Panel(
        child: _notice(day.isOpen ? projected.icon : status.icon, text,
            description, color));
  }

  Widget _notice(IconData icon, String title, String body, Color color) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title,
                    style: TextStyle(
                        color: color,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.4)),
                const SizedBox(height: 6),
                Text(body,
                    style: const TextStyle(
                        color: _muted, fontSize: 12, height: 1.6)),
              ])),
        ],
      );

  Widget _rules(TodayAttendance day) => _Panel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('How your attendance is calculated',
            style: TextStyle(
                color: _ink, fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text('Working hours determine your result after punch-out.',
            style: TextStyle(color: _muted, fontSize: 12, height: 1.5)),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (context, constraints) {
          final rules = [
            (AttendanceStatus.present, '${_hours(day.fullMinutes)} or more'),
            (
              AttendanceStatus.halfDay,
              '${_hours(day.halfMinutes)} to under ${_hours(day.fullMinutes)}'
            ),
            (AttendanceStatus.absent, 'Under ${_hours(day.halfMinutes)}'),
          ];
          return Wrap(spacing: 10, runSpacing: 10, children: [
            for (final rule in rules)
              SizedBox(
                  width: constraints.maxWidth >= 600
                      ? (constraints.maxWidth - 20) / 3
                      : constraints.maxWidth,
                  child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                          color: rule.$1.background,
                          borderRadius: BorderRadius.circular(12)),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Icon(rule.$1.icon,
                                  size: 18, color: rule.$1.color),
                              const SizedBox(width: 7),
                              Text(rule.$1.label,
                                  style: TextStyle(
                                      color: rule.$1.color,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13))
                            ]),
                            const SizedBox(height: 7),
                            Text(rule.$2,
                                style: const TextStyle(
                                    color: _muted, fontSize: 12)),
                          ]))),
          ]);
        }),
        const SizedBox(height: 14),
        const Text(
            'A working day without a punch-in becomes Absent after the day ends. Leave, days off and administrator corrections follow your calendar.',
            style: TextStyle(color: _muted, fontSize: 11, height: 1.6)),
      ]));

  String _clock(Duration duration) =>
      '${duration.inHours.toString().padLeft(2, '0')}:'
      '${(duration.inMinutes % 60).toString().padLeft(2, '0')}:'
      '${(duration.inSeconds % 60).toString().padLeft(2, '0')}';
  String _duration(Duration duration) =>
      '${duration.inHours}h ${duration.inMinutes % 60}m';
  String _hours(int minutes) => minutes % 60 == 0
      ? '${minutes ~/ 60}h'
      : '${minutes ~/ 60}h ${minutes % 60}m';
}

class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});
  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2EAE4)),
          boxShadow: const [
            BoxShadow(
                color: Color(0x040E3021), blurRadius: 16, offset: Offset(0, 4))
          ]),
      child: child);
}
