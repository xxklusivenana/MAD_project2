import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../logic/order_status.dart';

class OrderHistoryScreen extends StatelessWidget {
  final String role;
  final String restaurantId;

  const OrderHistoryScreen({
    super.key,
    required this.role,
    this.restaurantId = '',
  });

  // Gets the correct order history based on the user's role
  Stream<QuerySnapshot<Map<String, dynamic>>> _historyStream() {
    switch (role) {
      case 'customer':
        // Customers only see their own orders
        return OrderService.watchCustomerHistory();

      case 'driver':
        // Drivers only see orders assigned to them
        return OrderService.watchDriverHistory();

      case 'restaurant':
        // Restaurants see orders placed at their location
        return OrderService.watchRestaurantHistory(restaurantId);

      default:
        // Return an empty stream for unsupported roles
        return const Stream.empty();
    }
  }

  // Makes order statuses easier to read
  String _formatStatus(String status) {
    return status
        .replaceAll('_', ' ')
        .split(' ')
        .map((word) =>
            word.isEmpty ? word : word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  // Assigns a different color to each order status
  Color _statusColor(String status) {
    switch (status) {
      case 'delivered':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      case 'on_the_way':
      case 'picked_up':
        return Colors.blue;
      case 'driver_assigned':
      case 'driver_accepted':
        return Colors.deepPurple;
      case 'preparing':
      case 'ready':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order History'),
      ),

      // Listens for order updates from Firestore
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _historyStream(),
        builder: (context, snapshot) {

          // Show a loading icon while orders are being retrieved
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          // Display an error if Firestore cannot load orders
          if (snapshot.hasError) {
            return Center(
              child: Text('Unable to load order history: ${snapshot.error}'),
            );
          }

          // Get the list of orders returned by Firestore
          final orders = snapshot.data?.docs ?? [];

          // Display a message if there are no orders
          if (orders.isEmpty) {
            return const Center(
              child: Text('No orders found.'),
            );
          }

          // Build a scrollable list of order cards
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final doc = orders[index];
              final order = doc.data();

              // Get the order information from the document
              final status = order['status'] ?? 'unknown';
              final items = order['items'] as List<dynamic>? ?? [];

              final restaurantName =
                  order['restaurantName'] ?? 'Restaurant';

              final customerName =
                  order['customerName'] ?? 'Customer';

              final driverUid =
                  order['driverUid'] ?? 'Not assigned';

              // Convert the order total into a decimal number
              final total =
                  (order['total'] as num?)?.toDouble() ?? 0.0;

              return Card(
                margin: const EdgeInsets.only(bottom: 14),

                // Allows users to expand a card to see more order details
                child: ExpansionTile(
                  title: Text(
                    restaurantName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 6),
                      Text('Order ID: ${doc.id}'),

                      // show from the customer name to driver
                      if (role != 'customer')
                        Text('Customer: $customerName'),

                      // show driver name to customer
                      if (role != 'driver')
                        Text('Driver: $driverUid'),

                      Text('Total: \$${total.toStringAsFixed(2)}'),
                      const SizedBox(height: 6),

                      // Show the order status with its assigned color
                      Chip(
                        label: Text(_formatStatus(status)),
                        backgroundColor:
                            _statusColor(status).withValues(alpha: 0.15),
                        labelStyle: TextStyle(
                          color: _statusColor(status),
                        ),
                      ),
                    ],
                  ),
                  children: [
                    const Divider(),

                    // Heading for the list of purchased items
                    const ListTile(
                      title: Text(
                        'Order Items',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),

                    // Display each item included in the order
                    ...items.map((item) {
                      final data =
                          Map<String, dynamic>.from(item as Map);

                      return ListTile(
                        dense: true,
                        title: Text(data['name'] ?? 'Menu item'),
                        subtitle: Text(
                          'Quantity: ${data['quantity'] ?? 1}',
                        ),
                        trailing: Text(
                          '\$${((data['price'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}',
                        ),
                      );
                    }),

                    // Show the estimated delivery time when available
                    if (order['promisedEtaMinutes'] != null)
                      ListTile(
                        title: const Text('Promised ETA'),
                        subtitle: Text(
                          '${order['promisedEtaMinutes']} minutes',
                        ),
                      ),

                    // Show the date and time the order was created
                    if (order['createdAt'] is Timestamp)
                      ListTile(
                        title: const Text('Order Date'),
                        subtitle: Text(
                          (order['createdAt'] as Timestamp)
                              .toDate()
                              .toLocal()
                              .toString(),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}