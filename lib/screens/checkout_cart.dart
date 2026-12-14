import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '/logic/checkout_service.dart';
import '/logic/delivery_service.dart';
import '/rule/menu.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '/logic/fcm_service.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  final TextEditingController _addressController = TextEditingController(
  );
  bool _loading = false;

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _placeOrder() async {
    final String address = _addressController.text.trim();
    if (address.isEmpty) {
      _showMessage('Please enter a delivery address.');
      return;
    }

    setState(() => _loading = true);

    try {
      final String? problem = await CheckoutService.updateCart();
      if (problem != null) {
        _showMessage(problem);
        return;
      }
      await CheckoutService.placeOrder(address);
      _showMessage('Order placed!');
      if (mounted) Navigator.pop(context);
    } on FirebaseException catch (e) {
      _showMessage(friendlyError(e));
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = CheckoutService.items;

    return Scaffold(
      appBar: AppBar(title: const Text('Your Cart')),
      body: items.isEmpty
          ? const Center(child: Text('Your cart is empty.'))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'From: ${CheckoutService.restaurantName}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: ListTile(
                          title: Text('${item.quantity} x ${item.name}'),
                          subtitle: Text(
                            item.notes.isEmpty
                                ? item.size
                                : '${item.size} - ${item.notes}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('\$${item.total.toStringAsFixed(2)}'),
                              IconButton(
                                tooltip: 'Remove',
                                icon: const Icon(Icons.delete),
                                onPressed: _loading
                                    ? null
                                    : () => setState(() {
                                          CheckoutService.remove(index);
                                        }),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      TextField(
                        controller: _addressController,
                        decoration: const InputDecoration(
                          labelText: 'Delivery address',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '\$${CheckoutService.total}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _loading ? null : _placeOrder,
                          child: Text(_loading ? 'Loading' : 'Place Order'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        bottomNavigationBar: const AppMenuBar(currentIndex: 2),

    );
  }
}
