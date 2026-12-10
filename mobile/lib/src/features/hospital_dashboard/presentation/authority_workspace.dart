import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snakecare_mobile/src/features/auth/domain/auth_session.dart';
import 'package:snakecare_mobile/src/features/auth/presentation/auth_controller.dart';
import 'package:snakecare_mobile/src/features/auth/presentation/user_management_screen.dart';
import 'package:snakecare_mobile/src/features/ambulance_tracking/tracking_screen.dart';
import 'package:snakecare_mobile/src/features/hospital_dashboard/presentation/hospital_dashboard_screen.dart';
import 'package:snakecare_mobile/src/features/hospital_dashboard/presentation/hospital_doctors_screen.dart';
import 'package:snakecare_mobile/src/features/system_status/presentation/system_status_screen.dart';

/// Desktop navigation shares the existing, authenticated feature screens.
class AuthorityWorkspace extends ConsumerStatefulWidget {
  const AuthorityWorkspace({required this.session, super.key});
  final AuthSession session;

  @override
  ConsumerState<AuthorityWorkspace> createState() => _AuthorityWorkspaceState();
}

class _AuthorityWorkspaceState extends ConsumerState<AuthorityWorkspace> {
  int _selected = 0;
  bool get _government => widget.session.user.role == UserRole.governmentAdmin;

  List<(String, IconData)> get _sections => _government
      ? [
          ('Regional overview', Icons.public),
          ('Hospital verification', Icons.verified_user_outlined),
          ('Authority accounts', Icons.admin_panel_settings_outlined),
          ('Service status', Icons.monitor_heart_outlined),
        ]
      : [
          ('Operations overview', Icons.dashboard_outlined),
          ('Cases & resources', Icons.local_hospital_outlined),
          ('Ambulance operations', Icons.emergency_outlined),
          ('Service status', Icons.monitor_heart_outlined),
          ('Doctors & staff', Icons.badge_outlined),
        ];

  void _select(int index) => setState(() => _selected = index);

  void _goBack() {
    if (_selected != 0) {
      _select(0);
      return;
    }
    ref.read(authControllerProvider.notifier).logout();
  }

  Widget _navigation() => Container(
        width: 248,
        color: Colors.white,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 28, 24, 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.health_and_safety,
                      color: Color(0xFF1F7A4D),
                      size: 30,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'SnakeCare',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                child: Text(
                  _government ? 'GOVERNMENT AUTHORITY' : 'HOSPITAL AUTHORITY',
                  style: const TextStyle(fontSize: 11, letterSpacing: 1.2),
                ),
              ),
              for (var i = 0; i < _sections.length; i++)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Builder(
                    builder: (context) {
                      final active = _selected == i;
                      final foreground =
                          active ? Colors.white : const Color(0xFF263238);
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        decoration: BoxDecoration(
                          color: active
                              ? const Color(0xFF1F7A4D)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          selected: active,
                          selectedColor: foreground,
                          textColor: foreground,
                          iconColor: foreground,
                          tileColor: Colors.transparent,
                          selectedTileColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          leading: Icon(_sections[i].$2),
                          title: Text(
                            _sections[i].$1,
                            style: TextStyle(
                              color: foreground,
                              fontWeight:
                                  active ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                          onTap: () {
                            _select(i);
                            if (MediaQuery.sizeOf(context).width < 1000) {
                              Navigator.pop(context);
                            }
                          },
                        ),
                      );
                    },
                  ),
                ),
              const Spacer(),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Sign out'),
                onTap: ref.read(authControllerProvider.notifier).logout,
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      );

  Widget _overview() => SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _government ? 'Regional coordination' : 'Hospital operations',
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Text(
              _government
                  ? 'Review hospital identities and authority access across the network.'
                  : 'Coordinate incoming cases, hospital resources and your ambulance team.',
            ),
            const SizedBox(height: 28),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth > 850
                    ? (constraints.maxWidth - 32) / 3
                    : constraints.maxWidth;
                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (var i = 1; i < _sections.length; i++)
                      SizedBox(
                        width: width,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  _sections[i].$2,
                                  size: 30,
                                  color: const Color(0xFF1F7A4D),
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  _sections[i].$1,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                OutlinedButton.icon(
                                  onPressed: () => _select(i),
                                  icon: const Icon(Icons.arrow_forward),
                                  label: const Text('Open workspace'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 28),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      color: Color(0xFF1F7A4D),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        _government
                            ? 'Hospital teams manage their own ambulance drivers and trip assignments. Government access is reserved for oversight and hospital verification.'
                            : 'Ambulance assignments are limited to your hospital and approved drivers. Review incoming requests in the ambulance workspace.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _content() {
    if (_selected == 4 && !_government) {
      return HospitalDoctorsScreen(accessToken: widget.session.accessToken);
    }
    if (_selected == 0) return _overview();
    if (_selected == 1) {
      return HospitalDashboardScreen(
        accessToken: widget.session.accessToken,
        role: widget.session.user.role,
      );
    }
    if (_selected == 2) {
      return _government
          ? UserManagementScreen(
              accessToken: widget.session.accessToken,
              currentUserId: widget.session.user.id,
            )
          : TrackingScreen(
              accessToken: widget.session.accessToken,
              portal: TrackingPortal.hospital,
            );
    }
    return const SystemStatusScreen();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        scaffoldBackgroundColor: const Color(0xFFF9F9FF),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1F7A4D)),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF111C2D),
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
      ),
      child: Scaffold(
        drawer: wide ? null : Drawer(child: _navigation()),
        body: Row(
          children: [
            if (wide) _navigation(),
            Expanded(
              child: Column(
                children: [
                  AppBar(
                    automaticallyImplyLeading: false,
                    leadingWidth: wide ? 56 : 104,
                    leading: Row(
                      children: [
                        if (!wide)
                          Builder(
                            builder: (context) => IconButton(
                              tooltip: 'Open navigation',
                              icon: const Icon(Icons.menu),
                              onPressed: () =>
                                  Scaffold.of(context).openDrawer(),
                            ),
                          ),
                        IconButton(
                          tooltip: _selected == 0
                              ? 'Back to sign in'
                              : 'Back to overview',
                          icon: const Icon(Icons.arrow_back),
                          onPressed: _goBack,
                        ),
                      ],
                    ),
                    title: Text(_sections[_selected].$1),
                    actions: [
                      Padding(
                        padding: const EdgeInsets.only(right: 24),
                        child: Center(
                          child: Text(
                            widget.session.user.name ?? 'Authority workspace',
                          ),
                        ),
                      ),
                    ],
                  ),
                  Expanded(child: _content()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
