import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sarthi_app/controllers/transit_controller.dart';
import 'package:sarthi_app/core/app_colors.dart';
import 'package:sarthi_app/models/bus.dart';
import 'package:sarthi_app/models/ride_request.dart';
import 'package:sarthi_app/models/ticket.dart';
import 'package:sarthi_app/services/transit_service.dart';
import 'package:sarthi_app/services/user_notification_service.dart';
import 'package:sarthi_app/views/profile_page.dart';
import 'package:sarthi_app/views/transit/bus_live_tracking_sheet.dart';
import 'package:sarthi_app/views/transit/bus_qr_scanner_view.dart';
import 'package:sarthi_app/views/transit/campus_map_view.dart';

/// Main transit screen for students powered by Firebase.
class TransitHomeView extends StatefulWidget {
  const TransitHomeView({super.key});

  @override
  State<TransitHomeView> createState() => _TransitHomeViewState();
}

class _TransitHomeViewState extends State<TransitHomeView> {
  final _controller = TransitController(FirebaseTransitService());
  bool _isRequesting = false;
  final Set<String> _dismissedNoticeRideIds = {};
  final Set<String> _notifiedDestinationTicketIds = {};
  final Set<String> _notifiedCompletedRideIds = {};
  final Set<String> _notifiedLocationRequestKeys = {};

  /// Dynamic campus stops derived directly from CampusMapView.campusLocations
  List<String> get _campusStops => CampusMapView.stopNames;

  @override
  void initState() {
    super.initState();
    if (_campusStops.isNotEmpty) {
      if (!_campusStops.contains(_controller.pickup)) {
        _controller.pickup = _campusStops.first;
      }
      if (!_campusStops.contains(_controller.drop)) {
        _controller.drop = _campusStops.length > 1
            ? _campusStops[1]
            : _campusStops.first;
      }
    }
    _controller.addListener(_refresh);
    _controller.load();
    UserNotificationService.initialize();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {});
    _checkBusDestinationReached();
    _checkEvCartDestinationReached();
    _checkDriverLocationRequest();
  }

  void _checkDriverLocationRequest() {
    final ride = _controller.activeRide;
    if (ride == null || !ride.locationRequested || ride.locationSharingEnabled) {
      return;
    }
    final key =
        '${ride.id}_${ride.locationRequestedAt?.millisecondsSinceEpoch ?? 0}';
    if (_notifiedLocationRequestKeys.contains(key)) return;
    _notifiedLocationRequestKeys.add(key);
    HapticFeedback.heavyImpact();
    UserNotificationService.showDestinationReachedNotification(
      id: ride.id.hashCode ^ 0x4C4F43,
      title: 'Driver Requested Your Location',
      body:
          '${ride.assignedCartName ?? 'Your EV Cart'} is asking for your live location to find you.',
    );
  }

  void _checkEvCartDestinationReached() {
    for (final ride in _controller.rides) {
      if (ride.status == 'completed' &&
          !_notifiedCompletedRideIds.contains(ride.id) &&
          DateTime.now().difference(ride.createdAt).inMinutes < 180) {
        _notifiedCompletedRideIds.add(ride.id);
        HapticFeedback.heavyImpact();
        UserNotificationService.showDestinationReachedNotification(
          id: ride.id.hashCode,
          title: 'Destination Reached!',
          body: 'You arrived at ${ride.drop}. Thank you for riding with Sarthi!',
        );
      }
    }
  }

  void _checkBusDestinationReached() {
    final activeOrBoardedTickets =
        _controller.tickets.where((t) => !t.isCancelled);
    for (final ticket in activeOrBoardedTickets) {
      if (_notifiedDestinationTicketIds.contains(ticket.id)) continue;
      final dest = ticket.destination.trim().toLowerCase();
      if (dest.isEmpty) continue;

      Bus? matchedBus;
      for (final b in _controller.buses) {
        final sameId = ticket.bus.id.isNotEmpty && b.id == ticket.bus.id;
        final sameRoute = ticket.bus.route.isNotEmpty &&
            b.route.trim().toLowerCase() == ticket.bus.route.trim().toLowerCase();
        if (sameId || sameRoute) {
          matchedBus = b;
          break;
        }
      }
      if (matchedBus == null) continue;

      final candidates = <String>[
        if (matchedBus.currentLocation != null) matchedBus.currentLocation!,
        if (matchedBus.stops.isNotEmpty &&
            matchedBus.currentStopIndex >= 0 &&
            matchedBus.currentStopIndex < matchedBus.stops.length)
          matchedBus.stops[matchedBus.currentStopIndex].name,
      ];

      final reached = candidates.any((stopName) {
        final s = stopName.trim().toLowerCase();
        return s.isNotEmpty &&
            (s == dest || s.contains(dest) || dest.contains(s));
      });

      if (reached) {
        _notifiedDestinationTicketIds.add(ticket.id);
        HapticFeedback.heavyImpact();
        UserNotificationService.showDestinationReachedNotification(
          id: ticket.id.hashCode,
          title: 'Destination Reached!',
          body:
              'Your bus (${matchedBus.route}) has reached your destination: ${ticket.destination}.',
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: const Row(
                children: [
                  Icon(Icons.notifications_active_rounded,
                      color: AppColors.emerald, size: 26),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Destination Reached!',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                  ),
                ],
              ),
              content: Text(
                'Your bus (${matchedBus!.route}) has reached your destination: ${ticket.destination}.',
                style: const TextStyle(fontSize: 14, color: Color(0xFF374151)),
              ),
              actions: [
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        });
      }
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_refresh);
    _controller.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF9FAFB),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Material(
            color: Colors.white,
            child: _controller.isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.emerald),
                  )
                : Column(
                    children: [
                      _header(),
                      Expanded(child: _passengerView()),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );

  Widget _header() => Container(
    padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.directions_bus_rounded,
            color: AppColors.emerald,
            size: 24,
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SARTHI',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: Color(0xFF111827),
                ),
              ),
              Text(
                'IIT Ropar Transit',
                style: TextStyle(
                  fontSize: 11,
                  color: Color(0xFF6B7280),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: _ticketsSheet,
          tooltip: 'My Tickets',
          icon: Badge(
            isLabelVisible: _controller.tickets.any((ticket) => ticket.isActive),
            label: Text(
              '${_controller.tickets.where((ticket) => ticket.isActive).length}',
            ),
            backgroundColor: AppColors.emerald,
            child: const Icon(
              Icons.confirmation_number_outlined,
              color: AppColors.emerald,
              size: 26,
            ),
          ),
        ),
        IconButton(
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const ProfilePage())),
          icon: const Icon(
            Icons.account_circle_outlined,
            color: Color(0xFF4B5563),
            size: 28,
          ),
          tooltip: 'Profile',
        ),
      ],
    ),
  );

  Widget _tab(String label, IconData icon, bool active, VoidCallback onTap) =>
      Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: active ? const Color(0xFFECFDF5) : const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active ? AppColors.emerald : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: active ? AppColors.emerald : const Color(0xFF6B7280),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: active
                        ? const Color(0xFF065F46)
                        : const Color(0xFF4B5563),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _passengerView() => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Row(
          children: [
            _tab(
              'EV Carts',
              Icons.airport_shuttle_rounded,
              !_controller.isBusTab,
              () => _controller.setPassengerTab(false),
            ),
            const SizedBox(width: 10),
            _tab(
              'City Buses',
              Icons.directions_bus_rounded,
              _controller.isBusTab,
              () => _controller.setPassengerTab(true),
            ),
          ],
        ),
      ),
      Expanded(child: _controller.isBusTab ? _busList() : _cartBooking()),
    ],
  );

  Widget _cartBooking() {
    final activeRide = _controller.activeRide;
    RideRequest? latestNoticeRide;
    if (activeRide == null) {
      for (final r in _controller.rides) {
        if ((r.status == 'rejected' ||
                r.status == 'completed' ||
                r.status == 'cancelled') &&
            !_dismissedNoticeRideIds.contains(r.id) &&
            DateTime.now().difference(r.createdAt).inMinutes < 60) {
          latestNoticeRide = r;
          break;
        }
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
        final maxSheetHeight = keyboardOpen
            ? constraints.maxHeight
            : constraints.maxHeight * 0.62;

        return Column(
          children: [
            if (!keyboardOpen)
              Expanded(
                child: CampusMapView(
                  pickupLocation: _controller.pickup,
                  dropLocation: _controller.drop,
                  cartLocations: _controller.cartLocations,
                  onSelectStop: (stop) {
                    if (stop != _controller.pickup) {
                      _controller.setDrop(stop);
                    }
                  },
                ),
              ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxSheetHeight),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 16,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: activeRide != null
                      ? _activeRideCard(activeRide)
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (latestNoticeRide != null)
                              _rideNoticeBanner(latestNoticeRide),
                            _cartBookingForm(),
                          ],
                        ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _rideNoticeBanner(RideRequest ride) {
    final isRejected = ride.status == 'rejected';
    final isCancelled = ride.status == 'cancelled';

    Color bgColor;
    Color borderColor;
    Color titleColor;
    Color subColor;
    IconData iconData;
    String title;
    String message;

    if (isRejected) {
      bgColor = const Color(0xFFFEF2F2);
      borderColor = const Color(0xFFFCA5A5);
      titleColor = const Color(0xFF991B1B);
      subColor = const Color(0xFFB91C1C);
      iconData = Icons.cancel_outlined;
      title = 'Ride Request Declined';
      message =
          'The driver was unable to accept your ride from ${ride.pickup} to ${ride.drop}. You can try requesting again.';
    } else if (isCancelled) {
      bgColor = const Color(0xFFFFFBEB);
      borderColor = const Color(0xFFFDE68A);
      titleColor = const Color(0xFFB45309);
      subColor = const Color(0xFF92400E);
      iconData = Icons.info_outline_rounded;
      title = 'Ride Request Cancelled';
      message =
          'Your ride request from ${ride.pickup} to ${ride.drop} has been cancelled.';
    } else {
      bgColor = const Color(0xFFECFDF5);
      borderColor = const Color(0xFFA7F3D0);
      titleColor = const Color(0xFF065F46);
      subColor = const Color(0xFF047857);
      iconData = Icons.check_circle_outline;
      title = 'Ride Completed!';
      message =
          'You arrived at ${ride.drop}. Thank you for traveling with Sarthi!';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(iconData, color: titleColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(message, style: TextStyle(fontSize: 11, color: subColor)),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => setState(() => _dismissedNoticeRideIds.add(ride.id)),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(Icons.close, size: 16, color: titleColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _activeRideCard(RideRequest ride) {
    Color statusColor;
    String statusTitle;
    IconData statusIcon;
    String? assignedLabel;

    switch (ride.status) {
      case 'accepted':
        statusColor = const Color(0xFF2563EB);
        statusTitle =
            (ride.assignedCartName != null && ride.assignedCartName!.isNotEmpty)
            ? '${ride.assignedCartName} En Route'
            : 'Cart Assigned & En Route';
        statusIcon = Icons.airport_shuttle;
        if (ride.assignedCartName != null &&
            ride.assignedCartName!.isNotEmpty) {
          assignedLabel = ride.assignedCartName;
        }
        break;
      case 'arriving':
        statusColor = const Color(0xFF7C3AED);
        statusTitle = 'Cart Arrived at Pickup';
        statusIcon = Icons.location_on;
        break;
      case 'in_progress':
        statusColor = AppColors.emerald;
        statusTitle = 'Ride in Progress';
        statusIcon = Icons.navigation;
        break;
      default:
        statusColor = const Color(0xFFD97706);
        statusTitle = 'Searching for Nearest EV Cart...';
        statusIcon = Icons.hourglass_top_rounded;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Status header row ──────────────────────────────────────
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.13),
                shape: BoxShape.circle,
              ),
              child: Icon(statusIcon, color: statusColor, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    statusTitle,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                    ),
                  ),
                  Text(
                    assignedLabel ?? 'Requested ${ride.createdLabel}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // ── Pickup / Drop container ────────────────────────────────
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(Icons.circle, color: AppColors.emerald, size: 9),
                  const SizedBox(width: 8),
                  const Text(
                    'Pickup: ',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: Color(0xFF374151),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      ride.pickup,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF374151),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.location_on,
                    color: Colors.redAccent,
                    size: 11,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Drop: ',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: Color(0xFF374151),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      ride.drop,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF374151),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (ride.formattedPurpose.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 13,
                        color: Color(0xFF047857),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Purpose: ${ride.formattedPurpose}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF065F46),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        // ── Live Location Request / Sharing Controls ──────────────
        if (ride.locationRequested && !ride.locationSharingEnabled) ...[
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(
                      Icons.my_location_rounded,
                      size: 16,
                      color: Color(0xFF1D4ED8),
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Driver requested your live location',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E3A8A),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            _controller.declineLocationRequest(ride.id),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF475569),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Decline',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () =>
                            _controller.startSharingRideLocation(ride.id),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Share Live GPS',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () async {
              if (ride.locationSharingEnabled) {
                await _controller.stopSharingRideLocation(ride.id);
              } else {
                await _controller.startSharingRideLocation(ride.id);
              }
            },
            icon: Icon(
              ride.locationSharingEnabled
                  ? Icons.location_off_rounded
                  : Icons.my_location_rounded,
              size: 15,
              color: ride.locationSharingEnabled
                  ? const Color(0xFF047857)
                  : const Color(0xFF2563EB),
            ),
            label: Text(
              ride.locationSharingEnabled
                  ? 'Sharing Live Location (Tap to Stop)'
                  : 'Share My Live Location',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: ride.locationSharingEnabled
                    ? const Color(0xFF047857)
                    : const Color(0xFF2563EB),
              ),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor: ride.locationSharingEnabled
                  ? const Color(0xFFECFDF5)
                  : const Color(0xFFEFF6FF),
              side: BorderSide(
                color: ride.locationSharingEnabled
                    ? const Color(0xFFA7F3D0)
                    : const Color(0xFFBFDBFE),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(vertical: 9),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        const SizedBox(height: 8),
        // ── Cancel button ──────────────────────────────────────────
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () async {
              await _controller.cancelActiveRide(ride.id);
            },
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFFCA5A5)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(vertical: 10),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(Icons.close, size: 14, color: Colors.redAccent),
                SizedBox(width: 6),
                Text(
                  'Cancel Request',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.redAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _cartBookingForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: Color(0xFFECFDF5),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.electric_rickshaw,
                color: AppColors.emerald,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Campus EV Cart',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Free Campus Shuttle',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF059669),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, color: AppColors.emerald, size: 7),
                  SizedBox(width: 4),
                  Text(
                    'Available',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF065F46),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Pickup dropdown
        _stopDropdown(
          label: 'Pickup Point',
          icon: Icons.my_location,
          iconColor: AppColors.emerald,
          value: _controller.pickup,
          onChanged: (val) {
            if (val != null) _controller.setPickup(val);
          },
        ),
        const SizedBox(height: 10),
        // Drop dropdown
        _stopDropdown(
          label: 'Drop Location',
          icon: Icons.location_on,
          iconColor: Colors.redAccent,
          value: _controller.drop,
          onChanged: (val) {
            if (val != null) _controller.setDrop(val);
          },
        ),
        const SizedBox(height: 12),
        // Purpose selector
        const Text(
          'Purpose of Ride',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF374151),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: RideRequest.purposeOptions.map((option) {
            final isSelected = _controller.selectedPurpose == option;
            final IconData iconData = option == RideRequest.purposeDisability
                ? Icons.accessible_rounded
                : (option == RideRequest.purposeLuggage
                      ? Icons.luggage_rounded
                      : Icons.edit_note_rounded);
            return ChoiceChip(
              avatar: Icon(
                iconData,
                size: 16,
                color: isSelected ? Colors.white : AppColors.emerald,
              ),
              label: Text(
                option,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : const Color(0xFF1F2937),
                ),
              ),
              selected: isSelected,
              selectedColor: AppColors.emerald,
              backgroundColor: const Color(0xFFF3F4F6),
              showCheckmark: false,
              onSelected: (_) => _controller.setPurpose(option),
            );
          }).toList(),
        ),
        if (_controller.selectedPurpose == RideRequest.purposeOther) ...[
          const SizedBox(height: 8),
          TextField(
            onChanged: _controller.setPurposeDetails,
            textInputAction: TextInputAction.done,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Please mention your reason',
              hintStyle: const TextStyle(fontSize: 12),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: AppColors.emerald,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        // Request button
        ElevatedButton(
          onPressed: _isRequesting
              ? null
              : () async {
                  if (_controller.pickup == _controller.drop) {
                    _showMessage(
                      'Pickup and Drop cannot be the same location.',
                    );
                    return;
                  }
                  final purposeError = _controller.validatePurpose();
                  if (purposeError != null) {
                    _showMessage(purposeError);
                    return;
                  }
                  setState(() => _isRequesting = true);
                  try {
                    await _controller.requestCart();
                    _showMessage('EV Cart requested successfully!');
                  } catch (e) {
                    _showMessage(e.toString().replaceAll('Exception: ', ''));
                    debugPrint('Failed to request cart: $e');
                  } finally {
                    if (mounted) setState(() => _isRequesting = false);
                  }
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.emerald,
            padding: const EdgeInsets.symmetric(vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 1,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_isRequesting)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              else
                const Icon(Icons.flash_on, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Text(
                _isRequesting ? 'Requesting...' : 'Request EV Cart Now',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stopDropdown({
    required String label,
    required IconData icon,
    required Color iconColor,
    required String value,
    required ValueChanged<String?> onChanged,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
    decoration: BoxDecoration(
      color: const Color(0xFFF9FAFB),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE5E7EB)),
    ),
    child: Row(
      children: [
        Icon(icon, color: iconColor, size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: _campusStops.contains(value) ? value : _campusStops.first,
              items: _campusStops
                  .map(
                    (stop) => DropdownMenuItem(
                      value: stop,
                      child: Text(
                        stop,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    ),
  );
  Widget _daySelectorBar() {
    final activeKey = _controller.selectedScheduleDayKey;
    final isCustom = activeKey == 'custom';

    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _compactDayItem(
              label: 'Today',
              isSelected: activeKey == 'today',
              onTap: () => _controller.selectScheduleDay('today'),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _compactDayItem(
              label: 'Tomorrow',
              isSelected: activeKey == 'tomorrow',
              onTap: () => _controller.selectScheduleDay('tomorrow'),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _compactDayItem(
              label: isCustom
                  ? _controller.formatShortDate(
                      _controller.selectedScheduleDate,
                    )
                  : 'Date',
              icon: Icons.calendar_today_rounded,
              isSelected: isCustom,
              onTap: _pickCustomDate,
            ),
          ),
        ],
      ),
    );
  }

  Widget _compactDayItem({
    required String label,
    IconData? icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.emerald : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.emerald.withValues(alpha: 0.25),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 13,
                color: isSelected ? Colors.white : const Color(0xFF64748B),
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  color: isSelected ? Colors.white : const Color(0xFF475569),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickCustomDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _controller.selectedScheduleDate,
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.emerald,
              onPrimary: Colors.white,
              onSurface: Color(0xFF1F2937),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      await _controller.selectScheduleDay('custom', date: picked);
    }
  }

  Widget _busList() {
    final activeTickets =
        _controller.tickets.where((t) => t.isActive).toList();
    final nonCancelledTickets =
        _controller.tickets.where((t) => !t.isCancelled).toList();
    final latestActiveTicket = activeTickets.isNotEmpty
        ? activeTickets.first
        : (nonCancelledTickets.isNotEmpty ? nonCancelledTickets.first : null);

    final displayedBuses = _controller.activeDisplayedBuses;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (latestActiveTicket != null) ...[
          _activeBusTicketBanner(latestActiveTicket),
          const SizedBox(height: 12),
        ],

        // 1. Day Selector Bar (Today, Tomorrow, and Date Picker)
        _daySelectorBar(),
        const SizedBox(height: 14),

        // 2. Schedule Section Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Trips for ${_controller.selectedScheduleDayLabel}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${displayedBuses.length} scheduled trips available',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
            if (_controller.tickets.isNotEmpty)
              GestureDetector(
                onTap: _ticketsSheet,
                child: Text(
                  'My Tickets (${_controller.tickets.length})',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.emerald,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        // 3. Loading state / Empty state / Bus cards
        if (_controller.isLoadingSchedule)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.emerald),
            ),
          )
        else if (displayedBuses.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.directions_bus_outlined,
                    size: 44,
                    color: Color(0xFF9CA3AF),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'No scheduled buses found for this day',
                    style: TextStyle(color: Color(0xFF6B7280), fontSize: 14),
                  ),
                ],
              ),
            ),
          )
        else
          for (final bus in displayedBuses) ...[
            _busCard(bus),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _activeBusTicketBanner(Ticket ticket) {
    final isConfirmed = ticket.isConfirmed;
    final color = isConfirmed ? const Color(0xFF2563EB) : AppColors.emerald;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showTicketDialog(ticket),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isConfirmed
                ? const Color(0xFFEFF6FF)
                : const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isConfirmed
                  ? const Color(0xFFBFDBFE)
                  : const Color(0xFFA7F3D0),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isConfirmed ? Icons.verified_rounded : Icons.qr_code_rounded,
                  color: color,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            ticket.bus.route,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1F2937),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            ticket.bus.departureTime,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${ticket.pickup} ➔ ${ticket.destination} · Pass: ${ticket.id}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF6B7280),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isConfirmed ? 'Receipt' : 'Confirm',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _busCard(Bus bus) {
    final int onboarded = bus.onboardedPassengers;
    final int capacity = bus.totalSeats;
    final double occupancy = bus.occupancyRate;
    final Color occupancyColor = bus.isFull
        ? Colors.redAccent
        : (occupancy >= 0.8 ? const Color(0xFFF59E0B) : AppColors.emerald);
    final isStarted = _controller.isTripStarted(bus);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openBusLiveTrackingModal(bus),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE5E7EB)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top line: Departure time, Live Speed badge (ONLY if started), Reg number
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.schedule,
                              size: 13,
                              color: AppColors.emerald,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              bus.departureTime,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF065F46),
                              ),
                            ),
                            if (bus.arrivalTime != null &&
                                bus.arrivalTime!.isNotEmpty) ...[
                              Text(
                                ' → ${bus.arrivalTime}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF047857),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Speed badge ONLY shown if trip is actively running:
                      if (isStarted)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0F2FE),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 5,
                                height: 5,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF0284C7),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                bus.speed,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0284C7),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Scheduled',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Text(
                    bus.registrationNumber,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),

              // Route name as title (compact modern typography)
              Text(
                bus.route,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                  height: 1.25,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),

              // Compressed inline passenger occupancy bar
              Row(
                children: [
                  const Icon(
                    Icons.people_outline_rounded,
                    size: 13,
                    color: Color(0xFF64748B),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$onboarded/$capacity onboard',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: occupancy,
                        minHeight: 4,
                        backgroundColor: const Color(0xFFE2E8F0),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          occupancyColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${(occupancy * 100).round()}%',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: occupancyColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Bottom row: Seats available + Live Route button & Book Seat button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.event_seat_rounded,
                        size: 14,
                        color: bus.isFull
                            ? Colors.redAccent
                            : AppColors.emerald,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        bus.isFull ? 'Bus Full' : '${bus.availableSeats} seats',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: bus.isFull
                              ? Colors.redAccent
                              : const Color(0xFF047857),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: () => _openBusLiveTrackingModal(bus),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0F9FF),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.route_rounded,
                                size: 13,
                                color: Color(0xFF0284C7),
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Live Route',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0284C7),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        height: 28,
                        child: ElevatedButton(
                          onPressed: bus.isFull
                              ? null
                              : () => _openBookSeatModal(bus),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.emerald,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            elevation: 0,
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text(
                            'Book Seat',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openBusLiveTrackingModal(Bus bus) {
    BusLiveTrackingSheet.show(
      context,
      bus: bus,
      onBookSeat: () => _openBookSeatModal(bus),
    );
  }

  void _openBookSeatModal(Bus bus) {
    final stops = bus.availableStops;
    String selectedPickup = stops.isNotEmpty ? stops.first : 'Main Campus';
    String selectedDrop = stops.length > 1 ? stops.last : selectedPickup;
    bool isBooking = false;
    String? errorMsg;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bCtx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final isSameStop = selectedPickup == selectedDrop;

          return Container(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1D5DB),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.emerald.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.directions_bus_rounded,
                        color: AppColors.emerald,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bus.route,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF18181B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Departure: ${bus.departureTime} · ${bus.registrationNumber}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF71717A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4FDF8),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.event_seat_rounded,
                        size: 16,
                        color: Color(0xFF059669),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${bus.availableSeats} of ${bus.totalSeats} seats remaining',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF047857),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Select Boarding & Destination Stops',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF3F3F46),
                  ),
                ),
                const SizedBox(height: 10),
                // Pickup Stop
                _stopPickerDropdown(
                  label: 'Boarding Point (Pickup)',
                  icon: Icons.trip_origin_rounded,
                  iconColor: AppColors.emerald,
                  value: selectedPickup,
                  options: stops,
                  onChanged: (val) {
                    if (val != null) {
                      setModalState(() {
                        selectedPickup = val;
                        errorMsg = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                // Destination Stop
                _stopPickerDropdown(
                  label: 'Destination (Drop-off)',
                  icon: Icons.location_on_rounded,
                  iconColor: Colors.redAccent,
                  value: selectedDrop,
                  options: stops,
                  onChanged: (val) {
                    if (val != null) {
                      setModalState(() {
                        selectedDrop = val;
                        errorMsg = null;
                      });
                    }
                  },
                ),
                if (isSameStop) ...[
                  const SizedBox(height: 8),
                  const Text(
                    '⚠ Boarding point and destination must be different.',
                    style: TextStyle(
                      color: Color(0xFFDC2626),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errorMsg!,
                    style: const TextStyle(
                      color: Color(0xFFDC2626),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: (isSameStop || isBooking)
                      ? null
                      : () async {
                          setModalState(() {
                            isBooking = true;
                            errorMsg = null;
                          });
                          try {
                            final ticket = await _controller.bookBus(
                              bus,
                              pickup: selectedPickup,
                              destination: selectedDrop,
                            );
                            if (mounted && bCtx.mounted) {
                              Navigator.pop(bCtx);
                              _showTicketDialog(ticket);
                            }
                          } catch (e) {
                            setModalState(() {
                              isBooking = false;
                              errorMsg = 'Failed to book seat: $e';
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: isBooking
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Confirm Seat & Generate Ticket',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _stopPickerDropdown({
    required String label,
    required IconData icon,
    required Color iconColor,
    required String value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
  }) {
    final validValue = options.contains(value) ? value : options.first;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: validValue,
                isExpanded: true,
                icon: const Icon(
                  Icons.keyboard_arrow_down,
                  color: Color(0xFF9CA3AF),
                  size: 20,
                ),
                items: options.map((s) {
                  return DropdownMenuItem<String>(
                    value: s,
                    child: Text(
                      s,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF1F2937),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showTicketDialog(Ticket ticket) {
    bool isSubmitting = false;
    String? errorMsg;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          Future<void> confirmWithCode(String code, String method) async {
            if (isSubmitting) return;
            setDialogState(() {
              isSubmitting = true;
              errorMsg = null;
            });
            try {
              final updated = await _controller.confirmBusTicket(
                ticket: ticket,
                code: code,
                method: method,
              );
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Ticket ${updated.id} confirmed! Have a safe trip.'),
                    backgroundColor: AppColors.emerald,
                  ),
                );
              }
            } catch (e) {
              if (!ctx.mounted) return;
              setDialogState(() {
                isSubmitting = false;
                errorMsg = e.toString().replaceAll('Exception: ', '');
              });
            }
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      ticket.isConfirmed
                          ? Icons.verified_rounded
                          : Icons.confirmation_number_rounded,
                      color: ticket.isConfirmed
                          ? const Color(0xFF2563EB)
                          : AppColors.emerald,
                      size: 26,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      ticket.isConfirmed ? 'Ticket Boarded' : 'Confirm Ticket',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: ticket.isConfirmed
                        ? const Color(0xFFDBEAFE)
                        : const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    ticket.isConfirmed ? 'BOARDED' : 'VALID',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: ticket.isConfirmed
                          ? const Color(0xFF1D4ED8)
                          : const Color(0xFF15803D),
                    ),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    ticket.bus.route,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Departure: ${ticket.bus.departureTime} · ${ticket.bus.registrationNumber}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                  ),
                  const SizedBox(height: 10),
                  // Pickup and destination chips
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9FAFB),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.circle, color: AppColors.emerald, size: 8),
                            const SizedBox(width: 6),
                            const Text(
                              'Pickup: ',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                            Expanded(
                              child: Text(
                                ticket.pickup,
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.location_on,
                                color: Colors.redAccent, size: 10),
                            const SizedBox(width: 6),
                            const Text(
                              'Drop: ',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                            Expanded(
                              child: Text(
                                ticket.destination,
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.emerald.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.emerald.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      ticket.id,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: AppColors.emerald,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (ticket.isConfirmed)
                    const Text(
                      '✓ Boarding confirmed. Welcome aboard!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1D4ED8),
                      ),
                    )
                  else ...[
                    // Scan Driver's QR Code with camera
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                final scanned = await Navigator.of(context).push<String>(
                                  MaterialPageRoute<String>(
                                    builder: (_) => const BusQrScannerView(),
                                  ),
                                );
                                if (scanned != null && scanned.trim().isNotEmpty) {
                                  await confirmWithCode(scanned, 'qr_scan');
                                }
                              },
                        icon: isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.qr_code_scanner_rounded, size: 20),
                        label: const Text(
                          'Scan Driver QR Code',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.emerald,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorMsg!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFFDC2626),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Close',
                  style: TextStyle(
                    color: AppColors.emerald,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _ticketsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        expand: false,
        builder: (_, scrollController) => Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'My Transit Tickets',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              const Text(
                'Stored securely in Firebase',
                style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _controller.tickets.isEmpty
                    ? const Center(
                        child: Text(
                          'No tickets booked yet.',
                          style: TextStyle(color: Color(0xFF6B7280)),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        itemCount: _controller.tickets.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final ticket = _controller.tickets[index];
                          return Material(
                            color: const Color(0xFFF9FAFB),
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              onTap: ticket.isCancelled
                                  ? null
                                  : () {
                                      Navigator.pop(context);
                                      _showTicketDialog(ticket);
                                    },
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFE5E7EB),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      ticket.isCancelled
                                          ? Icons.cancel_outlined
                                          : (ticket.isConfirmed
                                                ? Icons.verified_rounded
                                                : Icons.confirmation_number_rounded),
                                      color: ticket.isCancelled
                                          ? const Color(0xFF9CA3AF)
                                          : (ticket.isConfirmed
                                                ? const Color(0xFF2563EB)
                                                : AppColors.emerald),
                                      size: 32,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  ticket.bus.route,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14,
                                                    color: ticket.isCancelled
                                                        ? const Color(0xFF9CA3AF)
                                                        : null,
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: ticket.isCancelled
                                                      ? const Color(0xFFFEE2E2)
                                                      : (ticket.isConfirmed
                                                            ? const Color(0xFFDBEAFE)
                                                            : const Color(0xFFDCFCE7)),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  ticket.isCancelled
                                                      ? 'CANCELLED'
                                                      : (ticket.isConfirmed
                                                            ? 'BOARDED'
                                                            : 'VALID'),
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.bold,
                                                    color: ticket.isCancelled
                                                        ? const Color(0xFFDC2626)
                                                        : (ticket.isConfirmed
                                                              ? const Color(0xFF1D4ED8)
                                                              : const Color(0xFF15803D)),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${ticket.pickup} ➔ ${ticket.destination}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: Color(0xFF374151),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Departure: ${ticket.bus.departureTime} · ${ticket.bus.registrationNumber}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF6B7280),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Ticket: ${ticket.id}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: ticket.isConfirmed
                                                  ? const Color(0xFF2563EB)
                                                  : AppColors.emerald,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.emerald.withValues(
                                          alpha: 0.1,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.qr_code_2_rounded,
                                            size: 16,
                                            color: AppColors.emerald,
                                          ),
                                          SizedBox(width: 4),
                                          Text(
                                            'QR',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.emerald,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
