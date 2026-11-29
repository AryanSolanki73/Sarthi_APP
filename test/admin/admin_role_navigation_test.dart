import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarthi_app/admin/models/admin_role.dart';
import 'package:sarthi_app/admin/screen/admin_dashboard_screen.dart';
import 'package:sarthi_app/admin/screen/admin_login_screen.dart';
import 'package:sarthi_app/admin/screen/bus_admin_dashboard_screen.dart';
import 'package:sarthi_app/admin/screen/ev_admin_dashboard_screen.dart';
import 'package:sarthi_app/admin/widgets/admin_collapsible_sidebar.dart';

void main() {
  group('Admin Portal Role-based Dashboard Distinction Tests', () {
    testWidgets(
      'Login screen provides preview options for Bus Admin, EV Admin, and Super Admin',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(const MaterialApp(home: AdminLoginScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Admin Portal Sign In'), findsOneWidget);
        expect(find.text('Bus Admin'), findsOneWidget);
        expect(find.text('EV Admin'), findsOneWidget);
        expect(find.text('Super Admin'), findsOneWidget);
      },
    );

    testWidgets('Tapping Bus Admin role opens BusAdminDashboardScreen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const MaterialApp(home: AdminLoginScreen()));
      await tester.pumpAndSettle();

      final busAdminChip = find.text('Bus Admin');
      await tester.tap(busAdminChip);
      await tester.pumpAndSettle();

      expect(find.byType(BusAdminDashboardScreen), findsOneWidget);
      expect(find.text('BUS CONTROL'), findsOneWidget);
      expect(find.text('Bus Operations Dashboard'), findsOneWidget);
      expect(find.text('Schedules'), findsWidgets);
      expect(find.text('Buses'), findsWidgets);
    });

    testWidgets('Tapping EV Admin role opens EvAdminDashboardScreen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const MaterialApp(home: AdminLoginScreen()));
      await tester.pumpAndSettle();

      final evAdminChip = find.text('EV Admin');
      await tester.tap(evAdminChip);
      await tester.pumpAndSettle();

      expect(find.byType(EvAdminDashboardScreen), findsOneWidget);
      expect(find.text('EV CONTROL'), findsOneWidget);
      expect(find.text('EV Cart Operations Dashboard'), findsOneWidget);
      expect(find.text('EV Carts'), findsWidgets);
      expect(find.text('Rides'), findsWidgets);
    });

    testWidgets(
      'Tapping Super Admin role opens AdminDashboardScreen with portal links',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1100);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(const MaterialApp(home: AdminLoginScreen()));
        await tester.pumpAndSettle();

        final superAdminChip = find.text('Super Admin');
        await tester.tap(superAdminChip);
        await tester.pumpAndSettle();

        expect(find.byType(AdminDashboardScreen), findsOneWidget);
        expect(find.text('TRANSIT CONTROL'), findsOneWidget);
        expect(find.text('Bus Admin Portal'), findsWidgets);
        expect(find.text('EV Admin Portal'), findsWidgets);
      },
    );

    testWidgets(
      'BusAdminDashboardScreen renders correctly on mobile viewport',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const profile = AdminProfile(
          uid: 'bus_1',
          email: 'bus.admin@iitrpr.ac.in',
          role: AdminRole.busAdmin,
          name: 'Bus Fleet Coordinator',
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: BusAdminDashboardScreen(adminProfile: profile),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bus Operations Dashboard'), findsOneWidget);
        expect(find.text('Bus Admin'), findsOneWidget);
      },
    );

    testWidgets('EvAdminDashboardScreen renders correctly on mobile viewport', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const profile = AdminProfile(
        uid: 'ev_1',
        email: 'ev.admin@iitrpr.ac.in',
        role: AdminRole.evAdmin,
        name: 'EV Mobility Manager',
      );

      await tester.pumpWidget(
        const MaterialApp(home: EvAdminDashboardScreen(adminProfile: profile)),
      );
      await tester.pumpAndSettle();

      expect(find.text('EV Cart Operations Dashboard'), findsOneWidget);
      expect(find.text('EV Cart Admin'), findsOneWidget);
    });

    testWidgets(
      'Collapsible sidebar renders all basic options and toggles between expanded and compact',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const profile = AdminProfile(
          uid: 'super_admin_test',
          email: 'admin@sarthi.edu',
          role: AdminRole.superAdmin,
          name: 'System Admin',
        );

        await tester.pumpWidget(
          const MaterialApp(home: AdminDashboardScreen(adminProfile: profile)),
        );
        await tester.pumpAndSettle();

        // Verify basic options are visible when expanded
        expect(find.text('Overview'), findsWidgets);
        expect(find.text('Bus Portal'), findsWidgets);
        expect(find.text('EV Portal'), findsWidgets);
        expect(find.text('Schedules'), findsWidgets);
        expect(find.text('Buses'), findsWidgets);
        expect(find.text('Tickets'), findsWidgets);
        expect(find.text('EV Carts'), findsWidgets);
        expect(find.text('Rides'), findsWidgets);
        expect(find.text('Students'), findsWidgets);
        expect(find.text('Drivers'), findsWidgets);
        expect(find.text('IIT Ropar Campus'), findsWidgets);

        // Verify collapse button is present and tap it
        final collapseBtn = find.byTooltip('Collapse sidebar');
        expect(collapseBtn, findsWidgets);
        await tester.tap(collapseBtn.first);
        await tester.pumpAndSettle();

        // Now sidebar should be collapsed: text labels inside sidebar disappear
        expect(find.byTooltip('Expand sidebar'), findsWidgets);

        // Tap expand button to restore
        final expandBtn = find.byTooltip('Expand sidebar');
        await tester.tap(expandBtn.first);
        await tester.pumpAndSettle();

        // Labels are visible again
        expect(find.text('Overview'), findsWidgets);
        expect(find.text('Schedules'), findsWidgets);
        expect(find.text('EV Carts'), findsWidgets);
      },
    );

    testWidgets(
      'Mobile drawer provides full navigation options for admin portal',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const profile = AdminProfile(
          uid: 'super_admin_mobile',
          email: 'admin@sarthi.edu',
          role: AdminRole.superAdmin,
          name: 'System Admin',
        );

        await tester.pumpWidget(
          const MaterialApp(home: AdminDashboardScreen(adminProfile: profile)),
        );
        await tester.pumpAndSettle();

        // Open drawer using the menu button
        final menuBtn = find.byTooltip('Open navigation menu');
        expect(menuBtn, findsOneWidget);
        await tester.tap(menuBtn);
        await tester.pumpAndSettle();

        // Verify drawer contains basic navigation items
        expect(find.text('Overview'), findsWidgets);
        expect(find.text('Bus Portal'), findsWidgets);
        expect(find.text('EV Portal'), findsWidgets);
        expect(find.text('Schedules'), findsWidgets);
        expect(find.text('EV Carts'), findsWidgets);
        expect(find.text('Students'), findsWidgets);

        // Close drawer
        final closeBtn = find.byTooltip('Close menu');
        expect(closeBtn, findsOneWidget);
        await tester.tap(closeBtn);
        await tester.pumpAndSettle();

        // Drawer is closed
        expect(find.byTooltip('Close menu'), findsNothing);
      },
    );

    testWidgets('Bus Admin sidebar hides Super Admin and EV sections', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const profile = AdminProfile(
        uid: 'bus_admin_only',
        email: 'bus.admin@iitrpr.ac.in',
        role: AdminRole.busAdmin,
        name: 'Bus Admin',
      );

      await tester.pumpWidget(
        const MaterialApp(home: BusAdminDashboardScreen(adminProfile: profile)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bus Portal'), findsWidgets);
      expect(find.text('Schedules'), findsWidgets);
      expect(find.text('Buses'), findsWidgets);
      expect(find.text('Tickets'), findsWidgets);
      expect(find.text('Students'), findsWidgets);
      expect(find.text('Drivers'), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(AdminCollapsibleSidebar),
          matching: find.text('Overview'),
        ),
        findsNothing,
      );
      expect(find.text('EV Portal'), findsNothing);
      expect(find.text('EV Carts'), findsNothing);
      expect(find.text('Rides'), findsNothing);
    });

    testWidgets('EV Admin sidebar hides Super Admin and Bus sections', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const profile = AdminProfile(
        uid: 'ev_admin_only',
        email: 'ev.admin@iitrpr.ac.in',
        role: AdminRole.evAdmin,
        name: 'EV Admin',
      );

      await tester.pumpWidget(
        const MaterialApp(home: EvAdminDashboardScreen(adminProfile: profile)),
      );
      await tester.pumpAndSettle();

      expect(find.text('EV Portal'), findsWidgets);
      expect(find.text('EV Carts'), findsWidgets);
      expect(find.text('Rides'), findsWidgets);
      expect(find.text('Students'), findsWidgets);
      expect(find.text('Drivers'), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(AdminCollapsibleSidebar),
          matching: find.text('Overview'),
        ),
        findsNothing,
      );
      expect(find.text('Bus Portal'), findsNothing);
      expect(find.text('Schedules'), findsNothing);
      expect(find.text('Buses'), findsNothing);
      expect(find.text('Tickets'), findsNothing);
    });

    testWidgets(
      'AdminDashboardScreen routes Bus and EV profiles to their dashboards',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const MaterialApp(
            home: AdminDashboardScreen(
              adminProfile: AdminProfile(
                uid: 'bus_guard',
                email: 'bus@iitrpr.ac.in',
                role: AdminRole.busAdmin,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(BusAdminDashboardScreen), findsOneWidget);

        await tester.pumpWidget(
          const MaterialApp(
            home: AdminDashboardScreen(
              key: ValueKey('ev_guard'),
              adminProfile: AdminProfile(
                uid: 'ev_guard',
                email: 'ev@iitrpr.ac.in',
                role: AdminRole.evAdmin,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(EvAdminDashboardScreen), findsOneWidget);
      },
    );
  });
}
