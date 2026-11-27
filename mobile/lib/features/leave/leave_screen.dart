import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../app/app_controller.dart';
import '../../core/api_client.dart';
import '../../shared/widgets.dart';
import '../../shared/workspace_widgets.dart';

String _label(String status) => switch (status) {
      'pending' => 'Pending',
      'approved' => 'Approved',
      'rejected' => 'Rejected',
      _ => 'All requests',
    };
Color _color(String status) => switch (status) {
      'pending' => const Color(0xFF95601A),
      'approved' => const Color(0xFF176747),
      'rejected' => const Color(0xFFAA3D4C),
      _ => workspaceInk,
    };
IconData _icon(String status) => switch (status) {
      'pending' => Icons.hourglass_top_rounded,
      'approved' => Icons.check_circle_outline,
      'rejected' => Icons.cancel_outlined,
      _ => Icons.event_note_outlined,
    };

int leaveCalendarDays(DateTime start, DateTime end) =>
    DateTime.utc(end.year, end.month, end.day)
        .difference(DateTime.utc(start.year, start.month, start.day))
        .inDays +
    1;

String _rangeLabel(DateTime start, DateTime end) {
  if (DateUtils.isSameDay(start, end))
    return DateFormat('d MMM yyyy').format(start);
  final first =
      DateFormat(start.year == end.year ? 'd MMM' : 'd MMM yyyy').format(start);
  return '$first – ${DateFormat('d MMM yyyy').format(end)}';
}

class LeaveScreen extends StatefulWidget {
  final AppController controller;
  final bool admin;
  const LeaveScreen({super.key, required this.controller, required this.admin});
  @override
  State<LeaveScreen> createState() => _LeaveScreenState();
}

class _LeaveScreenState extends State<LeaveScreen> {
  late Future<Map<String, dynamic>> _requests;
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String? _status, _savingRequest;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _requests = _fetch();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _fetch() =>
      widget.controller.call('/leave', query: {
        'page': _page,
        if (_status != null) 'status': _status,
        if (_query.isNotEmpty) 'search': _query,
      });
  void _reload(int page) => setState(() {
        _page = page;
        _requests = _fetch();
      });
  void _filter(String? value) {
    _status = value;
    _reload(1);
  }

  Future<void> _refresh() async {
    _reload(_page);
    try {
      await _requests;
    } catch (_) {/* The page displays the error. */}
  }

  void _searchChanged(String value) {
    _debounce?.cancel();
    setState(() => _query = value.trim());
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _reload(1);
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    _query = '';
    _reload(1);
  }

  Future<void> _submit() async {
    final created = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _LeaveForm(controller: widget.controller));
    if (!mounted || created != true) return;
    _debounce?.cancel();
    _search.clear();
    _query = '';
    _status = 'pending';
    _reload(1);
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Leave request sent for review')));
  }

  Future<void> _review(String id, String decision) async {
    if (_savingRequest != null) return;
    setState(() => _savingRequest = id);
    try {
      await widget.controller
          .call('/leave/$id', method: 'PATCH', data: {'status': decision});
      if (!mounted) return;
      _reload(1);
      await _requests;
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(decision == 'approved'
                ? 'Leave request approved'
                : 'Leave request rejected')));
    } catch (error) {
      if (mounted) {
        showFailure(context, error);
        _reload(_page);
      }
    } finally {
      if (mounted) setState(() => _savingRequest = null);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
      future: _requests,
      builder: (context, snapshot) {
        if (!snapshot.hasData &&
            snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) return ErrorPanel(retry: _refresh);
        final result = snapshot.requireData;
        final requests = (result['data'] as List)
            .map((value) => Map<String, dynamic>.from(value as Map))
            .toList();
        final summary =
            Map<String, dynamic>.from(result['summary'] as Map? ?? {});
        final loading = snapshot.connectionState != ConnectionState.done;
        final disabled = loading || _savingRequest != null;
        return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.all(20),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                WorkspaceHeading(
                    eyebrow: widget.admin
                        ? 'Administration / Time off'
                        : 'Your account / Time off',
                    title:
                        widget.admin ? 'Leave requests' : 'My leave requests',
                    subtitle: widget.admin
                        ? 'Review requests, support your team and keep every decision clear.'
                        : 'Plan your time away and follow every request from submission to decision.',
                    action: IconButton(
                        tooltip: 'Refresh requests',
                        onPressed: disabled ? null : _refresh,
                        icon: const Icon(Icons.refresh, color: workspaceInk))),
                const SizedBox(height: 22),
                _hero(disabled),
                const SizedBox(height: 18),
                LayoutBuilder(builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 700 ? 4 : 2;
                  final width =
                      (constraints.maxWidth - (columns - 1) * 12) / columns;
                  return Wrap(spacing: 12, runSpacing: 12, children: [
                    for (final status in [
                      'total',
                      'pending',
                      'approved',
                      'rejected'
                    ])
                      SizedBox(
                          width: width,
                          child: WorkspaceMetric(
                              label: status == 'total'
                                  ? 'Total requests'
                                  : _label(status),
                              value: summary[status]?.toString() ?? '—',
                              icon: _icon(status),
                              color: _color(status))),
                  ]);
                }),
                const SizedBox(height: 18),
                WorkspaceCard(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(widget.admin ? 'Review requests' : 'Request history',
                          style: const TextStyle(
                              color: workspaceInk,
                              fontSize: 18,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 7),
                      const Text(
                          'Find a request by name, email or reason. Filters include all pages.',
                          style: TextStyle(
                              color: workspaceMuted,
                              fontSize: 12,
                              height: 1.5)),
                      const SizedBox(height: 18),
                      TextField(
                          controller: _search,
                          enabled: _savingRequest == null,
                          maxLength: 100,
                          onChanged: _searchChanged,
                          decoration: InputDecoration(
                              labelText: 'Search requests',
                              counterText: '',
                              prefixIcon: const Icon(Icons.search, size: 20),
                              suffixIcon: _query.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: _clearSearch,
                                      icon:
                                          const Icon(Icons.close, size: 18)))),
                      const SizedBox(height: 14),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final status in <String?>[
                          null,
                          'pending',
                          'approved',
                          'rejected'
                        ])
                          ChoiceChip(
                              label: Text(status == null
                                  ? 'All requests'
                                  : _label(status)),
                              selected: _status == status,
                              onSelected:
                                  disabled ? null : (_) => _filter(status)),
                      ]),
                    ])),
                if (loading)
                  const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: LinearProgressIndicator(minHeight: 2)),
                const SizedBox(height: 18),
                if (requests.isNotEmpty)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(
                          '${requests.length} ${requests.length == 1 ? 'request' : 'requests'} on this page · Newest first',
                          style: const TextStyle(
                              color: workspaceMuted, fontSize: 11))),
                if (requests.isEmpty)
                  WorkspaceCard(
                      child: WorkspaceEmpty(
                          icon: _status == null
                              ? Icons.event_available_outlined
                              : _icon(_status!),
                          title: _query.isNotEmpty
                              ? 'No matching requests'
                              : _status == null
                                  ? 'No leave requests yet'
                                  : 'No ${_status!} requests',
                          message: _query.isNotEmpty
                              ? 'Try another name or reason, or clear your search.'
                              : widget.admin
                                  ? 'Requests from your team will appear here for review.'
                                  : 'Use Request leave to plan your time away. Your requests and decisions will appear here.')),
                for (final request in requests)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _requestCard(request)),
                if (_page > 1 || result['hasMore'] == true)
                  WorkspaceCard(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                                tooltip: 'Previous page',
                                onPressed: disabled || _page == 1
                                    ? null
                                    : () => _reload(_page - 1),
                                icon: const Icon(Icons.chevron_left)),
                            Text('Page $_page',
                                style: const TextStyle(
                                    color: workspaceMuted, fontSize: 12)),
                            IconButton(
                                tooltip: 'Next page',
                                onPressed: disabled || result['hasMore'] != true
                                    ? null
                                    : () => _reload(_page + 1),
                                icon: const Icon(Icons.chevron_right)),
                          ])),
                const SizedBox(height: 8),
                const Text(
                    'Request duration counts calendar days, including both the start and end date.',
                    style: TextStyle(
                        color: workspaceMuted, fontSize: 11, height: 1.6)),
              ],
            ));
      });

  Widget _hero(bool disabled) => Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient:
              const LinearGradient(colors: [workspaceInk, Color(0xFF2D6B53)])),
      child: LayoutBuilder(builder: (context, constraints) {
        final intro =
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: Colors.white.withAlpha(20),
                  borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.event_available_outlined,
                  color: Color(0xFFCCE8D7), size: 25)),
          const SizedBox(height: 14),
          Text(
              widget.admin
                  ? 'A little planning. A better workday.'
                  : 'Make room for life beyond work.',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
              widget.admin
                  ? 'Keep pending requests moving with a clear, timely decision.'
                  : 'Choose your dates, share a reason and leave the rest to your administrator.',
              style: const TextStyle(
                  color: Color(0xFFD0E5D8), fontSize: 12, height: 1.6)),
        ]);
        final action = FilledButton.tonalIcon(
            onPressed: disabled
                ? null
                : widget.admin
                    ? () => _filter('pending')
                    : _submit,
            icon: Icon(widget.admin ? Icons.fact_check_outlined : Icons.add,
                size: 18),
            label: Text(widget.admin ? 'Review pending' : 'Request leave'));
        if (constraints.maxWidth < 700)
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [intro, const SizedBox(height: 20), action]);
        return Row(children: [
          Expanded(child: intro),
          const SizedBox(width: 24),
          action
        ]);
      }));

  Widget _requestCard(Map<String, dynamic> request) {
    final status = request['status'] as String;
    final id = request['id'] as String;
    final name = request['employee_name'] as String? ?? 'Employee';
    final start = DateTime.parse(request['start_date'] as String);
    final end = DateTime.parse(request['end_date'] as String);
    final days = request['days'] as int? ?? leaveCalendarDays(start, end);
    final submitted =
        DateTime.tryParse(request['created_at'] as String? ?? '')?.toLocal();
    final reviewed =
        DateTime.tryParse(request['reviewed_at'] as String? ?? '')?.toLocal();
    final reviewer = request['reviewed_by_name'] as String?;
    return WorkspaceCard(
        key: ValueKey('leave-$id'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (widget.admin) ...[
              CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xFFE7F0E9),
                  foregroundColor: workspaceInk,
                  child: Text(nameInitials(name),
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w700))),
              const SizedBox(width: 11)
            ],
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(widget.admin ? name : 'Leave request',
                      style: const TextStyle(
                          color: workspaceInk,
                          fontSize: 15,
                          fontWeight: FontWeight.w700)),
                  if (widget.admin && request['employee_email'] != null) ...[
                    const SizedBox(height: 4),
                    Text(request['employee_email'] as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: workspaceMuted, fontSize: 11))
                  ],
                ])),
            const SizedBox(width: 10),
            _StatusBadge(status),
          ]),
          const SizedBox(height: 18),
          Container(
              width: double.infinity,
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                  color: const Color(0xFFF3F7F3),
                  borderRadius: BorderRadius.circular(13)),
              child: Row(children: [
                const Icon(Icons.date_range_outlined,
                    size: 23, color: workspaceInk),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(_rangeLabel(start, end),
                          style: const TextStyle(
                              color: workspaceInk,
                              fontSize: 15,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 5),
                      Text(
                          '$days ${days == 1 ? 'calendar day' : 'calendar days'}',
                          style: const TextStyle(
                              color: workspaceMuted, fontSize: 12)),
                    ])),
              ])),
          const SizedBox(height: 18),
          const Text('REASON',
              style: TextStyle(
                  color: workspaceMuted,
                  fontSize: 9,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          Text(request['reason'] as String,
              style: const TextStyle(
                  color: workspaceInk, fontSize: 13, height: 1.7)),
          const SizedBox(height: 18),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Wrap(spacing: 18, runSpacing: 8, children: [
            if (submitted != null)
              _metadata(Icons.schedule,
                  'Submitted ${DateFormat('d MMM yyyy').format(submitted)}'),
            _metadata(Icons.tag,
                'Ref ${id.length > 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase()}'),
          ]),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(_icon(status), size: 15, color: _color(status)),
            const SizedBox(width: 7),
            Expanded(
                child: Text(
                    status == 'pending'
                        ? 'Awaiting administrator review'
                        : '${_label(status)}${reviewer == null ? '' : ' by $reviewer'}${reviewed == null ? '' : ' · ${DateFormat('d MMM yyyy').format(reviewed)}'}',
                    style: TextStyle(
                        color: _color(status), fontSize: 11, height: 1.5))),
          ]),
          if (widget.admin && status == 'pending') ...[
            const SizedBox(height: 18),
            Row(children: [
              Expanded(
                  child: OutlinedButton.icon(
                      onPressed: _savingRequest != null
                          ? null
                          : () => _review(id, 'rejected'),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: _color('rejected')),
                      icon: const Icon(Icons.close, size: 16),
                      label: const Text('Reject'))),
              const SizedBox(width: 10),
              Expanded(
                  child: FilledButton.icon(
                      onPressed: _savingRequest != null
                          ? null
                          : () => _review(id, 'approved'),
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('Approve'))),
            ]),
            if (_savingRequest == id)
              const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: LinearProgressIndicator(minHeight: 2)),
          ],
        ]));
  }

  Widget _metadata(IconData icon, String label) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: workspaceMuted),
        const SizedBox(width: 5),
        Flexible(
            child: Text(label,
                style: const TextStyle(color: workspaceMuted, fontSize: 10))),
      ]);
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge(this.status);
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
          color: _color(status).withAlpha(18),
          borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(_icon(status), color: _color(status), size: 13),
        const SizedBox(width: 5),
        Text(_label(status),
            style: TextStyle(
                color: _color(status),
                fontSize: 10,
                fontWeight: FontWeight.w700))
      ]));
}

class _LeaveForm extends StatefulWidget {
  final AppController controller;
  const _LeaveForm({required this.controller});
  @override
  State<_LeaveForm> createState() => _LeaveFormState();
}

class _LeaveFormState extends State<_LeaveForm> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  late DateTime _start = DateUtils.dateOnly(DateTime.now());
  late DateTime _end = _start;
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final picked = await showDatePicker(
        context: context,
        initialDate: start ? _start : _end,
        firstDate: start ? DateTime(1900) : _start,
        lastDate: DateTime(9999, 12, 31),
        helpText: start ? 'Leave start date' : 'Leave end date');
    if (!mounted || picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = picked;
      }
    });
  }

  Future<void> _send() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final format = DateFormat('yyyy-MM-dd');
      await widget.controller.call('/leave', method: 'POST', data: {
        'startDate': format.format(_start),
        'endDate': format.format(_end),
        'reason': _reason.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted)
        setState(() => _error = error is ApiException
            ? error.message
            : 'Unable to send your request. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final days = leaveCalendarDays(_start, _end);
    final compact = MediaQuery.sizeOf(context).width < 480;
    return PopScope(
        canPop: !_saving,
        child: AlertDialog(
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          icon: const Icon(Icons.event_available_outlined,
              color: workspaceInk, size: 28),
          title: const Text('Request leave'),
          scrollable: true,
          content: SizedBox(
              width: 500,
              child: Form(
                  key: _form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                          'Plan your time away. Your administrator will review the details below.',
                          style: TextStyle(
                              color: workspaceMuted,
                              fontSize: 13,
                              height: 1.6)),
                      const SizedBox(height: 22),
                      if (compact) ...[
                        _dateButton('Start date', _start, true),
                        const SizedBox(height: 12),
                        _dateButton('End date', _end, false),
                      ] else
                        Row(children: [
                          Expanded(
                              child: _dateButton('Start date', _start, true)),
                          const SizedBox(width: 12),
                          Expanded(child: _dateButton('End date', _end, false)),
                        ]),
                      const SizedBox(height: 14),
                      Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                              color: const Color(0xFFEDF5EF),
                              borderRadius: BorderRadius.circular(12)),
                          child: Row(children: [
                            const Icon(Icons.event_note_outlined,
                                color: workspaceInk, size: 21),
                            const SizedBox(width: 11),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(
                                      '$days ${days == 1 ? 'calendar day' : 'calendar days'} requested',
                                      style: const TextStyle(
                                          color: workspaceInk,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 4),
                                  const Text(
                                      'Includes both dates and any weekends.',
                                      style: TextStyle(
                                          color: workspaceMuted,
                                          fontSize: 11,
                                          height: 1.5)),
                                ])),
                          ])),
                      const SizedBox(height: 22),
                      TextFormField(
                          controller: _reason,
                          enabled: !_saving,
                          minLines: 3,
                          maxLines: 5,
                          maxLength: 500,
                          decoration: const InputDecoration(
                              labelText: 'Reason for leave',
                              alignLabelWithHint: true,
                              hintText:
                                  'Briefly explain why you need time away.',
                              errorMaxLines: 2),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                                  ? 'Please enter a reason'
                                  : value.length > 500
                                      ? 'Use at most 500 characters'
                                      : value.contains('\u0000')
                                          ? 'Remove unsupported characters'
                                          : null),
                      const SizedBox(height: 8),
                      const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.info_outline,
                                size: 16, color: workspaceMuted),
                            SizedBox(width: 8),
                            Expanded(
                                child: Text(
                                    'Your request starts as Pending. Track the decision from your leave history.',
                                    style: TextStyle(
                                        color: workspaceMuted,
                                        fontSize: 11,
                                        height: 1.6))),
                          ]),
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color: const Color(0xFFFAEDEF),
                                borderRadius: BorderRadius.circular(10)),
                            child: Text(_error!,
                                style: TextStyle(
                                    color: _color('rejected'),
                                    fontSize: 12,
                                    height: 1.5)))
                      ],
                    ],
                  ))),
          actions: [
            TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context),
                child: const Text('Cancel')),
            BusyButton(busy: _saving, onPressed: _send, label: 'Send request')
          ],
        ));
  }

  Widget _dateButton(String label, DateTime date, bool start) => SizedBox(
      width: double.infinity,
      child: OutlinedButton(
          onPressed: _saving ? null : () => _pick(start),
          style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(14)),
          child: Row(children: [
            const Icon(Icons.calendar_today_outlined, size: 18),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(label,
                      style:
                          const TextStyle(color: workspaceMuted, fontSize: 10)),
                  const SizedBox(height: 5),
                  Text(DateFormat('d MMM yyyy').format(date),
                      style: const TextStyle(
                          color: workspaceInk,
                          fontSize: 13,
                          fontWeight: FontWeight.w700)),
                ])),
          ])));
}
