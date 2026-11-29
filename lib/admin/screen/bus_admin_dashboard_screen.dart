import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../auth/admin_auth_service.dart';
import '../models/admin_role.dart';
import '../models/bus_schedule_model.dart';
import '../services/bus_schedule_service.dart';
import 'admin_dashboard_screen.dart';
import 'admin_login_screen.dart';
import 'bus_schedule_screen.dart';
import 'ev_admin_dashboard_screen.dart';
import 'student_management_screen.dart';
import 'transit_management_screens.dart';
import '../widgets/admin_collapsible_sidebar.dart';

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

  Future<QuerySnapshot<Map<String, dynamic>>?> _safeGet(
    Query<Map<String, dynamic>>? query,
  ) async {
    if (query == null) return null;
    try {
      return await query.get();
    } catch (_) {
      return null;
    }
  }

  Future<_BusMetricsData> _loadMetrics() async {
    final todayDayId = OfficialBusScheduleData.dayIdForDate(DateTime.now());
    final firestore = _firestore;

    final results = await Future.wait([
      _safeGet(firestore?.collection('buses')),
      _safeGet(firestore?.collection('users')),
      _scheduleService
          .getScheduleForDay(todayDayId)
          .catchError(
            (_) =>
                OfficialBusScheduleData.allDefaultSchedules[todayDayId] ??
                OfficialBusScheduleData.mondaySchedule,
          ),
    ]);

    final busesSnap = results[0] as QuerySnapshot<Map<String, dynamic>>?;
    final usersSnap = results[1] as QuerySnapshot<Map<String, dynamic>>?;
    final schedule = results[2] as DayBusSchedule;

    int? totalBuses;
    int? unassignedBuses;
    if (busesSnap != null) {
      final uniqueByReg = <String, bool>{};
      for (final d in busesSnap.docs) {
        final rawReg = (d.data()['registrationNumber'] ?? d.id).toString().trim();
        final key = rawReg.isNotEmpty ? rawReg.toUpperCase() : d.id;
        final hasDriver =
            (d.data()['driverName'] ?? '').toString().trim().isNotEmpty;
        uniqueByReg[key] = (uniqueByReg[key] ?? false) || hasDriver;
      }
      totalBuses = uniqueByReg.length;
      unassignedBuses = uniqueByReg.values.where((has) => !has).length;
    }

    final int? totalBusDrivers = usersSnap?.docs.where((d) {
      final data = d.data();
      final driverType = (data['driverType'] ?? '').toString().toLowerCase();
      final serviceType = (data['serviceType'] ?? '').toString().toLowerCase();
      final role = (data['role'] ?? '').toString().toLowerCase();
      return driverType == 'bus' ||
          serviceType == 'bus' ||
          role == 'bus_driver';
    }).length;

    final scheduledTripsCount = schedule.trips.where((t) => t.isActive).length;

    return _BusMetricsData(
      totalBuses: totalBuses,
      unassignedBuses: unassignedBuses,
      totalBusDrivers: totalBusDrivers,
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

  bool _isSidebarCollapsed = false;

  void _toggleSidebar() {
    setState(() => _isSidebarCollapsed = !_isSidebarCollapsed);
  }

  void _openBusSchedules() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BusScheduleScreen(adminProfile: _profile),
      ),
    );
  }

  void _openBusFleet() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BusManagementScreen(adminProfile: _profile),
      ),
    );
  }

  void _openTickets() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TicketManagementScreen(adminProfile: _profile),
      ),
    );
  }

  void _openStudents() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudentManagementScreen(adminProfile: _profile),
      ),
    );
  }

  void _openCartLocations() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CartLocationManagementScreen(adminProfile: _profile),
      ),
    );
  }

  void _openRides() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RideManagementScreen(adminProfile: _profile),
      ),
    );
  }

  void _openDrivers() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DriverManagementScreen(
          adminProfile: _profile,
          serviceTypeFilter:
              _profile.role == AdminRole.superAdmin ? null : 'bus',
        ),
      ),
    );
  }

  void _openOverview() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminDashboardScreen(adminProfile: _profile),
      ),
    );
  }

  void _openEvAdminDashboard() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EvAdminDashboardScreen(adminProfile: _profile),
      ),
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
                  child: AdminCollapsibleSidebar(
                    profile: _profile,
                    currentSection: AdminSidebarSection.busDashboard,
                    isDrawer: true,
                    onClose: () => Navigator.of(context).pop(),
                    onSignOut: _signOut,
                    onOpenOverview: _profile.role == AdminRole.superAdmin
                        ? _openOverview
                        : null,
                    onOpenBusDashboard: () {},
                    onOpenEvDashboard: _profile.role == AdminRole.superAdmin
                        ? _openEvAdminDashboard
                        : null,
                    onOpenBusSchedules: _openBusSchedules,
                    onOpenBusFleet: _openBusFleet,
                    onOpenCartLocations: _openCartLocations,
                    onOpenRides: _openRides,
                    onOpenTickets: _openTickets,
                    onOpenStudents: _openStudents,
                    onOpenDrivers: _openDrivers,
                  ),
                ),
          body: Row(
            children: [
              if (showSidebar)
                AdminCollapsibleSidebar(
                  profile: _profile,
                  currentSection: AdminSidebarSection.busDashboard,
                  isCollapsed: _isSidebarCollapsed,
                  onToggleCollapse: _toggleSidebar,
                  onSignOut: _signOut,
                  onOpenOverview: _profile.role == AdminRole.superAdmin
                      ? _openOverview
                      : null,
                  onOpenBusDashboard: () {},
                  onOpenEvDashboard: _profile.role == AdminRole.superAdmin
                      ? _openEvAdminDashboard
                      : null,
                  onOpenBusSchedules: _openBusSchedules,
                  onOpenBusFleet: _openBusFleet,
                  onOpenCartLocations: _openCartLocations,
                  onOpenRides: _openRides,
                  onOpenTickets: _openTickets,
                  onOpenStudents: _openStudents,
                  onOpenDrivers: _openDrivers,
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
                      onToggleSidebar: _toggleSidebar,
                      isSidebarCollapsed: _isSidebarCollapsed,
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
                              onOpenDrivers: _openDrivers,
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
    required this.totalBuses,
    required this.unassignedBuses,
    required this.totalBusDrivers,
    required this.scheduledTripsCount,
    required this.todaySchedule,
  });

  final int? totalBuses;
  final int? unassignedBuses;
  final int? totalBusDrivers;
  final int scheduledTripsCount;
  final DayBusSchedule todaySchedule;
}

class _BusTopBar extends StatelessWidget {
  const _BusTopBar({
    required this.profile,
    required this.onSignOut,
    this.showMenuButton = false,
    this.onOpenSidebar,
    this.onToggleSidebar,
    this.isSidebarCollapsed = false,
  });

  final AdminProfile profile;
  final VoidCallback onSignOut;
  final bool showMenuButton;
  final VoidCallback? onOpenSidebar;
  final VoidCallback? onToggleSidebar;
  final bool isSidebarCollapsed;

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
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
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
          ),
          const SizedBox(width: 12),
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

class _BusDashboardContent extends StatelessWidget {
  const _BusDashboardContent({
    required this.profile,
    required this.metricsFuture,
    required this.onRefresh,
    required this.onOpenBusSchedules,
    required this.onOpenBusFleet,
    required this.onOpenTickets,
    required this.onOpenStudents,
    required this.onOpenDrivers,
  });

  final AdminProfile profile;
  final Future<_BusMetricsData> metricsFuture;
  final VoidCallback onRefresh;
  final VoidCallback onOpenBusSchedules;
  final VoidCallback onOpenBusFleet;
  final VoidCallback onOpenTickets;
  final VoidCallback onOpenStudents;
  final VoidCallback onOpenDrivers;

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
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _BusMetricsGrid(
                  items: [
                    _BusMetricItem(
                      label: 'Total Buses in Campus',
                      value: data?.totalBuses,
                      hint: 'total campus bus fleet',
                      icon: Icons.directions_bus_rounded,
                      tint: _busMint,
                      iconColor: _busGreen,
                    ),
                    _BusMetricItem(
                      label: 'Unassigned Buses',
                      value: data?.unassignedBuses,
                      hint: 'buses awaiting driver',
                      icon: Icons.commute_rounded,
                      tint: const Color(0xFFEDF4FF),
                      iconColor: const Color(0xFF3266BB),
                    ),
                    _BusMetricItem(
                      label: 'Total Bus Drivers',
                      value: data?.totalBusDrivers,
                      hint: 'bus drivers available',
                      icon: Icons.badge_outlined,
                      tint: const Color(0xFFF2EDFF),
                      iconColor: const Color(0xFF7C57BD),
                    ),
                    _BusMetricItem(
                      label: 'Today\'s Schedules',
                      value: data?.scheduledTripsCount,
                      hint:
                          '${data?.todaySchedule.dayTitle ?? 'Daily'} timetable runs',
                      icon: Icons.schedule_rounded,
                      tint: const Color(0xFFFFF5DF),
                      iconColor: const Color(0xFFA96508),
                    ),
                  ],
                ),
                if (data != null) ...[
                  const SizedBox(height: 20),
                  _TodaySchedulesAssignPanel(
                    schedule: data.todaySchedule,
                    onViewAll: onOpenBusSchedules,
                    onAssignTrip: (trip) {
                      showDialog<void>(
                        context: context,
                        builder: (ctx) => AssignBusToTripDialog(
                          trip: trip,
                          onAssign: (reg, seats, driverName, driverPhone) async {
                            final messenger = ScaffoldMessenger.of(context);
                            final updatedTrips = data.todaySchedule.trips.map((t) {
                              if (t.id == trip.id) {
                                return t.copyWith(
                                  registrationNumber: reg,
                                  totalSeats: seats,
                                  availableSeats: seats,
                                  driverName: driverName,
                                  driverPhone: driverPhone,
                                );
                              }
                              return t;
                            }).toList();
                            final updated = data.todaySchedule.copyWith(
                              trips: updatedTrips,
                            );
                            if (Firebase.apps.isNotEmpty) {
                              try {
                                await BusScheduleService().saveSchedule(updated);
                                if (driverName != null && driverName.isNotEmpty) {
                                  final userQ = await FirebaseFirestore.instance
                                      .collection('users')
                                      .where('name', isEqualTo: driverName)
                                      .limit(1)
                                      .get();
                                  if (userQ.docs.isNotEmpty) {
                                    await userQ.docs.first.reference.update({
                                      'assignedVehicle': reg,
                                    });
                                  }
                                }
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Saved $reg${driverName?.isNotEmpty == true ? ' ($driverName)' : ''} to Firestore.',
                                    ),
                                    backgroundColor: _busGreen,
                                  ),
                                );
                              } catch (e) {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text('Failed to save to Firestore: $e'),
                                    backgroundColor: const Color(0xFFBA1A1A),
                                  ),
                                );
                              }
                            }
                            onRefresh();
                          },
                        ),
                      );
                    },
                  ),
                ],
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
          onOpenDrivers: onOpenDrivers,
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

    final stream = FirebaseFirestore.instance.collection('buses').snapshots();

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

              final grouped = <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};
              for (final doc in docs) {
                final rawReg =
                    (doc.data()['registrationNumber'] ?? doc.id).toString().trim();
                final key = rawReg.isNotEmpty ? rawReg.toUpperCase() : doc.id;
                grouped.putIfAbsent(key, () => []).add(doc);
              }

              return Column(
                children: grouped.entries.take(5).map((entry) {
                  final group = entry.value;
                  final data = group.first.data();
                  final reg = data['registrationNumber']?.toString() ?? group.first.id;
                  final isActive = group.any((d) => d.data()['isActive'] == true);
                  final assignedDriver = group
                      .map((d) => (d.data()['driverName'] ?? '').toString().trim())
                      .firstWhere((n) => n.isNotEmpty, orElse: () => 'Unassigned');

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
                      'Used on ${group.length} ${group.length == 1 ? 'trip' : 'trips'} · Driver: $assignedDriver',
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
    required this.onOpenDrivers,
  });

  final VoidCallback onOpenBusSchedules;
  final VoidCallback onOpenBusFleet;
  final VoidCallback onOpenTickets;
  final VoidCallback onOpenStudents;
  final VoidCallback onOpenDrivers;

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
        title: 'Bus Drivers & Credentials',
        subtitle: 'Create bus driver email/password accounts and assign buses',
        icon: Icons.badge_outlined,
        onTap: onOpenDrivers,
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

class _TodaySchedulesAssignPanel extends StatelessWidget {
  const _TodaySchedulesAssignPanel({
    required this.schedule,
    required this.onViewAll,
    required this.onAssignTrip,
  });

  final DayBusSchedule schedule;
  final VoidCallback onViewAll;
  final void Function(ScheduledTrip trip) onAssignTrip;

  @override
  Widget build(BuildContext context) {
    final activeTrips = schedule.trips.where((t) => t.isActive).toList();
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
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Today\'s Schedules (${schedule.dayTitle})',
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Assign a bus and driver directly to today\'s trips',
                        style: TextStyle(color: _muted, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: onViewAll,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: _busGreen,
                  ),
                  child: const Text('Full Timetable', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: _line),
          if (activeTrips.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'No active trips scheduled for today.',
                  style: TextStyle(color: _muted, fontSize: 11),
                ),
              ),
            )
          else
            ...activeTrips.take(5).map((trip) {
              final driverLabel = trip.driverName?.isNotEmpty == true
                  ? trip.driverName!
                  : 'Unassigned driver';
              return ListTile(
                dense: true,
                leading: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _busMint,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    'T${trip.tripNumber}',
                    style: const TextStyle(
                      color: _busGreen,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
                title: Text(
                  trip.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: _ink,
                  ),
                ),
                subtitle: Text(
                  '${trip.departureTime} · ${trip.registrationNumber} · $driverLabel',
                  style: const TextStyle(color: _muted, fontSize: 10),
                ),
                trailing: OutlinedButton.icon(
                  onPressed: () => onAssignTrip(trip),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: _busGreen,
                    side: const BorderSide(color: _busGreen),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  ),
                  icon: const Icon(Icons.assignment_ind_outlined, size: 13),
                  label: const Text(
                    'Assign',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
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
