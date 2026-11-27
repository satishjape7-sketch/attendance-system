import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../app/app_controller.dart';
import '../../shared/widgets.dart';
import '../../shared/workspace_widgets.dart';
import '../auth/user.dart';

class UsersScreen extends StatefulWidget {
  final AppController controller;
  const UsersScreen({super.key, required this.controller});
  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final List<AppUser> _users = [];
  int _page = 1;
  bool _busy = false, _hasMore = true;
  Object? _error;
  String _search = '';
  bool? _activeFilter;
  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final page = reset ? 1 : _page;
      final result =
          await widget.controller.call('/users', query: {'page': page});
      final users = (result['data'] as List)
          .map((v) => AppUser.fromJson(Map<String, dynamic>.from(v as Map)))
          .toList();
      if (!mounted) return;
      setState(() {
        if (reset) _users.clear();
        _users.addAll(users);
        _page = page + 1;
        _hasMore = result['hasMore'] as bool;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggle(AppUser user) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text(
                    '${user.active ? 'Deactivate' : 'Activate'} ${user.name}?'),
                content: Text(user.active
                    ? 'This employee will lose access immediately. Attendance records are retained.'
                    : 'This employee will be able to sign in again.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Confirm')),
                ]));
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.controller.call('/users/${user.id}/status',
          method: 'PATCH', data: {'active': !user.active});
      if (mounted) {
        setState(() => _busy = false);
        await _load(reset: true);
      }
    } catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final created = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => CreateUserDialog(controller: widget.controller));
    if (created == true && mounted) await _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.trim().toLowerCase();
    final filtered = _users
        .where((user) =>
            (_activeFilter == null || user.active == _activeFilter) &&
            (user.name.toLowerCase().contains(query) ||
                user.email.toLowerCase().contains(query)))
        .toList();
    final active = _users.where((user) => user.active).length;
    final admins = _users.where((user) => user.isAdmin).length;
    return RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              WorkspaceHeading(
                  eyebrow: 'Administration / Team',
                  title: 'Team members',
                  subtitle:
                      'Manage employee access and keep your team directory organized.',
                  action: IconButton(
                      tooltip: 'Refresh team',
                      onPressed: _busy ? null : () => _load(reset: true),
                      icon: const Icon(Icons.refresh, color: workspaceInk))),
              const SizedBox(height: 22),
              Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [workspaceInk, Color(0xFF2D6B53)]),
                      borderRadius: BorderRadius.circular(20)),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.groups_outlined,
                            color: Color(0xFFCAE5D4), size: 28),
                        const SizedBox(height: 12),
                        const Text('Good teams start with great people.',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        const Text(
                            'Add employees, review account details and manage their access.',
                            style: TextStyle(
                                color: Color(0xFFD0E5D8),
                                fontSize: 12,
                                height: 1.6)),
                        const SizedBox(height: 18),
                        FilledButton.tonalIcon(
                            onPressed: _busy ? null : _create,
                            icon: const Icon(Icons.person_add_alt, size: 18),
                            label: const Text('Add employee')),
                      ])),
              const SizedBox(height: 18),
              LayoutBuilder(builder: (context, constraints) {
                final metrics = [
                  (
                    label: 'Loaded members',
                    value: _users.length,
                    icon: Icons.people_outline,
                    color: workspaceInk
                  ),
                  (
                    label: 'Active accounts',
                    value: active,
                    icon: Icons.check_circle_outline,
                    color: const Color(0xFF176747)
                  ),
                  (
                    label: 'Inactive accounts',
                    value: _users.length - active,
                    icon: Icons.person_off_outlined,
                    color: const Color(0xFF965740)
                  ),
                  (
                    label: 'Administrators',
                    value: admins,
                    icon: Icons.admin_panel_settings_outlined,
                    color: const Color(0xFF365D96)
                  ),
                ];
                final columns = constraints.maxWidth >= 700 ? 4 : 2;
                final width =
                    (constraints.maxWidth - (columns - 1) * 12) / columns;
                return Wrap(spacing: 12, runSpacing: 12, children: [
                  for (final metric in metrics)
                    SizedBox(
                        width: width,
                        child: WorkspaceMetric(
                            label: metric.label,
                            value: '${metric.value}',
                            icon: metric.icon,
                            color: metric.color)),
                ]);
              }),
              const SizedBox(height: 18),
              WorkspaceCard(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    const Text('Employee directory',
                        style: TextStyle(
                            color: workspaceInk,
                            fontSize: 18,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 7),
                    Text(
                        '${filtered.length} of ${_users.length} loaded members',
                        style: const TextStyle(
                            color: workspaceMuted, fontSize: 12)),
                    const SizedBox(height: 18),
                    TextField(
                        onChanged: (value) => setState(() => _search = value),
                        decoration: const InputDecoration(
                            labelText: 'Search team',
                            hintText: 'Name or work email',
                            prefixIcon: Icon(Icons.search, size: 20))),
                    const SizedBox(height: 14),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final filter in <({String label, bool? value})>[
                        (label: 'All members', value: null),
                        (label: 'Active', value: true),
                        (label: 'Inactive', value: false)
                      ])
                        ChoiceChip(
                            label: Text(filter.label),
                            selected: _activeFilter == filter.value,
                            onSelected: (_) =>
                                setState(() => _activeFilter = filter.value)),
                    ]),
                    if (_hasMore) ...[
                      const SizedBox(height: 12),
                      const Text(
                          'Search and counts cover loaded members. Load more to include additional accounts.',
                          style: TextStyle(
                              color: workspaceMuted, fontSize: 11, height: 1.5))
                    ],
                  ])),
              const SizedBox(height: 16),
              for (final user in filtered)
                Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _member(user)),
              if (_error != null)
                WorkspaceCard(
                    child:
                        ErrorPanel(retry: () => _load(reset: _users.isEmpty))),
              if (_busy)
                const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator())),
              if (!_busy && filtered.isEmpty && _error == null)
                WorkspaceCard(
                    child: WorkspaceEmpty(
                        icon: Icons.person_search_outlined,
                        title: _users.isEmpty
                            ? 'Your team starts here'
                            : 'No matching members',
                        message: _users.isEmpty
                            ? 'Add your first employee to get started.'
                            : 'Try another name, email or account filter.')),
              if (!_busy && _hasMore && _error == null)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: OutlinedButton.icon(
                        onPressed: () => _load(),
                        icon: const Icon(Icons.expand_more),
                        label: const Text('Load more members'))),
            ]));
  }

  Widget _member(AppUser user) =>
      WorkspaceCard(child: LayoutBuilder(builder: (context, constraints) {
        final identity =
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
              radius: 23,
              backgroundColor: const Color(0xFFE6F0E8),
              foregroundColor: workspaceInk,
              child: Text(nameInitials(user.name),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700))),
          const SizedBox(width: 13),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(user.name,
                    style: const TextStyle(
                        color: workspaceInk,
                        fontSize: 16,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                Text(user.email,
                    style:
                        const TextStyle(color: workspaceMuted, fontSize: 12)),
                const SizedBox(height: 12),
                Wrap(spacing: 7, runSpacing: 7, children: [
                  WorkspaceTag(user.isAdmin ? 'Administrator' : 'Employee',
                      color: user.isAdmin
                          ? const Color(0xFF365D96)
                          : workspaceInk),
                  WorkspaceTag(user.active ? 'Active' : 'Inactive',
                      color: user.active
                          ? const Color(0xFF176747)
                          : const Color(0xFF965740)),
                ]),
                if (user.createdAt != null) ...[
                  const SizedBox(height: 12),
                  Text(
                      'Joined ${DateFormat('d MMM yyyy').format(user.createdAt!)}',
                      style:
                          const TextStyle(color: workspaceMuted, fontSize: 11))
                ],
              ])),
        ]);
        final access = user.isAdmin
            ? const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.verified_user_outlined,
                    size: 18, color: workspaceMuted),
                SizedBox(width: 7),
                Text('Admin access',
                    style: TextStyle(color: workspaceMuted, fontSize: 12)),
              ])
            : Row(mainAxisSize: MainAxisSize.min, children: [
                const Flexible(
                    child: Text('Account access',
                        style: TextStyle(color: workspaceMuted, fontSize: 12))),
                const SizedBox(width: 10),
                Switch(
                    value: user.active,
                    onChanged: _busy ? null : (_) => _toggle(user)),
              ]);
        if (constraints.maxWidth < 570)
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                identity,
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Divider(height: 1)),
                access,
              ]);
        return Row(children: [
          Expanded(child: identity),
          const SizedBox(width: 24),
          access
        ]);
      }));
}

class CreateUserDialog extends StatefulWidget {
  final AppController controller;
  const CreateUserDialog({super.key, required this.controller});
  @override
  State<CreateUserDialog> createState() => _CreateUserDialogState();
}

class _CreateUserDialogState extends State<CreateUserDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _email = TextEditingController(),
      _password = TextEditingController();
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.controller.call('/users', method: 'POST', data: {
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'password': _password.text,
        'role': 'employee',
      });
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !_busy,
      child: AlertDialog(
        icon: const Icon(Icons.person_add_alt_outlined, color: workspaceInk),
        title: const Text('Add employee'),
        content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
                child: Form(
                    key: _form,
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                              'Create a team account with employee access.',
                              style: TextStyle(
                                  color: workspaceMuted,
                                  fontSize: 13,
                                  height: 1.5)),
                          const SizedBox(height: 22),
                          TextFormField(
                              controller: _name,
                              maxLength: 100,
                              decoration: const InputDecoration(
                                  labelText: 'Full name',
                                  prefixIcon: Icon(Icons.person_outline)),
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Enter a name'
                                  : null),
                          TextFormField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                  labelText: 'Work email',
                                  prefixIcon: Icon(Icons.alternate_email)),
                              validator: (v) => v != null &&
                                      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                          .hasMatch(v.trim())
                                  ? null
                                  : 'Enter a valid email'),
                          const SizedBox(height: 16),
                          TextFormField(
                              controller: _password,
                              obscureText: true,
                              decoration: const InputDecoration(
                                  labelText: 'Initial password',
                                  prefixIcon: Icon(Icons.lock_outline),
                                  helperText:
                                      'At least 12 characters, at most 72 bytes',
                                  helperMaxLines: 2,
                                  errorMaxLines: 2),
                              validator: (v) => v == null ||
                                      v.length < 12 ||
                                      utf8.encode(v).length > 72
                                  ? 'Use 12–72 bytes'
                                  : null),
                          if (_error != null)
                            Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: Text(_error!)),
                        ])))),
        actions: [
          TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context),
              child: const Text('Cancel')),
          BusyButton(busy: _busy, onPressed: _save, label: 'Create employee'),
        ],
      ));
}
