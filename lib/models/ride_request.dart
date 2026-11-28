import 'package:cloud_firestore/cloud_firestore.dart';

/// A student's request for an EV cart stored in Firebase Firestore.
class RideRequest {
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
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  static const String purposeDisability = 'Disability';
  static const String purposeLuggage = 'Luggage';
  static const String purposeOther = 'Other';
  static const List<String> purposeOptions = [
    purposeDisability,
    purposeLuggage,
    purposeOther,
  ];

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
  final DateTime createdAt;

  bool get isActive =>
      status == 'pending' ||
      status == 'accepted' ||
      status == 'arriving' ||
      status == 'in_progress';

  String get formattedPurpose {
    final cleanPurpose = purpose.trim();
    if (cleanPurpose.isEmpty) return '';
    final details = purposeDetails?.trim() ?? '';
    if (cleanPurpose.toLowerCase() == 'other' && details.isNotEmpty) {
      return '$cleanPurpose: $details';
    }
    return details.isNotEmpty ? '$cleanPurpose ($details)' : cleanPurpose;
  }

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

    final rawDetails =
        (map['purposeDetails'] ?? map['reason'] ?? map['purposeDescription'])
            as String?;

    return RideRequest(
      id: doc.id,
      pickup: map['pickup'] as String? ?? '',
      drop: map['drop'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      userName: map['userName'] as String? ?? 'Student',
      userEmail: map['userEmail'] as String? ?? '',
      status: map['status'] as String? ?? 'pending',
      purpose: map['purpose'] as String? ?? '',
      purposeDetails: rawDetails?.trim().isNotEmpty == true
          ? rawDetails!.trim()
          : null,
      assignedCartId: map['assignedCartId'] as String?,
      assignedCartName: map['assignedCartName'] as String?,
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
    'purpose': purpose,
    if (purposeDetails != null && purposeDetails!.trim().isNotEmpty)
      'purposeDetails': purposeDetails!.trim(),
    'assignedCartId': assignedCartId,
    'assignedCartName': assignedCartName,
    'createdAt': Timestamp.fromDate(createdAt),
  };
}
