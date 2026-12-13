import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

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

  static void add(CartItem item, String newRestaurantId, String newRestaurantName) {
    if (restaurantId != newRestaurantId) {
      items.clear();
    }
    restaurantId = newRestaurantId;
    restaurantName = newRestaurantName;
    items.add(item);
  }

  static void remove(int index) {
    items.removeAt(index);
    if (items.isEmpty) {
      restaurantId = '';
      restaurantName = '';
    }
  }

  static void clear() {
    items.clear();
    restaurantId = '';
    restaurantName = '';
  }

    static Future<String?> updateCart() async {
    final firestore = FirebaseFirestore.instance;
    final restaurantRef = firestore.collection('restaurants').doc(restaurantId);

    final restaurantDoc = await restaurantRef.get();
    if (!restaurantDoc.exists) {
      return 'This restaurant does not exist.';
    }
    if (restaurantDoc.data()?['isOpen'] == false) {
      return 'This restaurant is closed.';
    }

    for (final item in items) {
      final itemDoc =
          await restaurantRef.collection('menuItems').doc(item.menuItemId).get();
      final data = itemDoc.data() ?? {};
      if (data['isAvailable'] == false) {
        return item.name + ' is sold out.';
      }
    }

    return null;
  }

  static Future<void> placeOrder(String deliveryAddress) async {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    final List<Map<String, dynamic>> orderItems = [];

    for (final item in items) {
      orderItems.add({
        'name': item.name,
        'price': item.price,
        'size': item.size,
        'quantity': item.quantity,
        'notes': item.notes,
      });
    }
  
    await FirebaseFirestore.instance.collection('orders').add({
      'customerUid': uid,
      'restaurantId': restaurantId,
      'restaurantName': restaurantName,
      'items': orderItems,
      'total': total,
      'deliveryAddress': deliveryAddress,
      'status': 'placed',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    clear();
  }
}