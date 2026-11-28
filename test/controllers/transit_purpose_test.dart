import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarthi_app/admin/models/bus_schedule_model.dart';
import 'package:sarthi_app/admin/services/bus_schedule_service.dart';
import 'package:sarthi_app/controllers/transit_controller.dart';
import 'package:sarthi_app/models/bus.dart';
import 'package:sarthi_app/models/cart_location.dart';
import 'package:sarthi_app/models/ride_request.dart';
import 'package:sarthi_app/models/ticket.dart';
import 'package:sarthi_app/services/transit_service.dart';
import 'package:sarthi_app/views/transit/transit_home_view.dart';

class _FakeTransitService implements TransitService {
  final StreamController<List<RideRequest>> ridesStreamController =
      StreamController<List<RideRequest>>.broadcast();
  final List<Map<String, dynamic>> createdRequests = [];

  @override
  Future<RideRequest> createRideRequest({
    required String pickup,
    required String drop,
    required String purpose,
    String? purposeDetails,
  }) async {
    createdRequests.add({
      'pickup': pickup,
      'drop': drop,
      'purpose': purpose,
      'purposeDetails': purposeDetails,
    });
    return RideRequest(
      id: 'ride_${createdRequests.length}',
      pickup: pickup,
      drop: drop,
      userId: 'user_1',
      purpose: purpose,
      purposeDetails: purposeDetails,
    );
  }

  @override
  Future<void> cancelRideRequest(String requestId) async {}

  @override
  Future<Ticket> bookBus(
    Bus bus, {
    required String pickup,
    required String destination,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<List<Bus>> fetchBuses() async => [];

  @override
  Future<void> seedInitialDataIfEmpty() async {}

  @override
  Stream<List<Bus>> streamBuses() => const Stream.empty();

  @override
  Stream<List<CartLocation>> streamCartLocations() => const Stream.empty();

  @override
  Stream<List<RideRequest>> streamUserRides() => ridesStreamController.stream;

  @override
  Stream<List<Ticket>> streamUserTickets() => const Stream.empty();
}

class _FakeBusScheduleService extends BusScheduleService {
  @override
  Future<DayBusSchedule> getScheduleForDay(String dayId) async {
    return OfficialBusScheduleData.mondaySchedule;
  }
}

void main() {
  group('RideRequest Purpose & TransitController', () {
    test('RideRequest formats Disability, Luggage, and Other purposes', () {
      final disability = RideRequest(
        id: '1',
        pickup: 'Satluj Hostel',
        drop: 'J.C. Bose Block',
        userId: 'u1',
        purpose: RideRequest.purposeDisability,
      );
      expect(disability.formattedPurpose, 'Disability');
      expect(disability.toMap()['purpose'], 'Disability');
      expect(disability.toMap().containsKey('purposeDetails'), isFalse);

      final other = RideRequest(
        id: '2',
        pickup: 'Satluj Hostel',
        drop: 'Main Gate',
        userId: 'u1',
        purpose: RideRequest.purposeOther,
        purposeDetails: 'Sprained ankle',
      );
      expect(other.formattedPurpose, 'Other: Sprained ankle');
      expect(other.toMap()['purpose'], 'Other');
      expect(other.toMap()['purposeDetails'], 'Sprained ankle');
    });

    test('TransitController enforces purpose selection and Other details', () async {
      final service = _FakeTransitService();
      final controller = TransitController(
        service,
        scheduleService: _FakeBusScheduleService(),
      );

      expect(
        controller.validatePurpose(),
        'Please select a purpose for the EV cart ride.',
      );
      await expectLater(controller.requestCart(), throwsArgumentError);

      controller.setPurpose(RideRequest.purposeOther);
      expect(
        controller.validatePurpose(),
        'Please mention the reason for your ride.',
      );
      await expectLater(controller.requestCart(), throwsArgumentError);

      controller.setPurposeDetails('Carrying lab equipment');
      expect(controller.validatePurpose(), isNull);

      final created = await controller.requestCart();
      expect(created.purpose, 'Other');
      expect(created.purposeDetails, 'Carrying lab equipment');
      expect(service.createdRequests.single['purpose'], 'Other');
      expect(
        service.createdRequests.single['purposeDetails'],
        'Carrying lab equipment',
      );
      expect(controller.selectedPurpose, isNull);
      expect(controller.purposeDetails, isEmpty);
    });
  });

  group('TransitHomeView Purpose UI', () {
    testWidgets('requires selecting purpose and text for Other before request', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(540, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final service = _FakeTransitService();
      final controller = TransitController(
        service,
        scheduleService: _FakeBusScheduleService(),
      );
      controller.isLoading = false;

      await tester.pumpWidget(
        MaterialApp(home: TransitHomeView(controller: controller)),
      );
      await tester.pump();

      expect(find.text('Purpose of Ride *'), findsOneWidget);
      expect(find.text('Disability'), findsOneWidget);
      expect(find.text('Luggage'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);

      // Tapping Request without selecting purpose shows validation error
      final requestBtn = find.text('Request EV Cart Now');
      await tester.ensureVisible(requestBtn);
      await tester.tap(requestBtn);
      await tester.pump();

      expect(
        find.text('Please select a purpose for the EV cart ride.'),
        findsWidgets,
      );
      expect(service.createdRequests, isEmpty);

      // Select Other -> shows text field and requires text
      await tester.tap(find.byKey(const ValueKey('purpose_chip_Other')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey('other_purpose_input')),
        findsOneWidget,
      );

      await tester.tap(requestBtn);
      await tester.pump();
      expect(
        find.text('Please mention the reason for your ride.'),
        findsWidgets,
      );
      expect(service.createdRequests, isEmpty);

      // Enter text and submit -> creates ride request with purpose and details
      await tester.enterText(
        find.byKey(const ValueKey('other_purpose_input')),
        'Medical emergency',
      );
      await tester.tap(requestBtn);
      await tester.pumpAndSettle();

      expect(service.createdRequests.length, 1);
      expect(service.createdRequests.first['purpose'], 'Other');
      expect(
        service.createdRequests.first['purposeDetails'],
        'Medical emergency',
      );
      expect(find.text('Purpose: '), findsOneWidget);
      expect(find.text('Other: Medical emergency'), findsOneWidget);
    });
  });
}
