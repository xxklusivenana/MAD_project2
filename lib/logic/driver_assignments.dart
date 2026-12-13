import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math';

class DriverAssignmentService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Default simulation settings
  static const double defaultDriverSpeedMph = 25.0;
  static const double defaultPreferredRadiusMiles = 25.0;

  // Haversine formula: calculate distance between two GPS points
  static double distanceMiles(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusMiles = 3958.8;

    final dLat = _radians(lat2 - lat1);
    final dLon = _radians(lon2 - lon1);

    final a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_radians(lat1)) *
            cos(_radians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return earthRadiusMiles * c;
  }

  static double _radians(double degrees) {
    return degrees * pi / 180;
  }

  // Run the assignment process for one order
  static Future<Map<String, dynamic>> assignOrder({
    required String orderId,
    double driverSpeedMph = defaultDriverSpeedMph,
    double trafficMultiplier = 1.0,
  }) async {
    if (driverSpeedMph <= 0 || trafficMultiplier < 1) {
      throw Exception('Invalid simulation settings.');
    }

    final orderRef = _db.collection('orders').doc(orderId);
    final orderSnapshot = await orderRef.get();

    if (!orderSnapshot.exists) {
      throw Exception('Order does not exist.');
    }

    final order = orderSnapshot.data()!;

    if (order['status'] != 'accepted' &&
        order['status'] != 'ready') {
      throw Exception(
        'The restaurant must accept the order before assignment.',
      );
    }

    if (order['driverUid'] != null) {
      throw Exception('This order already has a driver.');
    }

    final restaurantId = order['restaurantId'] as String;

    final restaurantSnapshot =
        await _db.collection('restaurants').doc(restaurantId).get();

    if (!restaurantSnapshot.exists) {
      throw Exception('Restaurant does not exist.');
    }

    final restaurant = restaurantSnapshot.data()!;

    final restaurantLocation =
        restaurant['location'] as Map<String, dynamic>?;

    final deliveryLocation =
        order['deliveryLocation'] as Map<String, dynamic>?;

    final deliveryAddress = order['deliveryAddress'] as String?;

    if (restaurantLocation == null || deliveryLocation == null) {
      throw Exception(
        'Restaurant or delivery coordinates are missing.',
      );
    }

    if (deliveryAddress == null || deliveryAddress.trim().isEmpty) {
      throw Exception('Customer delivery address is missing.');
    }

    final restaurantLat =
        (restaurantLocation['latitude'] as num).toDouble();

    final restaurantLon =
        (restaurantLocation['longitude'] as num).toDouble();

    final deliveryLat =
        (deliveryLocation['latitude'] as num).toDouble();

    final deliveryLon =
        (deliveryLocation['longitude'] as num).toDouble();

    // Distance from restaurant to customer
    final restaurantToCustomer = distanceMiles(
      restaurantLat,
      restaurantLon,
      deliveryLat,
      deliveryLon,
    );

    final prepTime = (order['prepTime'] as num?)?.toDouble() ?? 0;

    final promisedEta =
        (order['promisedEtaMinutes'] as num?)?.toDouble() ??
        (restaurant['defaultEtaMinutes'] as num?)?.toDouble() ??
        45;

    // Get available drivers
    final driverSnapshot = await _db
        .collection('driverProfiles')
        .where('isAvailable', isEqualTo: true)
        .get();

    final List<Map<String, dynamic>> candidates = [];

    for (final driverDoc in driverSnapshot.docs) {
      final driver = driverDoc.data();
      final driverUid = driverDoc.id;

      final capacity =
          (driver['capacity'] as num?)?.toInt() ?? 3;

      final currentLoad =
          (driver['currentLoad'] as num?)?.toInt() ?? 0;

      final location =
          driver['location'] as Map<String, dynamic>?;

      if (location == null) continue;

      final driverLat =
          (location['latitude'] as num?)?.toDouble();

      final driverLon =
          (location['longitude'] as num?)?.toDouble();

      if (driverLat == null || driverLon == null) continue;

      // Distance from driver to restaurant
      final driverToRestaurant = distanceMiles(
        driverLat,
        driverLon,
        restaurantLat,
        restaurantLon,
      );

      final radius =
          (driver['preferredRadiusMiles'] as num?)?.toDouble() ??
          defaultPreferredRadiusMiles;

      final availableCapacity = capacity - currentLoad;

      final withinRadius = driverToRestaurant <= radius;
      final hasCapacity = availableCapacity > 0;

      final feasible = withinRadius && hasCapacity;

      // Estimated travel time for both delivery legs
      final travelToRestaurant =
          (driverToRestaurant / driverSpeedMph) *
          60 *
          trafficMultiplier;

      final deliveryTravelTime =
          (restaurantToCustomer / driverSpeedMph) *
          60 *
          trafficMultiplier;

      final estimatedEta =
          travelToRestaurant + prepTime + deliveryTravelTime;

      // Add a penalty for drivers who already have orders
      final loadRatio =
          capacity <= 0 ? 1.0 : currentLoad / capacity;

      final loadPenalty = loadRatio * 15;

      // Lower score is better
      final deliveryScore = estimatedEta + loadPenalty;

      final lateness = max(0.0, estimatedEta - promisedEta);

      candidates.add({
        'driverUid': driverUid,
        'distanceToRestaurantMiles': driverToRestaurant,
        'deliveryDistanceMiles': restaurantToCustomer,
        'totalDistanceMiles':
            driverToRestaurant + restaurantToCustomer,
        'currentLoad': currentLoad,
        'capacity': capacity,
        'availableCapacity': availableCapacity,
        'estimatedEtaMinutes': estimatedEta,
        'promisedEtaMinutes': promisedEta,
        'latenessMinutes': lateness,
        'deliveryScore': deliveryScore,
        'withinRadius': withinRadius,
        'hasCapacity': hasCapacity,
        'feasible': feasible,
        'trafficMultiplier': trafficMultiplier,
        'infeasibleReason': !withinRadius
            ? 'Outside preferred radius'
            : !hasCapacity
                ? 'Driver at full capacity'
                : null,
      });
    }

    // Sort all candidates by distance to restaurant
    candidates.sort(
      (a, b) =>
          (a['distanceToRestaurantMiles'] as double).compareTo(
        b['distanceToRestaurantMiles'] as double,
      ),
    );

    final feasibleCandidates = candidates
        .where((candidate) => candidate['feasible'] == true)
        .toList();

    // Nearest-driver-only baseline
    final nearestDriver = feasibleCandidates.isEmpty
        ? null
        : feasibleCandidates.first;

    // Choose driver with the lowest ETA and workload score
    feasibleCandidates.sort(
      (a, b) =>
          (a['deliveryScore'] as double).compareTo(
        b['deliveryScore'] as double,
      ),
    );

    final selectedDriver = feasibleCandidates.isEmpty
        ? null
        : feasibleCandidates.first;

    final assignmentRef =
        _db.collection('assignments').doc(orderId);

    // Keep the customer's readable address and coordinates separate
    final customerInfo = {
      'customerUid': order['customerUid'],
      'customerName': order['customerName'] ?? 'Customer',
      'customerEmail': order['customerEmail'] ?? '',
      'deliveryAddress': deliveryAddress,
      'deliveryLocation': {
        'longitude': deliveryLon,
        'latitude': deliveryLat,
      },
    };

    final result = <String, dynamic>{
      'orderId': orderId,
      'customer': customerInfo,
      'restaurantId': restaurantId,
      'restaurantName': order['restaurantName'] ?? restaurant['name'],
      'candidates': candidates,
      'candidateCount': candidates.length,
      'feasibleCount': feasibleCandidates.length,
      'nearestDriverBaseline': nearestDriver,
      'selectedDriver': selectedDriver,
      'driverUid': selectedDriver?['driverUid'],
      'assignmentMethod': 'distance_load_eta_score',
      'trafficMultiplier': trafficMultiplier,
      'driverSpeedMph': driverSpeedMph,
      'createdAt': FieldValue.serverTimestamp(),
    };

    // No feasible driver found
    if (selectedDriver == null) {
      result['result'] = 'no_driver_available';
      result['warning'] =
          'No driver available within 25 miles with enough capacity.';

      await assignmentRef.set(result);

      return result;
    }

    result['result'] = 'assigned';
    result['warning'] =
        (selectedDriver['latenessMinutes'] as double) > 0
            ? 'Longer arrival time: estimated delivery is late.'
            : null;

    // Save the assignment, update the order, reserve driver capacity
    await _db.runTransaction((transaction) async {
      final latestOrder = await transaction.get(orderRef);

      if (!latestOrder.exists ||
          latestOrder.data()?['driverUid'] != null ||
          !['accepted', 'ready'].contains(
            latestOrder.data()?['status'],
          )) {
        throw Exception(
          'Order was changed before assignment could finish.',
        );
      }

      final selectedDriverUid =
          selectedDriver['driverUid'] as String;

      final latestDriverRef =
          _db.collection('driverProfiles').doc(selectedDriverUid);
      
      // Reference to this driver's assignment folder
      final driverAssignmentRef =
          _db.collection('assignments').doc(selectedDriverUid);

      // Reference to this specific order under the driver
      final driverOrderRef =
          driverAssignmentRef.collection('orders').doc(orderId);

      final latestDriver = await transaction.get(latestDriverRef);

      if (!latestDriver.exists) {
        throw Exception('Selected driver no longer exists.');
      }

      final latestData = latestDriver.data()!;

      final latestCapacity =
          (latestData['capacity'] as num).toInt();

      final latestLoad =
          (latestData['currentLoad'] as num).toInt();

      if (latestData['isAvailable'] != true ||
          latestLoad >= latestCapacity) {
        throw Exception(
          'Selected driver is no longer available. Run assignment again.',
        );
      }

      final latestLocation =
          latestData['location'] as Map<String, dynamic>?;

      if (latestLocation == null) {
        throw Exception('Selected driver location is missing.');
      }

      final latestDistance = distanceMiles(
        (latestLocation['latitude'] as num).toDouble(),
        (latestLocation['longitude'] as num).toDouble(),
        restaurantLat,
        restaurantLon,
      );

      final latestRadius =
          (latestData['preferredRadiusMiles'] as num?)?.toDouble() ??
          defaultPreferredRadiusMiles;

      if (latestDistance > latestRadius) {
        throw Exception(
          'Selected driver is now outside the preferred radius.',
        );
      }

      // Save the assignment report
      transaction.set(assignmentRef, {
        ...result,
        'orderId': orderId,
        'driverUid': selectedDriverUid,
      });

      // Create or update the driver's assignment folder
      transaction.set(
        driverAssignmentRef,
        {
          'driverUid': selectedDriverUid,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      // Save this order under the selected driver
      transaction.set(driverOrderRef, {
        'orderId': orderId,
        'driverUid': selectedDriverUid,

        // Customer information
        'customerUid': order['customerUid'],
        'customerName': order['customerName'] ?? 'Customer',
        'customerEmail': order['customerEmail'] ?? '',
        'deliveryAddress': deliveryAddress,
        'deliveryLocation': {
          'longitude': deliveryLon,
          'latitude': deliveryLat,
        },

        // Restaurant information
        'restaurantId': restaurantId,
        'restaurantName':
            order['restaurantName'] ?? restaurant['name'],

        // Order information
        'items': order['items'] ?? [],
        'total': order['total'] ?? 0,
        'prepTime': prepTime,
        'promisedEtaMinutes': promisedEta,

        // Assignment information
        'estimatedEtaMinutes':
            selectedDriver['estimatedEtaMinutes'],
        'distanceToRestaurantMiles':
            selectedDriver['distanceToRestaurantMiles'],
        'deliveryDistanceMiles':
            selectedDriver['deliveryDistanceMiles'],
        'currentLoad': latestLoad + 1,
        'capacity': latestCapacity,

        // Status and timestamps
        'status': 'driver_assigned',
        'assignedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Assign the driver to the order
      transaction.update(orderRef, {
        'driverUid': selectedDriverUid,
        'status': 'driver_assigned',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Reserve one capacity slot immediately
      transaction.update(latestDriverRef, {
        'currentLoad': latestLoad + 1,
        'lastAssignedOrderId': orderId,
        'lastUpdated': FieldValue.serverTimestamp(),
      });
    });

    return result;
  }
}