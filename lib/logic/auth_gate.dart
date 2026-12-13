import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '/screens/login_page.dart';
import '/screens/settings.dart';
import '/screens/order_history.dart';

class AuthGate extends StatelessWidget {
  AuthGate({super.key});

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      // Check whether someone is signed in
      stream: _auth.authStateChanges(),
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const LoadingScreen();
        }

        // If nobody is signed in, show the login page
        final user = authSnapshot.data;

        if (user == null) {
          return const LoginPage();
        }

        // Listen for this user's Firestore profile
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _firestore
              .collection('users')
              .doc(user.uid)
              .snapshots(),
          builder: (context, profileSnapshot) {
            if (profileSnapshot.connectionState ==
                ConnectionState.waiting) {
              return const LoadingScreen();
            }

            if (profileSnapshot.hasError) {
              return const MessageScreen(
                message: 'Unable to load your account. Please try again.',
              );
            }

            // A profile should exist for every registered user
            if (!profileSnapshot.hasData ||
                !profileSnapshot.data!.exists) {
              return const MessageScreen(
                message: 'Your account profile could not be found.',
              );
            }

            final profile = profileSnapshot.data!.data()!;

            final String role = profile['role'] ?? '';
            final String status = profile['accountStatus'] ?? '';
            final String displayName =
                profile['displayName'] ?? 'User';
            final String restaurantId =
                profile['restaurantId'] ?? '';

            // pending accounts can't access dashboard
            if (status == 'pending') {
              return const MessageScreen(
                message: 'Your account is waiting for administrator approval.',
              );
            }

            if (status == 'rejected') {
              return const MessageScreen(
                message: 'Your account registration was rejected. Please contact the administrator.',
              );
            }

            // A role-change request doesn't remove user's current access
            if (status == 'pending_role_change') {
              return RoleDashboard(
                role: role,
                displayName: displayName,
                restaurantId: restaurantId,
                pendingRoleChange: true,
              );
            }

            if (status != 'active') {
              return const MessageScreen(
                message: 'Your account is not currently active.',
              );
            }

            // Send user to dashboard matching account role
            switch (role) {
              case 'customer':
                return RoleDashboard(
                  role: role,
                  displayName: displayName,
                  restaurantId: restaurantId,
                );

              case 'driver':
                return RoleDashboard(
                  role: role,
                  displayName: displayName,
                  restaurantId: restaurantId,
                );

              case 'restaurant':
                return RoleDashboard(
                  role: role,
                  displayName: displayName,
                  restaurantId: restaurantId,
                );

              default:
                return const MessageScreen(
                  message: 'Your account has an invalid account type. Please contact the administrator.',
                );
            }
          },
        );
      },
    );
  }
}

// Loading screen while Firebase checks user's account
class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }
}

// Temporary dashboard
class RoleDashboard extends StatelessWidget {
  final String role;
  final String displayName;
  final String restaurantId;
  final bool pendingRoleChange;

  const RoleDashboard({
    super.key,
    required this.role,
    required this.displayName,
    this.restaurantId = '',
    this.pendingRoleChange = false,
  });

  @override
  Widget build(BuildContext context) {
    String dashboardTitle;

    switch (role) {
      case 'customer':
        dashboardTitle = 'Customer Dashboard';
        break;
      case 'driver':
        dashboardTitle = 'Driver Dashboard';
        break;
      case 'restaurant':
        dashboardTitle = 'Restaurant Dashboard';
        break;
      default:
        dashboardTitle = 'Dashboard';
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(dashboardTitle),
        actions: [
          // Open order history
          IconButton(
            icon: const Icon(Icons.receipt_long),
            tooltip: 'Order History',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => OrderHistoryScreen(
                    role: role,
                    restaurantId: restaurantId,
                  ),
                ),
              );
            },
          ),

          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SettingsScreen(),
                ),
              );
            },
          ),

          // Sign out
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign Out',
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Welcome, $displayName!',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text('Account type: $role'),
              if (pendingRoleChange) ...[
                const SizedBox(height: 16),
                const Text(
                  'Your account type change is waiting for administrator approval. '
                  'You can continue using your current account.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.orange),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class MessageScreen extends StatelessWidget {
  final String message;

  const MessageScreen({
    super.key,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.info_outline, size: 55),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                },
                child: const Text('Sign Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}