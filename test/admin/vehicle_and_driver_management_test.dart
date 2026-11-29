import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarthi_app/admin/screen/bus_schedule_screen.dart';
import 'package:sarthi_app/admin/screen/transit_management_screens.dart';

void main() {
  group('Admin Portal Fleet, Driver, and Schedule Assignment Tests', () {
    testWidgets(
      'BusManagementScreen provides Add Bus action and Assign Driver buttons',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(const MaterialApp(home: BusManagementScreen()));
        await tester.pumpAndSettle();

        expect(find.text('BUS FLEET RECORDS'), findsOneWidget);
        expect(find.text('Add Bus'), findsOneWidget);

        // Tap Add Bus to open the dialog
        await tester.tap(find.text('Add Bus'));
        await tester.pumpAndSettle();

        expect(find.text('Add New Bus to Fleet'), findsOneWidget);
        expect(find.text('Registration Number *'), findsOneWidget);
        expect(find.text('Route *'), findsOneWidget);
        expect(find.text('Departure Time *'), findsOneWidget);
        expect(find.text('Total Seats *'), findsOneWidget);
        expect(find.text('Assign Driver (Optional)'), findsOneWidget);

        // Close dialog
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Add New Bus to Fleet'), findsNothing);
      },
    );

    testWidgets(
      'CartLocationManagementScreen provides Add EV Cart and shift controls',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const MaterialApp(home: CartLocationManagementScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('EV CART FLEET & LOCATIONS'), findsOneWidget);
        expect(find.text('Add EV Cart'), findsOneWidget);

        // Tap Add EV Cart to open the dialog
        await tester.tap(find.text('Add EV Cart'));
        await tester.pumpAndSettle();

        expect(find.text('Add New EV Cart'), findsOneWidget);
        expect(find.text('Cart Name / Designation *'), findsOneWidget);
        expect(find.text('Battery Level (%) *'), findsOneWidget);
        expect(find.text('Assign Pilot (Optional)'), findsOneWidget);
        expect(find.text('Operating Shift'), findsOneWidget);

        // Close dialog
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Add New EV Cart'), findsNothing);
      },
    );

    testWidgets(
      'DriverManagementScreen allows registering new Bus Captains and EV Pilots',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const MaterialApp(home: DriverManagementScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('DRIVERS REGISTRY'), findsOneWidget);
        expect(find.text('Add Driver'), findsOneWidget);

        // Tap Add Driver to open the dialog
        await tester.tap(find.text('Add Driver'));
        await tester.pumpAndSettle();

        expect(find.text('Register New Driver'), findsOneWidget);
        expect(find.text('Bus Captain'), findsOneWidget);
        expect(find.text('EV Cart Pilot'), findsOneWidget);
        expect(find.text('Full Name *'), findsOneWidget);
        expect(find.text('Driver Email ID *'), findsOneWidget);
        expect(find.text('Login Password *'), findsOneWidget);
        expect(find.text('Phone Number *'), findsOneWidget);
        expect(find.text('Assigned Shift'), findsNothing);
        expect(find.text('Assigned Bus (Registration)'), findsNothing);

        // Switch to EV Cart Pilot
        await tester.tap(find.text('EV Cart Pilot'));
        await tester.pumpAndSettle();

        // Close dialog
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Register New Driver'), findsNothing);
      },
    );

    testWidgets(
      'Portal-scoped DriverManagementScreen locks Bus or EV driver creation',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // Bus-scoped driver management
        await tester.pumpWidget(
          const MaterialApp(
            home: DriverManagementScreen(serviceTypeFilter: 'bus'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bus Drivers'), findsOneWidget);
        await tester.tap(find.text('Add Bus Driver'));
        await tester.pumpAndSettle();
        expect(find.text('Create Bus Driver'), findsOneWidget);
        expect(find.text('Driver Email ID *'), findsOneWidget);
        expect(find.text('Login Password *'), findsOneWidget);
        expect(find.text('EV Cart Pilot'), findsNothing);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // EV-scoped driver management
        await tester.pumpWidget(
          const MaterialApp(
            home: DriverManagementScreen(serviceTypeFilter: 'ev'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('EV Cart Drivers'), findsOneWidget);
        await tester.tap(find.text('Add Cart Driver'));
        await tester.pumpAndSettle();
        expect(find.text('Create EV Cart Driver'), findsOneWidget);
        expect(find.text('Driver Email ID *'), findsOneWidget);
        expect(find.text('Login Password *'), findsOneWidget);
        expect(find.text('Bus Captain'), findsNothing);
      },
    );

    testWidgets(
      'BusScheduleScreen allows assigning a bus to a scheduled trip',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(const MaterialApp(home: BusScheduleScreen()));
        await tester.pumpAndSettle();

        // Trip 1 card should show assigned bus chip
        expect(find.text('TRIP 1'), findsOneWidget);
        expect(find.byTooltip('Assign Bus'), findsWidgets);

        // Tap Assign Bus button on Trip 1
        await tester.tap(find.byTooltip('Assign Bus').first);
        await tester.pumpAndSettle();

        expect(find.text('Assign Bus: Trip 1'), findsOneWidget);
        expect(find.text('Select Bus *'), findsOneWidget);
        expect(find.text('Assigned Bus Driver'), findsOneWidget);

        // Open Bus dropdown inside dialog and select PB-12-Bus-02
        final busDropdown = find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(DropdownButtonFormField<String>),
            )
            .first;
        await tester.tap(busDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text('PB-12-Bus-02 (35 seats)').last);
        await tester.pumpAndSettle();

        // Tap Assign Bus & Driver button in the dialog
        final assignBtn = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Assign Bus & Driver'),
        );
        expect(assignBtn, findsOneWidget);
        await tester.tap(assignBtn);
        await tester.pumpAndSettle();

        // Expect trip card now shows PB-12-Bus-02 assigned
        expect(find.text('PB-12-Bus-02'), findsWidgets);
      },
    );
  });
}
