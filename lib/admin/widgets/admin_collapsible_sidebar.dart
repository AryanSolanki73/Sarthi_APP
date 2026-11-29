import 'package:flutter/material.dart';

import '../auth/admin_auth_service.dart';
import '../models/admin_role.dart';
import '../screen/admin_dashboard_screen.dart';
import '../screen/admin_login_screen.dart';
import '../screen/bus_admin_dashboard_screen.dart';
import '../screen/bus_schedule_screen.dart';
import '../screen/ev_admin_dashboard_screen.dart';
import '../screen/student_management_screen.dart';
import '../screen/transit_management_screens.dart';

const _ink = Color(0xFF18231F);
const _muted = Color(0xFF7B8983);
const _line = Color(0xFFE7ECE9);

/// Identifier for selecting and highlighting the active sidebar item.
enum AdminSidebarSection {
  overview,
  busDashboard,
  evDashboard,
  busSchedules,
  busFleet,
  cartLocations,
  rides,
  tickets,
  students,
  drivers,
}

/// A responsive, collapsible sidebar for the SARTHI Admin Portal.
///
/// Supports:
/// - Desktop full-width mode (252px) with complete navigation groups and metadata
/// - Desktop collapsed icon-only mode (76px) with tooltips and quick actions
/// - Mobile/Tablet drawer mode with auto-close callbacks
/// - All basic administrative options across Bus, EV, and Campus Transit modules
class AdminCollapsibleSidebar extends StatelessWidget {
  const AdminCollapsibleSidebar({
    super.key,
    required this.profile,
    required this.currentSection,
    this.isCollapsed = false,
    this.isDrawer = false,
    this.onToggleCollapse,
    this.onClose,
    required this.onSignOut,
    this.onOpenOverview,
    this.onOpenBusDashboard,
    this.onOpenEvDashboard,
    this.onOpenBusSchedules,
    this.onOpenBusFleet,
    this.onOpenCartLocations,
    this.onOpenRides,
    this.onOpenTickets,
    this.onOpenStudents,
    this.onOpenDrivers,
  });

  final AdminProfile profile;
  final AdminSidebarSection currentSection;
  final bool isCollapsed;
  final bool isDrawer;
  final VoidCallback? onToggleCollapse;
  final VoidCallback? onClose;
  final VoidCallback onSignOut;

  final VoidCallback? onOpenOverview;
  final VoidCallback? onOpenBusDashboard;
  final VoidCallback? onOpenEvDashboard;
  final VoidCallback? onOpenBusSchedules;
  final VoidCallback? onOpenBusFleet;
  final VoidCallback? onOpenCartLocations;
  final VoidCallback? onOpenRides;
  final VoidCallback? onOpenTickets;
  final VoidCallback? onOpenStudents;
  final VoidCallback? onOpenDrivers;

  void _handleTap(VoidCallback? callback) {
    if (isDrawer && onClose != null) {
      onClose!();
    }
    if (callback != null) {
      callback();
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeColor = profile.role.themeColor;
    final tintColor = profile.role.tintColor;

    final targetWidth = isDrawer ? null : (isCollapsed ? 76.0 : 252.0);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOutCubic,
      width: targetWidth,
      decoration: BoxDecoration(
        color: Colors.white,
        border: isDrawer ? null : const Border(right: BorderSide(color: _line)),
      ),
      child: SafeArea(
        child: ClipRect(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final contentWidth = isDrawer
                  ? constraints.maxWidth
                  : (isCollapsed ? 76.0 : 252.0);
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                child: SizedBox(
                  width: contentWidth,
                  height: constraints.hasBoundedHeight
                      ? constraints.maxHeight
                      : null,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: isCollapsed ? 10 : 16,
                      vertical: 18,
                    ),
                    child: ConstrainedBox(
                      constraints: constraints.hasBoundedHeight
                          ? BoxConstraints(
                              minHeight: constraints.maxHeight - 36,
                            )
                          : const BoxConstraints(),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Header with Brand and Toggle
                            _buildHeader(themeColor),
                            const SizedBox(height: 20),

                            // Navigation Sections
                            if (!isCollapsed) ...[
                              _buildSectionHeader('DASHBOARDS'),
                              const SizedBox(height: 4),
                            ],
                            if (profile.role == AdminRole.superAdmin)
                              _buildItem(
                                icon: Icons.grid_view_rounded,
                                label: 'Overview',
                                tooltip: 'Complete system overview',
                                selected:
                                    currentSection ==
                                    AdminSidebarSection.overview,
                                themeColor: themeColor,
                                tintColor: tintColor,
                                onTap: () => _handleTap(onOpenOverview),
                              ),
                            if (profile.role.hasBusAccess)
                              _buildItem(
                                icon: Icons.directions_bus_rounded,
                                label: 'Bus Portal',
                                badgeText: 'Bus',
                                tooltip: 'Bus fleet & schedules portal',
                                selected:
                                    currentSection ==
                                    AdminSidebarSection.busDashboard,
                                themeColor: const Color(0xFF1D6F42),
                                tintColor: const Color(0xFFE8F5E9),
                                onTap: () => _handleTap(onOpenBusDashboard),
                              ),
                            if (profile.role.hasEvAccess)
                              _buildItem(
                                icon: Icons.electric_car_rounded,
                                label: 'EV Portal',
                                badgeText: 'EV',
                                tooltip: 'Electric cart & rides portal',
                                selected:
                                    currentSection ==
                                    AdminSidebarSection.evDashboard,
                                themeColor: const Color(0xFF0F766E),
                                tintColor: const Color(0xFFE6FFFA),
                                onTap: () => _handleTap(onOpenEvDashboard),
                              ),

                            if (profile.role.hasBusAccess) ...[
                              const SizedBox(height: 14),
                              if (!isCollapsed) ...[
                                _buildSectionHeader('BUS'),
                                const SizedBox(height: 4),
                              ] else ...[
                                const Divider(color: _line, height: 16),
                              ],
                              _buildItem(
                                icon: Icons.calendar_month_rounded,
                                label: 'Schedules',
                                tooltip: 'Manage daily timetables & routes',
                                selected:
                                    currentSection ==
                                    AdminSidebarSection.busSchedules,
                                themeColor: const Color(0xFF1D6F42),
                                tintColor: const Color(0xFFE8F5E9),
                                onTap: () => _handleTap(onOpenBusSchedules),
                              ),
                              _buildItem(
                                icon: Icons.commute_rounded,
                                label: 'Buses',
                                tooltip: 'Manage buses & seat capacities',
                                selected:
                                    currentSection ==
                                    AdminSidebarSection.busFleet,
                                themeColor: const Color(0xFF1D6F42),
                                tintColor: const Color(0xFFE8F5E9),
                                onTap: () => _handleTap(onOpenBusFleet),
                              ),
                              _buildItem(
                                icon: Icons.receipt_long_rounded,
                                label: 'Tickets',
                                tooltip: 'Student tickets & passes',
                                selected:
                                    currentSection ==
                                    AdminSidebarSection.tickets,
                                themeColor: const Color(0xFF7C57BD),
                                tintColor: const Color(0xFFF2EDFF),
                                onTap: () => _handleTap(onOpenTickets),
                              ),
                            ],

                            if (profile.role.hasEvAccess) ...[
                              const SizedBox(height: 14),
                              if (!isCollapsed) ...[
                                _buildSectionHeader('EV CARTS'),
                                const SizedBox(height: 4),
                              ] else ...[
                                const Divider(color: _line, height: 16),
                              ],
                              _buildItem(
                                icon: Icons.location_on_outlined,
                                label: 'EV Carts',
                                tooltip: 'Live cart locations & battery',
                                selected:
                                    currentSection ==
                                    AdminSidebarSection.cartLocations,
                                themeColor: const Color(0xFF0F766E),
                                tintColor: const Color(0xFFE6FFFA),
                                onTap: () => _handleTap(onOpenCartLocations),
                              ),
                              _buildItem(
                                icon: Icons.route_rounded,
                                label: 'Rides',
                                tooltip: 'On-demand student ride requests',
                                selected:
                                    currentSection == AdminSidebarSection.rides,
                                themeColor: const Color(0xFF0F766E),
                                tintColor: const Color(0xFFE6FFFA),
                                onTap: () => _handleTap(onOpenRides),
                              ),
                            ],

                            const SizedBox(height: 14),
                            if (!isCollapsed) ...[
                              _buildSectionHeader('USERS'),
                              const SizedBox(height: 4),
                            ] else ...[
                              const Divider(color: _line, height: 16),
                            ],
                            _buildItem(
                              icon: Icons.people_alt_outlined,
                              label: 'Students',
                              tooltip: 'Registered student transit users',
                              selected:
                                  currentSection ==
                                  AdminSidebarSection.students,
                              themeColor: themeColor,
                              tintColor: tintColor,
                              onTap: () => _handleTap(onOpenStudents),
                            ),
                            _buildItem(
                              icon: Icons.badge_outlined,
                              label: 'Drivers',
                              tooltip: 'Manage bus & cart drivers and shifts',
                              selected:
                                  currentSection == AdminSidebarSection.drivers,
                              themeColor: themeColor,
                              tintColor: tintColor,
                              onTap: () => _handleTap(onOpenDrivers),
                            ),

                            const Spacer(),
                            const SizedBox(height: 16),

                            // Campus Info Card (Expanded only)
                            if (!isCollapsed) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF7FAF8),
                                  border: Border.all(color: _line),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.hub_rounded,
                                          size: 13,
                                          color: themeColor,
                                        ),
                                        const SizedBox(width: 6),
                                        const Text(
                                          'OPERATING ZONE',
                                          style: TextStyle(
                                            color: _muted,
                                            fontSize: 9,
                                            letterSpacing: 1,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    const Text(
                                      'IIT Ropar Campus',
                                      style: TextStyle(
                                        color: _ink,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      profile.role.displayName,
                                      style: TextStyle(
                                        color: themeColor,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              const Divider(color: _line, height: 1),
                              const SizedBox(height: 12),
                            ],

                            // Profile & Sign Out Footer
                            _buildFooter(themeColor, tintColor),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(Color themeColor) {
    if (isCollapsed) {
      return Column(
        children: [
          Tooltip(
            message: 'SARTHI Transit Portal',
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: themeColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(profile.role.icon, color: Colors.white, size: 22),
            ),
          ),
          if (onToggleCollapse != null) ...[
            const SizedBox(height: 10),
            IconButton(
              tooltip: 'Expand sidebar',
              icon: const Icon(Icons.chevron_right_rounded, color: _muted),
              onPressed: onToggleCollapse,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ],
      );
    }

    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: themeColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(profile.role.icon, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SARTHI',
                style: TextStyle(
                  color: _ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                profile.role.workspaceTitle,
                style: TextStyle(
                  color: themeColor,
                  fontSize: 9,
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
            icon: const Icon(Icons.close_rounded, color: _muted, size: 20),
            onPressed: onClose,
          )
        else if (onToggleCollapse != null)
          IconButton(
            tooltip: 'Collapse sidebar',
            icon: const Icon(Icons.menu_open_rounded, color: _muted, size: 20),
            onPressed: onToggleCollapse,
          ),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2),
      child: Text(
        title,
        style: const TextStyle(
          color: _muted,
          fontSize: 9,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildItem({
    required IconData icon,
    required String label,
    required String tooltip,
    required bool selected,
    required Color themeColor,
    required Color tintColor,
    String? badgeText,
    bool unavailable = false,
    VoidCallback? onTap,
  }) {
    if (isCollapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Tooltip(
          message: tooltip,
          waitDuration: const Duration(milliseconds: 300),
          child: Material(
            color: selected ? tintColor : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: unavailable ? null : onTap,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 48,
                height: 44,
                alignment: Alignment.center,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      icon,
                      size: 20,
                      color: unavailable
                          ? _muted
                          : (selected
                                ? themeColor
                                : _ink.withValues(alpha: 0.8)),
                    ),
                    if (badgeText != null && !unavailable)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: themeColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? tintColor : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: unavailable ? null : onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: unavailable
                      ? _muted
                      : (selected ? themeColor : _ink.withValues(alpha: 0.85)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: unavailable
                          ? _muted
                          : (selected ? themeColor : _ink),
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (badgeText != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: unavailable ? const Color(0xFFF3F5F4) : tintColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badgeText,
                      style: TextStyle(
                        color: unavailable ? _muted : themeColor,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(Color themeColor, Color tintColor) {
    final letter = profile.name.isNotEmpty
        ? profile.name[0].toUpperCase()
        : (profile.email.isNotEmpty ? profile.email[0].toUpperCase() : 'A');

    if (isCollapsed) {
      return Column(
        children: [
          Tooltip(
            message: '${profile.name}\n${profile.email}',
            child: Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tintColor,
                shape: BoxShape.circle,
              ),
              child: Text(
                letter,
                style: TextStyle(
                  color: themeColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Tooltip(
            message: 'Sign out',
            child: IconButton(
              icon: const Icon(Icons.logout_rounded, color: _muted, size: 20),
              onPressed: onSignOut,
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: tintColor, shape: BoxShape.circle),
          child: Text(
            letter,
            style: TextStyle(
              color: themeColor,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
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
                profile.email.isNotEmpty
                    ? profile.email
                    : profile.role.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 10),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Sign out',
          icon: const Icon(Icons.logout_rounded, color: _muted, size: 18),
          onPressed: onSignOut,
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}

/// Shared shell that wraps admin module pages with the collapsible sidebar on desktop
/// and a navigation drawer on smaller viewports.
class AdminPortalShell extends StatefulWidget {
  const AdminPortalShell({
    super.key,
    required this.currentSection,
    required this.child,
    this.profile,
  });

  final AdminSidebarSection currentSection;
  final Widget child;
  final AdminProfile? profile;

  @override
  State<AdminPortalShell> createState() => _AdminPortalShellState();
}

class _AdminPortalShellState extends State<AdminPortalShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _isCollapsed = false;

  AdminProfile get _effectiveProfile =>
      widget.profile ??
      const AdminProfile(
        uid: 'admin',
        email: 'admin@iitrpr.ac.in',
        role: AdminRole.superAdmin,
        name: 'System Admin',
      );

  Future<void> _signOut() async {
    await AdminAuthService().signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const AdminLoginScreen()),
      (route) => false,
    );
  }

  void _replaceWith(Widget screen) {
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute<void>(builder: (_) => screen));
  }

  void _openRootDashboard(Widget screen) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => screen),
      (route) => false,
    );
  }

  Widget _buildSidebar({required bool isDrawer}) {
    final profile = _effectiveProfile;
    final driverFilter = profile.role == AdminRole.busAdmin
        ? 'bus'
        : (profile.role == AdminRole.evAdmin ? 'ev' : null);

    return AdminCollapsibleSidebar(
      profile: profile,
      currentSection: widget.currentSection,
      isCollapsed: isDrawer ? false : _isCollapsed,
      isDrawer: isDrawer,
      onToggleCollapse: isDrawer
          ? null
          : () => setState(() => _isCollapsed = !_isCollapsed),
      onClose: isDrawer ? () => Navigator.of(context).pop() : null,
      onSignOut: _signOut,
      onOpenOverview: profile.role == AdminRole.superAdmin
          ? () =>
                _openRootDashboard(AdminDashboardScreen(adminProfile: profile))
          : null,
      onOpenBusDashboard: profile.role.hasBusAccess
          ? () => _openRootDashboard(
              BusAdminDashboardScreen(adminProfile: profile),
            )
          : null,
      onOpenEvDashboard: profile.role.hasEvAccess
          ? () => _openRootDashboard(
              EvAdminDashboardScreen(adminProfile: profile),
            )
          : null,
      onOpenBusSchedules: () {
        if (widget.currentSection != AdminSidebarSection.busSchedules) {
          _replaceWith(BusScheduleScreen(adminProfile: profile));
        }
      },
      onOpenBusFleet: () {
        if (widget.currentSection != AdminSidebarSection.busFleet) {
          _replaceWith(BusManagementScreen(adminProfile: profile));
        }
      },
      onOpenCartLocations: () {
        if (widget.currentSection != AdminSidebarSection.cartLocations) {
          _replaceWith(CartLocationManagementScreen(adminProfile: profile));
        }
      },
      onOpenRides: () {
        if (widget.currentSection != AdminSidebarSection.rides) {
          _replaceWith(RideManagementScreen(adminProfile: profile));
        }
      },
      onOpenTickets: () {
        if (widget.currentSection != AdminSidebarSection.tickets) {
          _replaceWith(TicketManagementScreen(adminProfile: profile));
        }
      },
      onOpenStudents: () {
        if (widget.currentSection != AdminSidebarSection.students) {
          _replaceWith(StudentManagementScreen(adminProfile: profile));
        }
      },
      onOpenDrivers: () {
        if (widget.currentSection != AdminSidebarSection.drivers) {
          _replaceWith(
            DriverManagementScreen(
              serviceTypeFilter: driverFilter,
              adminProfile: profile,
            ),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showSidebar = constraints.maxWidth >= 1000;
        return Scaffold(
          key: _scaffoldKey,
          drawer: showSidebar
              ? null
              : Drawer(
                  backgroundColor: Colors.white,
                  surfaceTintColor: Colors.transparent,
                  child: _buildSidebar(isDrawer: true),
                ),
          body: Row(
            children: [
              if (showSidebar) _buildSidebar(isDrawer: false),
              Expanded(child: widget.child),
            ],
          ),
        );
      },
    );
  }
}
