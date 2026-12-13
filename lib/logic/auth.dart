import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  // Connect to Firebase Cloud Functions
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Create profile after Firebase Authentication signup
  Future<void> createUserProfile({
    required String displayName,
    required String selectedRole,
    String? restaurantId,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('No authenticated user found.');
    }

    // Validate selected account type
    if (!['customer', 'driver', 'restaurant'].contains(selectedRole)) {
      throw Exception('Invalid account type.');
    }

    if (displayName.trim().isEmpty) {
      throw Exception('Display name cannot be empty.');
    }

    // Create the user's Firestore profile
    await _firestore.collection('users').doc(user.uid).set({
      'displayName': displayName.trim(),
      'email': user.email,
      'role': selectedRole,
      'createdAt': FieldValue.serverTimestamp(),
      'accountStatus': 'active',
    });
  }

  // submit request to change the user's account type
  Future<void> requestRoleChange({
    required String requestedRole,
    String? restaurantId,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('You must be signed in.');
    }

    if (!['customer', 'driver', 'restaurant']
        .contains(requestedRole)) {
      throw Exception('Invalid account type.');
    }

    final profileRef =
        _firestore.collection('users').doc(user.uid);

    final profileSnapshot = await profileRef.get();

    if (!profileSnapshot.exists) {
      throw Exception('User profile does not exist.');
    }

    final profile = profileSnapshot.data()!;

    if (profile['accountStatus'] != 'active') {
      throw Exception(
        'Your account already has a pending request or is not active.',
      );
    }

    if (profile['role'] == requestedRole) {
      throw Exception('You already have this account type.');
    }

    // Submit the request without changing the current role
    await profileRef.update({
      'requestedRole': requestedRole,
      'accountStatus': 'pending_role_change',
    });
  }

  // approve or reject account request
  Future<void> approveUserRole({
    required String uid,
    required bool approve,
    String? restaurantId,
  }) async {
    final profileRef =
        _firestore.collection('users').doc(uid);

    final profileSnapshot = await profileRef.get();

    if (!profileSnapshot.exists) {
      throw Exception('User profile does not exist.');
    }

    final profile = profileSnapshot.data()!;

    if (profile['accountStatus'] != 'pending_role_change') {
      throw Exception('This account has no pending role request.');
    }

    final requestedRole = profile['requestedRole'];

    if (requestedRole == null) {
      throw Exception('No requested account type was found.');
    }

    if (approve) {
      final Map<String, dynamic> updates = {
        'role': requestedRole,
        'accountStatus': 'active',
        'requestedRole': FieldValue.delete(),
      };

      // Restaurant accounts must be linked to a verified restaurant
      if (requestedRole == 'restaurant') {
        if (restaurantId == null || restaurantId.trim().isEmpty) {
          throw Exception('A restaurant ID is required for approval.');
        }

        final restaurantSnapshot = await _firestore
            .collection('restaurants')
            .doc(restaurantId.trim())
            .get();

        if (!restaurantSnapshot.exists ||
            restaurantSnapshot.data()?['ownerUid'] != uid) {
          throw Exception(
            'The restaurant does not exist or does not belong to this user.',
          );
        }

        updates['restaurantID'] = restaurantId.trim();
      } else {
        updates['restaurantID'] = FieldValue.delete();
      }

      await profileRef.update(updates);
    } else {
      // Restore original account status and keep the current role
      await profileRef.update({
        'accountStatus': 'active',
        'requestedRole': FieldValue.delete(),
      });
    }
  }

  // Update the user's display name
  Future<void> updateDisplayName({
    required String displayName,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('You must be signed in.');
    }

    if (displayName.trim().isEmpty) {
      throw Exception('Display name cannot be empty.');
    }

    await _firestore.collection('users').doc(user.uid).update({
      'displayName': displayName.trim(),
    });
  }

  // Sign in an existing user
  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  // Register a new user
  Future<void> register({
    required String email,
    required String password,
    required String displayName,
    required String selectedRole,
    String? restaurantId,
  }) async {
    // Create Firebase Authentication account
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user;

    if (user == null) {
      throw Exception('Account creation failed.');
    }

    // Create the matching Firestore user profile
    final Map<String, dynamic> profileData = {
      'displayName': displayName.trim(),
      'email': user.email,
      'role': selectedRole,
      'createdAt': FieldValue.serverTimestamp(),
      'accountStatus': 'active',
    };

    // Link the account to a restaurant, if applicable
    if (selectedRole == 'restaurant' &&
        restaurantId != null &&
        restaurantId.trim().isNotEmpty) {
      profileData['restaurantID'] = restaurantId.trim();
    }

    await _firestore.collection('users').doc(user.uid).set(profileData);
  }
}
