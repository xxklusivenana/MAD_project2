import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '/rule/menu.dart';
import '/main.dart';
import '/logic/delivery_service.dart';
import '/logic/fcm_service.dart';

const List<String> activeStatuses = [
  'pending',
  'offered',
  'accepted',
  'picked_up',
  'en_route',
];

class DriverDashboardScreen extends StatefulWidget {
  const DriverDashboardScreen({super.key});

  @override
  State<DriverDashboardScreen> createState() => _DriverDashboardScreenState();
}

class _DriverDashboardScreenState extends State<DriverDashboardScreen> {
  final DeliveryService _service = DeliveryService();

  bool _loading = false;
  bool _locationLost = false;

  final FCMService _fcm = FCMService();

  @override
  void initState() {
    super.initState();
    _startNotifications();
  }

  Future<void> _startNotifications() async {
    try {
      await _fcm.initialize(
        onData: (message, source) {
          final String title = message.notification?.title ?? 'New update';
          final String body = message.notification?.body ?? '';
          _showMessage('$title $body');
        },
        onStatus: (status) {
          debugPrint(status);
        },
      );
    } catch (e) {
      debugPrint('Notifications not started: $e');
    }
  }

  @override
  void dispose() {
    _fcm.dispose();
    super.dispose();
  }

  Future<void> _toggleAvailability(String uid, bool newValue) async {
    setState(() => _loading = true);

    try {
      await _service.setAvailability(uid, newValue);
    } on FirebaseException catch (e) {
      _showMessage(friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _changeStatus({
    required String assignmentId,
    required String? orderId,
    required String assignmentStatus,
    String? orderStatus,
  }) async {
    setState(() => _loading = true);

    try {
      await _service.updateAssignmentStatus(assignmentId, assignmentStatus);

      if (orderId != null && orderStatus != null) {
        await _service.updateOrderStatus(orderId, orderStatus);
      }
    } on FirebaseException catch (e) {
      _showMessage(friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _buildAssignmentCard(String assignmentId, Map<String, dynamic> data) {
    final String status = (data['status'] ?? 'pending').toString();
    final String? orderId = data['orderId'] as String?;
    final String restaurant =
        (data['restaurantName'] ?? data['restaurantId'] ?? 'Restaurant')
            .toString();
    final String address =
        (data['deliveryAddress'] ?? 'Address pending').toString();
    final String? reason = data['reason'] as String?;
    final String shortId =
        assignmentId.length > 6 ? assignmentId.substring(0, 6) : assignmentId;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Delivery #$shortId',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Chip(label: Text(status)),
              ],
            ),
            const SizedBox(height: 6),
            Text('Pickup: $restaurant'),
            Text('Drop-off: $address'),
            if (reason != null) Text('Why you: $reason'),
            const SizedBox(height: 12),

            if (status == 'pending' || status == 'offered')
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _loading
                          ? null
                          : () => _changeStatus(
                                assignmentId: assignmentId,
                                orderId: orderId,
                                assignmentStatus: 'accepted',
                              ),
                      child: const Text('Accept'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _loading
                          ? null
                          : () => _changeStatus(
                                assignmentId: assignmentId,
                                orderId: orderId,
                                assignmentStatus: 'rejected',
                              ),
                      child: const Text('Reject'),
                    ),
                  ),
                ],
              ),

            if (status == 'accepted')
              ElevatedButton(
                onPressed: _loading
                    ? null
                    : () => _changeStatus(
                          assignmentId: assignmentId,
                          orderId: orderId,
                          assignmentStatus: 'picked_up',
                          orderStatus: 'picked_up',
                        ),
                child: const Text('Mark Picked Up'),
              ),

            if (status == 'picked_up' || status == 'en_route')
              ElevatedButton(
                onPressed: _loading
                    ? null
                    : () => _changeStatus(
                          assignmentId: assignmentId,
                          orderId: orderId,
                          assignmentStatus: 'completed',
                          orderStatus: 'delivered',
                        ),
                child: const Text('Complete Delivery'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      return const Scaffold(
        body: Center(child: Text('Please sign in.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _service.driverProfileStream(uid),
        builder: (context, profileSnapshot) {
          if (profileSnapshot.hasError) {
            return const Center(
              child: Text('Could not load your driver profile.'),
            );
          }
          if (!profileSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!profileSnapshot.data!.exists) {
            return const Center(
              child: Text('Your driver profile is not setup.'),
            );
          }

          final profile = profileSnapshot.data!.data() ?? {};
          final bool isAvailable = profile['isAvailable'] == true;
          final int currentLoad = profile['currentLoad'] ?? 0;
          final int capacity = profile['capacity'] ?? 1;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_locationLost)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  color: Colors.yellow,
                  child: const Text('Location lost. Route tracking is paused.'),
                ),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Shift status',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Switch(
                            value: isAvailable,
                            onChanged: _loading
                                ? null
                                : (value) => _toggleAvailability(uid, value),
                          ),
                        ],
                      ),
                      Text(isAvailable ? 'Available for deliveries' : 'Offline'),
                      Text('Load: $currentLoad / $capacity orders'),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),
              const Text(
                'My deliveries',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),

              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _service.driverAssignmentsStream(uid),
                builder: (context, assignmentSnapshot) {
                  if (assignmentSnapshot.hasError) {
                    return const Text('Could not load deliveries.');
                  }
                  if (!assignmentSnapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final List<QueryDocumentSnapshot<Map<String, dynamic>>>
                      docs = [];
                  for (final doc in assignmentSnapshot.data!.docs) {
                    final status = doc.data()['status'] ?? 'pending';
                    if (activeStatuses.contains(status)) {
                      docs.add(doc);
                    }
                  }

                  if (docs.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No deliveries right now.'),
                      ),
                    );
                  }

                  return Column(
                    children: [
                      for (final doc in docs)
                        _buildAssignmentCard(doc.id, doc.data()),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
            bottomNavigationBar: const AppMenuBar(currentIndex: 0),

    );
  }
}