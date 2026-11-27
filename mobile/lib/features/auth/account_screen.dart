import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../app/app_controller.dart';
import '../../shared/widgets.dart';
import 'user.dart';

const _ink = Color(0xFF173D32);
const _muted = Color(0xFF66766E);
const _line = Color(0xFFE3EBE6);

class AccountScreen extends StatefulWidget {
  final AppController controller;
  const AccountScreen({super.key, required this.controller});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  late AppUser _user;
  bool _busy = false, _editing = false, _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _user = widget.controller.user!;
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.controller.call('/auth/me');
      final user =
          AppUser.fromJson(Map<String, dynamic>.from(result['data'] as Map));
      if (mounted) setState(() => _user = user);
    } catch (_) {
      if (mounted)
        setState(() => _error =
            'Unable to refresh your profile. Showing your saved details.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _change() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await widget.controller.changePassword(_current.text, _next.text);
    } catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.controller.logout();
    } catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final words = _user.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final initials = words.isEmpty
        ? '?'
        : [words.first, if (words.length > 1) words.last]
            .map((word) => word.characters.first)
            .join()
            .toUpperCase();
    final role = _user.isAdmin ? 'Administrator' : 'Employee';
    return ListView(padding: const EdgeInsets.all(20), children: [
      const Text('YOUR ACCOUNT',
          style: TextStyle(
              color: _muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.8)),
      const SizedBox(height: 6),
      const Text('My profile',
          style: TextStyle(
              color: _ink,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8)),
      const SizedBox(height: 6),
      const Text('Your personal details and account security, in one place.',
          style: TextStyle(color: _muted, height: 1.5)),
      const SizedBox(height: 24),
      Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [Color(0xFF163D32), Color(0xFF2C6A54)]),
            borderRadius: BorderRadius.circular(24)),
        child: LayoutBuilder(builder: (context, constraints) {
          final avatar = Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                  color: const Color(0xFFDBEEE3),
                  borderRadius: BorderRadius.circular(24),
                  border:
                      Border.all(color: Colors.white.withAlpha(90), width: 3)),
              alignment: Alignment.center,
              child: Text(initials,
                  style: const TextStyle(
                      color: _ink, fontSize: 27, fontWeight: FontWeight.w800)));
          final identity =
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_user.name,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            SelectableText(_user.email,
                style: const TextStyle(color: Color(0xFFD7EADF), height: 1.5)),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _badge(
                  _user.isAdmin
                      ? Icons.admin_panel_settings_outlined
                      : Icons.badge_outlined,
                  role),
              _badge(
                  _user.active
                      ? Icons.check_circle_outline
                      : Icons.pause_circle_outline,
                  _user.active ? 'Active account' : 'Inactive account'),
            ]),
          ]);
          if (constraints.maxWidth < 480) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [avatar, const SizedBox(height: 18), identity]);
          }
          return Row(children: [
            avatar,
            const SizedBox(width: 24),
            Expanded(child: identity)
          ]);
        }),
      ),
      if (_loading)
        const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(minHeight: 2)),
      if (_error != null)
        Padding(
            padding: const EdgeInsets.only(top: 12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_error!, style: const TextStyle(color: _muted)),
              TextButton(onPressed: _refresh, child: const Text('Retry')),
            ])),
      const SizedBox(height: 20),
      LayoutBuilder(builder: (context, constraints) {
        final details = _details(role);
        final settings = Column(
            children: [_security(), const SizedBox(height: 16), _session()]);
        if (constraints.maxWidth < 780)
          return Column(
              children: [details, const SizedBox(height: 16), settings]);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 3, child: details),
          const SizedBox(width: 20),
          Expanded(flex: 2, child: settings),
        ]);
      }),
      const SizedBox(height: 20),
      const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline, size: 16, color: _muted),
        SizedBox(width: 8),
        Expanded(
            child: Text(
                'Need to update your account details? Contact your administrator.',
                style: TextStyle(color: _muted, fontSize: 12, height: 1.5))),
      ]),
    ]);
  }

  Widget _badge(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
            color: Colors.white.withAlpha(24),
            border: Border.all(color: Colors.white.withAlpha(35)),
            borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: const Color(0xFFDAEDE1)),
          const SizedBox(width: 6),
          Text(text,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _details(String role) => _ProfileCard(
        icon: Icons.person_outline,
        title: 'Account details',
        subtitle: 'Your information on record',
        child: Column(children: [
          _detail(Icons.person_outline, 'Full name', _user.name),
          _detail(Icons.alternate_email, 'Work email', _user.email),
          _detail(Icons.work_outline, 'Account role', role),
          _detail(Icons.verified_user_outlined, 'Account status',
              _user.active ? 'Active' : 'Inactive'),
          _detail(
              Icons.calendar_today_outlined,
              'Member since',
              _user.createdAt == null
                  ? 'Not available'
                  : DateFormat('d MMMM yyyy').format(_user.createdAt!)),
          _detail(Icons.fingerprint, 'User ID', _user.id, last: true),
        ]),
      );

  Widget _detail(IconData icon, String label, String value,
          {bool last = false}) =>
      Container(
        padding: const EdgeInsets.symmetric(vertical: 17),
        decoration: BoxDecoration(
            border:
                last ? null : const Border(bottom: BorderSide(color: _line))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 19, color: _muted),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(label,
                    style: const TextStyle(color: _muted, fontSize: 12)),
                const SizedBox(height: 5),
                SelectableText(value,
                    style: TextStyle(
                        color: _ink,
                        fontSize: label == 'User ID' ? 12 : 14,
                        fontWeight: FontWeight.w600,
                        height: 1.5)),
              ])),
        ]),
      );

  Widget _security() => _ProfileCard(
        icon: Icons.lock_outline,
        title: 'Security',
        subtitle: 'Keep your account protected',
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 20),
          const Text('Password',
              style: TextStyle(color: _ink, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const Text('Use a strong, unique password for your work account.',
              style: TextStyle(color: _muted, fontSize: 13, height: 1.6)),
          const SizedBox(height: 18),
          if (!_editing)
            OutlinedButton.icon(
                onPressed: _busy ? null : () => setState(() => _editing = true),
                icon: const Icon(Icons.key_outlined, size: 18),
                label: const Text('Change password'))
          else
            Form(
                key: _form,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _passwordField(
                          _current,
                          'Current password',
                          (value) => value == null || value.isEmpty
                              ? 'Enter your password'
                              : null,
                          autofill: AutofillHints.password),
                      const SizedBox(height: 14),
                      _passwordField(
                          _next,
                          'New password',
                          (value) => value == null ||
                                  value.length < 12 ||
                                  utf8.encode(value).length > 72
                              ? 'Use at least 12 characters and at most 72 bytes'
                              : null),
                      const SizedBox(height: 14),
                      _passwordField(
                          _confirm,
                          'Confirm new password',
                          (value) => value != _next.text
                              ? 'Passwords do not match'
                              : null),
                      const SizedBox(height: 14),
                      const Text(
                          'Updating your password signs you out on all devices.',
                          style: TextStyle(
                              color: _muted, fontSize: 12, height: 1.5)),
                      const SizedBox(height: 16),
                      BusyButton(
                          busy: _busy,
                          onPressed: _change,
                          label: 'Update password'),
                      TextButton(
                          onPressed: _busy
                              ? null
                              : () {
                                  _current.clear();
                                  _next.clear();
                                  _confirm.clear();
                                  setState(() => _editing = false);
                                },
                          child: const Text('Cancel')),
                    ])),
        ]),
      );

  Widget _passwordField(TextEditingController controller, String label,
          String? Function(String?) validator,
          {String autofill = AutofillHints.newPassword}) =>
      TextFormField(
        controller: controller,
        enabled: !_busy,
        obscureText: true,
        autofillHints: [autofill],
        decoration: InputDecoration(
            labelText: label,
            errorMaxLines: 3,
            contentPadding: const EdgeInsets.all(14)),
        validator: validator,
      );

  Widget _session() => _ProfileCard(
        icon: Icons.devices_outlined,
        title: 'Sign-in & access',
        subtitle: 'Manage your account session',
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 18),
          const Text(
              'Sign out of your account on every device. You can sign back in anytime.',
              style: TextStyle(color: _muted, fontSize: 13, height: 1.6)),
          const SizedBox(height: 18),
          OutlinedButton.icon(
              onPressed: _busy ? null : _logout,
              style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFA23B3B),
                  side: const BorderSide(color: Color(0xFFEAD7D7))),
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Sign out of all sessions')),
        ]),
      );
}

class _ProfileCard extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final Widget child;
  const _ProfileCard(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.child});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _line),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x050F3525),
                  blurRadius: 16,
                  offset: Offset(0, 5))
            ]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                    color: const Color(0xFFF0F6F2),
                    borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: _ink, size: 19)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      style: const TextStyle(
                          color: _ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(subtitle,
                      style: const TextStyle(
                          color: _muted, fontSize: 12, height: 1.4)),
                ])),
          ]),
          child,
        ]),
      );
}
