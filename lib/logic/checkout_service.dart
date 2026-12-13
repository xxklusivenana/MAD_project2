import 'package:cloud_firestore/cloud_firestore.dart';

import 'order_status.dart';

class CartItem {
  final String menuItemId;
  final String name;
  double price;
  final String size;
  final int quantity;
  final String notes;

  CartItem({
    required this.menuItemId,
    required this.name,
    required this.price,
    required this.size,
    required this.quantity,
    required this.notes,
  });

  double get total => price * quantity;
}

class CheckoutService {
  static final List<CartItem> items = [];
  static String restaurantId = '';
  static String restaurantName = '';

  static double get total {
    double sum = 0;

    for (final item in items) {
      sum += item.total;
    }

    return sum;
  }

  // Add an item to the cart
  static void add(
    CartItem item,
    String newRestaurantId,
    String newRestaurantName,
  ) {
    if (restaurantId != newRestaurantId) {
      items.clear();
    }

    restaurantId = newRestaurantId;
    restaurantName = newRestaurantName;

    items.add(item);
  }

  // Remove an item from the cart
  static void remove(int index) {
    items.removeAt(index);

    if (items.isEmpty) {
      restaurantId = '';
      restaurantName = '';
    }
  }

  // Empty the cart
  static void clear() {
    items.clear();
    restaurantId = '';
    restaurantName = '';
  }

  // Check whether the restaurant and menu items are still valid
  static Future<String?> updateCart() async {
    final firestore = FirebaseFirestore.instance;

    final restaurantRef =
        firestore.collection('restaurants').doc(restaurantId);

    final restaurantDoc = await restaurantRef.get();

    if (!restaurantDoc.exists) {
      return 'This restaurant does not exist.';
    }

    if (restaurantDoc.data()?['isOpen'] == false) {
      return 'This restaurant is closed.';
    }

    for (final item in items) {
      final itemDoc = await restaurantRef
          .collection('menuItems')
          .doc(item.menuItemId)
          .get();

      if (!itemDoc.exists) {
        return item.name + ' is no longer available.';
      }

      final data = itemDoc.data() ?? {};

      if (data['isAvailable'] == false) {
        return item.name + ' is sold out.';
      }
    }

    return null;
  }

  // Place the customer's order
  static Future<String> placeOrder(String deliveryAddress) async {
    if (items.isEmpty) {
      throw Exception('Your cart is empty.');
    }

    if (deliveryAddress.trim().isEmpty) {
      throw Exception('Please enter a delivery address.');
    }

    // Check that the restaurant and menu items are still valid
    final cartError = await updateCart();

    if (cartError != null) {
      throw Exception(cartError);
    }

    // Get restaurant information
    final restaurantDoc = await FirebaseFirestore.instance
        .collection('restaurants')
        .doc(restaurantId)
        .get();

    if (!restaurantDoc.exists) {
      throw Exception('Restaurant does not exist.');
    }

    final restaurant = restaurantDoc.data()!;

    // Prepare the cart items for the order
    final orderItems = items.map((item) {
      return {
        'menuItemId': item.menuItemId,
        'name': item.name,
        'price': item.price,
        'size': item.size,
        'quantity': item.quantity,
        'notes': item.notes,
      };
    }).toList();

    // Get the restaurant's preparation and delivery estimates
    final prepTime =
        (restaurant['defaultPrepMinutes'] as num?)?.toInt() ?? 15;

    final restaurantEta =
        (restaurant['defaultEtaMinutes'] as num?)?.toInt() ?? 30;

    // Create the order through OrderService, convert address into coordinates
    final orderId = await OrderService.createOrder(
      restaurantId: restaurantId,
      restaurantName: restaurantName,
      items: orderItems,
      total: total,
      deliveryAddress: deliveryAddress.trim(),
      prepTime: prepTime,
      promisedEtaMinutes: prepTime + restaurantEta,
    );

    // Clear the cart only after the order is successfully created
    clear();

    return orderId;
  }
}