import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';
import 'logic/auth.dart';

// test screen for profile creation, authentication, and functions
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const FoodRunnerApp());
}

class FoodRunnerApp extends StatelessWidget {
  const FoodRunnerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Food Runner Account Test',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.deepOrange,
        useMaterial3: true,
      ),
      home: const AccountTestScreen(),
    );
  }
}

class AccountTestScreen extends StatefulWidget {
  const AccountTestScreen({super.key});

  @override
  State<AccountTestScreen> createState() => _AccountTestScreenState();
}

class _AccountTestScreenState extends State<AccountTestScreen> {
  final _auth = FirebaseAuth.instance;
  final _authService = AuthService();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  String _selectedRole = 'customer';

  bool _isRegistering = true;
  bool _isLoading = false;

  bool _isValidEmail(String email) {
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );

    return emailRegex.hasMatch(email.trim());
  }

  String _message = '';

  // Keep values so profile creation can be retried
  Map<String, dynamic>? _pendingProfileData;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
  
  // create the Firebase Authentication account, then have Cloud Function to create the Firestore profile
  Future<void> _createAccount() async {
    if (_emailController.text.trim().isEmpty ||
        _passwordController.text.isEmpty ||
        _nameController.text.trim().isEmpty) {
      setState(() => _message = 'Please complete all required fields.');
      return;
    }

    if (!_isValidEmail(_emailController.text)) {
      setState(() {
        _message = 'Please enter a valid email address.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _message = '';
    });

    try {
      await _auth.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      // Save the profile details in case profile creation needs to be retried
      _pendingProfileData = {
        'displayName': _nameController.text.trim(),
        'selectedRole': _selectedRole,
      };

      await _retryProfileCreation();

      if (mounted) {
        setState(() {
          _message = 'Account created successfully.';
        });
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _message = e.message ?? 'Authentication failed.');
    } catch (e) {
      setState(() {
        _message =
            'Your login account may have been created, but profile creation failed. '
            'Use Retry Profile Creation below. Details: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
  // retry creating Firestore profile
  Future<void> _retryProfileCreation() async {
    if (_pendingProfileData == null) return;

    setState(() {
      _isLoading = true;
      _message = '';
    });

    try {
      await _authService.createUserProfile(
        displayName: _pendingProfileData!['displayName'],
        selectedRole: _pendingProfileData!['selectedRole'],
      );

      _pendingProfileData = null;

      if (mounted) {
        setState(() {
          _message = 'Profile created successfully. Your account is active.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _message = 'Profile creation failed: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Sign in to existing Firebase Authentication account
  Future<void> _signIn() async {
    if (!_isValidEmail(_emailController.text)) {
      setState(() {
        _message = 'Please enter a valid email address.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _message = '';
    });

    try {
      await _auth.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      setState(() => _message = 'Signed in successfully.');
    } on FirebaseAuthException catch (e) {
      setState(() => _message = e.message ?? 'Sign-in failed.');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Send a password reset email
  Future<void> _resetPassword() async {
    final email = _emailController.text.trim();

    if (email.isEmpty) {
      setState(() => _message = 'Enter your email address first.');
      return;
    }

    try {
      await _auth.sendPasswordResetEmail(email: email);

      setState(() {
        _message = 'Password reset email sent.';
      });
    } on FirebaseAuthException catch (e) {
      setState(() => _message = e.message ?? 'Could not send reset email.');
    }
  }

  // Sign out of Firebase Authentication
  Future<void> _signOut() async {
    await _auth.signOut();

    setState(() {
      _message = 'Signed out.';
      _pendingProfileData = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Food Runner - Testing'),
      ),
      body: StreamBuilder<User?>(
        stream: _auth.authStateChanges(),
        builder: (context, authSnapshot) {
          if (authSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final user = authSnapshot.data;

          // If signed in, show the user's Firestore profile
          if (user != null) {
            return _buildSignedInView(user);
          }

          // show registration or login
          return _buildAccountForm();
        },
      ),
    );
  }

  Widget _buildAccountForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _isRegistering ? 'Create Test Account' : 'Sign In',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),

          // Registration-only fields
          if (_isRegistering) ...[
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Display Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            DropdownButtonFormField<String>(
              value: _selectedRole,
              decoration: const InputDecoration(
                labelText: 'Account Type',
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
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedRole = value);
                }
              },
            ),
            const SizedBox(height: 12),
          ],

          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),

          TextField(
            controller: _passwordController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Password',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),

          FilledButton(
            onPressed: _isLoading
                ? null
                : (_isRegistering ? _createAccount : _signIn),
            child: Text(
              _isLoading
                  ? 'Please wait...'
                  : (_isRegistering ? 'Create Account' : 'Sign In'),
            ),
          ),

          if (_pendingProfileData != null) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _isLoading ? null : _retryProfileCreation,
              child: const Text('Retry Profile Creation'),
            ),
          ],

          TextButton(
            onPressed: () {
              setState(() {
                _isRegistering = !_isRegistering;
                _message = '';
              });
            },
            child: Text(
              _isRegistering
                  ? 'Already have an account? Sign in'
                  : 'Need an account? Register',
            ),
          ),

          TextButton(
            onPressed: _resetPassword,
            child: const Text('Forgot Password?'),
          ),

          if (_message.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(_message),
          ],
        ],
      ),
    );
  }

  // Display profile and approval status
  Widget _buildSignedInView(User user) {
    final profileRef =
        FirebaseFirestore.instance.collection('users').doc(user.uid);

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: profileRef.snapshots(),
      builder: (context, profileSnapshot) {
        if (profileSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (profileSnapshot.hasError) {
          return Center(
            child: Text('Could not load profile: ${profileSnapshot.error}'),
          );
        }

        if (!profileSnapshot.hasData ||
            !profileSnapshot.data!.exists) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'You are signed in, but no Firestore profile was found.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  if (_pendingProfileData != null)
                    FilledButton(
                      onPressed: _isLoading ? null : _retryProfileCreation,
                      child: const Text('Retry Profile Creation'),
                    ),
                  OutlinedButton(
                    onPressed: _signOut,
                    child: const Text('Sign Out'),
                  ),
                ],
              ),
            ),
          );
        }

        final profile = profileSnapshot.data!.data()!;
        final role = profile['role'] ?? 'Not set';
        final status = profile['accountStatus'] ?? 'Not set';

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Account Information',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),

              // saved profile fields
              Table(
                border: TableBorder.all(color: Colors.grey),
                columnWidths: const {
                  0: FlexColumnWidth(1),
                  1: FlexColumnWidth(2),
                },
                children: [
                  _tableRow('Field', 'Value', isHeader: true),
                  _tableRow('UID', user.uid),
                  _tableRow('Display Name', profile['displayName']),
                  _tableRow('Email', profile['email']),
                  _tableRow('Role', role),
                  _tableRow('Account Status', status),
                  _tableRow(
                    'Requested Role',
                    profile['requestedRole'] ?? 'None',
                  ),
                  if (profile['restaurantId'] != null)
                    _tableRow('Restaurant ID', profile['restaurantId']),
                  if (profile['requestedRestaurantId'] != null)
                    _tableRow(
                      'Requested Restaurant ID',
                      profile['requestedRestaurantId'],
                    ),
                ],
              ),

              const SizedBox(height: 20),

              // test explanation
              Text(
                _statusMessage(status),
                style: Theme.of(context).textTheme.bodyLarge,
              ),

              const SizedBox(height: 20),

              OutlinedButton(
                onPressed: _signOut,
                child: const Text('Sign Out'),
              ),

              if (_message.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(_message),
              ],
            ],
          ),
        );
      },
    );
  }

  // row for the profile information table
  TableRow _tableRow(
    String field,
    dynamic value, {
    bool isHeader = false,
  }) {
    final style = TextStyle(
      fontWeight: isHeader ? FontWeight.bold : FontWeight.normal,
    );

    return TableRow(
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: Text(field, style: style),
        ),
        Padding(
          padding: const EdgeInsets.all(10),
          child: Text(value?.toString() ?? 'Not set', style: style),
        ),
      ],
    );
  }

  // Give a simple explanation of account status
  String _statusMessage(String status) {
    switch (status) {
      case 'pending':
        return 'Your account is waiting for administrator approval.';
      case 'pending_role_change':
        return 'Your role-change request is waiting for approval. '
            'Your current role remains active.';
      case 'active':
        return 'Your account is active.';
      case 'rejected':
        return 'Your account registration was rejected.';
      default:
        return 'Account status: $status';
    }
  }
}