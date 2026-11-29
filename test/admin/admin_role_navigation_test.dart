import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarthi_app/admin/models/admin_role.dart';
import 'package:sarthi_app/admin/screen/admin_dashboard_screen.dart';
import 'package:sarthi_app/admin/screen/admin_login_screen.dart';
import 'package:sarthi_app/admin/screen/bus_admin_dashboard_screen.dart';
import 'package:sarthi_app/admin/screen/ev_admin_dashboard_screen.dart';

void main() {
  group('Admin Portal Role-based Dashboard Distinction Tests', () {
    testWidgets('Login screen provides preview options for Bus Admin, EV Admin, and Super Admin',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: AdminLoginScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Admin Portal Sign In'), findsOneWidget);
      expect(find.text('Bus Admin'), findsOneWidget);
      expect(find.text('EV Admin'), findsOneWidget);
      expect(find.text('Super Admin'), findsOneWidget);
    });

    testWidgets('Tapping Bus Admin role opens BusAdminDashboardScreen', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: AdminLoginScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final busAdminChip = find.text('Bus Admin');
      await tester.tap(busAdminChip);
      await tester.pumpAndSettle();

      expect(find.byType(BusAdminDashboardScreen), findsOneWidget);
      expect(find.text('BUS CONTROL'), findsOneWidget);
      expect(find.text('Bus Operations Dashboard'), findsOneWidget);
      expect(find.text('Bus Schedules'), findsOneWidget);
      expect(find.text('Bus Fleet Records'), findsWidgets);
    });

    testWidgets('Tapping EV Admin role opens EvAdminDashboardScreen', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: AdminLoginScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final evAdminChip = find.text('EV Admin');
      await tester.tap(evAdminChip);
      await tester.pumpAndSettle();

      expect(find.byType(EvAdminDashboardScreen), findsOneWidget);
      expect(find.text('EV CONTROL'), findsOneWidget);
      expect(find.text('EV Cart Operations Dashboard'), findsOneWidget);
      expect(find.text('EV Cart Locations'), findsWidgets);
      expect(find.text('Rides & Bookings'), findsWidgets);
    });

    testWidgets('Tapping Super Admin role opens AdminDashboardScreen with portal links',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: AdminLoginScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final superAdminChip = find.text('Super Admin');
      await tester.tap(superAdminChip);
      await tester.pumpAndSettle();

      expect(find.byType(AdminDashboardScreen), findsOneWidget);
      expect(find.text('TRANSIT CONTROL'), findsOneWidget);
      expect(find.text('Bus Admin Portal'), findsWidgets);
      expect(find.text('EV Admin Portal'), findsWidgets);
    });

    testWidgets('BusAdminDashboardScreen renders correctly on mobile viewport',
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
    });

    testWidgets('EvAdminDashboardScreen renders correctly on mobile viewport',
        (tester) async {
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
        const MaterialApp(
          home: EvAdminDashboardScreen(adminProfile: profile),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('EV Cart Operations Dashboard'), findsOneWidget);
      expect(find.text('EV Cart Admin'), findsOneWidget);
    });
  });
}
