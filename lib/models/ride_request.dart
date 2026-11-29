import 'package:cloud_firestore/cloud_firestore.dart';

/// A student's request for an EV cart stored in Firebase Firestore.
class RideRequest {
  static const String purposeDisability = 'Disability';
  static const String purposeLuggage = 'Luggage';
  static const String purposeOther = 'Other';
  static const List<String> purposeOptions = [
    purposeDisability,
    purposeLuggage,
    purposeOther,
  ];

  RideRequest({
    required this.id,
    required this.pickup,
    required this.drop,
    required this.userId,
    this.userName = 'Student',
    this.userEmail = '',
    this.status = 'pending', // pending, accepted, arriving, in_progress, completed, rejected, cancelled
    this.purpose = '',
    this.purposeDetails,
    this.assignedCartId,
    this.assignedCartName,
    this.locationRequested = false,
    this.locationRequestedAt,
    this.locationSharingEnabled = false,
    this.userLat,
    this.userLng,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final String pickup;
  final String drop;
  final String userId;
  final String userName;
  final String userEmail;
  final String status;
  final String purpose;
  final String? purposeDetails;
  final String? assignedCartId;
  final String? assignedCartName;
  final bool locationRequested;
  final DateTime? locationRequestedAt;
  final bool locationSharingEnabled;
  final double? userLat;
  final double? userLng;
  final DateTime createdAt;

  String get formattedPurpose {
    final p = purpose.trim();
    final details = purposeDetails?.trim() ?? '';
    if (p.isEmpty) return '';
    if (p == purposeOther && details.isNotEmpty) {
      return '$p: $details';
    }
    return p;
  }

  bool get isActive =>
      status == 'pending' ||
      status == 'accepted' ||
      status == 'arriving' ||
      status == 'in_progress';

  String get createdLabel {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  factory RideRequest.fromDoc(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? {};
    DateTime created;
    if (map['createdAt'] is Timestamp) {
      created = (map['createdAt'] as Timestamp).toDate();
    } else if (map['createdAt'] is String) {
      created = DateTime.tryParse(map['createdAt']) ?? DateTime.now();
    } else {
      created = DateTime.now();
    }

    DateTime? locReqAt;
    if (map['locationRequestedAt'] is Timestamp) {
      locReqAt = (map['locationRequestedAt'] as Timestamp).toDate();
    } else if (map['locationRequestedAt'] is String) {
      locReqAt = DateTime.tryParse(map['locationRequestedAt']);
    }

    return RideRequest(
      id: doc.id,
      pickup: map['pickup'] as String? ?? '',
      drop: map['drop'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      userName: map['userName'] as String? ?? 'Student',
      userEmail: map['userEmail'] as String? ?? '',
      status: map['status'] as String? ?? 'pending',
      purpose: map['purpose'] as String? ?? '',
      purposeDetails: map['purposeDetails'] as String?,
      assignedCartId: map['assignedCartId'] as String?,
      assignedCartName: map['assignedCartName'] as String?,
      locationRequested: map['locationRequested'] as bool? ?? false,
      locationRequestedAt: locReqAt,
      locationSharingEnabled: map['locationSharingEnabled'] as bool? ?? false,
      userLat: (map['userLat'] as num?)?.toDouble(),
      userLng: (map['userLng'] as num?)?.toDouble(),
      createdAt: created,
    );
  }

  Map<String, dynamic> toMap() => {
    'pickup': pickup,
    'drop': drop,
    'userId': userId,
    'userName': userName,
    'userEmail': userEmail,
    'status': status,
    if (purpose.trim().isNotEmpty) 'purpose': purpose.trim(),
    if (purposeDetails != null && purposeDetails!.trim().isNotEmpty)
      'purposeDetails': purposeDetails!.trim(),
    'assignedCartId': assignedCartId,
    'assignedCartName': assignedCartName,
    'createdAt': Timestamp.fromDate(createdAt),
  };
}
