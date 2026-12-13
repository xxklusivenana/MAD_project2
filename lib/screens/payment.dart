import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:food_runner/rule/menu.dart';
import '/rule/menu.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '/logic/fcm_service.dart';

class PaymentPage extends StatelessWidget {
  const PaymentPage({super.key});

  String _itemsText(List<dynamic> items) {
    String text = '';
    for (final item in items) {
      if (item is Map) {
        text = text + '${item['quantity']} x ${item['name']}\n';
      }
    }
    return text.trim();
  }

  @override
  Widget build(BuildContext context) {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('My Orders')),
      body: uid == null
          ? const Center(child: Text('Please sign in.'))
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('orders')
                  .where('customerUid', isEqualTo: uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('Could not load orders.'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data!.docs.toList();
                if (docs.isEmpty) {
                  return const Center(child: Text('No orders yet.'));
                }

                docs.sort((a, b) {
                  final Timestamp? timeA = a.data()['createdAt'];
                  final Timestamp? timeB = b.data()['createdAt'];
                  if (timeA == null || timeB == null) return 0;
                  return timeB.compareTo(timeA);
                });

                return ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data();
                    final String restaurant =
                        (data['restaurantName'] ?? 'Restaurant').toString();
                    final String status = (data['status'] ?? 'placed').toString();
                    final double total = (data['total'] ?? 0).toDouble();
                    final List<dynamic> items = data['items'] ?? [];

                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  restaurant,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Chip(label: Text(status)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(_itemsText(items)),
                            const SizedBox(height: 6),
                            Text('Total: \$' + total.toStringAsFixed(2)),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
      bottomNavigationBar: const AppMenuBar(currentIndex: 1),
    );
  }
}