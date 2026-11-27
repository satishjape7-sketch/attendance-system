import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../app/app_controller.dart';
import '../../core/api_client.dart';
import '../../shared/widgets.dart';
import '../../shared/workspace_widgets.dart';
import 'attendance_status.dart';

final _dateFormat = DateFormat('yyyy-MM-dd');
final _monthFormat = DateFormat('yyyy-MM');
const _ink = Color(0xFF153C32);

class AttendanceDashboard extends StatefulWidget {
  final AppController controller;
  final bool team;
  final AttendanceDay? person;
  const AttendanceDashboard({
    super.key,
    required this.controller,
    this.team = false,
    this.person,
  });

  @override
  State<AttendanceDashboard> createState() => _AttendanceDashboardState();
}

class _AttendanceDashboardState extends State<AttendanceDashboard> {
  late Future<Map<String, dynamic>> _request;
  DateTime? _period, _selectedDay;
  String _search = '';
  AttendanceStatus? _filter;

  @override
  void initState() {
    super.initState();
    _period = widget.person?.date;
    _selectedDay = _period;
    _load();
  }

  void _load() {
    final period = _period;
    _request = widget.controller.call(
      widget.team ? '/attendance/team-day' : '/attendance/calendar',
      query: {
        if (widget.team && period != null) 'date': _dateFormat.format(period),
        if (!widget.team && period != null)
          'month': _monthFormat.format(period),
        if (widget.person != null) 'userId': widget.person!.userId,
      },
    );
  }

  void _changePeriod(DateTime? value) => setState(() {
        _period = value;
        _selectedDay = null;
        _load();
      });

  Future<void> _pickDay(DateTime day, DateTime today) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: day,
      currentDate: today,
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (picked != null && mounted) _changePeriod(picked);
  }

  Future<void> _openPerson(AttendanceDay person) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Employee attendance')),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: AttendanceDashboard(
              controller: widget.controller, person: person),
        ))),
      ),
    ));
    if (mounted) setState(_load);
  }

  Future<void> _correct(AttendanceDay day) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _CorrectionDialog(controller: widget.controller, day: day),
    );
    if (changed == true && mounted) setState(_load);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _request,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorPanel(retry: () => setState(_load));
          }
          final response = snapshot.requireData;
          final today = DateTime.parse(response['today'] as String);
          final period = widget.team
              ? DateTime.parse(response['date'] as String)
              : DateTime.parse('${response['month']}-01');
          final days = (response['data'] as List)
              .map((item) => AttendanceDay.fromJson(
                  Map<String, dynamic>.from(item as Map)))
              .toList();
          final loading = snapshot.connectionState != ConnectionState.done;
          return RefreshIndicator(
            onRefresh: () async {
              setState(_load);
              try {
                await _request;
              } catch (_) {/* FutureBuilder displays the error. */}
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.all(20),
                  sliver: SliverList(
                      delegate: SliverChildListDelegate([
                    _hero(period, today, loading),
                    if (loading) const LinearProgressIndicator(),
                    const SizedBox(height: 14),
                    _summary(days),
                    const SizedBox(height: 18),
                    if (widget.team) ...[
                      _distribution(days),
                      const SizedBox(height: 18)
                    ],
                    if (widget.team)
                      ..._teamContent(days)
                    else
                      ..._calendar(period, today, days),
                  ])),
                ),
              ],
            ),
          );
        },
      );

  Widget _hero(DateTime period, DateTime today, bool loading) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        WorkspaceHeading(
            eyebrow: widget.team
                ? 'Administration / Reports'
                : 'Attendance / Calendar',
            title: widget.team
                ? 'Team attendance'
                : widget.person?.name ?? 'My attendance',
            subtitle: widget.team
                ? 'A clear view of your team’s workday. Review punches, hours and exceptions.'
                : 'Your month at a glance. Select any recorded day to see the full details.',
            action: IconButton(
                tooltip: 'Refresh attendance',
                onPressed: loading ? null : () => setState(_load),
                icon: const Icon(Icons.refresh, color: _ink))),
        const SizedBox(height: 22),
        Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                gradient:
                    const LinearGradient(colors: [_ink, Color(0xFF2D6B53)]),
                borderRadius: BorderRadius.circular(20)),
            child: LayoutBuilder(builder: (context, constraints) {
              final identity = Row(children: [
                Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                        color: Colors.white.withAlpha(22),
                        borderRadius: BorderRadius.circular(13)),
                    child: Icon(
                        widget.team
                            ? Icons.analytics_outlined
                            : Icons.calendar_month_outlined,
                        color: const Color(0xFFCDE8D6),
                        size: 25)),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(
                          widget.team
                              ? 'DAILY ATTENDANCE REPORT'
                              : 'MONTHLY ATTENDANCE',
                          style: const TextStyle(
                              color: Color(0xFFB4D6C2),
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.3)),
                      const SizedBox(height: 7),
                      Text(
                          widget.team
                              ? DateFormat('EEE, d MMM yyyy').format(period)
                              : DateFormat.yMMMM().format(period),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w700)),
                    ])),
              ]);
              final controls = Wrap(spacing: 8, runSpacing: 8, children: [
                if (widget.team)
                  FilledButton.tonalIcon(
                      onPressed: loading ? null : () => _pickDay(period, today),
                      icon: const Icon(Icons.date_range_outlined, size: 18),
                      label: const Text('Choose date')),
                if (widget.team && period != today)
                  TextButton(
                      onPressed: loading ? null : () => _changePeriod(null),
                      style:
                          TextButton.styleFrom(foregroundColor: Colors.white),
                      child: const Text('Today')),
                if (!widget.team)
                  const Text('Every workday, accounted for.',
                      style: TextStyle(color: Color(0xFFD0E5D8), fontSize: 12)),
              ]);
              if (constraints.maxWidth < 650)
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [identity, const SizedBox(height: 16), controls]);
              return Row(children: [
                Expanded(child: identity),
                const SizedBox(width: 18),
                controls
              ]);
            })),
        const SizedBox(height: 6),
      ]);

  Widget _summary(List<AttendanceDay> days) {
    final counts = <AttendanceStatus, int>{};
    var minutes = 0;
    for (final day in days) {
      counts.update(day.status, (count) => count + 1, ifAbsent: () => 1);
      if (day.checkIn != null && day.checkOut != null)
        minutes += day.checkOut!.difference(day.checkIn!).inMinutes;
    }
    final metrics =
        <({String label, String value, IconData icon, Color color})>[
      if (widget.team)
        (
          label: 'All users',
          value: '${days.length}',
          icon: Icons.people_outline,
          color: _ink
        ),
      for (final status in [
        AttendanceStatus.present,
        AttendanceStatus.halfDay,
        AttendanceStatus.absent,
        if (widget.team) AttendanceStatus.checkedIn,
        if (widget.team) AttendanceStatus.pending
      ])
        (
          label: status.label,
          value: '${counts[status] ?? 0}',
          icon: status.icon,
          color: status.color
        ),
      if (!widget.team)
        (
          label: 'Worked hours',
          value: '${minutes ~/ 60}h ${minutes % 60}m',
          icon: Icons.schedule,
          color: const Color(0xFF365D96)
        ),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth >= 900
          ? metrics.length
          : constraints.maxWidth >= 540
              ? 3
              : 2;
      final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
      return Wrap(spacing: 12, runSpacing: 12, children: [
        for (final metric in metrics)
          SizedBox(
              width: width,
              child: WorkspaceMetric(
                  label: metric.label,
                  value: metric.value,
                  icon: metric.icon,
                  color: metric.color)),
      ]);
    });
  }

  Widget _distribution(List<AttendanceDay> days) {
    final counts = <AttendanceStatus, int>{};
    for (final day in days) {
      counts.update(day.status, (value) => value + 1, ifAbsent: () => 1);
    }
    return _Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Attendance overview',
          style: TextStyle(
              color: _ink, fontWeight: FontWeight.w700, fontSize: 15)),
      const SizedBox(height: 5),
      const Text('Status distribution for the selected day',
          style: TextStyle(color: workspaceMuted, fontSize: 12)),
      const SizedBox(height: 18),
      if (days.isEmpty)
        const Text('No attendance data for this date.',
            style: TextStyle(color: workspaceMuted))
      else ...[
        ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
                height: 12,
                child: Row(children: [
                  for (final entry in counts.entries)
                    Expanded(
                        flex: entry.value,
                        child: ColoredBox(
                            color: entry.key.color,
                            child: const SizedBox.expand())),
                ]))),
        const SizedBox(height: 14),
        Wrap(spacing: 18, runSpacing: 10, children: [
          for (final entry in counts.entries)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                      color: entry.key.color, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text('${entry.key.label}  ${entry.value}',
                  style: const TextStyle(color: workspaceMuted, fontSize: 11)),
            ]),
        ]),
      ],
    ]));
  }

  List<Widget> _teamContent(List<AttendanceDay> days) {
    final query = _search.trim().toLowerCase();
    final filtered = days
        .where((day) =>
            (_filter == null || day.status == _filter) &&
            (day.name.toLowerCase().contains(query) ||
                day.email.toLowerCase().contains(query)))
        .toList();
    return [
      _Panel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(
              child: Text('Daily roster',
                  style: TextStyle(
                      color: _ink, fontSize: 18, fontWeight: FontWeight.w700))),
          WorkspaceTag('${filtered.length} of ${days.length} users'),
        ]),
        const SizedBox(height: 6),
        const Text(
            'Review each employee’s attendance and open their monthly calendar.',
            style: TextStyle(color: workspaceMuted, fontSize: 12, height: 1.5)),
        const SizedBox(height: 20),
        LayoutBuilder(builder: (context, constraints) {
          final search = TextField(
              onChanged: (value) => setState(() => _search = value),
              decoration: const InputDecoration(
                  labelText: 'Search name or email',
                  prefixIcon: Icon(Icons.search, size: 20)));
          final status = DropdownButtonFormField<String>(
              initialValue: _filter?.code ?? '',
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Attendance status'),
              items: [
                const DropdownMenuItem(value: '', child: Text('All statuses')),
                for (final status in AttendanceStatus.values)
                  DropdownMenuItem(
                      value: status.code, child: Text(status.label))
              ],
              onChanged: (value) => setState(() => _filter =
                  value == null || value.isEmpty
                      ? null
                      : AttendanceStatus.parse(value)));
          if (constraints.maxWidth < 560)
            return Column(
                children: [search, const SizedBox(height: 14), status]);
          return Row(children: [
            Expanded(flex: 2, child: search),
            const SizedBox(width: 16),
            Expanded(child: status)
          ]);
        }),
      ])),
      const SizedBox(height: 16),
      if (filtered.isEmpty)
        const _Panel(
            child: WorkspaceEmpty(
                icon: Icons.manage_search,
                title: 'No matching attendance',
                message: 'Try a different name, status or report date.')),
      if (filtered.isNotEmpty)
        LayoutBuilder(builder: (context, constraints) {
          final wide = constraints.maxWidth >= 820;
          if (!wide)
            return Column(children: [
              for (final day in filtered)
                Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _Panel(child: _rosterRow(day, false))),
            ]);
          return _Panel(
              child: Column(children: [
            Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                decoration: BoxDecoration(
                    color: const Color(0xFFF4F7F4),
                    borderRadius: BorderRadius.circular(10)),
                child: const Row(children: [
                  Expanded(
                      flex: 4, child: Text('EMPLOYEE', style: _tableLabel)),
                  Expanded(flex: 3, child: Text('STATUS', style: _tableLabel)),
                  Expanded(
                      flex: 2, child: Text('PUNCH IN', style: _tableLabel)),
                  Expanded(
                      flex: 2, child: Text('PUNCH OUT', style: _tableLabel)),
                  Expanded(flex: 2, child: Text('HOURS', style: _tableLabel)),
                  SizedBox(width: 38),
                ])),
            for (var i = 0; i < filtered.length; i++) ...[
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
                  child: _rosterRow(filtered[i], true)),
              if (i < filtered.length - 1) const Divider(height: 1),
            ],
          ]));
        }),
      const SizedBox(height: 10),
      const Text(
          'Punch times use your device timezone. Attendance dates follow your organization’s timezone.',
          style: TextStyle(color: workspaceMuted, fontSize: 11, height: 1.6)),
    ];
  }

  static const _tableLabel = TextStyle(
      color: workspaceMuted,
      fontSize: 9,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.7);

  Widget _rosterRow(AttendanceDay day, bool wide) {
    final identity = Row(children: [
      CircleAvatar(
          radius: 20,
          backgroundColor: const Color(0xFFE8F0E9),
          foregroundColor: _ink,
          child: Text(nameInitials(day.name),
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
      const SizedBox(width: 11),
      Expanded(
          child: InkWell(
              onTap: () => _openPerson(day),
              borderRadius: BorderRadius.circular(8),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(day.name,
                        style: const TextStyle(
                            color: _ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(day.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: workspaceMuted, fontSize: 11)),
                  ]))),
    ]);
    final actions = PopupMenuButton<String>(
        tooltip: 'Attendance actions for ${day.name}',
        onSelected: (action) =>
            action == 'calendar' ? _openPerson(day) : _correct(day),
        itemBuilder: (_) => const [
              PopupMenuItem(
                  value: 'calendar', child: Text('View monthly calendar')),
              PopupMenuItem(value: 'correct', child: Text('Correct status')),
            ]);
    if (wide)
      return Row(children: [
        Expanded(
            flex: 4,
            child: Padding(
                padding: const EdgeInsets.only(right: 12), child: identity)),
        Expanded(
            flex: 3,
            child: Align(
                alignment: Alignment.centerLeft,
                child: StatusChip(day.status))),
        Expanded(
            flex: 2,
            child: Text(day.inTime,
                style: const TextStyle(color: _ink, fontSize: 12))),
        Expanded(
            flex: 2,
            child: Text(day.outTime,
                style: const TextStyle(color: _ink, fontSize: 12))),
        Expanded(
            flex: 2,
            child: Text(day.duration,
                style: const TextStyle(
                    color: _ink, fontSize: 12, fontWeight: FontWeight.w700))),
        SizedBox(width: 38, child: actions),
      ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: identity), actions]),
      const SizedBox(height: 16),
      StatusChip(day.status),
      const SizedBox(height: 16),
      Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: const Color(0xFFF6F8F5),
              borderRadius: BorderRadius.circular(12)),
          child: _Times(day)),
    ]);
  }

  List<Widget> _calendar(
      DateTime month, DateTime today, List<AttendanceDay> days) {
    final byDay = {for (final day in days) day.date.day: day};
    final selected = _selectedDay != null &&
            _selectedDay!.year == month.year &&
            _selectedDay!.month == month.month
        ? byDay[_selectedDay!.day]
        : month.year == today.year &&
                month.month == today.month &&
                byDay[today.day] != null
            ? byDay[today.day]
            : days.isNotEmpty
                ? days.last
                : null;
    final firstColumn = month.weekday - 1;
    final lastDay = DateTime(month.year, month.month + 1, 0).day;
    final weeks = (firstColumn + lastDay + 6) ~/ 7;
    final grid = _Panel(
        child: Column(children: [
      Row(children: [
        IconButton(
            tooltip: 'Previous month',
            onPressed: month.year == 1 && month.month == 1
                ? null
                : () => _changePeriod(DateTime(month.year, month.month - 1)),
            icon: const Icon(Icons.chevron_left)),
        Expanded(
            child: Text(DateFormat.yMMMM().format(month),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: _ink, fontSize: 18, fontWeight: FontWeight.w700))),
        IconButton(
            tooltip: 'Next month',
            onPressed: DateTime(month.year, month.month + 1).isAfter(today)
                ? null
                : () => _changePeriod(DateTime(month.year, month.month + 1)),
            icon: const Icon(Icons.chevron_right)),
      ]),
      const SizedBox(height: 6),
      TextButton.icon(
          onPressed: () => _changePeriod(null),
          icon: const Icon(Icons.today, size: 16),
          label: const Text('Current month')),
      const SizedBox(height: 18),
      Row(children: [
        for (final weekday in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'])
          Expanded(
              child: Center(
                  child: Text(weekday,
                      style: TextStyle(
                          color: workspaceMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700)))),
      ]),
      const SizedBox(height: 10),
      for (var week = 0; week < weeks; week++)
        Row(children: [
          for (var column = 0; column < 7; column++)
            Expanded(
                child: _calendarCell(week * 7 + column - firstColumn + 1,
                    lastDay, byDay, selected, month, today)),
        ]),
      const SizedBox(height: 16),
      const Row(children: [
        Icon(Icons.touch_app_outlined, size: 15, color: workspaceMuted),
        SizedBox(width: 7),
        Expanded(
            child: Text('Select a colored date to view its attendance.',
                style: TextStyle(color: workspaceMuted, fontSize: 11)))
      ]),
    ]));
    final detail = Column(children: [
      _Panel(
          child: selected == null
              ? const WorkspaceEmpty(
                  icon: Icons.event_note_outlined,
                  title: 'No attendance to display',
                  message:
                      'Recorded attendance days will appear in your calendar.')
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('DAY DETAILS',
                      style: TextStyle(
                          color: workspaceMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.3)),
                  const SizedBox(height: 16),
                  Row(children: [
                    Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 10, horizontal: 15),
                        decoration: BoxDecoration(
                            color: selected.status.background,
                            borderRadius: BorderRadius.circular(13)),
                        child: Text(DateFormat('dd').format(selected.date),
                            style: TextStyle(
                                color: selected.status.color,
                                fontSize: 28,
                                fontWeight: FontWeight.w800))),
                    const SizedBox(width: 13),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(DateFormat('EEEE').format(selected.date),
                              style: const TextStyle(
                                  color: _ink,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(DateFormat('d MMMM yyyy').format(selected.date),
                              style: const TextStyle(
                                  color: workspaceMuted, fontSize: 12)),
                        ])),
                  ]),
                  const SizedBox(height: 18),
                  StatusChip(selected.status),
                  const SizedBox(height: 20),
                  const Divider(height: 1),
                  const SizedBox(height: 20),
                  _dayDetail(Icons.login, 'Punch in', selected.inTime),
                  const SizedBox(height: 18),
                  _dayDetail(Icons.logout, 'Punch out', selected.outTime),
                  const SizedBox(height: 18),
                  _dayDetail(Icons.schedule, 'Working time', selected.duration),
                  if (selected.checkIn == null) ...[
                    const SizedBox(height: 18),
                    const Text('No punches recorded for this date.',
                        style: TextStyle(color: workspaceMuted, fontSize: 12))
                  ],
                  if (selected.correctionReason != null &&
                      widget.controller.user?.isAdmin == true) ...[
                    const SizedBox(height: 18),
                    Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: const Color(0xFFF6F8F5),
                            borderRadius: BorderRadius.circular(10)),
                        child: Text(
                            'Correction reason · ${selected.correctionReason}',
                            style: const TextStyle(
                                color: workspaceMuted,
                                fontSize: 12,
                                height: 1.5))),
                  ],
                  if (widget.person != null) ...[
                    const SizedBox(height: 18),
                    SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                            onPressed: () => _correct(selected),
                            icon: const Icon(Icons.edit_outlined, size: 17),
                            label: const Text('Correct status')))
                  ],
                ])),
      const SizedBox(height: 16),
      _Panel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Calendar key',
            style: TextStyle(
                color: _ink, fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 14),
        Wrap(spacing: 7, runSpacing: 8, children: [
          for (final status in AttendanceStatus.values)
            if ([
                  AttendanceStatus.present,
                  AttendanceStatus.halfDay,
                  AttendanceStatus.absent
                ].contains(status) ||
                days.any((day) => day.status == status))
              StatusChip(status),
        ]),
        const SizedBox(height: 14),
        const Text(
            'Outlined date marks today. Pale dates have no recorded attendance.',
            style: TextStyle(color: workspaceMuted, fontSize: 11, height: 1.6)),
      ])),
    ]);
    return [
      LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth < 900)
          return Column(children: [grid, const SizedBox(height: 16), detail]);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 7, child: grid),
          const SizedBox(width: 18),
          Expanded(flex: 4, child: detail),
        ]);
      }),
      const SizedBox(height: 16),
      const Text(
          'Worked hours include completed punches. Your calendar also reflects approved status corrections.',
          style: TextStyle(color: workspaceMuted, fontSize: 11, height: 1.6)),
    ];
  }

  Widget _dayDetail(IconData icon, String label, String value) =>
      Row(key: ValueKey('calendar-$label'), children: [
        Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
                color: const Color(0xFFF3F7F3),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: workspaceMuted)),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: const TextStyle(color: workspaceMuted, fontSize: 11)),
          const SizedBox(height: 4),
          Text(value,
              style: const TextStyle(
                  color: _ink, fontSize: 15, fontWeight: FontWeight.w700)),
        ])),
      ]);

  Widget _calendarCell(int number, int last, Map<int, AttendanceDay> byDay,
      AttendanceDay? selected, DateTime month, DateTime today) {
    return LayoutBuilder(builder: (context, constraints) {
      final roomy = constraints.maxWidth >= 65;
      final height = roomy ? 77.0 : 47.0;
      if (number < 1 || number > last) return SizedBox(height: height + 6);
      final day = byDay[number];
      final status = day?.status;
      final active = day != null && day == selected;
      final isToday = month.year == today.year &&
          month.month == today.month &&
          number == today.day;
      final color = status?.color ?? const Color(0xFFA4AEA7);
      return Padding(
        padding: const EdgeInsets.all(3),
        child: Semantics(
            selected: active,
            button: day != null,
            child: Tooltip(
              message: status == null
                  ? '$number · No attendance'
                  : '$number · ${status.label}',
              child: Material(
                  color: active
                      ? color
                      : status?.background ?? const Color(0xFFF7F9F6),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                      side: BorderSide(
                          color: isToday
                              ? _ink
                              : active
                                  ? color
                                  : Colors.transparent,
                          width: isToday ? 2 : 1)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: day == null
                        ? null
                        : () => setState(() => _selectedDay = day.date),
                    child: SizedBox(
                        height: height,
                        child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('$number',
                                  style: TextStyle(
                                      color: active ? Colors.white : color,
                                      fontSize: roomy ? 17 : 13,
                                      fontWeight: FontWeight.w700)),
                              if (status != null) ...[
                                const SizedBox(height: 4),
                                if (roomy)
                                  Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 2),
                                      child: Text(status.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              color:
                                                  active ? Colors.white : color,
                                              fontSize: 8,
                                              fontWeight: FontWeight.w600)))
                                else
                                  Icon(status.icon,
                                      size: 11,
                                      color: active ? Colors.white : color)
                              ],
                            ])),
                  )),
            )),
      );
    });
  }
}

class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) => WorkspaceCard(child: child);
}

class _Times extends StatelessWidget {
  final AttendanceDay day;
  const _Times(this.day);

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 24, runSpacing: 8, children: [
        _item('Check-in', day.inTime),
        _item('Check-out', day.outTime),
        _item('Worked', day.duration),
      ]);

  Widget _item(String label, String time) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: const TextStyle(color: Color(0xFF526075), fontSize: 12)),
          Text(time, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      );
}

class _CorrectionDialog extends StatefulWidget {
  final AppController controller;
  final AttendanceDay day;
  const _CorrectionDialog({required this.controller, required this.day});

  @override
  State<_CorrectionDialog> createState() => _CorrectionDialogState();
}

class _CorrectionDialogState extends State<_CorrectionDialog> {
  static const _choices = [
    AttendanceStatus.present,
    AttendanceStatus.halfDay,
    AttendanceStatus.absent,
    AttendanceStatus.leave,
    AttendanceStatus.holiday,
    AttendanceStatus.dayOff,
  ];
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  late String _status = widget.day.correctionReason != null &&
          _choices.contains(widget.day.status)
      ? widget.day.status.code
      : '';
  DateTime? _checkOut;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pickCheckout() async {
    final start = widget.day.checkIn!;
    final now = DateTime.now();
    final initial = _checkOut ?? start;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: start,
      lastDate: now,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null || !mounted) return;
    final checkout =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (checkout.isBefore(start) || checkout.isAfter(DateTime.now())) {
      setState(() => _error = 'Choose a time between check-in and now.');
      return;
    }
    setState(() {
      _checkOut = checkout;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final day = widget.day;
      await widget.controller.call(
          '/attendance/correction/${day.userId}/${_dateFormat.format(day.date)}',
          method: 'PUT',
          data: {
            'status': _status.isEmpty ? null : _status,
            'reason': _reason.text.trim(),
            if (_checkOut != null)
              'checkOut': _checkOut!.toUtc().toIso8601String(),
          });
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is ApiException
              ? error.message
              : 'Unable to save the correction. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Correct attendance'),
        scrollable: true,
        content: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(
                  '${widget.day.name} · ${DateFormat.yMMMd().format(widget.day.date)}'),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _status,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Status'),
                items: [
                  const DropdownMenuItem(
                      value: '', child: Text('Use automatic status')),
                  for (final status in _choices)
                    DropdownMenuItem(
                        value: status.code, child: Text(status.label)),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _status = value ?? ''),
              ),
              if (widget.day.checkIn != null && widget.day.checkOut == null)
                TextButton.icon(
                  onPressed: _saving ? null : _pickCheckout,
                  icon: const Icon(Icons.schedule),
                  label: Text(_checkOut == null
                      ? 'Add missing checkout'
                      : DateFormat('MMM d, h:mm a').format(_checkOut!)),
                ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _reason,
                enabled: !_saving,
                maxLength: 500,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Reason'),
                validator: (value) => (value?.trim().length ?? 0) < 3
                    ? 'Enter a reason for this change.'
                    : null,
              ),
              if (_error != null)
                Text(_error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
            ])),
        actions: [
          TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancel')),
          BusyButton(busy: _saving, onPressed: _save, label: 'Save correction'),
        ],
      );
}
