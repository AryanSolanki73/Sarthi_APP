import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../auth/admin_auth_service.dart';
import '../models/admin_role.dart';
import '../models/bus_schedule_model.dart';
import '../services/bus_schedule_service.dart';
import 'admin_login_screen.dart';
import 'bus_schedule_screen.dart';
import 'student_management_screen.dart';
import 'transit_management_screens.dart';

const _busGreen = Color(0xFF1D6F42);
const _busMint = Color(0xFFE8F5E9);
const _ink = Color(0xFF18231F);
const _muted = Color(0xFF7B8983);
const _line = Color(0xFFE7ECE9);
const _pageBackground = Color(0xFFF5F7F6);

/// Dedicated dashboard tailored specifically for Bus Administrators.
class BusAdminDashboardScreen extends StatefulWidget {
  const BusAdminDashboardScreen({super.key, this.adminProfile, this.firestore});

  final AdminProfile? adminProfile;
  final FirebaseFirestore? firestore;

  @override
  State<BusAdminDashboardScreen> createState() =>
      _BusAdminDashboardScreenState();
}

class _BusAdminDashboardScreenState extends State<BusAdminDashboardScreen> {
  late final FirebaseFirestore? _firestore;
  final _scheduleService = BusScheduleService();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  late Future<_BusMetricsData> _metricsFuture;
  late AdminProfile _profile;

  @override
  void initState() {
    super.initState();
    _firestore =
        widget.firestore ??
        (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);
    _profile =
        widget.adminProfile ??
        AdminProfile(
          uid: Firebase.apps.isNotEmpty
              ? (FirebaseAuth.instance.currentUser?.uid ?? 'bus_admin')
              : 'bus_admin',
          email: Firebase.apps.isNotEmpty
              ? (FirebaseAuth.instance.currentUser?.email ??
                    'bus.admin@iitrpr.ac.in')
              : 'bus.admin@iitrpr.ac.in',
          role: AdminRole.busAdmin,
          name: 'Bus Administrator',
        );
    _metricsFuture = _loadMetrics();
  }

  Future<int?> _safeCount(Query<Map<String, dynamic>>? query) async {
    if (query == null) return null;
    try {
      final result = await query.count().get();
      return result.count;
    } catch (_) {
      return null;
    }
  }

  Future<_BusMetricsData> _loadMetrics() async {
    final todayDayId = OfficialBusScheduleData.dayIdForDate(DateTime.now());
    final firestore = _firestore;

    final results = await Future.wait([
      _safeCount(
        firestore?.collection('buses').where('isActive', isEqualTo: true),
      ),
      _safeCount(firestore?.collection('buses')),
      _safeCount(firestore?.collection('tickets')),
      _scheduleService
          .getScheduleForDay(todayDayId)
          .catchError(
            (_) =>
                OfficialBusScheduleData.allDefaultSchedules[todayDayId] ??
                OfficialBusScheduleData.mondaySchedule,
          ),
    ]);

    final activeBuses = results[0] as int?;
    final totalBuses = results[1] as int?;
    final totalTickets = results[2] as int?;
    final schedule = results[3] as DayBusSchedule;
    final scheduledTripsCount = schedule.trips.where((t) => t.isActive).length;

    return _BusMetricsData(
      activeBuses: activeBuses,
      totalBuses: totalBuses,
      totalTickets: totalTickets,
      scheduledTripsCount: scheduledTripsCount,
      todaySchedule: schedule,
    );
  }

  void _refresh() {
    setState(() {
      _metricsFuture = _loadMetrics();
    });
  }

  Future<void> _signOut() async {
    await AdminAuthService().signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const AdminLoginScreen()),
      (route) => false,
    );
  }

  void _openBusSchedules() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const BusScheduleScreen()));
  }

  void _openBusFleet() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const BusManagementScreen()),
    );
  }

  void _openTickets() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const TicketManagementScreen()),
    );
  }

  void _openStudents() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const StudentManagementScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showSidebar = constraints.maxWidth >= 1000;
        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: _pageBackground,
          drawer: showSidebar
              ? null
              : Drawer(
                  backgroundColor: Colors.white,
                  surfaceTintColor: Colors.transparent,
                  child: SafeArea(
                    child: _BusSidebar(
                      profile: _profile,
                      onOpenBusSchedules: () {
                        Navigator.of(context).pop();
                        _openBusSchedules();
                      },
                      onOpenBusFleet: () {
                        Navigator.of(context).pop();
                        _openBusFleet();
                      },
                      onOpenTickets: () {
                        Navigator.of(context).pop();
                        _openTickets();
                      },
                      onOpenStudents: () {
                        Navigator.of(context).pop();
                        _openStudents();
                      },
                      isDrawer: true,
                      onClose: () => Navigator.of(context).pop(),
                      onSignOut: () {
                        Navigator.of(context).pop();
                        _signOut();
                      },
                    ),
                  ),
                ),
          body: Row(
            children: [
              if (showSidebar)
                _BusSidebar(
                  profile: _profile,
                  onOpenBusSchedules: _openBusSchedules,
                  onOpenBusFleet: _openBusFleet,
                  onOpenTickets: _openTickets,
                  onOpenStudents: _openStudents,
                ),
              Expanded(
                child: Column(
                  children: [
                    _BusTopBar(
                      profile: _profile,
                      onSignOut: _signOut,
                      showMenuButton: !showSidebar,
                      onOpenSidebar: () =>
                          _scaffoldKey.currentState?.openDrawer(),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          showSidebar ? 24 : 16,
                          showSidebar ? 26 : 18,
                          showSidebar ? 24 : 16,
                          36,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1420),
                            child: _BusDashboardContent(
                              profile: _profile,
                              metricsFuture: _metricsFuture,
                              onRefresh: _refresh,
                              onOpenBusSchedules: _openBusSchedules,
                              onOpenBusFleet: _openBusFleet,
                              onOpenTickets: _openTickets,
                              onOpenStudents: _openStudents,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BusMetricsData {
  const _BusMetricsData({
    required this.activeBuses,
    required this.totalBuses,
    required this.totalTickets,
    required this.scheduledTripsCount,
    required this.todaySchedule,
  });

  final int? activeBuses;
  final int? totalBuses;
  final int? totalTickets;
  final int scheduledTripsCount;
  final DayBusSchedule todaySchedule;
}

class _BusTopBar extends StatelessWidget {
  const _BusTopBar({
    required this.profile,
    required this.onSignOut,
    this.showMenuButton = false,
    this.onOpenSidebar,
  });

  final AdminProfile profile;
  final VoidCallback onSignOut;
  final bool showMenuButton;
  final VoidCallback? onOpenSidebar;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 70,
      padding: EdgeInsets.symmetric(horizontal: showMenuButton ? 12 : 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _line)),
      ),
      child: Row(
        children: [
          if (showMenuButton) ...[
            IconButton(
              tooltip: 'Open navigation menu',
              icon: const Icon(Icons.menu, color: _ink),
              onPressed: onOpenSidebar,
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (MediaQuery.sizeOf(context).width >= 520)
                    const Text(
                      'Bus Workspace  /  ',
                      style: TextStyle(color: _muted),
                    ),
                  const Text(
                    'Overview',
                    style: TextStyle(color: _ink, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _busMint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.directions_bus_rounded,
                          color: _busGreen,
                          size: 13,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Bus Admin',
                          style: TextStyle(
                            color: _busGreen,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          if (MediaQuery.sizeOf(context).width >= 620) ...[
            _BusAvatar(name: profile.name, email: profile.email, size: 34),
            const SizedBox(width: 9),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: Text(
                profile.email.isNotEmpty ? profile.email : profile.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          IconButton(
            tooltip: 'Sign out',
            onPressed: onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
    );
  }
}

class _BusSidebar extends StatelessWidget {
  const _BusSidebar({
    required this.profile,
    required this.onOpenBusSchedules,
    required this.onOpenBusFleet,
    required this.onOpenTickets,
    required this.onOpenStudents,
    this.isDrawer = false,
    this.onClose,
    this.onSignOut,
  });

  final AdminProfile profile;
  final VoidCallback onOpenBusSchedules;
  final VoidCallback onOpenBusFleet;
  final VoidCallback onOpenTickets;
  final VoidCallback onOpenStudents;
  final bool isDrawer;
  final VoidCallback? onClose;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: isDrawer ? null : 248,
      decoration: BoxDecoration(
        color: Colors.white,
        border: isDrawer ? null : const Border(right: BorderSide(color: _line)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: constraints.hasBoundedHeight
                  ? BoxConstraints(minHeight: constraints.maxHeight)
                  : const BoxConstraints(),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: _busGreen,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.directions_bus_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 11),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SARTHI',
                                style: TextStyle(
                                  color: _ink,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'BUS CONTROL',
                                style: TextStyle(
                                  color: _busGreen,
                                  fontSize: 10,
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isDrawer && onClose != null)
                          IconButton(
                            tooltip: 'Close menu',
                            icon: const Icon(
                              Icons.close,
                              color: _muted,
                              size: 20,
                            ),
                            onPressed: onClose,
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Padding(
                      padding: EdgeInsets.only(left: 12, bottom: 8),
                      child: Text(
                        'BUS WORKSPACE',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 10,
                          letterSpacing: 1.3,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _BusSidebarItem(
                      icon: Icons.grid_view_rounded,
                      label: 'Overview',
                      selected: true,
                      onTap: isDrawer ? onClose : null,
                    ),
                    _BusSidebarItem(
                      icon: Icons.calendar_month_rounded,
                      label: 'Bus Schedules',
                      onTap: onOpenBusSchedules,
                    ),
                    _BusSidebarItem(
                      icon: Icons.directions_bus_outlined,
                      label: 'Bus Fleet Records',
                      onTap: onOpenBusFleet,
                    ),
                    _BusSidebarItem(
                      icon: Icons.receipt_long_outlined,
                      label: 'Tickets & Passes',
                      onTap: onOpenTickets,
                    ),
                    _BusSidebarItem(
                      icon: Icons.people_outline,
                      label: 'Student Directory',
                      onTap: onOpenStudents,
                    ),
                    const Spacer(),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7FAF8),
                        border: Border.all(color: _line),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SERVICE SCOPE',
                            style: TextStyle(
                              color: _muted,
                              fontSize: 9,
                              letterSpacing: 1,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Campus Bus Routes',
                            style: TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Official timetable w.e.f. 27-07-2026',
                            style: TextStyle(color: _muted, fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(color: _line),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _BusAvatar(
                          name: profile.name,
                          email: profile.email,
                          size: 36,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profile.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _ink,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                profile.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _muted,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (onSignOut != null)
                          IconButton(
                            tooltip: 'Sign out',
                            icon: const Icon(
                              Icons.logout,
                              color: _muted,
                              size: 18,
                            ),
                            onPressed: onSignOut,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BusSidebarItem extends StatelessWidget {
  const _BusSidebarItem({
    required this.icon,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          margin: const EdgeInsets.only(bottom: 4),
          decoration: BoxDecoration(
            color: selected ? _busMint : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(icon, color: selected ? _busGreen : _muted, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? _busGreen : _ink,
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BusDashboardContent extends StatelessWidget {
  const _BusDashboardContent({
    required this.profile,
    required this.metricsFuture,
    required this.onRefresh,
    required this.onOpenBusSchedules,
    required this.onOpenBusFleet,
    required this.onOpenTickets,
    required this.onOpenStudents,
  });

  final AdminProfile profile;
  final Future<_BusMetricsData> metricsFuture;
  final VoidCallback onRefresh;
  final VoidCallback onOpenBusSchedules;
  final VoidCallback onOpenBusFleet;
  final VoidCallback onOpenTickets;
  final VoidCallback onOpenStudents;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'BUS TRANSIT OPERATIONS',
                    style: TextStyle(
                      color: _busGreen,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Bus Operations Dashboard',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Welcome back, ${profile.name}. Manage campus bus schedules, live fleet runs, and tickets.',
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Refresh summary',
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 22),
        FutureBuilder<_BusMetricsData>(
          future: metricsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const SizedBox(
                height: 130,
                child: Center(
                  child: CircularProgressIndicator(color: _busGreen),
                ),
              );
            }
            final data = snapshot.data;
            return _BusMetricsGrid(
              items: [
                _BusMetricItem(
                  label: 'Active Buses',
                  value: data?.activeBuses,
                  hint: 'currently active on routes',
                  icon: Icons.directions_bus_rounded,
                  tint: _busMint,
                  iconColor: _busGreen,
                ),
                _BusMetricItem(
                  label: 'Registered Bus Fleet',
                  value: data?.totalBuses,
                  hint: 'total fleet records',
                  icon: Icons.commute_rounded,
                  tint: const Color(0xFFEDF4FF),
                  iconColor: const Color(0xFF3266BB),
                ),
                _BusMetricItem(
                  label: 'Today\'s Scheduled Trips',
                  value: data?.scheduledTripsCount,
                  hint:
                      '${data?.todaySchedule.dayTitle ?? 'Daily'} timetable runs',
                  icon: Icons.schedule_rounded,
                  tint: const Color(0xFFFFF5DF),
                  iconColor: const Color(0xFFA96508),
                ),
                _BusMetricItem(
                  label: 'Bus Tickets Issued',
                  value: data?.totalTickets,
                  hint: 'passenger bookings',
                  icon: Icons.receipt_long_rounded,
                  tint: const Color(0xFFF2EDFF),
                  iconColor: const Color(0xFF7C57BD),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        _BusOperationsPanels(
          onOpenBusFleet: onOpenBusFleet,
          onOpenBusSchedules: onOpenBusSchedules,
          onOpenTickets: onOpenTickets,
        ),
        const SizedBox(height: 24),
        _BusManagementSection(
          onOpenBusSchedules: onOpenBusSchedules,
          onOpenBusFleet: onOpenBusFleet,
          onOpenTickets: onOpenTickets,
          onOpenStudents: onOpenStudents,
        ),
      ],
    );
  }
}

class _BusMetricItem {
  const _BusMetricItem({
    required this.label,
    required this.value,
    required this.hint,
    required this.icon,
    required this.tint,
    required this.iconColor,
  });

  final String label;
  final int? value;
  final String hint;
  final IconData icon;
  final Color tint;
  final Color iconColor;
}

class _BusMetricsGrid extends StatelessWidget {
  const _BusMetricsGrid({required this.items});

  final List<_BusMetricItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1050
            ? 4
            : constraints.maxWidth >= 560
            ? 2
            : 1;
        const gap = 13.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: items
              .map(
                (item) => SizedBox(
                  width: width,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 136),
                    padding: const EdgeInsets.all(17),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: _line),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0A203B2B),
                          blurRadius: 20,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.label,
                                style: const TextStyle(
                                  color: _muted,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            Container(
                              width: 35,
                              height: 35,
                              decoration: BoxDecoration(
                                color: item.tint,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(
                                item.icon,
                                color: item.iconColor,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          item.value?.toString() ?? 'Unavailable',
                          style: TextStyle(
                            color: item.value == null ? _muted : _ink,
                            fontSize: item.value == null ? 17 : 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.value == null
                              ? 'Could not load count'
                              : item.hint,
                          style: const TextStyle(color: _muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _BusOperationsPanels extends StatelessWidget {
  const _BusOperationsPanels({
    required this.onOpenBusFleet,
    required this.onOpenBusSchedules,
    required this.onOpenTickets,
  });

  final VoidCallback onOpenBusFleet;
  final VoidCallback onOpenBusSchedules;
  final VoidCallback onOpenTickets;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fleetPanel = _ActiveBusFleetPanel(onViewAll: onOpenBusFleet);
        final ticketsPanel = _RecentTicketsPanel(onViewAll: onOpenTickets);

        if (constraints.maxWidth < 880) {
          return Column(
            children: [fleetPanel, const SizedBox(height: 14), ticketsPanel],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: fleetPanel),
            const SizedBox(width: 15),
            Expanded(flex: 2, child: ticketsPanel),
          ],
        );
      },
    );
  }
}

class _ActiveBusFleetPanel extends StatelessWidget {
  const _ActiveBusFleetPanel({required this.onViewAll});

  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _line),
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.all(24),
        child: const Center(
          child: Text(
            'Bus fleet records offline.',
            style: TextStyle(color: _muted, fontSize: 11),
          ),
        ),
      );
    }

    final stream = FirebaseFirestore.instance
        .collection('buses')
        .limit(5)
        .snapshots();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Row(
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bus Fleet Records',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Active buses and route assignments',
                      style: TextStyle(color: _muted, fontSize: 10),
                    ),
                  ],
                ),
                const Spacer(),
                TextButton(
                  onPressed: onViewAll,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: _busGreen,
                  ),
                  child: const Text('View all', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: _line),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: stream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'Fleet records unavailable',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ),
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                  height: 120,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: _busGreen,
                      strokeWidth: 2,
                    ),
                  ),
                );
              }
              final docs = snapshot.data?.docs ?? [];
              if (docs.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'No bus records found. Publish a schedule or add buses.',
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                  ),
                );
              }

              return Column(
                children: docs.map((doc) {
                  final data = doc.data();
                  final reg = data['registrationNumber']?.toString() ?? doc.id;
                  final route =
                      data['route']?.toString() ?? 'Route not specified';
                  final departure =
                      data['departureTime']?.toString() ?? '--:--';
                  final isActive = data['isActive'] == true;

                  return ListTile(
                    dense: true,
                    leading: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: isActive ? _busMint : const Color(0xFFF3F5F4),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        Icons.directions_bus_rounded,
                        color: isActive ? _busGreen : _muted,
                        size: 18,
                      ),
                    ),
                    title: Text(
                      reg,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: _ink,
                      ),
                    ),
                    subtitle: Text(
                      '$route · Departs: $departure',
                      style: const TextStyle(color: _muted, fontSize: 10),
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isActive ? _busMint : const Color(0xFFF3F5F4),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isActive ? 'Active' : 'Inactive',
                        style: TextStyle(
                          color: isActive ? _busGreen : _muted,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RecentTicketsPanel extends StatelessWidget {
  const _RecentTicketsPanel({required this.onViewAll});

  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _line),
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.all(24),
        child: const Center(
          child: Text(
            'Recent ticket records offline.',
            style: TextStyle(color: _muted, fontSize: 11),
          ),
        ),
      );
    }

    final stream = FirebaseFirestore.instance
        .collection('tickets')
        .limit(5)
        .snapshots();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Row(
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recent Tickets',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Latest passenger passes & bookings',
                      style: TextStyle(color: _muted, fontSize: 10),
                    ),
                  ],
                ),
                const Spacer(),
                TextButton(
                  onPressed: onViewAll,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: _busGreen,
                  ),
                  child: const Text('View all', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: _line),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: stream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'Tickets unavailable',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ),
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                  height: 120,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: _busGreen,
                      strokeWidth: 2,
                    ),
                  ),
                );
              }
              final docs = snapshot.data?.docs ?? [];
              if (docs.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'No recent tickets found.',
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                  ),
                );
              }

              return Column(
                children: docs.map((doc) {
                  final data = doc.data();
                  final user =
                      data['userName']?.toString() ??
                      data['userEmail']?.toString() ??
                      'Student';
                  final route =
                      data['busRoute']?.toString() ??
                      data['route']?.toString() ??
                      'Transit Route';
                  final status = data['status']?.toString() ?? 'Confirmed';

                  return ListTile(
                    dense: true,
                    leading: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2EDFF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        color: Color(0xFF7C57BD),
                        size: 16,
                      ),
                    ),
                    title: Text(
                      user,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                        color: _ink,
                      ),
                    ),
                    subtitle: Text(
                      route,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 10),
                    ),
                    trailing: Text(
                      status,
                      style: const TextStyle(
                        color: _busGreen,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BusManagementSection extends StatelessWidget {
  const _BusManagementSection({
    required this.onOpenBusSchedules,
    required this.onOpenBusFleet,
    required this.onOpenTickets,
    required this.onOpenStudents,
  });

  final VoidCallback onOpenBusSchedules;
  final VoidCallback onOpenBusFleet;
  final VoidCallback onOpenTickets;
  final VoidCallback onOpenStudents;

  @override
  Widget build(BuildContext context) {
    final items = [
      _BusManagementCardData(
        title: 'Bus Schedules & Timetable',
        subtitle: 'Official IIT Ropar timetable, edit trips, publish weekly',
        icon: Icons.calendar_month_rounded,
        onTap: onOpenBusSchedules,
      ),
      _BusManagementCardData(
        title: 'Bus Fleet Management',
        subtitle: 'View buses, registration numbers, routes, and capacities',
        icon: Icons.directions_bus_rounded,
        onTap: onOpenBusFleet,
      ),
      _BusManagementCardData(
        title: 'Bus Tickets & Passes',
        subtitle: 'Review student tickets, bookings, and active bus passes',
        icon: Icons.receipt_long_rounded,
        onTap: onOpenTickets,
      ),
      _BusManagementCardData(
        title: 'Student Transit Directory',
        subtitle: 'View registered students utilizing campus bus services',
        icon: Icons.people_outline,
        onTap: onOpenStudents,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Bus Management Modules',
          style: TextStyle(
            color: _ink,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Administrative tools for operating the campus bus transit network.',
          style: TextStyle(color: _muted, fontSize: 11),
        ),
        const SizedBox(height: 13),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 950 ? 2 : 1;
            const gap = 12.0;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: items
                  .map(
                    (item) => SizedBox(
                      width: width,
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          onTap: item.onTap,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              border: Border.all(color: _line),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: _busMint,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Icon(
                                    item.icon,
                                    color: _busGreen,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        style: const TextStyle(
                                          color: _ink,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        item.subtitle,
                                        style: const TextStyle(
                                          color: _muted,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  color: _busGreen,
                                  size: 14,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _BusManagementCardData {
  const _BusManagementCardData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
}

class _BusAvatar extends StatelessWidget {
  const _BusAvatar({
    required this.name,
    required this.email,
    required this.size,
  });

  final String name;
  final String email;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letter = name.isNotEmpty
        ? name[0].toUpperCase()
        : (email.isNotEmpty ? email[0].toUpperCase() : 'B');
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: _busMint, shape: BoxShape.circle),
      child: Text(
        letter,
        style: const TextStyle(
          color: _busGreen,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
  }
}
