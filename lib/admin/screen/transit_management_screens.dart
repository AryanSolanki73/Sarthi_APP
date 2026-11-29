import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:sarthi_app/models/bus.dart';
import 'package:sarthi_app/models/cart_location.dart';
import 'package:sarthi_app/models/ride_request.dart';
import 'package:sarthi_app/models/ticket.dart';
import 'package:sarthi_app/views/transit/campus_map_view.dart';

import '../models/admin_role.dart';
import '../widgets/admin_collapsible_sidebar.dart';

const _green = Color(0xFF087F5B);
const _mint = Color(0xFFE7F6EF);
const _ink = Color(0xFF18231F);
const _muted = Color(0xFF7B8983);
const _line = Color(0xFFE7ECE9);
const _pageBackground = Color(0xFFF5F7F6);

class BusManagementScreen extends StatelessWidget {
  const BusManagementScreen({super.key, this.adminProfile});

  final AdminProfile? adminProfile;

  void _showAddBusDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => const _AddBusDialog(),
    );
  }

  void _showAssignDriverDialog(
    BuildContext context,
    String docId,
    String registration,
    String? currentDriver,
    String? currentPhone,
  ) {
    showDialog<void>(
      context: context,
      builder: (context) => _AssignBusDriverDialog(
        docId: docId,
        registration: registration,
        currentDriver: currentDriver,
        currentPhone: currentPhone,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _AdminFirestoreListScreen(
    sidebarSection: AdminSidebarSection.busFleet,
    adminProfile: adminProfile,
    title: 'Bus fleet records',
    subtitle: 'Bus fleet inventory and assigned captains',
    collection: 'buses',
    searchHint: 'Search route, registration number, or driver...',
    actionButton: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: _green,
            side: const BorderSide(color: _green),
          ),
          icon: const Icon(Icons.badge_outlined, size: 16),
          label: const Text('Bus Drivers', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const DriverManagementScreen(serviceTypeFilter: 'bus'),
            ),
          ),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: _green),
          icon: const Icon(Icons.add, size: 16),
          label: const Text('Add Bus', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          onPressed: () => _showAddBusDialog(context),
        ),
      ],
    ),
    searchText: (data, id) =>
        '$id ${data['route'] ?? ''} ${data['registrationNumber'] ?? ''} ${data['driverName'] ?? ''}',
    customListBuilder: (context, filteredDocs) {
      final grouped = <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};
      for (final doc in filteredDocs) {
        final rawReg = (doc.data()['registrationNumber'] ?? doc.id).toString().trim();
        final key = rawReg.isNotEmpty ? rawReg.toUpperCase() : doc.id;
        grouped.putIfAbsent(key, () => []).add(doc);
      }

      return Column(
        children: grouped.entries.map((entry) {
          final group = entry.value;
          final primaryDoc = group.first;
          final primaryData = primaryDoc.data();
          final registration = (primaryData['registrationNumber'] ?? primaryDoc.id)
              .toString()
              .trim();
          final bus = Bus.fromDoc(primaryDoc);

          String? driverName;
          String? driverPhone;
          int maxSeats = bus.totalSeats;
          bool anyActive = false;
          final times = <String>[];

          for (final d in group) {
            final data = d.data();
            final dn = (data['driverName'] ?? '').toString().trim();
            if (driverName == null && dn.isNotEmpty) {
              driverName = dn;
              driverPhone = (data['driverPhone'] ?? '').toString().trim();
            }
            final ts = (data['totalSeats'] as num?)?.toInt() ?? 0;
            if (ts > maxSeats) maxSeats = ts;
            if (data['isActive'] == true) anyActive = true;
            final dep = (data['departureTime'] ?? '').toString().trim();
            if (dep.isNotEmpty && !times.contains(dep) && times.length < 3) {
              times.add(dep);
            }
          }

          final tripSummary = group.length == 1
              ? '1 trip (${times.isNotEmpty ? times.first : bus.route})'
              : 'Reused across ${group.length} trips${times.isNotEmpty ? ' · ${times.join(', ')}${group.length > 3 ? '...' : ''}' : ''}';

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _RecordCard(
              icon: Icons.directions_bus_outlined,
              title: registration.isNotEmpty ? registration : 'Registration unavailable',
              subtitle: tripSummary,
              details:
                  'Capacity: $maxSeats seats · Driver: ${driverName?.isNotEmpty == true ? '$driverName (${driverPhone?.isNotEmpty == true ? driverPhone : 'No phone'})' : 'Unassigned'}',
              status: anyActive ? 'Active' : 'Inactive',
              statusGood: anyActive,
              action: Wrap(
                spacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      side: const BorderSide(color: _green),
                    ),
                    icon: const Icon(Icons.person_add_alt_1_outlined, size: 14, color: _green),
                    label: Text(
                      driverName?.isNotEmpty == true ? 'Reassign Driver' : 'Assign Driver',
                      style: const TextStyle(fontSize: 11, color: _green, fontWeight: FontWeight.w700),
                    ),
                    onPressed: () => _showAssignDriverDialog(
                      context,
                      primaryDoc.id,
                      registration,
                      driverName,
                      driverPhone,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit bus info',
                    icon: const Icon(Icons.edit_outlined, size: 18, color: _green),
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => _EditBusDialog(
                        docId: primaryDoc.id,
                        registration: registration,
                        totalSeats: maxSeats,
                        isActive: anyActive,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete bus',
                    icon: const Icon(Icons.delete_outline, size: 18, color: Color(0xFFC62828)),
                    onPressed: () => _confirmAndDelete(
                      context,
                      title: 'Delete Bus $registration?',
                      message:
                          'This removes all $registration fleet records (${group.length} ${group.length == 1 ? 'entry' : 'entries'}) from Firestore.',
                      onDelete: () async {
                        final matching = await FirebaseFirestore.instance
                            .collection('buses')
                            .where('registrationNumber', isEqualTo: registration)
                            .get();
                        final batch = FirebaseFirestore.instance.batch();
                        if (matching.docs.isEmpty) {
                          batch.delete(
                            FirebaseFirestore.instance.collection('buses').doc(primaryDoc.id),
                          );
                        } else {
                          for (final d in matching.docs) {
                            batch.delete(d.reference);
                          }
                        }
                        await batch.commit();
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      );
    },
    rowBuilder: (context, doc) => const SizedBox.shrink(),
  );
}

class CartLocationManagementScreen extends StatelessWidget {
  const CartLocationManagementScreen({super.key, this.adminProfile});

  final AdminProfile? adminProfile;

  void _showAddCartDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => const _AddCartDialog(),
    );
  }

  void _showAssignShiftDialog(
    BuildContext context,
    String docId,
    String name,
    String? currentDriver,
    String? currentShift,
  ) {
    showDialog<void>(
      context: context,
      builder: (context) => AssignCartDriverShiftDialog(
        docId: docId,
        cartName: name,
        currentDriver: currentDriver,
        currentShift: currentShift,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _AdminFirestoreListScreen(
    sidebarSection: AdminSidebarSection.cartLocations,
    adminProfile: adminProfile,
    title: 'EV cart fleet & locations',
    subtitle: 'Campus electric shuttles, battery, and driver shift assignments',
    collection: 'locations',
    searchHint: 'Search cart name, driver, or shift...',
    actionButton: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF0F766E),
            side: const BorderSide(color: Color(0xFF0F766E)),
          ),
          icon: const Icon(Icons.badge_outlined, size: 16),
          label: const Text('Manage Cart Drivers', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const DriverManagementScreen(serviceTypeFilter: 'ev'),
            ),
          ),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
          icon: const Icon(Icons.add, size: 16),
          label: const Text('Add EV Cart', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          onPressed: () => _showAddCartDialog(context),
        ),
      ],
    ),
    searchText: (data, id) =>
        '$id ${data['name'] ?? ''} ${data['status'] ?? ''} ${data['driverName'] ?? ''} ${data['driverShift'] ?? ''}',
    rowBuilder: (context, doc) {
      final cart = CartLocation.fromDoc(doc);
      final data = doc.data();
      final hasCoordinates =
          data['latitude'] is num && data['longitude'] is num;
      final location = hasCoordinates
          ? '${cart.latitude}, ${cart.longitude}'
          : 'Campus zone';
      final name = data['name']?.toString() ?? cart.name;
      final battery = data['batteryLevel'] ?? cart.batteryLevel;
      final driverOnline = data['driverOnline'] as bool? ?? cart.driverOnline;
      final driverName = data['driverName']?.toString();
      final driverShift = data['driverShift']?.toString();

      return _RecordCard(
        icon: Icons.electric_car_outlined,
        title: name.isNotEmpty ? name : 'Cart name unavailable',
        subtitle: 'Shift: ${driverShift?.isNotEmpty == true ? driverShift : 'Unscheduled'} · Loc: $location',
        details:
            'Battery: $battery% · Pilot: ${driverName?.isNotEmpty == true ? driverName : 'Unassigned'} · Online: ${driverOnline ? 'Yes' : 'No'}${data['updatedAt'] == null ? '' : ' · Updated ${_storedDate(data['updatedAt'])}'}',
        status: cart.isOnline ? 'Active' : 'Offline',
        statusGood: cart.isOnline,
        action: Wrap(
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                side: const BorderSide(color: Color(0xFF0F766E)),
              ),
              icon: const Icon(Icons.schedule_rounded, size: 14, color: Color(0xFF0F766E)),
              label: Text(
                driverName?.isNotEmpty == true ? 'Assign Shift' : 'Assign Driver & Shift',
                style: const TextStyle(fontSize: 11, color: Color(0xFF0F766E), fontWeight: FontWeight.w700),
              ),
              onPressed: () => _showAssignShiftDialog(
                context,
                doc.id,
                name,
                driverName,
                driverShift,
              ),
            ),
            IconButton(
              tooltip: 'Edit cart info',
              icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF0F766E)),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _EditCartDialog(
                  docId: doc.id,
                  name: name,
                  batteryLevel: (battery is num) ? battery.toInt() : 100,
                  driverOnline: driverOnline,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Delete cart',
              icon: const Icon(Icons.delete_outline, size: 18, color: Color(0xFFC62828)),
              onPressed: () => _confirmAndDelete(
                context,
                title: 'Delete EV Cart "$name"?',
                message: 'This removes the cart from Firestore locations.',
                onDelete: () => FirebaseFirestore.instance
                    .collection('locations')
                    .doc(doc.id)
                    .delete(),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class DriverManagementScreen extends StatelessWidget {
  const DriverManagementScreen({
    super.key,
    this.serviceTypeFilter,
    this.adminProfile,
  });

  /// Optional `'bus'` or `'ev'` filter to scope the screen to a single portal.
  final String? serviceTypeFilter;
  final AdminProfile? adminProfile;

  void _showAddDriverDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => _AddDriverDialog(lockedServiceType: serviceTypeFilter),
    );
  }

  void _showAssignVehicleDialog(
    BuildContext context,
    String docId,
    String name,
    String type,
    String? currentVehicle,
    String? currentShift,
  ) {
    showDialog<void>(
      context: context,
      builder: (context) => _AssignDriverShiftVehicleDialog(
        docId: docId,
        driverName: name,
        serviceType: type,
        currentVehicle: currentVehicle,
        currentShift: currentShift,
      ),
    );
  }

  static bool _isDriverDoc(Map<String, dynamic> data) {
    final driverType = data['driverType']?.toString().toLowerCase() ?? '';
    final serviceType = data['serviceType']?.toString().toLowerCase() ?? '';
    final role = data['role']?.toString().toLowerCase() ?? '';
    return driverType == 'bus' ||
        driverType == 'cart' ||
        serviceType == 'bus' ||
        serviceType == 'ev' ||
        role.contains('driver');
  }

  static String _resolveDriverType(Map<String, dynamic> data) {
    final driverType = data['driverType']?.toString().toLowerCase() ?? '';
    if (driverType == 'cart' || driverType == 'ev') return 'cart';
    if (driverType == 'bus') return 'bus';
    final serviceType = data['serviceType']?.toString().toLowerCase() ?? '';
    if (serviceType == 'ev' || serviceType == 'cart') return 'cart';
    final role = data['role']?.toString().toLowerCase() ?? '';
    if (role.contains('ev') || role.contains('cart')) return 'cart';
    return 'bus';
  }

  @override
  Widget build(BuildContext context) {
    final isBusOnly = serviceTypeFilter == 'bus';
    final isEvOnly = serviceTypeFilter == 'ev';
    final accentColor = isEvOnly ? const Color(0xFF0F766E) : _green;

    return _AdminFirestoreListScreen(
      sidebarSection: AdminSidebarSection.drivers,
      adminProfile: adminProfile,
      title: isBusOnly
          ? 'Bus Drivers'
          : isEvOnly
              ? 'EV Cart Drivers'
              : 'Drivers Registry',
      subtitle: isBusOnly
          ? 'Create bus driver credentials, assign buses, and manage shifts'
          : isEvOnly
              ? 'Create cart driver credentials, assign carts, and manage shifts'
              : 'Bus drivers and EV cart drivers shift roster',
      collection: 'users',
      searchHint: 'Search driver name, email, vehicle, phone, or shift...',
      docFilter: (data) {
        if (!_isDriverDoc(data)) return false;
        final kind = _resolveDriverType(data);
        if (isBusOnly) return kind == 'bus';
        if (isEvOnly) return kind == 'cart';
        return true;
      },
      actionButton: FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: accentColor),
        icon: const Icon(Icons.person_add_rounded, size: 16),
        label: Text(
          isBusOnly
              ? 'Add Bus Driver'
              : isEvOnly
                  ? 'Add Cart Driver'
                  : 'Add Driver',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        onPressed: () => _showAddDriverDialog(context),
      ),
      searchText: (data, id) =>
          '$id ${data['name'] ?? ''} ${data['email'] ?? ''} ${data['phone'] ?? ''} ${data['driverType'] ?? ''} ${data['serviceType'] ?? ''} ${data['assignedVehicle'] ?? ''} ${data['shift'] ?? ''}',
      rowBuilder: (context, doc) {
        final data = doc.data();
        final name = data['name']?.toString() ?? 'Driver';
        final email = data['email']?.toString() ?? '';
        final phone = data['phone']?.toString() ?? 'No phone';
        final driverType = _resolveDriverType(data);
        final isEv = driverType == 'cart';
        final serviceType = isEv ? 'ev' : 'bus';
        final license = data['licenseNumber']?.toString() ?? 'N/A';
        final shift = data['shift']?.toString() ?? 'General Shift';
        final vehicle = data['assignedVehicle']?.toString();
        final status = data['status']?.toString() ?? 'Active';
        final isActive = status.toLowerCase() != 'inactive';
        final typeLabel = isEv ? 'Cart Driver' : 'Bus Driver';
        final identityLine = email.isNotEmpty
            ? '$typeLabel · $email · $phone · License: $license'
            : '$typeLabel · $phone · License: $license';

        return _RecordCard(
          icon: isEv ? Icons.electric_car_rounded : Icons.directions_bus_rounded,
          title: name,
          subtitle: identityLine,
          details: 'Assigned: ${vehicle?.isNotEmpty == true ? vehicle : 'Unassigned'} · Shift: $shift',
          status: status,
          statusGood: isActive,
          action: Wrap(
            spacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  side: BorderSide(color: isEv ? const Color(0xFF0F766E) : _green),
                ),
                icon: Icon(Icons.edit_calendar_rounded, size: 14, color: isEv ? const Color(0xFF0F766E) : _green),
                label: Text(
                  vehicle?.isNotEmpty == true ? 'Update Shift' : 'Assign Vehicle & Shift',
                  style: TextStyle(
                    fontSize: 11,
                    color: isEv ? const Color(0xFF0F766E) : _green,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () => _showAssignVehicleDialog(
                  context,
                  doc.id,
                  name,
                  serviceType,
                  vehicle,
                  shift,
                ),
              ),
              IconButton(
                tooltip: 'Edit driver info',
                icon: Icon(Icons.edit_outlined, size: 18, color: isEv ? const Color(0xFF0F766E) : _green),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => _EditDriverDialog(
                    docId: doc.id,
                    name: name,
                    phone: phone == 'No phone' ? '' : phone,
                    licenseNumber: license == 'N/A' ? '' : license,
                    driverType: driverType,
                    status: status,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Delete driver',
                icon: const Icon(Icons.delete_outline, size: 18, color: Color(0xFFC62828)),
                onPressed: () => _confirmAndDelete(
                  context,
                  title: 'Delete Driver "$name"?',
                  message: 'This removes the driver profile from Firestore users.',
                  onDelete: () => FirebaseFirestore.instance
                      .collection('users')
                      .doc(doc.id)
                      .delete(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class RideManagementScreen extends StatelessWidget {
  const RideManagementScreen({super.key, this.adminProfile});

  final AdminProfile? adminProfile;

  Future<void> _rejectRide(BuildContext context, String rideId) async {
    if (Firebase.apps.isEmpty) return;
    try {
      await FirebaseFirestore.instance.collection('rides').doc(rideId).update({
        'status': 'rejected',
        'rejectedAt': FieldValue.serverTimestamp(),
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ride request rejected.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to reject ride: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => _AdminFirestoreListScreen(
    sidebarSection: AdminSidebarSection.rides,
    adminProfile: adminProfile,
    title: 'Rides & bookings',
    subtitle: 'Approve student EV cart requests, assign carts, and notify drivers',
    collection: 'rides',
    searchHint: 'Search student, pickup, drop-off, or status...',
    searchText: (data, id) =>
        '$id ${data['userName'] ?? ''} ${data['userEmail'] ?? ''} ${data['pickup'] ?? ''} ${data['drop'] ?? ''} ${data['status'] ?? ''}',
    rowBuilder: (context, doc) {
      final ride = RideRequest.fromDoc(doc);
      final data = doc.data();
      final assigned = ride.assignedCartName ?? ride.assignedCartId;
      final driverName = (data['assignedDriverName'] ?? '').toString().trim();
      final isPending = ride.status == 'pending';
      final canAssign = isPending || (ride.isActive && (assigned == null || assigned.isEmpty));

      return _RecordCard(
        icon: Icons.route_outlined,
        title: '${ride.pickup} → ${ride.drop}',
        subtitle:
            '${data['userName'] ?? 'Student name unavailable'}${data['userEmail'] == null || data['userEmail'].toString().isEmpty ? '' : ' · ${data['userEmail']}'}',
        details:
            'Requested ${_storedDate(doc.data()['createdAt'])}${assigned == null || assigned.isEmpty ? '' : ' · Cart: $assigned'}${driverName.isEmpty ? '' : ' · Driver: $driverName'}',
        status: data['status']?.toString() ?? 'Status unavailable',
        statusGood:
            data['status'] is String &&
            (ride.isActive || ride.status == 'completed'),
        action: canAssign
            ? Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (isPending)
                    TextButton(
                      onPressed: () => _rejectRide(context, doc.id),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: const Color(0xFFC62828),
                      ),
                      child: const Text('Reject', style: TextStyle(fontSize: 11)),
                    ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0F766E),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    ),
                    icon: const Icon(Icons.check_circle_outline, size: 14),
                    label: Text(
                      isPending ? 'Approve & Assign' : 'Assign Cart',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                    onPressed: () {
                      showDialog<void>(
                        context: context,
                        builder: (_) => ApproveAssignRideDialog(
                          rideId: doc.id,
                          ride: ride,
                        ),
                      );
                    },
                  ),
                ],
              )
            : null,
      );
    },
  );
}

class TicketManagementScreen extends StatelessWidget {
  const TicketManagementScreen({super.key, this.adminProfile});

  final AdminProfile? adminProfile;

  @override
  Widget build(BuildContext context) => _AdminFirestoreListScreen(
    sidebarSection: AdminSidebarSection.tickets,
    adminProfile: adminProfile,
    title: 'Tickets',
    subtitle: 'Bus tickets from the tickets collection',
    collection: 'tickets',
    searchHint: 'Search ticket, student, route, or registration...',
    searchText: (data, id) {
      final bus = data['bus'];
      final busData = bus is Map<String, dynamic>
          ? bus
          : const <String, dynamic>{};
      return '$id ${data['userName'] ?? ''} ${data['userId'] ?? ''} ${busData['route'] ?? ''} ${busData['registrationNumber'] ?? ''}';
    },
    rowBuilder: (context, doc) {
      final ticket = Ticket.fromDoc(doc);
      final data = doc.data();
      final busData = data['bus'] is Map<String, dynamic>
          ? data['bus'] as Map<String, dynamic>
          : const <String, dynamic>{};
      final route = busData['route']?.toString();
      final bookedAt = _storedDate(data['bookedAt']);
      return _RecordCard(
        icon: Icons.confirmation_number_outlined,
        title: ticket.id,
        subtitle:
            '${data['userName'] ?? 'Student name unavailable'} · ${route?.isNotEmpty == true ? route : 'Route unavailable'}',
        details:
            '${busData['registrationNumber'] ?? 'Bus registration unavailable'} · Booked $bookedAt',
        status: data['isUsed'] is bool
            ? (ticket.isUsed ? 'Used' : 'Valid')
            : 'Usage status unavailable',
        statusGood: data['isUsed'] is bool && !ticket.isUsed,
      );
    },
  );
}

typedef _SearchText = String Function(Map<String, dynamic> data, String id);
typedef _RecordBuilder = Widget Function(
  BuildContext context,
  QueryDocumentSnapshot<Map<String, dynamic>> doc,
);

class _AdminFirestoreListScreen extends StatefulWidget {
  const _AdminFirestoreListScreen({
    required this.sidebarSection,
    required this.title,
    required this.subtitle,
    required this.collection,
    required this.searchHint,
    required this.searchText,
    required this.rowBuilder,
    this.adminProfile,
    this.actionButton,
    this.docFilter,
    this.customListBuilder,
  });

  final AdminSidebarSection sidebarSection;
  final AdminProfile? adminProfile;
  final String title;
  final String subtitle;
  final String collection;
  final String searchHint;
  final _SearchText searchText;
  final _RecordBuilder rowBuilder;
  final Widget? actionButton;
  final bool Function(Map<String, dynamic>)? docFilter;
  final Widget Function(
    BuildContext context,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> filteredDocs,
  )? customListBuilder;

  @override
  State<_AdminFirestoreListScreen> createState() =>
      _AdminFirestoreListScreenState();
}

class _AdminFirestoreListScreenState extends State<_AdminFirestoreListScreen> {
  final _searchController = TextEditingController();
  late Stream<QuerySnapshot<Map<String, dynamic>>> _records;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _records = Firebase.apps.isNotEmpty
        ? FirebaseFirestore.instance.collection(widget.collection).snapshots()
        : const Stream.empty();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() {
    setState(() {
      _records = Firebase.apps.isNotEmpty
          ? FirebaseFirestore.instance.collection(widget.collection).snapshots()
          : const Stream.empty();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AdminPortalShell(
      currentSection: widget.sidebarSection,
      profile: widget.adminProfile,
      child: Scaffold(
        backgroundColor: _pageBackground,
      body: Column(
        children: [
          Container(
            height: 70,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: _line)),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back to Dashboard',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back, color: _ink),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Workspace  /  ',
                  style: TextStyle(color: _muted, fontSize: 13),
                ),
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh records',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh, color: _green),
                ),
                if (widget.actionButton != null) ...[
                  const SizedBox(width: 8),
                  widget.actionButton!,
                ],
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _mint,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.shield_outlined, size: 14, color: _green),
                      SizedBox(width: 6),
                      Text(
                        'Admin Access',
                        style: TextStyle(
                          color: _green,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 36),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title.toUpperCase(),
                        style: const TextStyle(
                          color: _green,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.subtitle,
                        style: const TextStyle(color: _muted, fontSize: 13),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _searchController,
                        onChanged: (value) => setState(() {
                          _search = value.trim().toLowerCase();
                        }),
                        decoration: InputDecoration(
                          hintText: widget.searchHint,
                          prefixIcon: const Icon(Icons.search, color: _muted),
                          suffixIcon: _search.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, color: _muted),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _search = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _line),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _line),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: _records,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return _ListMessage(
                              icon: Icons.cloud_off_outlined,
                              message: _firestoreError(snapshot.error),
                            );
                          }
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Padding(
                              padding: EdgeInsets.all(48),
                              child: Center(
                                child: CircularProgressIndicator(color: _green),
                              ),
                            );
                          }
                          final docs = snapshot.data?.docs ?? [];
                          final scopedDocs = widget.docFilter == null
                              ? docs
                              : docs
                                  .where((doc) => widget.docFilter!(doc.data()))
                                  .toList();
                          final filtered = scopedDocs
                              .where(
                                (doc) =>
                                    _search.isEmpty ||
                                    widget
                                        .searchText(doc.data(), doc.id)
                                        .toLowerCase()
                                        .contains(_search),
                              )
                              .toList();
                          if (scopedDocs.isEmpty) {
                            return const _ListMessage(
                              icon: Icons.inbox_outlined,
                              message: 'No records are available in this collection.',
                            );
                          }
                          if (filtered.isEmpty) {
                            return const _ListMessage(
                              icon: Icons.search_off,
                              message: 'No records match your search.',
                            );
                          }
                          if (widget.customListBuilder != null) {
                            return widget.customListBuilder!(context, filtered);
                          }
                          return Column(
                            children: filtered
                                .map(
                                  (doc) => Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: widget.rowBuilder(context, doc),
                                  ),
                                )
                                .toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.details,
    required this.status,
    required this.statusGood,
    this.action,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String details;
  final String status;
  final bool statusGood;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final statusColor = statusGood ? _green : const Color(0xFFA96508);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06203B2B),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _mint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: _green, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty ? 'Record' : title,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(color: _muted, fontSize: 11),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 5),
                Text(
                  details,
                  style: const TextStyle(color: _muted, fontSize: 10),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: statusGood ? _mint : const Color(0xFFFFF5DF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status.isEmpty ? 'Unknown' : status,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: 8),
                action!,
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ListMessage extends StatelessWidget {
  const _ListMessage({required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(40),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: _line),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: _muted, size: 28),
        const SizedBox(height: 10),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, fontSize: 12),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// DIALOGS: CREATE BUS, ASSIGN BUS DRIVER, CREATE CART, ASSIGN SHIFT, CREATE DRIVER
// ---------------------------------------------------------------------------

class _AddBusDialog extends StatefulWidget {
  const _AddBusDialog();

  @override
  State<_AddBusDialog> createState() => _AddBusDialogState();
}

class _AddBusDialogState extends State<_AddBusDialog> {
  final _formKey = GlobalKey<FormState>();
  final _regController = TextEditingController(text: 'PB-12-Bus-05');
  final _routeController = TextEditingController(text: 'Main Campus ⇄ Transit Station');
  final _departureController = TextEditingController(text: '08:30 AM');
  final _seatsController = TextEditingController(text: '35');
  final _driverNameController = TextEditingController();
  final _driverPhoneController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _regController.dispose();
    _routeController.dispose();
    _departureController.dispose();
    _seatsController.dispose();
    _driverNameController.dispose();
    _driverPhoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (Firebase.apps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Firebase is uninitialized in offline mode.')),
      );
      Navigator.of(context).pop();
      return;
    }

    setState(() => _saving = true);
    try {
      final reg = _regController.text.trim();
      final seats = int.tryParse(_seatsController.text.trim()) ?? 35;
      final driverName = _driverNameController.text.trim();
      final driverPhone = _driverPhoneController.text.trim();

      await FirebaseFirestore.instance.collection('buses').doc(reg).set({
        'registrationNumber': reg,
        'route': _routeController.text.trim(),
        'departureTime': _departureController.text.trim(),
        'totalSeats': seats,
        'availableSeats': seats,
        'isActive': true,
        'driverName': driverName.isNotEmpty ? driverName : null,
        'driverPhone': driverPhone.isNotEmpty ? driverPhone : null,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (driverName.isNotEmpty) {
        // shortcut: syncs by driver name, upgrade to driver ID when auth accounts link
        final existingDrivers = await FirebaseFirestore.instance
            .collection('users')
            .where('name', isEqualTo: driverName)
            .limit(1)
            .get();
        if (existingDrivers.docs.isNotEmpty) {
          await existingDrivers.docs.first.reference.update({'assignedVehicle': reg});
        }
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bus $reg added to fleet.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add bus: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add New Bus to Fleet'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _regController,
                  decoration: const InputDecoration(
                    labelText: 'Registration Number *',
                    hintText: 'e.g. PB-12-Bus-05',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _routeController,
                  decoration: const InputDecoration(
                    labelText: 'Route *',
                    hintText: 'e.g. Main Campus ⇄ Transit Station',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _departureController,
                        decoration: const InputDecoration(
                          labelText: 'Departure Time *',
                          hintText: 'e.g. 08:30 AM',
                        ),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _seatsController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Total Seats *',
                          hintText: '35',
                        ),
                        validator: (v) => int.tryParse(v ?? '') == null ? 'Valid number' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _driverNameController,
                  decoration: const InputDecoration(
                    labelText: 'Assign Driver (Optional)',
                    hintText: 'Driver name',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _driverPhoneController,
                  decoration: const InputDecoration(
                    labelText: 'Driver Phone (Optional)',
                    hintText: '+91 98765 43210',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _green),
          onPressed: _saving ? null : _submit,
          child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('Add Bus'),
        ),
      ],
    );
  }
}

class _AssignBusDriverDialog extends StatefulWidget {
  const _AssignBusDriverDialog({
    required this.docId,
    required this.registration,
    this.currentDriver,
    this.currentPhone,
  });

  final String docId;
  final String registration;
  final String? currentDriver;
  final String? currentPhone;

  @override
  State<_AssignBusDriverDialog> createState() => _AssignBusDriverDialogState();
}

class _AssignBusDriverDialogState extends State<_AssignBusDriverDialog> {
  late final TextEditingController _driverNameController;
  late final TextEditingController _driverPhoneController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _driverNameController = TextEditingController(text: widget.currentDriver ?? '');
    _driverPhoneController = TextEditingController(text: widget.currentPhone ?? '');
  }

  @override
  void dispose() {
    _driverNameController.dispose();
    _driverPhoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (Firebase.apps.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _saving = true);
    try {
      final name = _driverNameController.text.trim();
      final phone = _driverPhoneController.text.trim();

      final matchingBuses = await FirebaseFirestore.instance
          .collection('buses')
          .where('registrationNumber', isEqualTo: widget.registration)
          .get();

      final batch = FirebaseFirestore.instance.batch();
      final driverUpdate = {
        'driverName': name.isNotEmpty ? name : null,
        'driverPhone': phone.isNotEmpty ? phone : null,
      };
      if (matchingBuses.docs.isEmpty) {
        batch.update(
          FirebaseFirestore.instance.collection('buses').doc(widget.docId),
          driverUpdate,
        );
      } else {
        for (final doc in matchingBuses.docs) {
          batch.update(doc.reference, driverUpdate);
        }
      }
      await batch.commit();

      // Sync driver onto any bus_schedules trips using this registrationNumber
      final schedulesSnap = await FirebaseFirestore.instance
          .collection('bus_schedules')
          .get();
      for (final schedDoc in schedulesSnap.docs) {
        if (schedDoc.id == 'active_meta') continue;
        final tripsRaw = schedDoc.data()['trips'];
        if (tripsRaw is! List) continue;
        bool changed = false;
        final updatedTrips = tripsRaw.map((item) {
          final tripMap = Map<String, dynamic>.from(item as Map);
          if ((tripMap['registrationNumber'] ?? '').toString().trim().toUpperCase() ==
              widget.registration.trim().toUpperCase()) {
            changed = true;
            if (name.isNotEmpty) {
              tripMap['driverName'] = name;
            } else {
              tripMap.remove('driverName');
            }
            if (phone.isNotEmpty) {
              tripMap['driverPhone'] = phone;
            } else {
              tripMap.remove('driverPhone');
            }
          }
          return tripMap;
        }).toList();
        if (changed) {
          await schedDoc.reference.update({'trips': updatedTrips});
        }
      }

      if (name.isNotEmpty) {
        // shortcut: links by name, upgrade to driver ID with user management
        final query = await FirebaseFirestore.instance
            .collection('users')
            .where('name', isEqualTo: name)
            .limit(1)
            .get();
        if (query.docs.isNotEmpty) {
          await query.docs.first.reference.update({'assignedVehicle': widget.registration});
        }
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Assigned driver $name to ${widget.registration}.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to assign driver: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Assign Driver: ${widget.registration}'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DriverPickerDropdown(
              driverType: 'bus',
              initialName: _driverNameController.text,
              labelText: 'Select Bus Driver',
              onSelected: (name, phone) {
                _driverNameController.text = name;
                if (phone != null && phone.isNotEmpty) {
                  _driverPhoneController.text = phone;
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _driverPhoneController,
              decoration: const InputDecoration(
                labelText: 'Driver Phone',
                hintText: '+91 98765 00000',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _green),
          onPressed: _saving ? null : _save,
          child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('Save Driver'),
        ),
      ],
    );
  }
}

class _AddCartDialog extends StatefulWidget {
  const _AddCartDialog();

  @override
  State<_AddCartDialog> createState() => _AddCartDialogState();
}

class _AddCartDialogState extends State<_AddCartDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController(text: 'Cart 3 (Hostel Block)');
  final _batteryController = TextEditingController(text: '100');
  final _driverNameController = TextEditingController();
  String _shift = 'Morning Shift (06:00 - 14:00)';
  bool _saving = false;

  static const _shifts = [
    'Morning Shift (06:00 - 14:00)',
    'Evening Shift (14:00 - 22:00)',
    'Night Shift (22:00 - 06:00)',
    'General Shift (08:00 - 18:00)',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _batteryController.dispose();
    _driverNameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (Firebase.apps.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    setState(() => _saving = true);
    try {
      final name = _nameController.text.trim();
      final battery = int.tryParse(_batteryController.text.trim()) ?? 100;
      final driverName = _driverNameController.text.trim();

      await FirebaseFirestore.instance.collection('locations').add({
        'name': name,
        'latitude': 30.969205,
        'longitude': 76.468457,
        'heading': 0.0,
        'status': 'active',
        'driverOnline': driverName.isNotEmpty,
        'batteryLevel': battery,
        'driverName': driverName.isNotEmpty ? driverName : null,
        'driverShift': _shift,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (driverName.isNotEmpty) {
        // shortcut: links by driver name, upgrade to driver UID when integrated
        final existingDrivers = await FirebaseFirestore.instance
            .collection('users')
            .where('name', isEqualTo: driverName)
            .limit(1)
            .get();
        if (existingDrivers.docs.isNotEmpty) {
          await existingDrivers.docs.first.reference.update({
            'assignedVehicle': name,
            'shift': _shift,
          });
        }
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('EV Cart $name added.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add EV cart: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add New EV Cart'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Cart Name / Designation *',
                    hintText: 'e.g. Cart 3 (Hostel Block)',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _batteryController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Battery Level (%) *',
                    hintText: '100',
                  ),
                  validator: (v) => int.tryParse(v ?? '') == null ? 'Valid battery %' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _driverNameController,
                  decoration: const InputDecoration(
                    labelText: 'Assign Pilot (Optional)',
                    hintText: 'Driver / Pilot name',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _shift,
                  decoration: const InputDecoration(labelText: 'Operating Shift'),
                  items: _shifts
                      .map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 12))))
                      .toList(),
                  onChanged: (v) => setState(() => _shift = v ?? _shift),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
          onPressed: _saving ? null : _submit,
          child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('Add Cart'),
        ),
      ],
    );
  }
}

class AssignCartDriverShiftDialog extends StatefulWidget {
  const AssignCartDriverShiftDialog({
    super.key,
    required this.docId,
    required this.cartName,
    this.currentDriver,
    this.currentShift,
    this.onSaved,
  });

  final String docId;
  final String cartName;
  final String? currentDriver;
  final String? currentShift;
  final VoidCallback? onSaved;

  @override
  State<AssignCartDriverShiftDialog> createState() => _AssignCartDriverShiftDialogState();
}

class _AssignCartDriverShiftDialogState extends State<AssignCartDriverShiftDialog> {
  late final TextEditingController _driverNameController;
  late String _shift;
  bool _online = true;
  bool _saving = false;

  static const _shifts = [
    'Morning Shift (06:00 - 14:00)',
    'Evening Shift (14:00 - 22:00)',
    'Night Shift (22:00 - 06:00)',
    'General Shift (08:00 - 18:00)',
  ];

  @override
  void initState() {
    super.initState();
    _driverNameController = TextEditingController(text: widget.currentDriver ?? '');
    _shift = widget.currentShift ?? _shifts.first;
  }

  @override
  void dispose() {
    _driverNameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (Firebase.apps.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _saving = true);
    try {
      final name = _driverNameController.text.trim();

      await FirebaseFirestore.instance.collection('locations').doc(widget.docId).update({
        'driverName': name.isNotEmpty ? name : null,
        'driverShift': _shift,
        'driverOnline': _online && name.isNotEmpty,
        'status': _online && name.isNotEmpty ? 'active' : 'offline',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (name.isNotEmpty) {
        // shortcut: syncs by driver name, upgrade to ID when user schema supports it
        final query = await FirebaseFirestore.instance
            .collection('users')
            .where('name', isEqualTo: name)
            .limit(1)
            .get();
        if (query.docs.isNotEmpty) {
          await query.docs.first.reference.update({
            'assignedVehicle': widget.cartName,
            'shift': _shift,
          });
        }
      }

      if (mounted) {
        widget.onSaved?.call();
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Assigned pilot $name on $_shift to ${widget.cartName}.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to assign driver & shift: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Assign Shift: ${widget.cartName}'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DriverPickerDropdown(
              driverType: 'cart',
              initialName: _driverNameController.text,
              labelText: 'Select Cart Driver',
              onSelected: (name, _) {
                _driverNameController.text = name;
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _shifts.contains(_shift) ? _shift : _shifts.first,
              decoration: const InputDecoration(labelText: 'Shift Schedule'),
              items: _shifts
                  .map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 12))))
                  .toList(),
              onChanged: (v) => setState(() => _shift = v ?? _shift),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mark Pilot Online for Shift', style: TextStyle(fontSize: 13)),
              value: _online,
              activeThumbColor: const Color(0xFF0F766E),
              onChanged: (v) => setState(() => _online = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
          onPressed: _saving ? null : _save,
          child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('Assign Shift'),
        ),
      ],
    );
  }
}

class _AddDriverDialog extends StatefulWidget {
  const _AddDriverDialog({this.lockedServiceType});

  final String? lockedServiceType;

  @override
  State<_AddDriverDialog> createState() => _AddDriverDialogState();
}

class _AddDriverDialogState extends State<_AddDriverDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _licenseController = TextEditingController();
  late String _serviceType;
  bool _obscurePassword = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _serviceType = widget.lockedServiceType ?? 'bus';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _licenseController.dispose();
    super.dispose();
  }

  Future<String?> _provisionAuthAndProfile({
    required String email,
    required String password,
    required String name,
    required Map<String, dynamic> driverPayload,
  }) async {
    // Use a temporary secondary FirebaseApp so:
    // 1. The active admin stays signed in.
    // 2. Writing `users/{uid}` is authenticated as the new user (`request.auth.uid == uid`),
    //    which satisfies standard Firestore `users` security rules.
    final secondaryApp = await Firebase.initializeApp(
      name: 'DriverProvision_${DateTime.now().millisecondsSinceEpoch}',
      options: Firebase.app().options,
    );
    try {
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final cred = await secondaryAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      await cred.user?.updateDisplayName(name);
      final uid = cred.user?.uid;
      if (uid != null) {
        final secondaryFirestore = FirebaseFirestore.instanceFor(app: secondaryApp);
        await secondaryFirestore.collection('users').doc(uid).set({
          ...driverPayload,
          'uid': uid,
        }, SetOptions(merge: true));
      }
      return uid;
    } finally {
      await secondaryApp.delete();
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (Firebase.apps.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    setState(() => _saving = true);
    try {
      final name = _nameController.text.trim();
      final email = _emailController.text.trim().toLowerCase();
      final password = _passwordController.text;
      final phone = _phoneController.text.trim();
      final license = _licenseController.text.trim();

      final driverRole = _serviceType == 'ev' ? 'ev_driver' : 'bus_driver';
      final driverType = _serviceType == 'ev' ? 'cart' : 'bus';
      final driverPayload = <String, dynamic>{
        'name': name,
        'email': email,
        'phone': phone,
        'driverType': driverType,
        'serviceType': _serviceType,
        'role': driverRole,
        'licenseNumber': license.isNotEmpty ? license : null,
        'shift': null,
        'assignedVehicle': null,
        'status': 'Active',
        'hasLoginAccount': true,
        'createdAt': FieldValue.serverTimestamp(),
      };

      final uid = await _provisionAuthAndProfile(
        email: email,
        password: password,
        name: name,
        driverPayload: driverPayload,
      );

      if (uid == null) {
        await FirebaseFirestore.instance.collection('users').add(driverPayload);
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Driver $name ($email) created and saved to Firestore.')),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Failed to create driver login (${e.code}).')),
        );
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        final msg = e.code == 'permission-denied'
            ? 'Firestore permission denied. Ensure you are signed in as an authorized Firebase Admin and `users` rules allow creating driver profiles.'
            : (e.message ?? 'Firestore error (${e.code}).');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add driver: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLocked = widget.lockedServiceType != null;
    final accentColor = _serviceType == 'ev' ? const Color(0xFF0F766E) : _green;

    return AlertDialog(
      title: Text(
        widget.lockedServiceType == 'bus'
            ? 'Create Bus Driver'
            : widget.lockedServiceType == 'ev'
                ? 'Create EV Cart Driver'
                : 'Register New Driver',
      ),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isLocked) ...[
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'bus', label: Text('Bus Captain')),
                      ButtonSegment(value: 'ev', label: Text('EV Cart Pilot')),
                    ],
                    selected: {_serviceType},
                    onSelectionChanged: (set) => setState(() => _serviceType = set.first),
                  ),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Full Name *',
                    hintText: 'e.g. Ramesh Kumar',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Driver Email ID *',
                    hintText: 'e.g. driver1@iitrpr.ac.in',
                  ),
                  validator: (v) {
                    final email = v?.trim() ?? '';
                    if (email.isEmpty) return 'Required';
                    if (!email.contains('@') || !email.contains('.')) {
                      return 'Enter a valid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Login Password *',
                    hintText: 'Minimum 6 characters',
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  validator: (v) => (v == null || v.length < 6)
                      ? 'Minimum 6 characters required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneController,
                  decoration: const InputDecoration(
                    labelText: 'Phone Number *',
                    hintText: '+91 98765 43210',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _licenseController,
                  decoration: const InputDecoration(
                    labelText: 'Driving License No.',
                    hintText: 'e.g. DL-14-2022-001234',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: accentColor),
          onPressed: _saving ? null : _submit,
          child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('Create Driver'),
        ),
      ],
    );
  }
}

class _AssignDriverShiftVehicleDialog extends StatefulWidget {
  const _AssignDriverShiftVehicleDialog({
    required this.docId,
    required this.driverName,
    required this.serviceType,
    this.currentVehicle,
    this.currentShift,
  });

  final String docId;
  final String driverName;
  final String serviceType;
  final String? currentVehicle;
  final String? currentShift;

  @override
  State<_AssignDriverShiftVehicleDialog> createState() => _AssignDriverShiftVehicleDialogState();
}

class _AssignDriverShiftVehicleDialogState extends State<_AssignDriverShiftVehicleDialog> {
  late final TextEditingController _vehicleController;
  late String _shift;
  String _status = 'Active';
  bool _saving = false;

  static const _shifts = [
    'Morning Shift (06:00 - 14:00)',
    'Evening Shift (14:00 - 22:00)',
    'Night Shift (22:00 - 06:00)',
    'General Shift (08:00 - 18:00)',
  ];

  @override
  void initState() {
    super.initState();
    _vehicleController = TextEditingController(text: widget.currentVehicle ?? '');
    _shift = widget.currentShift ?? _shifts.first;
  }

  @override
  void dispose() {
    _vehicleController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (Firebase.apps.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _saving = true);
    try {
      final vehicle = _vehicleController.text.trim();

      await FirebaseFirestore.instance.collection('users').doc(widget.docId).update({
        'assignedVehicle': vehicle.isNotEmpty ? vehicle : null,
        'shift': _shift,
        'status': _status,
      });

      // Update vehicle if applicable
      if (vehicle.isNotEmpty) {
        if (widget.serviceType == 'bus') {
          final query = await FirebaseFirestore.instance
              .collection('buses')
              .where('registrationNumber', isEqualTo: vehicle)
              .limit(1)
              .get();
          if (query.docs.isNotEmpty) {
            await query.docs.first.reference.update({'driverName': widget.driverName});
          }
        } else {
          final query = await FirebaseFirestore.instance
              .collection('locations')
              .where('name', isEqualTo: vehicle)
              .limit(1)
              .get();
          if (query.docs.isNotEmpty) {
            await query.docs.first.reference.update({
              'driverName': widget.driverName,
              'driverShift': _shift,
              'driverOnline': _status == 'Active',
            });
          }
        }
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Updated ${widget.driverName}: Shift $_shift, Vehicle $vehicle.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update driver: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEv = widget.serviceType == 'ev';
    return AlertDialog(
      title: Text('Assign Shift & Vehicle: ${widget.driverName}'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _shifts.contains(_shift) ? _shift : _shifts.first,
              decoration: const InputDecoration(labelText: 'Shift Schedule'),
              items: _shifts
                  .map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 12))))
                  .toList(),
              onChanged: (v) => setState(() => _shift = v ?? _shift),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _vehicleController,
              decoration: InputDecoration(
                labelText: isEv ? 'Assigned EV Cart' : 'Assigned Bus Registration',
                hintText: isEv ? 'e.g. Cart 2' : 'e.g. PB-12-Bus-01',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status'),
              items: const [
                DropdownMenuItem(value: 'Active', child: Text('Active (On Duty)')),
                DropdownMenuItem(value: 'Off-duty', child: Text('Off Duty')),
                DropdownMenuItem(value: 'Inactive', child: Text('Inactive')),
              ],
              onChanged: (v) => setState(() => _status = v ?? _status),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _green),
          onPressed: _saving ? null : _save,
          child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('Save Changes'),
        ),
      ],
    );
  }
}

/// Dropdown that loads registered drivers from `users` filtered by [driverType] (`'bus'` or `'cart'`).
class DriverPickerDropdown extends StatefulWidget {
  const DriverPickerDropdown({
    super.key,
    required this.driverType,
    required this.onSelected,
    this.initialName,
    this.labelText = 'Select Driver',
  });

  final String driverType;
  final String? initialName;
  final String labelText;
  final void Function(String name, String? phone) onSelected;

  @override
  State<DriverPickerDropdown> createState() => _DriverPickerDropdownState();
}

class _DriverPickerDropdownState extends State<DriverPickerDropdown> {
  String? _selectedName;
  List<Map<String, String>> _drivers = const [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _selectedName =
        widget.initialName?.trim().isNotEmpty == true ? widget.initialName!.trim() : null;
    _loadDrivers();
  }

  Future<void> _loadDrivers() async {
    if (Firebase.apps.isEmpty) return;
    setState(() => _loading = true);
    try {
      final snap = await FirebaseFirestore.instance.collection('users').get();
      final list = <Map<String, String>>[];
      for (final doc in snap.docs) {
        final data = doc.data();
        if (!DriverManagementScreen._isDriverDoc(data)) continue;
        if (DriverManagementScreen._resolveDriverType(data) != widget.driverType) {
          continue;
        }
        final name = (data['name'] ?? '').toString().trim();
        if (name.isEmpty) continue;
        list.add({
          'name': name,
          'phone': (data['phone'] ?? '').toString().trim(),
        });
      }
      if (mounted) {
        setState(() {
          _drivers = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(minHeight: 2),
      );
    }

    final names = _drivers.map((d) => d['name']!).toList();
    if (_selectedName != null && !names.contains(_selectedName)) {
      names.insert(0, _selectedName!);
    }

    final emptyHint = widget.driverType == 'cart'
        ? 'No cart drivers registered yet'
        : 'No bus drivers registered yet';

    return DropdownButtonFormField<String>(
      initialValue: _selectedName,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: widget.labelText,
        hintText: names.isEmpty ? emptyHint : 'Choose driver',
      ),
      items: names.map((name) {
        final match = _drivers.where((d) => d['name'] == name).firstOrNull;
        final phone = match?['phone'] ?? '';
        return DropdownMenuItem(
          value: name,
          child: Text(
            phone.isNotEmpty ? '$name ($phone)' : name,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13),
          ),
        );
      }).toList(),
      onChanged: names.isEmpty
          ? null
          : (value) {
              if (value == null) return;
              setState(() => _selectedName = value);
              final match = _drivers.where((d) => d['name'] == value).firstOrNull;
              widget.onSelected(value, match?['phone']);
            },
    );
  }
}

/// Dropdown that loads unique buses from `buses` (merged with default fleet).
class BusPickerDropdown extends StatefulWidget {
  const BusPickerDropdown({
    super.key,
    required this.onSelected,
    this.initialRegistration,
    this.labelText = 'Select Bus',
  });

  final String? initialRegistration;
  final String labelText;
  final void Function(String registration, int seats) onSelected;

  @override
  State<BusPickerDropdown> createState() => _BusPickerDropdownState();
}

class _BusPickerDropdownState extends State<BusPickerDropdown> {
  static const _defaultFleet = <String, int>{
    'PB-12-Bus-01': 35,
    'PB-12-Bus-02': 35,
    'PB-12-Bus-03': 35,
    'PB-12-Bus-04': 40,
    'PB-12-Bus-05': 35,
    'PB-12-Bus-06': 50,
  };

  late Map<String, int> _busesByReg;
  String? _selectedReg;

  @override
  void initState() {
    super.initState();
    _busesByReg = Map<String, int>.from(_defaultFleet);
    final initReg = widget.initialRegistration?.trim();
    if (initReg != null && initReg.isNotEmpty) {
      _selectedReg = initReg;
      _busesByReg.putIfAbsent(initReg, () => 35);
    }
    _loadBuses();
  }

  Future<void> _loadBuses() async {
    if (Firebase.apps.isEmpty) return;
    try {
      final snap = await FirebaseFirestore.instance.collection('buses').get();
      final merged = Map<String, int>.from(_defaultFleet);
      for (final doc in snap.docs) {
        final data = doc.data();
        final reg = (data['registrationNumber'] ?? '').toString().trim();
        if (reg.isEmpty) continue;
        final seats = (data['totalSeats'] as num?)?.toInt() ?? 35;
        merged[reg] = seats;
      }
      if (mounted) {
        setState(() {
          _busesByReg = merged;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final regs = _busesByReg.keys.toList();
    return DropdownButtonFormField<String>(
      initialValue: _selectedReg,
      isExpanded: true,
      decoration: InputDecoration(labelText: widget.labelText),
      items: regs.map((reg) {
        final seats = _busesByReg[reg] ?? 35;
        return DropdownMenuItem(
          value: reg,
          child: Text(
            '$reg ($seats seats)',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13),
          ),
        );
      }).toList(),
      onChanged: (value) {
        if (value == null) return;
        setState(() => _selectedReg = value);
        widget.onSelected(value, _busesByReg[value] ?? 35);
      },
    );
  }
}

/// Dialog for EV Admin to approve a student's EV cart request, assign a cart & driver,
/// and notify the assigned driver in Firestore.
class ApproveAssignRideDialog extends StatefulWidget {
  const ApproveAssignRideDialog({
    super.key,
    required this.rideId,
    required this.ride,
    this.onSaved,
  });

  final String rideId;
  final RideRequest ride;
  final VoidCallback? onSaved;

  @override
  State<ApproveAssignRideDialog> createState() => _ApproveAssignRideDialogState();
}

class _ApproveAssignRideDialogState extends State<ApproveAssignRideDialog> {
  List<Map<String, dynamic>> _carts = const [];
  String? _selectedCartId;
  String? _selectedCartName;
  String? _selectedDriverName;
  bool _loadingCarts = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedCartId = widget.ride.assignedCartId;
    _selectedCartName = widget.ride.assignedCartName;
    _loadCarts();
  }

  static double _haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusMeters = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  static String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(2)} km';
  }

  Future<void> _loadCarts() async {
    if (Firebase.apps.isEmpty) return;
    setState(() => _loadingCarts = true);
    try {
      final firestore = FirebaseFirestore.instance;
      final results = await Future.wait([
        firestore.collection('locations').get(),
        firestore
            .collection('rides')
            .where('status', whereIn: const ['accepted', 'arriving', 'in_progress'])
            .get(),
      ]);

      final snap = results[0];
      final activeRidesSnap = results[1];

      final busyCartIds = <String>{};
      for (final rideDoc in activeRidesSnap.docs) {
        if (rideDoc.id == widget.rideId) continue;
        final cid = (rideDoc.data()['assignedCartId'] ?? '').toString().trim();
        if (cid.isNotEmpty) busyCartIds.add(cid);
      }

      // Resolve pickup coordinates from CampusMapView.campusLocations
      final pickupKey = widget.ride.pickup.trim().toLowerCase();
      double? pickupLat;
      double? pickupLng;
      for (final entry in CampusMapView.campusLocations.entries) {
        if (entry.key.trim().toLowerCase() == pickupKey) {
          pickupLat = entry.value.latitude;
          pickupLng = entry.value.longitude;
          break;
        }
      }

      final list = <Map<String, dynamic>>[];
      for (final doc in snap.docs) {
        if (busyCartIds.contains(doc.id) &&
            doc.id != widget.ride.assignedCartId) {
          continue;
        }
        final data = doc.data();
        final name = (data['name'] ?? doc.id).toString().trim();
        final driver = (data['driverName'] ?? '').toString().trim();
        final online = data['driverOnline'] == true;
        final lat = (data['latitude'] as num?)?.toDouble();
        final lng = (data['longitude'] as num?)?.toDouble();

        double? distanceMeters;
        if (pickupLat != null &&
            pickupLng != null &&
            lat != null &&
            lng != null &&
            (lat != 0 || lng != 0)) {
          distanceMeters = _haversineMeters(pickupLat, pickupLng, lat, lng);
        }

        list.add({
          'id': doc.id,
          'name': name,
          'driver': driver,
          'isOnline': online,
          'online': online ? 'Online' : 'Offline',
          'distanceMeters': distanceMeters,
          'distanceLabel':
              distanceMeters != null ? _formatDistance(distanceMeters) : '',
        });
      }

      // Sort: Online available carts first, then nearest to pickup, then name
      list.sort((a, b) {
        final aOnline = a['isOnline'] == true;
        final bOnline = b['isOnline'] == true;
        if (aOnline != bOnline) return aOnline ? -1 : 1;

        final aDist = a['distanceMeters'] as double?;
        final bDist = b['distanceMeters'] as double?;
        if (aDist != null && bDist != null) {
          return aDist.compareTo(bDist);
        }
        if (aDist != null) return -1;
        if (bDist != null) return 1;

        return (a['name'] as String).compareTo(b['name'] as String);
      });

      if (mounted) {
        setState(() {
          _carts = list;
          _loadingCarts = false;
          final hasSelected =
              _selectedCartId != null &&
              list.any((c) => c['id'] == _selectedCartId);
          if (!hasSelected && list.isNotEmpty) {
            _selectedCartId = list.first['id'] as String;
            _selectedCartName = list.first['name'] as String;
            final d = (list.first['driver'] as String?) ?? '';
            if (d.isNotEmpty) _selectedDriverName = d;
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingCarts = false);
    }
  }

  Future<void> _approveAndAssign() async {
    if (_selectedCartId == null || _selectedCartId!.isEmpty) return;
    if (Firebase.apps.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    setState(() => _saving = true);
    try {
      final cartName = _selectedCartName ?? _selectedCartId!;
      final driverName = _selectedDriverName?.trim() ?? '';
      final firestore = FirebaseFirestore.instance;

      await firestore.collection('rides').doc(widget.rideId).update({
        'status': 'accepted',
        'assignedCartId': _selectedCartId,
        'assignedCartName': cartName,
        if (driverName.isNotEmpty) 'driverName': driverName,
        if (driverName.isNotEmpty) 'assignedDriverName': driverName,
        'driverNotified': true,
        'assignedByAdmin': true,
        'approvedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final notificationText =
          'New EV ride assigned: ${widget.ride.pickup} → ${widget.ride.drop} (${widget.ride.userName})';

      await firestore.collection('locations').doc(_selectedCartId).update({
        if (driverName.isNotEmpty) 'driverName': driverName,
        'assignedRideId': widget.rideId,
        'lastRideNotification': notificationText,
        'lastNotifiedAt': FieldValue.serverTimestamp(),
      });

      // Also create a notification record for the assigned driver (non-blocking).
      try {
        await firestore.collection('notifications').add({
          'recipientRole': 'ev_driver',
          'recipientName': driverName.isNotEmpty ? driverName : null,
          'cartId': _selectedCartId,
          'cartName': cartName,
          'rideId': widget.rideId,
          'title': 'New EV Cart Ride Assigned',
          'body': notificationText,
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {}

      if (mounted) {
        widget.onSaved?.call();
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF0F766E),
            content: Text(
              'Approved ride & assigned $cartName${driverName.isNotEmpty ? ' (Driver: $driverName notified)' : ''}.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to approve & assign ride: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Approve & Assign EV Cart'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.ride.pickup} → ${widget.ride.drop}',
                style: const TextStyle(fontWeight: FontWeight.w700, color: _ink),
              ),
              const SizedBox(height: 4),
              Text(
                'Student: ${widget.ride.userName}',
                style: const TextStyle(fontSize: 12, color: _muted),
              ),
              if (widget.ride.formattedPurpose.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'Purpose: ${widget.ride.formattedPurpose}',
                  style: const TextStyle(fontSize: 11, color: Color(0xFFA96508)),
                ),
              ],
              const SizedBox(height: 16),
              if (_loadingCarts)
                const LinearProgressIndicator(minHeight: 2)
              else
                DropdownButtonFormField<String>(
                  initialValue: _selectedCartId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Select Available EV Cart *',
                    hintText: _carts.isEmpty
                        ? 'No unassigned EV carts available'
                        : 'Choose an available EV cart',
                  ),
                  items: _carts.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final c = entry.value;
                    final d = (c['driver'] as String?) ?? '';
                    final dist = (c['distanceLabel'] as String?) ?? '';
                    final distSuffix = dist.isNotEmpty
                        ? ' · $dist${idx == 0 ? ' (Nearest)' : ''}'
                        : '';
                    final label = d.isNotEmpty
                        ? '${c['name']} · $d (${c['online']})$distSuffix'
                        : '${c['name']} · Unassigned (${c['online']})$distSuffix';
                    return DropdownMenuItem(
                      value: c['id'] as String,
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    );
                  }).toList(),
                  onChanged: _carts.isEmpty
                      ? null
                      : (id) {
                          if (id == null) return;
                          final match = _carts.where((c) => c['id'] == id).firstOrNull;
                          setState(() {
                            _selectedCartId = id;
                            _selectedCartName = match?['name'] as String?;
                            final d = (match?['driver'] as String?) ?? '';
                            if (d.isNotEmpty) _selectedDriverName = d;
                          });
                        },
                ),
              const SizedBox(height: 12),
              DriverPickerDropdown(
                key: ValueKey('ride_driver_${_selectedDriverName ?? ''}'),
                driverType: 'cart',
                initialName: _selectedDriverName,
                labelText: 'Notify Cart Driver',
                onSelected: (name, _) {
                  _selectedDriverName = name;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
          onPressed: (_saving || _selectedCartId == null) ? null : _approveAndAssign,
          child: _saving
              ? const CircularProgressIndicator(color: Colors.white)
              : const Text('Approve & Assign Cart'),
        ),
      ],
    );
  }
}

String _firestoreError(Object? error) {
  if (error is FirebaseException) {
    if (error.code == 'permission-denied' || error.code == 'unauthenticated') {
      return 'Access denied. Check that Firestore rules allow this admin account to read these records.';
    }
    if (error.code == 'unavailable' ||
        error.code == 'deadline-exceeded' ||
        error.code == 'network-request-failed') {
      return 'Could not reach Firestore. Check the network and try refreshing.';
    }
    return 'Firestore could not load these records (${error.code}).';
  }
  return 'Could not load these records. Try refreshing.';
}

String _formatDate(DateTime date) {
  final local = date.toLocal();
  return '${local.day}/${local.month}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String _storedDate(Object? value) {
  if (value is Timestamp) return _formatDate(value.toDate());
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return _formatDate(parsed);
  }
  return 'timestamp unavailable';
}

Future<void> _confirmAndDelete(
  BuildContext context, {
  required String title,
  required String message,
  required Future<void> Function() onDelete,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC62828)),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed != true || Firebase.apps.isEmpty) return;
  try {
    await onDelete();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Deleted from Firestore.')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Delete failed: $e')),
      );
    }
  }
}

class _EditBusDialog extends StatefulWidget {
  const _EditBusDialog({
    required this.docId,
    required this.registration,
    required this.totalSeats,
    required this.isActive,
  });

  final String docId;
  final String registration;
  final int totalSeats;
  final bool isActive;

  @override
  State<_EditBusDialog> createState() => _EditBusDialogState();
}

class _EditBusDialogState extends State<_EditBusDialog> {
  late final TextEditingController _regController;
  late final TextEditingController _seatsController;
  late bool _isActive;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _regController = TextEditingController(text: widget.registration);
    _seatsController = TextEditingController(text: widget.totalSeats.toString());
    _isActive = widget.isActive;
  }

  @override
  void dispose() {
    _regController.dispose();
    _seatsController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final newReg = _regController.text.trim();
    final seats = int.tryParse(_seatsController.text.trim()) ?? widget.totalSeats;
    if (newReg.isEmpty) return;
    if (Firebase.apps.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _saving = true);
    try {
      final matching = await FirebaseFirestore.instance
          .collection('buses')
          .where('registrationNumber', isEqualTo: widget.registration)
          .get();
      final batch = FirebaseFirestore.instance.batch();
      final updateData = {
        'registrationNumber': newReg,
        'totalSeats': seats,
        'isActive': _isActive,
      };
      if (matching.docs.isEmpty) {
        batch.update(
          FirebaseFirestore.instance.collection('buses').doc(widget.docId),
          updateData,
        );
      } else {
        for (final doc in matching.docs) {
          batch.update(doc.reference, updateData);
        }
      }
      await batch.commit();
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Updated bus $newReg in Firestore.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update bus: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Edit Bus: ${widget.registration}'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _regController,
              decoration: const InputDecoration(labelText: 'Registration Number *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _seatsController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Total Seats *'),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bus Active in Service', style: TextStyle(fontSize: 13)),
              value: _isActive,
              activeThumbColor: _green,
              onChanged: (v) => setState(() => _isActive = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _green),
          onPressed: _saving ? null : _save,
          child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('Save Bus'),
        ),
      ],
    );
  }
}

class _EditCartDialog extends StatefulWidget {
  const _EditCartDialog({
    required this.docId,
    required this.name,
    required this.batteryLevel,
    required this.driverOnline,
  });

  final String docId;
  final String name;
  final int batteryLevel;
  final bool driverOnline;

  @override
  State<_EditCartDialog> createState() => _EditCartDialogState();
}

class _EditCartDialogState extends State<_EditCartDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _batteryController;
  late bool _online;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.name);
    _batteryController = TextEditingController(text: widget.batteryLevel.toString());
    _online = widget.driverOnline;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _batteryController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final newName = _nameController.text.trim();
    final battery = (int.tryParse(_batteryController.text.trim()) ?? widget.batteryLevel).clamp(0, 100);
    if (newName.isEmpty) return;
    if (Firebase.apps.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance.collection('locations').doc(widget.docId).update({
        'name': newName,
        'batteryLevel': battery,
        'driverOnline': _online,
        'status': _online ? 'active' : 'offline',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Updated cart $newName in Firestore.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update cart: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Edit Cart: ${widget.name}'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Cart Name *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _batteryController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Battery Level (%) *'),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Cart Active / Online', style: TextStyle(fontSize: 13)),
              value: _online,
              activeThumbColor: const Color(0xFF0F766E),
              onChanged: (v) => setState(() => _online = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
          onPressed: _saving ? null : _save,
          child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('Save Cart'),
        ),
      ],
    );
  }
}

class _EditDriverDialog extends StatefulWidget {
  const _EditDriverDialog({
    required this.docId,
    required this.name,
    required this.phone,
    required this.licenseNumber,
    required this.driverType,
    required this.status,
  });

  final String docId;
  final String name;
  final String phone;
  final String licenseNumber;
  final String driverType;
  final String status;

  @override
  State<_EditDriverDialog> createState() => _EditDriverDialogState();
}

class _EditDriverDialogState extends State<_EditDriverDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _licenseController;
  late String _driverType;
  late String _status;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.name);
    _phoneController = TextEditingController(text: widget.phone);
    _licenseController = TextEditingController(text: widget.licenseNumber);
    _driverType = widget.driverType == 'cart' ? 'cart' : 'bus';
    _status = widget.status;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _licenseController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final license = _licenseController.text.trim();
    if (name.isEmpty) return;
    if (Firebase.apps.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _saving = true);
    try {
      final isCart = _driverType == 'cart';
      await FirebaseFirestore.instance.collection('users').doc(widget.docId).update({
        'name': name,
        'phone': phone,
        'licenseNumber': license.isNotEmpty ? license : null,
        'driverType': _driverType,
        'serviceType': isCart ? 'ev' : 'bus',
        'role': isCart ? 'ev_driver' : 'bus_driver',
        'status': _status,
      });
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Updated driver $name in Firestore.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update driver: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Edit Driver: ${widget.name}'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'bus', label: Text('Bus Driver')),
                  ButtonSegment(value: 'cart', label: Text('Cart Driver')),
                ],
                selected: {_driverType},
                onSelectionChanged: (set) => setState(() => _driverType = set.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Full Name *'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phoneController,
                decoration: const InputDecoration(labelText: 'Phone Number *'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _licenseController,
                decoration: const InputDecoration(labelText: 'Driving License No.'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: const ['Active', 'Off-duty', 'Inactive'].contains(_status)
                    ? _status
                    : 'Active',
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  DropdownMenuItem(value: 'Active', child: Text('Active')),
                  DropdownMenuItem(value: 'Off-duty', child: Text('Off Duty')),
                  DropdownMenuItem(value: 'Inactive', child: Text('Inactive')),
                ],
                onChanged: (v) => setState(() => _status = v ?? _status),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _green),
          onPressed: _saving ? null : _save,
          child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('Save Driver'),
        ),
      ],
    );
  }
}
