import 'package:flutter/material.dart';
import 'app_controller.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/account_screen.dart';
import '../features/attendance/today_screen.dart';
import '../features/attendance/attendance_dashboard.dart';
import '../features/users/users_screen.dart';
import '../features/leave/leave_screen.dart';
import '../shared/widgets.dart';
import '../shared/workspace_widgets.dart';

class AttendanceApp extends StatelessWidget {
  final AppController controller;
  const AttendanceApp({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: controller,
      builder: (context, _) => MaterialApp(
            title: 'Attend',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
                useMaterial3: true,
                colorScheme:
                    ColorScheme.fromSeed(seedColor: const Color(0xFF245C48)),
                scaffoldBackgroundColor: const Color(0xFFF6F8F5),
                appBarTheme: const AppBarTheme(
                    backgroundColor: Colors.white,
                    surfaceTintColor: Colors.transparent,
                    foregroundColor: workspaceInk,
                    elevation: 0,
                    scrolledUnderElevation: 0),
                inputDecorationTheme: InputDecorationTheme(
                    filled: true,
                    fillColor: const Color(0xFFFAFCFA),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 16),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: workspaceBorder)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: workspaceBorder))),
                filledButtonTheme: FilledButtonThemeData(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 46),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11)))),
                outlinedButtonTheme: OutlinedButtonThemeData(
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        side: const BorderSide(color: workspaceBorder),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11)))),
                navigationBarTheme: const NavigationBarThemeData(
                    backgroundColor: Colors.white,
                    indicatorColor: Color(0xFFDFEDE4),
                    surfaceTintColor: Colors.transparent),
                dividerTheme: const DividerThemeData(
                    color: workspaceBorder, thickness: 1)),
            home: controller.initializing
                ? const Scaffold(
                    body: Center(child: CircularProgressIndicator()))
                : controller.startupError != null
                    ? Scaffold(
                        body: ErrorPanel(
                            retry: controller.initialize,
                            message: controller.startupError!))
                    : controller.user == null
                        ? LoginScreen(controller: controller)
                        : HomeScreen(
                            key: ValueKey(controller.user!.id),
                            controller: controller),
          ));
}

class HomeScreen extends StatefulWidget {
  final AppController controller;
  const HomeScreen({super.key, required this.controller});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  @override
  Widget build(BuildContext context) {
    final admin = widget.controller.user!.isAdmin;
    final controller = widget.controller;
    final tabs = <({String label, IconData icon, Widget page})>[
      (
        label: 'Today',
        icon: Icons.today_outlined,
        page: TodayScreen(controller: controller)
      ),
      (
        label: 'Calendar',
        icon: Icons.calendar_month_outlined,
        page: AttendanceDashboard(
            controller: controller, key: const ValueKey('calendar'))
      ),
      (
        label: 'Leave',
        icon: Icons.event_available_outlined,
        page: LeaveScreen(controller: controller, admin: admin)
      ),
      if (admin)
        (
          label: 'Reports',
          icon: Icons.bar_chart,
          page: AttendanceDashboard(
              controller: controller, team: true, key: const ValueKey('report'))
        ),
      if (admin)
        (
          label: 'Team',
          icon: Icons.people_outline,
          page: UsersScreen(controller: controller)
        ),
      (
        label: 'Profile',
        icon: Icons.person_outline,
        page: AccountScreen(controller: controller)
      ),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth >= 1000;
      final user = controller.user!;
      final page = SafeArea(
          child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: tabs[_index].page)));
      return Scaffold(
        appBar: AppBar(
          toolbarHeight: 70,
          title: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: workspaceInk,
                    borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.fact_check_outlined,
                    color: Colors.white, size: 22)),
            const SizedBox(width: 11),
            const Flexible(
                child: Text('Attend',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7))),
            if (desktop) ...[
              const SizedBox(width: 20),
              const SizedBox(height: 25, child: VerticalDivider()),
              const SizedBox(width: 16),
              Text(admin ? 'Admin workspace' : 'Employee workspace',
                  style: const TextStyle(fontSize: 13, color: workspaceMuted))
            ],
          ]),
          actions: [
            if (desktop)
              Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(user.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13)),
                        const SizedBox(height: 3),
                        Text(admin ? 'Administrator' : 'Employee',
                            style: const TextStyle(
                                color: workspaceMuted, fontSize: 11)),
                      ]))
            else
              Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: WorkspaceTag(admin ? 'ADMIN' : 'EMPLOYEE')),
            Padding(
                padding: const EdgeInsets.only(right: 20),
                child: CircleAvatar(
                    radius: 19,
                    backgroundColor: const Color(0xFFE5EFE8),
                    foregroundColor: workspaceInk,
                    child: Text(nameInitials(user.name),
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)))),
          ],
          bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1), child: Divider(height: 1)),
        ),
        body: desktop
            ? Row(children: [
                Container(
                    width: 206,
                    decoration: const BoxDecoration(
                        color: Colors.white,
                        border:
                            Border(right: BorderSide(color: workspaceBorder))),
                    child: Column(children: [
                      const Padding(
                          padding: EdgeInsets.fromLTRB(24, 27, 24, 16),
                          child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text('WORKSPACE',
                                  style: TextStyle(
                                      color: workspaceMuted,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.6)))),
                      Expanded(
                          child: NavigationRail(
                              extended: true,
                              minExtendedWidth: 205,
                              backgroundColor: Colors.white,
                              selectedIndex: _index,
                              indicatorColor: const Color(0xFFE4EFE7),
                              selectedLabelTextStyle: const TextStyle(
                                  color: workspaceInk,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13),
                              unselectedLabelTextStyle: const TextStyle(
                                  color: workspaceMuted, fontSize: 13),
                              onDestinationSelected: (value) =>
                                  setState(() => _index = value),
                              destinations: [
                            for (final tab in tabs)
                              NavigationRailDestination(
                                  icon: Icon(tab.icon, size: 21),
                                  label: Text(tab.label))
                          ])),
                      Container(
                          margin: const EdgeInsets.all(16),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                              color: const Color(0xFFF1F6F2),
                              borderRadius: BorderRadius.circular(14)),
                          child: Row(children: [
                            const Icon(Icons.verified_user_outlined,
                                size: 20, color: workspaceInk),
                            const SizedBox(width: 9),
                            Expanded(
                                child: Text(
                                    admin
                                        ? 'Manage your team\nwith confidence'
                                        : 'Every workday,\naccounted for.',
                                    style: const TextStyle(
                                        color: workspaceMuted,
                                        fontSize: 11,
                                        height: 1.6)))
                          ])),
                    ])),
                Expanded(child: page),
              ])
            : page,
        bottomNavigationBar: desktop
            ? null
            : NavigationBar(
                selectedIndex: _index,
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                onDestinationSelected: (value) =>
                    setState(() => _index = value),
                destinations: [
                    for (final tab in tabs)
                      NavigationDestination(
                          icon: Icon(tab.icon), label: tab.label)
                  ]),
      );
    });
  }
}
