import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '/logic/delivery_service.dart';
import '/rule/menu.dart';
import '/logic/fcm_service.dart';

const List<String> restaurantActiveStatuses = [
  'placed',
  'accepted',
  'preparing',
  'ready',
];

class RestaurantDashboardScreen extends StatefulWidget {
  const RestaurantDashboardScreen({super.key});

  @override
  State<RestaurantDashboardScreen> createState() =>
      _RestaurantDashboardScreenState();
}

class _RestaurantDashboardScreenState extends State<RestaurantDashboardScreen> {
  final DeliveryService _service = DeliveryService();

  bool _loading = false;

  Future<void> _changeStatus(String orderId, String newStatus) async {
    setState(() => _loading = true);

    try {
      await _service.updateOrderStatus(orderId, newStatus);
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

  String _itemText(dynamic item) {
    if (item is Map) {
      final quantity = item['quantity'] ?? 1;
      final name = item['name'] ?? 'Item';
      return '${quantity}x $name';
    }
    return item.toString();
  }

  Widget _buildOrderCard(String orderId, Map<String, dynamic> data) {
    final String status = (data['status'] ?? 'placed').toString();
    final List<dynamic> items = data['items'] ?? [];
    final double total = (data['total'] ?? 0).toDouble();

    final String shortId =
        orderId.length > 6 ? orderId.substring(0, 6) : orderId;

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
                  'Order #$shortId',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Chip(label: Text(status)),
              ],
            ),
            const SizedBox(height: 6),
            if (items.isEmpty) const Text('No items listed'),
            for (final item in items) Text(_itemText(item)),
            const SizedBox(height: 6),
            Text('Total: \$${total.toStringAsFixed(2)}'),
            const SizedBox(height: 12),

            if (status == 'placed')
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed:
                          _loading ? null : () => _changeStatus(orderId, 'accepted'),
                      child: const Text('Accept'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _loading ? null : () => _changeStatus(orderId, 'rejected'),
                      child: const Text('Reject'),
                    ),
                  ),
                ],
              ),

            if (status == 'accepted')
              ElevatedButton(
                onPressed:
                    _loading ? null : () => _changeStatus(orderId, 'preparing'),
                child: const Text('Start Preparing'),
              ),

            if (status == 'preparing')
              ElevatedButton(
                onPressed:
                    _loading ? null : () => _changeStatus(orderId, 'ready'),
                child: const Text('Mark Ready for Pickup'),
              ),

            if (status == 'ready')
              const Text('Waiting for a driver.'),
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
        title: const Text('Restaurant Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _service.userStream(uid),
        builder: (context, userSnapshot) {
          if (userSnapshot.hasError) {
            return const 
            Center(child: Text('Could not load your account.'));
          }
          if (!userSnapshot.hasData) {
            return const 
            Center(child: Text('Loading'));
          }

          final user = userSnapshot.data!.data() ?? {};
          final String? restaurantId =
              (user['restaurantID'] ?? user['restaurantId']) as String?;

          if (restaurantId == null || restaurantId.isEmpty) {
            return const Center(
              child: Text('Your account cannot be found.'),
            );
          }

          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _service.restaurantOrdersStream(restaurantId),
            builder: (context, orderSnapshot) {
              if (orderSnapshot.hasError) {
                return  
                Center(child: Text('Could not load orders. ${orderSnapshot.error}')
                );
              }
              if (!orderSnapshot.hasData) {
                return const Center(child: Text('Loading'));
              }

              final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs = [];
              for (final doc in orderSnapshot.data!.docs) {
                final status = doc.data()['status'] ?? 'placed';
                if (restaurantActiveStatuses.contains(status)) {
                  docs.add(doc);
                }
              }

              docs.sort((a, b) {
                final Timestamp? time1 = a.data()['createdAt'];
                final Timestamp? time2 = b.data()['createdAt'];
                if (time1 == null || time2 == null) return 0;
                return time2.compareTo(time1);
              });

              if (docs.isEmpty) {
                return const Center(child: Text('No active orders.'));
              }

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final doc in docs) _buildOrderCard(doc.id, doc.data()),
                ],
              );
            },
          );
        },
      ),
        bottomNavigationBar: const AppMenuBar(currentIndex: 0),

    );
  }
}