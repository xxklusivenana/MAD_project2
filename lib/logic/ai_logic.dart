import 'dart:convert';
import 'package:flutter/services.dart';

import 'driver_assignments.dart';
import 'driver_location.dart';

class AiLogicService {
  static const String scenarioFile =
      'assets/data/driver_assignments.json';

  static const double defaultSpeedMph = 25.0;
  static const double defaultTrafficMultiplier = 1.0;
  static const double maxRadiusMiles = 25.0;

  // Scoring weights, lower scores = better candidates
  static const double etaWeight = 0.45;
  static const double distanceWeight = 0.35;
  static const double loadWeight = 0.20;

  // load json scenarios
  static Future<Map<String, dynamic>> loadScenarioFile() async {
    final jsonString = await rootBundle.loadString(scenarioFile);

    final decoded = jsonDecode(jsonString);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid driver assignment scenario file.');
    }

    return decoded;
  }

  static Future<List<Map<String, dynamic>>> loadScenarios() async {
    final data = await loadScenarioFile();

    final scenarios = data['scenarios'];

    if (scenarios is! List) {
      throw Exception('No scenarios were found in the JSON file.');
    }

    return scenarios
        .map((scenario) => Map<String, dynamic>.from(scenario))
        .toList();
  }

  // Current driver location
  static Future<Map<String, double>> getCurrentDriverLocation() async {
    return DriverLocationService.getCurrentLocation();
  }

  // Distance calculations, Haversine method
  static double calculateDistance(
    Map<String, dynamic> start,
    Map<String, dynamic> end,
  ) {
    final startLat = (start['latitude'] as num).toDouble();
    final startLon = (start['longitude'] as num).toDouble();

    final endLat = (end['latitude'] as num).toDouble();
    final endLon = (end['longitude'] as num).toDouble();

    return DriverAssignmentService.distanceMiles(
      startLat,
      startLon,
      endLat,
      endLon,
    );
  }

  // scenario evaluation
  static Map<String, dynamic> evaluateScenario(
    Map<String, dynamic> scenario, {
    double? defaultSpeed,
    double? defaultTraffic,
    double? maxRadius,
  }) {
    final speed = defaultSpeed ?? defaultSpeedMph;
    final traffic = defaultTraffic ??
        (scenario['trafficMultiplier'] as num?)?.toDouble() ??
        defaultTrafficMultiplier;

    final radius = maxRadius ?? maxRadiusMiles;

    final prepMinutes =
        (scenario['prepMinutes'] as num?)?.toDouble() ?? 0;

    final promisedEta =
        (scenario['promisedEtaMinutes'] as num?)?.toDouble() ?? 45;

    final restaurant =
        Map<String, dynamic>.from(scenario['restaurant']);

    final delivery =
        Map<String, dynamic>.from(scenario['delivery']);

    if (speed <= 0 ||
        traffic < 1 ||
        radius <= 0 ||
        prepMinutes < 0 ||
        promisedEta <= 0) {
      return {
        'scenarioName': scenario['name'],
        'success': false,
        'warning': 'Invalid scenario input.',
        'candidates': [],
        'selectedDriver': null,
        'nearestDriverBaseline': null,
      };
    }

    // Restaurant-to-customer distance, shared by all drivers
    final restaurantToCustomer = calculateDistance(
      restaurant,
      delivery,
    );

    final drivers = scenario['drivers'] as List;

    final candidates = <Map<String, dynamic>>[];

    // driver evaluation
    for (final item in drivers) {
      final driver = Map<String, dynamic>.from(item);

      final driverUid = driver['driverUid'] as String;

      final location = driver['location'];

      final capacity =
          (driver['capacity'] as num?)?.toInt() ?? 0;

      final currentLoad =
          (driver['currentLoad'] as num?)?.toInt() ?? 0;

      final available = driver['isAvailable'] == true;

      final driverSpeed =
          (driver['speedMph'] as num?)?.toDouble() ?? speed;

      final driverTraffic =
          (driver['trafficMultiplier'] as num?)?.toDouble() ??
              traffic;

      double? driverToRestaurant;

      String? infeasibleReason;

      if (location is! Map) {
        infeasibleReason = 'Driver location missing.';
      } else {
        try {
          driverToRestaurant = calculateDistance(
            Map<String, dynamic>.from(location),
            restaurant,
          );
        } catch (_) {
          infeasibleReason = 'Invalid driver coordinates.';
        }
      }

      final hasCapacity =
          capacity > 0 &&
          currentLoad >= 0 &&
          currentLoad < capacity;

      final withinRadius =
          driverToRestaurant != null &&
          driverToRestaurant <= radius;

      // feasible driver ?
      final feasible = available &&
          hasCapacity &&
          withinRadius &&
          driverSpeed > 0 &&
          driverTraffic >= 1 &&
          driverTraffic.isFinite;

      if (!available) {
        infeasibleReason = 'Driver unavailable.';
      } else if (!hasCapacity) {
        infeasibleReason = 'Driver at full capacity.';
      } else if (!withinRadius) {
        infeasibleReason = 'Outside preferred radius.';
      } else if (driverSpeed <= 0) {
        infeasibleReason = 'Invalid driver speed.';
      } else if (driverTraffic < 1 || !driverTraffic.isFinite) {
        infeasibleReason = 'Invalid traffic multiplier.';
      }

      double? travelToRestaurant;
      double? travelToCustomer;
      double? estimatedEta;
      double? totalDistance;

      if (driverToRestaurant != null) {
        totalDistance =
            driverToRestaurant + restaurantToCustomer;
      }

      // Calculate ETA when inputs are valid
      if (feasible) {
        travelToRestaurant =
            (driverToRestaurant! / driverSpeed) *
                60 *
                driverTraffic;

        travelToCustomer =
            (restaurantToCustomer / driverSpeed) *
                60 *
                driverTraffic;

        estimatedEta =
            travelToRestaurant +
            prepMinutes +
            travelToCustomer;
      }

      final lateness = estimatedEta == null
          ? null
          : (estimatedEta - promisedEta).clamp(0.0, double.infinity);

      final loadRatio = capacity <= 0
          ? 1.0
          : currentLoad / capacity;

      candidates.add({
        'driverUid': driverUid,
        'driverLocation': location,

        'available': available,
        'capacity': capacity,
        'currentLoad': currentLoad,
        'availableCapacity': capacity - currentLoad,

        'distanceToRestaurantMiles': driverToRestaurant,
        'deliveryDistanceMiles': restaurantToCustomer,
        'totalDistanceMiles': totalDistance,

        'travelToRestaurantMinutes': travelToRestaurant,
        'travelToCustomerMinutes': travelToCustomer,

        'preparationMinutes': prepMinutes,
        'trafficMultiplier': driverTraffic,
        'speedMph': driverSpeed,

        'estimatedEtaMinutes': estimatedEta,
        'promisedEtaMinutes': promisedEta,
        'latenessMinutes': lateness,

        'loadRatio': loadRatio,

        'withinRadius': withinRadius,
        'hasCapacity': hasCapacity,
        'feasible': feasible,

        'infeasibleReason': feasible ? null : infeasibleReason,
      });
    }

    final feasibleCandidates = candidates
        .where((candidate) => candidate['feasible'] == true)
        .toList();

    if (feasibleCandidates.isEmpty) {
      return {
        'scenarioName': scenario['name'],
        'success': false,
        'candidateCount': candidates.length,
        'feasibleCount': 0,
        'candidates': candidates,
        'selectedDriver': null,
        'nearestDriverBaseline': null,
        'metrics': {
          'latenessMinutes': null,
          'totalDriverDistanceMiles': null,
          'withinPromisedEta': 0,
        },
        'warning': 'No driver available',
        'failureReason': 'No feasible driver was found.',
      };
    }

    // baseline, closest feasible driver
    final baselineCandidates = [...feasibleCandidates];

    baselineCandidates.sort((a, b) {
      final distanceA =
          a['distanceToRestaurantMiles'] as double;

      final distanceB =
          b['distanceToRestaurantMiles'] as double;

      final comparison = distanceA.compareTo(distanceB);

      if (comparison != 0) return comparison;

      return (a['driverUid'] as String)
          .compareTo(b['driverUid'] as String);
    });

    final nearestDriver = baselineCandidates.first;

    // AI scoring
    final maxEta = feasibleCandidates
        .map((candidate) =>
            candidate['estimatedEtaMinutes'] as double)
        .reduce((a, b) => a > b ? a : b);

    final maxDistance = feasibleCandidates
        .map((candidate) =>
            candidate['distanceToRestaurantMiles'] as double)
        .reduce((a, b) => a > b ? a : b);

    for (final candidate in feasibleCandidates) {
      final eta =
          candidate['estimatedEtaMinutes'] as double;

      final distance =
          candidate['distanceToRestaurantMiles'] as double;

      final loadRatio =
          candidate['loadRatio'] as double;

      final normalizedEta =
          maxEta == 0 ? 0.0 : eta / maxEta;

      final normalizedDistance =
          maxDistance == 0 ? 0.0 : distance / maxDistance;

      final score =
          (etaWeight * normalizedEta) +
          (distanceWeight * normalizedDistance) +
          (loadWeight * loadRatio);

      candidate['deliveryScore'] = score;
    }

    // Sort by score, then driver ID
    feasibleCandidates.sort((a, b) {
      final scoreA = a['deliveryScore'] as double;
      final scoreB = b['deliveryScore'] as double;

      final comparison = scoreA.compareTo(scoreB);

      if (comparison != 0) return comparison;

      return (a['driverUid'] as String)
          .compareTo(b['driverUid'] as String);
    });

    final selectedDriver = feasibleCandidates.first;

    final selectedEta =
        selectedDriver['estimatedEtaMinutes'] as double;

    final selectedLateness =
        selectedDriver['latenessMinutes'] as double;

    final selectedDistance =
        selectedDriver['totalDistanceMiles'] as double;

    final withinPromisedEta =
        selectedEta <= promisedEta ? 1 : 0;

    // Fallback warnings
    String? warning;

    if (selectedLateness > 0) {
      warning = 'Longer Arrival Time';
    }

    return {
      'scenarioName': scenario['name'],
      'success': true,

      'candidateCount': candidates.length,
      'feasibleCount': feasibleCandidates.length,

      'candidates': candidates,

      'rankedCandidates': feasibleCandidates,

      'selectedDriver': selectedDriver,

      'nearestDriverBaseline': nearestDriver,

      'selectionChanged': selectedDriver['driverUid'] !=
          nearestDriver['driverUid'],

      'metrics': {
        'latenessMinutes': selectedLateness,
        'totalDriverDistanceMiles': selectedDistance,
        'withinPromisedEta': withinPromisedEta,
      },

      'warning': warning,
      'failureReason': null,
    };
  }

  // Evaluate scenarios
  static Future<Map<String, dynamic>> evaluateAllScenarios() async {
    final fileData = await loadScenarioFile();

    final scenarios = await loadScenarios();

    final defaultSpeed =
        (fileData['defaultSpeedMph'] as num?)?.toDouble() ??
            defaultSpeedMph;

    final defaultTraffic =
        (fileData['defaultTrafficMultiplier'] as num?)
                ?.toDouble() ??
            defaultTrafficMultiplier;

    final radius =
        (fileData['maxRadiusMiles'] as num?)?.toDouble() ??
            maxRadiusMiles;

    final results = <Map<String, dynamic>>[];

    double totalLateness = 0;
    double totalDriverDistance = 0;

    int successfulOrders = 0;
    int ordersWithinPromisedEta = 0;
    int failedOrders = 0;

    for (final scenario in scenarios) {
      final result = evaluateScenario(
        scenario,
        defaultSpeed: defaultSpeed,
        defaultTraffic: defaultTraffic,
        maxRadius: radius,
      );

      results.add(result);

      if (result['success'] == true) {
        successfulOrders++;

        final metrics =
            result['metrics'] as Map<String, dynamic>;

        totalLateness +=
            (metrics['latenessMinutes'] as num).toDouble();

        totalDriverDistance +=
            (metrics['totalDriverDistanceMiles'] as num)
                .toDouble();

        if (metrics['withinPromisedEta'] == 1) {
          ordersWithinPromisedEta++;
        }
      } else {
        failedOrders++;
      }
    }

    return {
      'results': results,

      'summary': {
        'totalScenarios': scenarios.length,
        'successfulOrders': successfulOrders,
        'failedOrders': failedOrders,

        'ordersWithinPromisedEta': ordersWithinPromisedEta,

        'totalLatenessMinutes': totalLateness,

        'totalDriverDistanceMiles': totalDriverDistance,

        'averageLatenessMinutes': successfulOrders == 0
            ? 0
            : totalLateness / successfulOrders,

        'averageDriverDistanceMiles': successfulOrders == 0
            ? 0
            : totalDriverDistance / successfulOrders,
      },
    };
  }
}