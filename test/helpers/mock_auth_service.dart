import 'package:sarthi_app/models/user_model.dart';
import 'package:sarthi_app/models/user_profile.dart';
import 'package:sarthi_app/services/auth_service.dart';

/// Mock authentication service for unit and widget tests only.
class MockAuthService implements AuthService {
  UserProfile? mockProfile = UserProfile(
    uid: 'mock_google_uid',
    name: 'Google Student',
    email: 'student@iitrpr.ac.in',
    photoUrl: null,
    phoneNumber: '9876543210',
    hostel: 'Satluj (Boys)',
    role: 'student',
  );

  @override
  Future<UserModel> signIn({required String email, required String password}) =>
      Future.value(
        UserModel(email: email.trim().toLowerCase(), role: UserRole.student),
      );

  @override
  Future<UserModel> createAccount({
    required String name,
    required String email,
    required String password,
  }) => Future.value(
    UserModel(
      name: name.trim(),
      email: email.trim().toLowerCase(),
      role: UserRole.student,
    ),
  );

  @override
  Future<UserProfile?> signInWithGoogle() {
    if (mockProfile != null &&
        !mockProfile!.email.trim().toLowerCase().endsWith('@iitrpr.ac.in')) {
      throw Exception('Only @iitrpr.ac.in email addresses are allowed.');
    }
    return Future.value(mockProfile);
  }

  @override
  Future<UserProfile?> getUserProfile(String uid) => Future.value(mockProfile);

  @override
  Future<void> saveUserProfile(UserProfile profile) {
    mockProfile = profile;
    return Future.value();
  }

  @override
  Future<void> signOut() async {}
}
