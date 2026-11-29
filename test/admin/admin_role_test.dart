import 'package:flutter_test/flutter_test.dart';
import 'package:sarthi_app/admin/models/admin_role.dart';

void main() {
  group('AdminRole Parsing & Permissions Tests', () {
    test('Correctly maps bus admin variations to AdminRole.busAdmin', () {
      expect(AdminRole.fromString('bus_admin'), AdminRole.busAdmin);
      expect(AdminRole.fromString('busadmin'), AdminRole.busAdmin);
      expect(AdminRole.fromString('bus'), AdminRole.busAdmin);
      expect(AdminRole.fromString('bus-admin'), AdminRole.busAdmin);
      expect(AdminRole.fromString('BUS_ADMIN'), AdminRole.busAdmin);
      expect(AdminRole.fromString('bus_administrator'), AdminRole.busAdmin);
    });

    test('Correctly maps EV admin variations to AdminRole.evAdmin', () {
      expect(AdminRole.fromString('ev_admin'), AdminRole.evAdmin);
      expect(AdminRole.fromString('evadmin'), AdminRole.evAdmin);
      expect(AdminRole.fromString('ev'), AdminRole.evAdmin);
      expect(AdminRole.fromString('cart_admin'), AdminRole.evAdmin);
      expect(AdminRole.fromString('ev_cart_admin'), AdminRole.evAdmin);
      expect(AdminRole.fromString('EV_ADMIN'), AdminRole.evAdmin);
    });

    test('Correctly maps super admin variations to AdminRole.superAdmin', () {
      expect(AdminRole.fromString('admin'), AdminRole.superAdmin);
      expect(AdminRole.fromString('super_admin'), AdminRole.superAdmin);
      expect(AdminRole.fromString('superadmin'), AdminRole.superAdmin);
      expect(AdminRole.fromString('ADMIN'), AdminRole.superAdmin);
      expect(AdminRole.fromString('transit_admin'), AdminRole.superAdmin);
    });

    test('Returns null for non-admin roles and invalid values', () {
      expect(AdminRole.fromString('student'), isNull);
      expect(AdminRole.fromString('passenger'), isNull);
      expect(AdminRole.fromString(''), isNull);
      expect(AdminRole.fromString(null), isNull);
      expect(AdminRole.fromString('unknown_role'), isNull);
    });

    test('Validates access permissions for roles', () {
      expect(AdminRole.busAdmin.hasBusAccess, isTrue);
      expect(AdminRole.busAdmin.hasEvAccess, isFalse);

      expect(AdminRole.evAdmin.hasBusAccess, isFalse);
      expect(AdminRole.evAdmin.hasEvAccess, isTrue);

      expect(AdminRole.superAdmin.hasBusAccess, isTrue);
      expect(AdminRole.superAdmin.hasEvAccess, isTrue);
    });

    test('AdminProfile creates, serializes, and copies cleanly', () {
      final profile = AdminProfile(
        uid: 'adm_123',
        email: 'bus.admin@iitrpr.ac.in',
        role: AdminRole.busAdmin,
        name: 'Bus Manager',
      );

      expect(profile.uid, 'adm_123');
      expect(profile.email, 'bus.admin@iitrpr.ac.in');
      expect(profile.role, AdminRole.busAdmin);
      expect(profile.name, 'Bus Manager');
      expect(profile.active, isTrue);

      final map = profile.toMap();
      expect(map['role'], 'bus_admin');
      expect(map['email'], 'bus.admin@iitrpr.ac.in');

      final fromMap = AdminProfile.fromMap(
        map,
        uid: 'adm_123',
        email: 'bus.admin@iitrpr.ac.in',
      );
      expect(fromMap.role, AdminRole.busAdmin);

      final copied = profile.copyWith(role: AdminRole.evAdmin);
      expect(copied.role, AdminRole.evAdmin);
      expect(copied.email, 'bus.admin@iitrpr.ac.in');
    });
  });
}
