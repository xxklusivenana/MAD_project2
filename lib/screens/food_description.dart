import 'package:flutter/material.dart';
import '/logic/checkout_service.dart';
import 'checkout_cart.dart';
import 'menu_items.dart';
import '/rule/menu.dart';
import 'checkout_cart.dart';
import 'customer_home.dart';
import 'driver_dashboard.dart';
import '/main.dart';
import 'settings.dart';
import 'food_description.dart';
import 'payment.dart';
import 'settings.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '/logic/fcm_service.dart';


class FoodDescriptionPage extends StatefulWidget {
  final String restaurantId;
  final String restaurantName;
  final String name;
  final double price;
  final String description;
  final String imageUrl;
  final String menuItemId;

  const FoodDescriptionPage({
    super.key,
    required this.restaurantId,
    required this.restaurantName,
    required this.name,
    required this.price,
    required this.description,
    required this.imageUrl,
    required this.menuItemId,
  });

  @override
  State<FoodDescriptionPage> createState() =>
      _FoodDescriptionPageState();
}

class _FoodDescriptionPageState extends State<FoodDescriptionPage> {
  String selectedSize = 'Medium';
  int quantity = 1;
  int currentNavIndex = 0;
  
  final TextEditingController notesController = TextEditingController();

  final List<String> sizes = ['Small', 'Medium', 'Large', 'XLarge'];

  @override
  void dispose() {
    notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'The Food Runner',
          style: TextStyle(
            color: Colors.black,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: widget.imageUrl.isEmpty
                  ? Container(
                      height: 170,                      color: Colors.grey,
                      child: const Icon(Icons.fastfood, 
                        size: 60),
                    )
                  : Image.network(
                      widget.imageUrl,
                      height: 150,
                    ),
            ),
            const SizedBox(height: 14),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.name,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  '\$' + widget.price.toStringAsFixed(2),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 14),

            const Text(
              'Description',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              widget.description.isEmpty
                  ? 'No description yet.'
                  : widget.description,
              style: const TextStyle(fontSize: 14, color: Colors.black),
            ),
            const SizedBox(height: 16),

            const Text(
              'Size',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: sizes.map((size) {
                final bool isSelected = selectedSize == size;
                return OutlinedButton(
                  onPressed: () {
                    setState(() {
                      selectedSize = size;
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    backgroundColor: isSelected ? Colors.pink : Colors.purple,
                    side: BorderSide(
                      color: isSelected ? Colors.black : Colors.grey,
                      width: isSelected ? 1.5 : 1,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: Text(
                    size,
                    style: const TextStyle(color: Colors.black, fontSize: 13),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            const Text(
              'Quantity',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              width: 140,
              height: 40,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.black),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  InkWell(
                    onTap: () {
                      if (quantity > 1) {
                        setState(() {
                          quantity--;
                        });
                      }
                    },
                    child: Container(
                      width: 40,
                      height: double.infinity,
                      decoration: const BoxDecoration(
                        color: Colors.pink,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(9),
                          bottomLeft: Radius.circular(9),
                        ),
                      ),
                      child: const Center(
                        child: Text('-', style: TextStyle(fontSize: 18)),
                      ),
                    ),
                  ),


                  Expanded(
                    child: Center(
                      child: Text(
                        '$quantity',
                        style: const TextStyle(fontSize: 15),
                      ),
                    ),
                  ),

                  InkWell(
                    onTap: () {
                      setState(() {
                        quantity++;
                      });
                    },
                    child: Container(
                      width: 40,
                      height: double.infinity,
                      decoration: const BoxDecoration(
                        color: Colors.pink,
                        borderRadius: BorderRadius.only(
                          topRight: Radius.circular(9),
                          bottomRight: Radius.circular(9),
                        ),
                      ),
                      child: const Center(
                        child: Text('+', style: TextStyle(fontSize: 18)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Notes',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: notesController,
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                hintText: 'Add Text',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      CheckoutService.add(
                        CartItem(
                          name: widget.name,
                          price: widget.price,
                          size: selectedSize,
                          quantity: quantity,
                          notes: notesController.text.trim(),
                          menuItemId: widget.menuItemId,
                        ),
                        widget.restaurantId,
                        widget.restaurantName,
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Added $quantity ($selectedSize) to cart!',
                          ),
                        ),
                      );
                      Navigator.pop(context);
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.green),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text(
                      'Add to cart',
                      style: TextStyle(color: Colors.green),
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.maybePop(context);
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.grey),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: Colors.black),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppMenuBar(currentIndex: 0),
    );
  }
}