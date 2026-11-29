import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/admin_role.dart';

class AdminAuthService {
  AdminAuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? (Firebase.apps.isNotEmpty ? FirebaseAuth.instance : null),
        _firestore = firestore ??
            (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  final FirebaseAuth? _auth;
  final FirebaseFirestore? _firestore;

  /// Returns the current signed in Firebase user, if any.
  User? get currentUser => _auth?.currentUser;

  /// Email/password sign-in with admin verification and role resolution.
  Future<AdminProfile> signInAdminWithEmail({
    required String email,
    required String password,
  }) async {
    final auth = _auth;
    if (auth == null) {
      throw FirebaseAuthException(
        code: 'app-not-initialized',
        message: 'Firebase is not initialized.',
      );
    }

    final credential = await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    try {
      final profile = await verifyAndGetProfile(credential.user!);
      return profile;
    } catch (_) {
      await auth.signOut();
      rethrow;
    }
  }

  /// Google sign-in with admin verification and role resolution.
  Future<AdminProfile> signInAdminWithGoogle() async {
    final auth = _auth;
    if (auth == null) {
      throw FirebaseAuthException(
        code: 'app-not-initialized',
        message: 'Firebase is not initialized.',
      );
    }

    final provider = GoogleAuthProvider();
    final credential = await auth.signInWithPopup(provider);

    try {
      final profile = await verifyAndGetProfile(credential.user!);
      return profile;
    } catch (_) {
      await auth.signOut();
      rethrow;
    }
  }

  /// Backward-compatible email login returning [UserCredential].
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final auth = _auth;
    if (auth == null) {
      throw FirebaseAuthException(
        code: 'app-not-initialized',
        message: 'Firebase is not initialized.',
      );
    }

    final credential = await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    try {
      await verifyAndGetProfile(credential.user!);
      return credential;
    } catch (_) {
      await auth.signOut();
      rethrow;
    }
  }

  /// Backward-compatible Google login returning [UserCredential].
  Future<UserCredential> signInWithGoogle() async {
    final auth = _auth;
    if (auth == null) {
      throw FirebaseAuthException(
        code: 'app-not-initialized',
        message: 'Firebase is not initialized.',
      );
    }

    final provider = GoogleAuthProvider();
    final credential = await auth.signInWithPopup(provider);

    try {
      await verifyAndGetProfile(credential.user!);
      return credential;
    } catch (_) {
      await auth.signOut();
      rethrow;
    }
  }

  /// Verifies an authenticated user has an active admin role in Firestore
  /// and returns their [AdminProfile].
  ///
  /// Searches:
  /// 1. `admins` collection by `user.uid`
  /// 2. `admins` collection by `email`
  /// 3. `users` collection by `user.uid`
  /// 4. `users` collection by `email`
  Future<AdminProfile> verifyAndGetProfile(User user) async {
    final firestore = _firestore;
    if (firestore == null) {
      throw FirebaseAuthException(
        code: 'app-not-initialized',
        message: 'Firebase is not initialized.',
      );
    }

    Map<String, dynamic>? data;
    String matchedDocId = user.uid;

    // 1. Check admins collection by UID
    final adminDoc = await firestore.collection('admins').doc(user.uid).get();
    if (adminDoc.exists && adminDoc.data() != null) {
      data = adminDoc.data();
      matchedDocId = adminDoc.id;
    }

    // 2. Check admins collection by email
    if (data == null && user.email != null && user.email!.isNotEmpty) {
      final emailQuery = await firestore
          .collection('admins')
          .where('email', isEqualTo: user.email!.trim().toLowerCase())
          .limit(1)
          .get();
      if (emailQuery.docs.isNotEmpty) {
        data = emailQuery.docs.first.data();
        matchedDocId = emailQuery.docs.first.id;
      }
    }

    // 3. Fallback: check users collection by UID
    if (data == null) {
      final userDoc = await firestore.collection('users').doc(user.uid).get();
      if (userDoc.exists && userDoc.data() != null) {
        final rawRole = userDoc.data()?['role'] as String?;
        if (AdminRole.fromString(rawRole) != null) {
          data = userDoc.data();
          matchedDocId = userDoc.id;
        }
      }
    }

    // 4. Fallback: check users collection by email
    if (data == null && user.email != null && user.email!.isNotEmpty) {
      final emailQuery = await firestore
          .collection('users')
          .where('email', isEqualTo: user.email!.trim().toLowerCase())
          .limit(1)
          .get();
      if (emailQuery.docs.isNotEmpty) {
        final rawRole = emailQuery.docs.first.data()['role'] as String?;
        if (AdminRole.fromString(rawRole) != null) {
          data = emailQuery.docs.first.data();
          matchedDocId = emailQuery.docs.first.id;
        }
      }
    }

    if (data == null) {
      throw FirebaseAuthException(
        code: 'admin-not-authorized',
        message: 'This account is not authorized as an administrator.',
      );
    }

    // Validate active state
    final isActive = data['active'] != false;
    if (!isActive) {
      throw FirebaseAuthException(
        code: 'user-disabled',
        message: 'This administrator account has been disabled.',
      );
    }

    // Validate role
    final role = AdminRole.fromString(data['role'] as String?);
    if (role == null) {
      throw FirebaseAuthException(
        code: 'admin-not-authorized',
        message: 'This account does not have an assigned administrator role.',
      );
    }

    return AdminProfile.fromMap(
      data,
      uid: matchedDocId,
      email: user.email ?? data['email'] as String? ?? '',
    );
  }

  /// Attempts to load the current session's [AdminProfile] if a user is logged in.
  Future<AdminProfile?> getCurrentAdminProfile() async {
    final user = currentUser;
    if (user == null) return null;

    try {
      return await verifyAndGetProfile(user);
    } catch (_) {
      return null;
    }
  }

  Future<void> signOut() {
    return _auth?.signOut() ?? Future.value();
  }
}
