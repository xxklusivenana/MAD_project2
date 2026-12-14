import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '/screens/login_page.dart';
import '/screens/settings.dart';
import '/screens/order_history.dart';
import '/screens/driver_dashboard.dart';
import '/screens/customer_home.dart';
import '/screens/restaurant_dashboard.dart';

class AuthGate extends StatelessWidget {
  AuthGate({super.key});

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _auth.authStateChanges(),
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const LoadingScreen();
        }

        final user = authSnapshot.data;

        if (user == null) {
          return const LoginPage();
        }

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _firestore.collection('users').doc(user.uid).snapshots(),
          builder: (context, profileSnapshot) {
            if (profileSnapshot.connectionState == ConnectionState.waiting) {
              return const LoadingScreen();
            }

            if (profileSnapshot.hasError) {
              return const MessageScreen(
                message: 'Unable to load your account. Please try again.',
              );
            }

            if (!profileSnapshot.hasData || !profileSnapshot.data!.exists) {
              return const MessageScreen(
                message: 'Your account profile could not be found.',
              );
            }

            final profile = profileSnapshot.data!.data()!;

<<<<<<< HEAD
            final String role = profile['role'] ?? '';
            final String status = profile['accountStatus'] ?? '';
            final String displayName =
                profile['displayName'] ?? 'User';
            final String restaurantId =
                profile['restaurantId'] ?? '';
=======
            final String role =
                (profile['role'] ?? '').toString().trim().toLowerCase();
            final String status =
                (profile['accountStatus'] ?? '').toString().trim();
            final String displayName = profile['displayName'] ?? 'User';
            final String restaurantId = profile['restaurantID'] ?? '';
>>>>>>> 1d662489dca08e816e02bccba48258922ec9fff8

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

            switch (role) {
              case 'customer':
              case 'driver':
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

  Widget _roleScreen() {
    if (role == 'driver') {
      return DriverDashboardScreen();
    }
    if (role == 'restaurant') {
      return RestaurantDashboardScreen();
    }
    return RestaurantsPage();
  }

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
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign Out',
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (pendingRoleChange)
            Container(
              width: double.infinity,
              color: Colors.orange.shade100,
              padding: const EdgeInsets.all(12),
              child: const Text(
                'Your account type change is waiting for administrator approval. You can continue using your current account.',
                textAlign: TextAlign.center,
              ),
            ),
          Expanded(child: _roleScreen()),
        ],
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
