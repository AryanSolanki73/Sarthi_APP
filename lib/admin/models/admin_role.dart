import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Distinct roles for administrators within the SARTHI transit system.
enum AdminRole {
  /// Responsible for buses, daily timetables, schedules, and bus tickets.
  busAdmin,

  /// Responsible for electric golf carts, live cart locations, drivers, and ride requests.
  evAdmin,

  /// Full access across bus transit and EV cart operations.
  superAdmin;

  /// Parses a string representation of an admin role safely.
  static AdminRole? fromString(String? role) {
    if (role == null) return null;
    final normalized = role
        .trim()
        .toLowerCase()
        .replaceAll('-', '_')
        .replaceAll(' ', '_');

    if (normalized == 'bus_admin' ||
        normalized == 'busadmin' ||
        normalized == 'bus' ||
        normalized == 'bus_administrator') {
      return AdminRole.busAdmin;
    }

    if (normalized == 'ev_admin' ||
        normalized == 'evadmin' ||
        normalized == 'ev' ||
        normalized == 'cart_admin' ||
        normalized == 'ev_cart_admin' ||
        normalized == 'electric_cart_admin') {
      return AdminRole.evAdmin;
    }

    if (normalized == 'admin' ||
        normalized == 'super_admin' ||
        normalized == 'superadmin' ||
        normalized == 'transit_admin' ||
        normalized == 'all') {
      return AdminRole.superAdmin;
    }

    return null;
  }

  /// Stored string identifier in Firestore.
  String get value {
    switch (this) {
      case AdminRole.busAdmin:
        return 'bus_admin';
      case AdminRole.evAdmin:
        return 'ev_admin';
      case AdminRole.superAdmin:
        return 'admin';
    }
  }

  /// User-friendly title for dashboard headers and profile banners.
  String get displayName {
    switch (this) {
      case AdminRole.busAdmin:
        return 'Bus Administrator';
      case AdminRole.evAdmin:
        return 'EV Cart Administrator';
      case AdminRole.superAdmin:
        return 'Transit System Administrator';
    }
  }

  /// Compact badge text for sidebar chips and tags.
  String get badgeLabel {
    switch (this) {
      case AdminRole.busAdmin:
        return 'Bus Admin';
      case AdminRole.evAdmin:
        return 'EV Admin';
      case AdminRole.superAdmin:
        return 'Super Admin';
    }
  }

  /// Description of what this administrator role manages.
  String get description {
    switch (this) {
      case AdminRole.busAdmin:
        return 'Manage bus fleet, official schedules & timetables, and passenger tickets';
      case AdminRole.evAdmin:
        return 'Track campus EV carts, live battery/location beacons, and on-demand rides';
      case AdminRole.superAdmin:
        return 'Unified control of bus schedules, EV cart fleet, rides, and transit accounts';
    }
  }

  /// Header title for the admin workspace.
  String get workspaceTitle {
    switch (this) {
      case AdminRole.busAdmin:
        return 'BUS CONTROL';
      case AdminRole.evAdmin:
        return 'EV CONTROL';
      case AdminRole.superAdmin:
        return 'TRANSIT CONTROL';
    }
  }

  /// Representative icon for this role.
  IconData get icon {
    switch (this) {
      case AdminRole.busAdmin:
        return Icons.directions_bus_rounded;
      case AdminRole.evAdmin:
        return Icons.electric_car_rounded;
      case AdminRole.superAdmin:
        return Icons.alt_route_rounded;
    }
  }

  /// Theme accent color for this role's UI.
  Color get themeColor {
    switch (this) {
      case AdminRole.busAdmin:
        return const Color(0xFF1D6F42); // Forest transit green
      case AdminRole.evAdmin:
        return const Color(0xFF0F766E); // Electric teal
      case AdminRole.superAdmin:
        return const Color(0xFF087F5B); // Primary Sarthi Emerald
    }
  }

  /// Light tint for pill backgrounds.
  Color get tintColor {
    switch (this) {
      case AdminRole.busAdmin:
        return const Color(0xFFE8F5E9);
      case AdminRole.evAdmin:
        return const Color(0xFFE6FFFA);
      case AdminRole.superAdmin:
        return const Color(0xFFE7F6EF);
    }
  }

  bool get hasBusAccess =>
      this == AdminRole.busAdmin || this == AdminRole.superAdmin;

  bool get hasEvAccess =>
      this == AdminRole.evAdmin || this == AdminRole.superAdmin;
}

/// Profile information of an authorized administrator.
class AdminProfile {
  const AdminProfile({
    required this.uid,
    required this.email,
    required this.role,
    this.name = 'Administrator',
    this.active = true,
  });

  final String uid;
  final String email;
  final AdminRole role;
  final String name;
  final bool active;

  /// Creates an AdminProfile from a Firestore DocumentSnapshot.
  factory AdminProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final rawRole = data['role'] as String?;
    final role = AdminRole.fromString(rawRole) ?? AdminRole.superAdmin;

    return AdminProfile(
      uid: doc.id,
      email: (data['email'] as String?)?.trim() ?? '',
      role: role,
      name: (data['name'] as String?)?.trim().isNotEmpty == true
          ? (data['name'] as String).trim()
          : (data['username'] as String?)?.trim().isNotEmpty == true
              ? (data['username'] as String).trim()
              : 'Administrator',
      active: data['active'] != false,
    );
  }

  /// Creates an AdminProfile from a plain map and known credentials.
  factory AdminProfile.fromMap(
    Map<String, dynamic> data, {
    required String uid,
    required String email,
  }) {
    final rawRole = data['role'] as String?;
    final role = AdminRole.fromString(rawRole) ?? AdminRole.superAdmin;

    return AdminProfile(
      uid: uid,
      email: (data['email'] as String?)?.trim() ?? email,
      role: role,
      name: (data['name'] as String?)?.trim().isNotEmpty == true
          ? (data['name'] as String).trim()
          : (data['username'] as String?)?.trim().isNotEmpty == true
              ? (data['username'] as String).trim()
              : (email.isNotEmpty ? email.split('@').first : 'Administrator'),
      active: data['active'] != false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'role': role.value,
      'name': name,
      'active': active,
    };
  }

  AdminProfile copyWith({
    String? uid,
    String? email,
    AdminRole? role,
    String? name,
    bool? active,
  }) {
    return AdminProfile(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      role: role ?? this.role,
      name: name ?? this.name,
      active: active ?? this.active,
    );
  }
}
