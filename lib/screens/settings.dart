import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '/rule/menu.dart';
import '/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final TextEditingController _nameController =
      TextEditingController();

  final TextEditingController _latitudeController =
      TextEditingController();

  final TextEditingController _longitudeController =
      TextEditingController();

  bool _saving = false;
  bool _nameLoaded = false;

  User? get currentUser => _auth.currentUser;

  DocumentReference<Map<String, dynamic>> get userRef =>
      _firestore.collection('users').doc(currentUser!.uid);

  DocumentReference<Map<String, dynamic>> get driverRef =>
      _firestore.collection('driverProfiles').doc(currentUser!.uid);

  @override
  void dispose() {
    _nameController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    super.dispose();
  }

  // Display a message to the user.
  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Update the user's display name.
  Future<void> _updateDisplayName() async {
    final name = _nameController.text.trim();

    if (name.isEmpty) {
      _showMessage('Please enter a display name.');
      return;
    }

    try {
      setState(() => _saving = true);

      await userRef.update({
        'displayName': name,
      });

      // Also update the Firebase Authentication display name.
      await currentUser!.updateDisplayName(name);

      _showMessage('Display name updated.');
    } catch (e) {
      _showMessage('Could not update display name: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // Submit a request to change account type.
  Future<void> _requestRoleChange(String newRole) async {
    try {
      final userSnapshot = await userRef.get();

      if (!userSnapshot.exists) {
        _showMessage('Your account profile was not found.');
        return;
      }

      final profile = userSnapshot.data()!;

      if (profile['accountStatus'] != 'active') {
        _showMessage('Only active accounts can request a role change.');
        return;
      }

      if (profile['role'] == newRole) {
        _showMessage('You already have this account type.');
        return;
      }

      await userRef.update({
        'requestedRole': newRole,
        'accountStatus': 'pending_role_change',
      });

      _showMessage('Your role-change request was submitted.');
    } catch (e) {
      _showMessage('Could not submit request: $e');
    }
  }

  // Send a password reset email.
  Future<void> _resetPassword() async {
    final email = currentUser?.email;

    if (email == null || email.isEmpty) {
      _showMessage('No email address is associated with this account.');
      return;
    }

    try {
      await _auth.sendPasswordResetEmail(email: email);
      _showMessage('Password reset email sent to $email.');
    } on FirebaseAuthException catch (e) {
      _showMessage(e.message ?? 'Could not send password reset email.');
    }
  }

  // Sign out of Firebase Authentication.
  Future<void> _signOut() async {
    await _auth.signOut();

    if (mounted) {
      Navigator.popUntil(context, (route) => route.isFirst);
    }
  }

  // Save driver capacity.
  Future<void> _updateCapacity(int capacity) async {
    if (capacity < 1 || capacity > 5) {
      _showMessage('Capacity must be between 1 and 5.');
      return;
    }

    try {
      await driverRef.update({
        'capacity': capacity,
        'lastUpdated': FieldValue.serverTimestamp(),
      });

      _showMessage('Driving capacity updated.');
    } catch (e) {
      _showMessage('Could not update capacity: $e');
    }
  }

  // Turn driver availability on or off.
  Future<void> _toggleAvailability(bool available) async {
    try {
      await driverRef.update({
        'isAvailable': available,
        'lastUpdated': FieldValue.serverTimestamp(),
      });

      _showMessage(
        available
            ? 'You are now available for orders.'
            : 'You are now unavailable for orders.',
      );
    } catch (e) {
      _showMessage('Could not update availability: $e');
    }
  }

  // Save the driver's preferred delivery location.
  Future<void> _savePreferredLocation() async {
    final latitude = double.tryParse(
      _latitudeController.text.trim(),
    );

    final longitude = double.tryParse(
      _longitudeController.text.trim(),
    );

    if (latitude == null ||
        longitude == null ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      _showMessage('Enter a valid latitude and longitude.');
      return;
    }

    try {
      await driverRef.update({
        'preferredLocation': {
          'latitude': latitude,
          'longitude': longitude,
        },
        'preferredRadiusMiles': 25,
        'lastUpdated': FieldValue.serverTimestamp(),
      });

      _showMessage(
        'Preferred location saved. Your delivery radius is 25 miles.',
      );
    } catch (e) {
      _showMessage('Could not save preferred location: $e');
    }
  }

  // Toggle whether the restaurant is accepting orders.
  Future<void> _toggleRestaurantOpen(
    String restaurantId,
    bool isOpen,
  ) async {
    try {
      await _firestore
          .collection('restaurants')
          .doc(restaurantId)
          .update({
        'isOpen': isOpen,
      });

      _showMessage(
        isOpen
            ? 'Your restaurant is now open.'
            : 'Your restaurant is now closed.',
      );
    } catch (e) {
      _showMessage('Could not update restaurant status: $e');
    }
  }

  // Build the driver-specific settings.
  Widget _buildDriverSettings() {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: driverRef.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const Text(
            'Your driver profile could not be found. '
            'Please contact the administrator.',
          );
        }

        final driver = snapshot.data!.data()!;

        final int capacity =
            (driver['capacity'] as num?)?.toInt() ?? 3;

        final int currentLoad =
            (driver['currentLoad'] as num?)?.toInt() ?? 0;

        final bool isAvailable =
            driver['isAvailable'] == true;

        final preferredLocation =
            driver['preferredLocation'] as Map<String, dynamic>?;

        if (preferredLocation != null) {
          final latitude = preferredLocation['latitude'];
          final longitude = preferredLocation['longitude'];

          if (!_latitudeController.text.isNotEmpty &&
              latitude != null) {
            _latitudeController.text = latitude.toString();
          }

          if (!_longitudeController.text.isNotEmpty &&
              longitude != null) {
            _longitudeController.text = longitude.toString();
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Driver Settings',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            Text('Current orders: $currentLoad'),

            const SizedBox(height: 12),

            const Text('Driving capacity'),

            DropdownButtonFormField<int>(
              value: capacity.clamp(1, 5),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                helperText: 'Choose a capacity between 1 and 5.',
              ),
              items: List.generate(5, (index) {
                final value = index + 1;

                return DropdownMenuItem(
                  value: value,
                  child: Text('$value orders'),
                );
              }),
              onChanged: (value) {
                if (value != null) {
                  _updateCapacity(value);
                }
              },
            ),

            const SizedBox(height: 16),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Available for orders'),
              subtitle: Text(
                isAvailable
                    ? 'You can receive orders.'
                    : 'You will not receive new orders.',
              ),
              value: isAvailable,
              onChanged: (value) => _toggleAvailability(value),
            ),

            const Divider(height: 30),

            const Text(
              'Preferred Delivery Location',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 6),

            const Text(
              'Enter the coordinates of your preferred location. '
              'You will only be considered for orders within 25 miles '
              'of this location when the order-matching logic enforces '
              'this distance.',
            ),

            const SizedBox(height: 12),

            TextField(
              controller: _latitudeController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Latitude',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            TextField(
              controller: _longitudeController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Longitude',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _savePreferredLocation,
                child: const Text('Save Preferred Location'),
              ),
            ),
          ],
        );
      },
    );
  }

  // Build restaurant-owner settings.
  Widget _buildRestaurantSettings(String restaurantId) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _firestore
          .collection('restaurants')
          .doc(restaurantId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const Text('Restaurant information could not be found.');
        }

        final restaurant = snapshot.data!.data()!;
        final bool isOpen = restaurant['isOpen'] == true;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Restaurant Settings',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              'Restaurant: ${restaurant['name'] ?? 'My Restaurant'}',
            ),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Restaurant Open'),
              subtitle: Text(
                isOpen
                    ? 'Your restaurant is accepting orders.'
                    : 'Your restaurant is not accepting orders.',
              ),
              value: isOpen,
              onChanged: (value) {
                _toggleRestaurantOpen(restaurantId, value);
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text('Please sign in again.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),

      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: userRef.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData ||
              !snapshot.data!.exists ||
              snapshot.data!.data() == null) {
            return const Center(
              child: Text('Unable to load your account information.'),
            );
          }

          final profile = snapshot.data!.data()!;

          final String displayName =
              profile['displayName'] ?? '';

          final String role = profile['role'] ?? 'unknown';

          final String accountStatus =
              profile['accountStatus'] ?? 'unknown';

          final String email =
              profile['email'] ?? currentUser!.email ?? 'Not available';

          final String restaurantId =
              profile['restaurantID'] ?? '';

          if (!_nameLoaded) {
            _nameController.text = displayName;
            _nameLoaded = true;
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Account Information',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 16),

              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Display Name',
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 10),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _updateDisplayName,
                  child: const Text('Update Display Name'),
                ),
              ),

              const SizedBox(height: 16),

              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Email'),
                subtitle: Text(email),
              ),

              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Account Type'),
                subtitle: Text(role),
              ),

              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Account Status'),
                subtitle: Text(accountStatus),
              ),

              const Divider(height: 32),

              const Text(
                'Account Type Request',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'Request to change your account type. '
                'Your current account access remains until an administrator reviews your request.',
              ),

              const SizedBox(height: 12),

              DropdownButtonFormField<String>(
                value: null,
                hint: const Text('Choose a new account type'),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'customer',
                    child: Text('Customer'),
                  ),
                  DropdownMenuItem(
                    value: 'driver',
                    child: Text('Driver'),
                  ),
                  DropdownMenuItem(
                    value: 'restaurant',
                    child: Text('Restaurant Owner'),
                  ),
                ],
                onChanged: accountStatus == 'active'
                    ? (value) {
                        if (value != null) {
                          _requestRoleChange(value);
                        }
                      }
                    : null,
              ),

              if (accountStatus == 'pending_role_change')
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'Your role-change request is waiting for approval.',
                    style: TextStyle(color: Colors.orange),
                  ),
                ),

              const Divider(height: 32),

              if (role == 'driver') ...[
                _buildDriverSettings(),
                const Divider(height: 32),
              ],

              if (role == 'restaurant') ...[
                if (restaurantId.isEmpty)
                  const Text(
                    'Your account is not linked to a restaurant yet. '
                    'Please contact administrator.',
                  )
                else
                  _buildRestaurantSettings(restaurantId),

                const Divider(height: 32),
              ],

              const Text(
                'App Preferences',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              ValueListenableBuilder<ThemeMode>(
                valueListenable: appThemeMode,
                builder: (context, themeMode, child) {
                  final isDark = themeMode == ThemeMode.dark;

                  return SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Dark Mode'),
                    subtitle: Text(
                      isDark ? 'Dark theme enabled' : 'Light theme enabled',
                    ),
                    value: isDark,
                    onChanged: (value) {
                      appThemeMode.value = value
                          ? ThemeMode.dark
                          : ThemeMode.light;
                    },
                  );
                },
              ),

              const Divider(height: 32),

              const Text(
                'Security',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              OutlinedButton.icon(
                onPressed: _resetPassword,
                icon: const Icon(Icons.lock_reset),
                label: const Text('Reset Password'),
              ),

              const SizedBox(height: 12),

              ElevatedButton.icon(
                onPressed: _signOut,
                icon: const Icon(Icons.logout),
                label: const Text('Sign Out'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: const AppMenuBar(currentIndex: 3)
    );
  }
}