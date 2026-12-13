import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:math';

class OrderService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final Geocoding _geocoding = Geocoding();

  static String? get uid => _auth.currentUser?.uid;

  // Create a new order, delivery address converted into coordinates before saving
  static Future<String> createOrder({
    required String restaurantId,
    required String restaurantName,
    required List<Map<String, dynamic>> items,
    required double total,
    required String deliveryAddress,
    required int prepTime,
    required int promisedEtaMinutes,
  }) async {
    final customerUid = uid;

    if (customerUid == null) {
      throw Exception('You must sign in before placing an order.');
    }

    if (deliveryAddress.trim().isEmpty) {
      throw Exception('Please enter a delivery address.');
    }

    // Convert the address into longitude and latitude
    final deliveryCoordinates = await getCoordinates(deliveryAddress);

    // Get the customer's profile information
    final customerDoc =
        await _db.collection('users').doc(customerUid).get();

    if (!customerDoc.exists) {
      throw Exception('Customer profile not found.');
    }

    final customer = customerDoc.data()!;

    // Create the order document
    final orderRef = _db.collection('orders').doc();

    await orderRef.set({
      'customerUid': customerUid,
      'customerName': customer['displayName'] ?? 'Customer',
      'customerEmail': customer['email'] ?? '',
      'restaurantId': restaurantId,
      'restaurantName': restaurantName,
      'items': items,
      'total': total,

      // Keep the original address as a readable string
      'deliveryAddress': deliveryAddress.trim(),

      // Save the converted coordinates in a map
      'deliveryLocation': {
        'longitude': deliveryCoordinates['longitude']!,
        'latitude': deliveryCoordinates['latitude']!,
      },

      'prepTime': prepTime,
      'promisedEtaMinutes': promisedEtaMinutes,
      'driverUid': null,
      'status': 'placed',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return orderRef.id;
  }

  // Convert a street address into latitude and longitude
  static Future<Map<String, double>> getCoordinates(
    String deliveryAddress,
  ) async {
    if (deliveryAddress.trim().isEmpty) {
      throw Exception('Please enter a delivery address.');
    }

    try {
      // Search for the address using the Geocoding package
      final locations =
          await _geocoding.locationFromAddress(deliveryAddress.trim());

      if (locations.isEmpty) {
        throw Exception('Address not found.');
      }

      // Use the first matching location
      final location = locations.first;

      return {
        'longitude': location.longitude,
        'latitude': location.latitude,
      };
    } on Exception {
      rethrow;
    } catch (e) {
      throw Exception(
        'Could not find the delivery address. '
        'Please check the address and try again. Error: $e',
      );
    }
  }

  // Listen to one order in real time
  static Stream<DocumentSnapshot<Map<String, dynamic>>> watchOrder(
    String orderId,
  ) {
    return _db.collection('orders').doc(orderId).snapshots();
  }

  // Restaurant owner updates restaurant-side order statuses
  static Future<void> updateRestaurantStatus({
    required String orderId,
    required String newStatus,
  }) async {
    const allowedStatuses = [
      'accepted',
      'preparing',
      'ready',
    ];

    if (!allowedStatuses.contains(newStatus)) {
      throw Exception('Invalid restaurant order status.');
    }

    await _db.collection('orders').doc(orderId).update({
      'status': newStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Assigned driver updates delivery-side order statuses
  static Future<void> updateDriverStatus({
    required String orderId,
    required String newStatus,
  }) async {
    const allowedStatuses = [
      'picked_up',
      'on_the_way',
    ];

    if (!allowedStatuses.contains(newStatus)) {
      throw Exception('Invalid driver order status.');
    }

    await _db.collection('orders').doc(orderId).update({
      'status': newStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Customer can cancel an order that hasn't been accepted yet.
  static Future<void> cancelOrder(String orderId) async {
    final orderRef = _db.collection('orders').doc(orderId);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(orderRef);

      if (!snapshot.exists) {
        throw Exception('Order not found.');
      }

      final order = snapshot.data()!;

      if (order['customerUid'] != uid) {
        throw Exception('You cannot cancel this order.');
      }

      if (order['status'] != 'placed') {
        throw Exception('This order can no longer be cancelled.');
      }

      transaction.update(orderRef, {
        'status': 'cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // Update the driver's current GPS coordinates
  static Future<void> updateDriverLocation({
    required double latitude,
    required double longitude,
  }) async {
    final driverUid = uid;

    if (driverUid == null) {
      throw Exception('Driver is not signed in.');
    }

    if (latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw Exception('Invalid GPS coordinates.');
    }

    await _db.collection('driverProfiles').doc(driverUid).update({
      'location': {
        'latitude': latitude,
        'longitude': longitude,
      },
      'lastUpdated': FieldValue.serverTimestamp(),
    });
  }

  // Customer order history
  static Stream<QuerySnapshot<Map<String, dynamic>>>
      watchCustomerHistory() {
    return _db
        .collection('orders')
        .where('customerUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // Driver order history
  static Stream<QuerySnapshot<Map<String, dynamic>>>
      watchDriverHistory() {
    return _db
        .collection('orders')
        .where('driverUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // Restaurant order history
  static Stream<QuerySnapshot<Map<String, dynamic>>>
      watchRestaurantHistory(String restaurantId) {
    return _db
        .collection('orders')
        .where('restaurantId', isEqualTo: restaurantId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // Driver accepts assigned order
  static Future<void> acceptAssignedOrder(String orderId) async {
    final driverUid = uid;

    if (driverUid == null) {
      throw Exception('Driver is not signed in.');
    }

    final orderRef = _db.collection('orders').doc(orderId);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(orderRef);

      if (!snapshot.exists) {
        throw Exception('Order not found.');
      }

      final order = snapshot.data()!;

      if (order['driverUid'] != driverUid ||
          order['status'] != 'driver_assigned') {
        throw Exception('This order is not assigned to you.');
      }

      transaction.update(orderRef, {
        'status': 'driver_accepted',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // Mark an order as delivered, release one capacity slot
  static Future<void> completeDelivery(String orderId) async {
    final driverUid = uid;

    if (driverUid == null) {
      throw Exception('Driver is not signed in.');
    }

    final orderRef = _db.collection('orders').doc(orderId);
    final driverRef =
        _db.collection('driverProfiles').doc(driverUid);

    await _db.runTransaction((transaction) async {
      final orderSnapshot = await transaction.get(orderRef);
      final driverSnapshot = await transaction.get(driverRef);

      if (!orderSnapshot.exists || !driverSnapshot.exists) {
        throw Exception('Order or driver profile not found.');
      }

      final order = orderSnapshot.data()!;
      final driver = driverSnapshot.data()!;

      if (order['driverUid'] != driverUid ||
          order['status'] != 'on_the_way') {
        throw Exception('This order cannot be completed.');
      }

      final currentLoad =
          (driver['currentLoad'] as num?)?.toInt() ?? 0;

      transaction.update(driverRef, {
        'currentLoad': max(0, currentLoad - 1),
        'lastCompletedOrderId': orderId,
        'lastUpdated': FieldValue.serverTimestamp(),
      });

      transaction.update(orderRef, {
        'status': 'delivered',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}