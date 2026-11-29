import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/ride_request.dart';
import '../../services/user_notification_service.dart';
import '../auth/admin_auth_service.dart';
import '../models/admin_role.dart';
import '../widgets/admin_collapsible_sidebar.dart';
import 'admin_dashboard_screen.dart';
import 'admin_login_screen.dart';
import 'bus_admin_dashboard_screen.dart';
import 'bus_schedule_screen.dart';
import 'student_management_screen.dart';
import 'transit_management_screens.dart';

const _evTeal = Color(0xFF0F766E);
const _evMint = Color(0xFFE6FFFA);
const _ink = Color(0xFF18231F);
const _muted = Color(0xFF7B8983);
const _line = Color(0xFFE7ECE9);
const _pageBackground = Color(0xFFF5F7F6);

/// Dedicated dashboard tailored specifically for EV Cart Administrators.
class EvAdminDashboardScreen extends StatefulWidget {
  const EvAdminDashboardScreen({super.key, this.adminProfile, this.firestore});

  final AdminProfile? adminProfile;
  final FirebaseFirestore? firestore;

  @override
  State<EvAdminDashboardScreen> createState() => _EvAdminDashboardScreenState();
}

class _EvAdminDashboardScreenState extends State<EvAdminDashboardScreen> {
  late final FirebaseFirestore? _firestore;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  late Future<_EvMetricsData> _metricsFuture;
  late AdminProfile _profile;
  bool _isSidebarCollapsed = false;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _pendingRidesSub;
  final Set<String> _knownPendingRideIds = <String>{};
  bool _initializedPendingWatch = false;

  void _toggleSidebar() {
    setState(() {
      _isSidebarCollapsed = !_isSidebarCollapsed;
    });
  }

  void _openOverview() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminDashboardScreen(
          adminProfile: _profile.copyWith(role: AdminRole.superAdmin),
        ),
      ),
    );
  }

  void _openBusAdminDashboard() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BusAdminDashboardScreen(
          adminProfile: _profile.copyWith(role: AdminRole.busAdmin),
        ),
      ),
    );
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
              ? (FirebaseAuth.instance.currentUser?.uid ?? 'ev_admin')
              : 'ev_admin',
          email: Firebase.apps.isNotEmpty
              ? (FirebaseAuth.instance.currentUser?.email ??
                    'ev.admin@iitrpr.ac.in')
              : 'ev.admin@iitrpr.ac.in',
          role: AdminRole.evAdmin,
          name: 'EV Cart Administrator',
        );
    _metricsFuture = _loadMetrics();
    UserNotificationService.initialize();
    _startPendingRideListener();
  }

  @override
  void dispose() {
    _pendingRidesSub?.cancel();
    super.dispose();
  }

  void _startPendingRideListener() {
    final firestore = _firestore;
    if (firestore == null) return;
    _pendingRidesSub = firestore
        .collection('rides')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .listen((snap) {
      final currentIds = snap.docs.map((d) => d.id).toSet();
      if (!_initializedPendingWatch) {
        _knownPendingRideIds.addAll(currentIds);
        _initializedPendingWatch = true;
        return;
      }

      final newDocs = snap.docs
          .where((d) => !_knownPendingRideIds.contains(d.id))
          .toList();
      _knownPendingRideIds
        ..clear()
        ..addAll(currentIds);

      if (newDocs.isNotEmpty && mounted) {
        SystemSound.play(SystemSoundType.alert);
        HapticFeedback.heavyImpact();
        _refresh();
        for (final doc in newDocs) {
          final r = RideRequest.fromDoc(doc);
          final purposePart = r.formattedPurpose.isNotEmpty
              ? ' · Purpose: ${r.formattedPurpose}'
              : '';
          UserNotificationService.showDestinationReachedNotification(
            id: doc.id.hashCode,
            title: 'New EV Cart Request',
            body: '${r.userName}: ${r.pickup} → ${r.drop}$purposePart',
          );
        }
        final firstDoc = newDocs.first;
        final ride = RideRequest.fromDoc(firstDoc);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: _evTeal,
            duration: const Duration(seconds: 6),
            content: Text(
              'New EV Cart Request from ${ride.userName}: ${ride.pickup} → ${ride.drop}',
            ),
            action: SnackBarAction(
              label: 'Approve & Assign',
              textColor: Colors.white,
              onPressed: () {
                showDialog<void>(
                  context: context,
                  builder: (_) => ApproveAssignRideDialog(
                    rideId: firstDoc.id,
                    ride: ride,
                    onSaved: _refresh,
                  ),
                );
              },
            ),
          ),
        );
      }
    }, onError: (_) {});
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

  Future<_EvMetricsData> _loadMetrics() async {
    final firestore = _firestore;

    final results = await Future.wait([
      _safeGet(firestore?.collection('locations')),
      _safeGet(firestore?.collection('users')),
      _safeCount(
        firestore
            ?.collection('rides')
            .where(
              'status',
              whereIn: const ['pending', 'accepted', 'in_progress'],
            ),
      ),
    ]);

    final cartsSnap = results[0] as QuerySnapshot<Map<String, dynamic>>?;
    final usersSnap = results[1] as QuerySnapshot<Map<String, dynamic>>?;
    final activeRides = results[2] as int?;

    final int? totalCarts = cartsSnap?.docs.length;
    final int? unassignedCarts = cartsSnap?.docs.where((d) {
      final driver = (d.data()['driverName'] ?? '').toString().trim();
      return driver.isEmpty;
    }).length;

    final int? totalCartDrivers = usersSnap?.docs.where((d) {
      final data = d.data();
      final driverType = (data['driverType'] ?? '').toString().toLowerCase();
      final serviceType = (data['serviceType'] ?? '').toString().toLowerCase();
      final role = (data['role'] ?? '').toString().toLowerCase();
      return driverType == 'cart' ||
          driverType == 'ev' ||
          serviceType == 'ev' ||
          role == 'ev_driver';
    }).length;

    return _EvMetricsData(
      totalCarts: totalCarts,
      unassignedCarts: unassignedCarts,
      totalCartDrivers: totalCartDrivers,
      activeRides: activeRides,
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

  void _openStudents() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudentManagementScreen(adminProfile: _profile),
      ),
    );
  }

  void _openDrivers() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DriverManagementScreen(
          adminProfile: _profile,
          serviceTypeFilter: _profile.role == AdminRole.superAdmin
              ? null
              : 'ev',
        ),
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
                    currentSection: AdminSidebarSection.evDashboard,
                    isDrawer: true,
                    onClose: () => Navigator.of(context).pop(),
                    onSignOut: _signOut,
                    onOpenOverview: _profile.role == AdminRole.superAdmin
                        ? _openOverview
                        : null,
                    onOpenBusDashboard: _profile.role == AdminRole.superAdmin
                        ? _openBusAdminDashboard
                        : null,
                    onOpenEvDashboard: () {},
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
                  currentSection: AdminSidebarSection.evDashboard,
                  isCollapsed: _isSidebarCollapsed,
                  onToggleCollapse: _toggleSidebar,
                  onSignOut: _signOut,
                  onOpenOverview: _profile.role == AdminRole.superAdmin
                      ? _openOverview
                      : null,
                  onOpenBusDashboard: _profile.role == AdminRole.superAdmin
                      ? _openBusAdminDashboard
                      : null,
                  onOpenEvDashboard: () {},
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
                    _EvTopBar(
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
                            child: _EvDashboardContent(
                              profile: _profile,
                              metricsFuture: _metricsFuture,
                              onRefresh: _refresh,
                              onOpenCartLocations: _openCartLocations,
                              onOpenRides: _openRides,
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

class _EvMetricsData {
  const _EvMetricsData({
    required this.totalCarts,
    required this.unassignedCarts,
    required this.totalCartDrivers,
    required this.activeRides,
  });

  final int? totalCarts;
  final int? unassignedCarts;
  final int? totalCartDrivers;
  final int? activeRides;
}

class _EvTopBar extends StatelessWidget {
  const _EvTopBar({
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
                        'EV Workspace  /  ',
                        style: TextStyle(color: _muted),
                      ),
                    const Text(
                      'Overview',
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _evMint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.electric_car_rounded,
                            color: _evTeal,
                            size: 13,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'EV Cart Admin',
                            style: TextStyle(
                              color: _evTeal,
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
            _EvAvatar(name: profile.name, email: profile.email, size: 34),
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

class _EvDashboardContent extends StatelessWidget {
  const _EvDashboardContent({
    required this.profile,
    required this.metricsFuture,
    required this.onRefresh,
    required this.onOpenCartLocations,
    required this.onOpenRides,
    required this.onOpenStudents,
    required this.onOpenDrivers,
  });

  final AdminProfile profile;
  final Future<_EvMetricsData> metricsFuture;
  final VoidCallback onRefresh;
  final VoidCallback onOpenCartLocations;
  final VoidCallback onOpenRides;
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
                    'EV FLEET & ON-DEMAND MOBILITY',
                    style: TextStyle(
                      color: _evTeal,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'EV Cart Operations Dashboard',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Welcome back, ${profile.name}. Monitor live cart positions, battery statuses, and rider dispatch.',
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
        FutureBuilder<_EvMetricsData>(
          future: metricsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const SizedBox(
                height: 130,
                child: Center(child: CircularProgressIndicator(color: _evTeal)),
              );
            }
            final data = snapshot.data;
            return _EvMetricsGrid(
              items: [
                _EvMetricItem(
                  label: 'Total Carts in Campus',
                  value: data?.totalCarts,
                  hint: 'total campus EV carts',
                  icon: Icons.electric_car_rounded,
                  tint: _evMint,
                  iconColor: _evTeal,
                ),
                _EvMetricItem(
                  label: 'Unassigned Carts',
                  value: data?.unassignedCarts,
                  hint: 'carts awaiting pilot/shift',
                  icon: Icons.car_repair_outlined,
                  tint: const Color(0xFFEDF4FF),
                  iconColor: const Color(0xFF3266BB),
                ),
                _EvMetricItem(
                  label: 'Total Cart Drivers',
                  value: data?.totalCartDrivers,
                  hint: 'cart drivers available',
                  icon: Icons.badge_outlined,
                  tint: const Color(0xFFF2EDFF),
                  iconColor: const Color(0xFF7C57BD),
                ),
                _EvMetricItem(
                  label: 'Active Ride Requests',
                  value: data?.activeRides,
                  hint: 'pending, accepted, or en route',
                  icon: Icons.route_rounded,
                  tint: const Color(0xFFFFF5DF),
                  iconColor: const Color(0xFFA96508),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        _EvOperationsPanels(
          onOpenRides: onOpenRides,
          onOpenCartLocations: onOpenCartLocations,
          onRefresh: onRefresh,
        ),
        const SizedBox(height: 24),
        _EvManagementSection(
          onOpenCartLocations: onOpenCartLocations,
          onOpenRides: onOpenRides,
          onOpenStudents: onOpenStudents,
          onOpenDrivers: onOpenDrivers,
        ),
      ],
    );
  }
}

class _EvMetricItem {
  const _EvMetricItem({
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

class _EvMetricsGrid extends StatelessWidget {
  const _EvMetricsGrid({required this.items});

  final List<_EvMetricItem> items;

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

class _EvOperationsPanels extends StatelessWidget {
  const _EvOperationsPanels({
    required this.onOpenRides,
    required this.onOpenCartLocations,
    required this.onRefresh,
  });

  final VoidCallback onOpenRides;
  final VoidCallback onOpenCartLocations;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final ridesPanel = _RecentRidesPanel(
          onViewAll: onOpenRides,
          onRefresh: onRefresh,
        );
        final cartsPanel = _CartFleetPanel(
          onViewAll: onOpenCartLocations,
          onRefresh: onRefresh,
        );

        if (constraints.maxWidth < 880) {
          return Column(
            children: [ridesPanel, const SizedBox(height: 14), cartsPanel],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: ridesPanel),
            const SizedBox(width: 15),
            Expanded(flex: 2, child: cartsPanel),
          ],
        );
      },
    );
  }
}

class _RecentRidesPanel extends StatelessWidget {
  const _RecentRidesPanel({
    required this.onViewAll,
    required this.onRefresh,
  });

  final VoidCallback onViewAll;
  final VoidCallback onRefresh;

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
            'Ride requests offline.',
            style: TextStyle(color: _muted, fontSize: 11),
          ),
        ),
      );
    }

    final stream = FirebaseFirestore.instance
        .collection('rides')
        .orderBy('createdAt', descending: true)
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
                      'Recent Ride Requests',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Live on-demand student requests',
                      style: TextStyle(color: _muted, fontSize: 10),
                    ),
                  ],
                ),
                const Spacer(),
                TextButton(
                  onPressed: onViewAll,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: _evTeal,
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
                      'Ride requests unavailable',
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
                      color: _evTeal,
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
                      'No recent ride requests found.',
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
                  final pickup = data['pickup']?.toString() ?? 'Pickup';
                  final drop = data['drop']?.toString() ?? 'Drop-off';
                  final status = data['status']?.toString() ?? 'pending';

                  final ride = RideRequest.fromDoc(doc);
                  final isPending = status.toLowerCase() == 'pending';
                  final needsCart = isPending ||
                      (ride.isActive &&
                          (ride.assignedCartId == null ||
                              ride.assignedCartId!.isEmpty));

                  return ListTile(
                    dense: true,
                    leading: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: _evMint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.route_rounded,
                        color: _evTeal,
                        size: 16,
                      ),
                    ),
                    title: Text(
                      user,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: _ink,
                      ),
                    ),
                    subtitle: Text(
                      '$pickup → $drop${ride.assignedCartName?.isNotEmpty == true ? ' · ${ride.assignedCartName}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 10),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _RideStatusChip(status: status),
                        if (needsCart) ...[
                          const SizedBox(width: 6),
                          OutlinedButton(
                            onPressed: () {
                              showDialog<void>(
                                context: context,
                                builder: (_) => ApproveAssignRideDialog(
                                  rideId: doc.id,
                                  ride: ride,
                                  onSaved: onRefresh,
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: _evTeal,
                              side: const BorderSide(color: _evTeal),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                            ),
                            child: Text(
                              isPending ? 'Approve' : 'Assign',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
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

class _RideStatusChip extends StatelessWidget {
  const _RideStatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final lower = status.toLowerCase();
    Color bg;
    Color fg;

    if (lower == 'completed') {
      bg = const Color(0xFFE8F5E9);
      fg = const Color(0xFF1D6F42);
    } else if (lower == 'accepted' || lower == 'in_progress') {
      bg = const Color(0xFFE6FFFA);
      fg = _evTeal;
    } else if (lower == 'cancelled') {
      bg = const Color(0xFFFFEBEE);
      fg = const Color(0xFFC62828);
    } else {
      bg = const Color(0xFFFFF5DF);
      fg = const Color(0xFFA96508);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(color: fg, fontSize: 9, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _CartFleetPanel extends StatelessWidget {
  const _CartFleetPanel({
    required this.onViewAll,
    required this.onRefresh,
  });

  final VoidCallback onViewAll;
  final VoidCallback onRefresh;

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
            'EV cart records offline.',
            style: TextStyle(color: _muted, fontSize: 11),
          ),
        ),
      );
    }

    final stream = FirebaseFirestore.instance
        .collection('locations')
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
                      'EV Cart Fleet Status',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Live cart beacons & battery',
                      style: TextStyle(color: _muted, fontSize: 10),
                    ),
                  ],
                ),
                const Spacer(),
                TextButton(
                  onPressed: onViewAll,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: _evTeal,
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
                      'Carts unavailable',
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
                      color: _evTeal,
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
                      'No cart location beacons found.',
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                  ),
                );
              }

              return Column(
                children: docs.map((doc) {
                  final data = doc.data();
                  final name = data['name']?.toString() ?? doc.id;
                  final battery =
                      (data['batteryLevel'] as num?)?.toInt() ?? 100;
                  final isOnline = data['driverOnline'] == true;
                  final driverName = (data['driverName'] ?? '').toString().trim();
                  final driverShift = (data['driverShift'] ?? '').toString().trim();
                  final driverLabel = driverName.isNotEmpty
                      ? driverName
                      : 'Unassigned';

                  return ListTile(
                    dense: true,
                    leading: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: isOnline ? _evMint : const Color(0xFFF3F5F4),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.electric_car_rounded,
                        color: isOnline ? _evTeal : _muted,
                        size: 16,
                      ),
                    ),
                    title: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                        color: _ink,
                      ),
                    ),
                    subtitle: Text(
                      'Battery: $battery% · Driver: $driverLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 10),
                    ),
                    trailing: OutlinedButton(
                      onPressed: () {
                        showDialog<void>(
                          context: context,
                          builder: (_) => AssignCartDriverShiftDialog(
                            docId: doc.id,
                            cartName: name,
                            currentDriver: driverName.isNotEmpty ? driverName : null,
                            currentShift: driverShift.isNotEmpty ? driverShift : null,
                            onSaved: onRefresh,
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: _evTeal,
                        side: const BorderSide(color: _evTeal),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                      ),
                      child: const Text(
                        'Assign',
                        style: TextStyle(
                          fontSize: 10,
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

class _EvManagementSection extends StatelessWidget {
  const _EvManagementSection({
    required this.onOpenCartLocations,
    required this.onOpenRides,
    required this.onOpenStudents,
    required this.onOpenDrivers,
  });

  final VoidCallback onOpenCartLocations;
  final VoidCallback onOpenRides;
  final VoidCallback onOpenStudents;
  final VoidCallback onOpenDrivers;

  @override
  Widget build(BuildContext context) {
    final items = [
      _EvManagementCardData(
        title: 'EV Cart Locations & Fleet',
        subtitle:
            'View real-time cart GPS coordinates, status, and battery levels',
        icon: Icons.electric_car_rounded,
        onTap: onOpenCartLocations,
      ),
      _EvManagementCardData(
        title: 'EV Cart Drivers & Shifts',
        subtitle:
            'Create cart pilot email/password accounts and manage cart shifts',
        icon: Icons.badge_outlined,
        onTap: onOpenDrivers,
      ),
      _EvManagementCardData(
        title: 'Rides & Bookings Dispatch',
        subtitle:
            'Manage student ride requests, assign carts, and view history',
        icon: Icons.route_rounded,
        onTap: onOpenRides,
      ),
      _EvManagementCardData(
        title: 'Student Directory',
        subtitle: 'Access student user profiles and ride permissions',
        icon: Icons.people_outline,
        onTap: onOpenStudents,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'EV Management Modules',
          style: TextStyle(
            color: _ink,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Administrative tools for operating the campus electric cart fleet.',
          style: TextStyle(color: _muted, fontSize: 11),
        ),
        const SizedBox(height: 13),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 950
                ? 3
                : (constraints.maxWidth >= 600 ? 2 : 1);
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
                                    color: _evMint,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Icon(
                                    item.icon,
                                    color: _evTeal,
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
                                  color: _evTeal,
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

class _EvManagementCardData {
  const _EvManagementCardData({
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

class _EvAvatar extends StatelessWidget {
  const _EvAvatar({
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
        : (email.isNotEmpty ? email[0].toUpperCase() : 'E');
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: _evMint, shape: BoxShape.circle),
      child: Text(
        letter,
        style: const TextStyle(
          color: _evTeal,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
  }
}
