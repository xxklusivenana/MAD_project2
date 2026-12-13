import 'package:cloud_firestore/cloud_firestore.dart';

class DeliveryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<DocumentSnapshot<Map<String, dynamic>>> userStream(String uid) {
    return _firestore.collection('users').doc(uid).snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> driverProfileStream(
    String uid,
  ) {
    return _firestore.collection('driverProfiles').doc(uid).snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> driverAssignmentsStream(
    String uid,
  ) {
    return _firestore
        .collection('assignments')
        .where('driverUid', isEqualTo: uid)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> restaurantOrdersStream(
    String restaurantId,
  ) {
    return _firestore
        .collection('orders')
        .where('restaurantId', isEqualTo: restaurantId)
        .snapshots();
  }


  Future<void> setAvailability(String uid, bool isAvailable) async {
    await _firestore.collection('driverProfiles').doc(uid).update({
      'isAvailable': isAvailable,
      'lastUpdated': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateAssignmentStatus(
    String assignmentId,
    String status,
  ) async {
    await _firestore.collection('assignments').doc(assignmentId).update({
      'status': status,
    });
  }

  Future<void> updateOrderStatus(String orderId, String status) async {
    await _firestore.collection('orders').doc(orderId).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}


String friendlyError(FirebaseException e) {
  switch (e.code) {
    case 'permission-denied':
      return 'You do not have permission.';
    case 'unavailable':
      return 'No connection. Try again.';
    case 'not-found':
      return 'That item no longer exists.';
    default:
      return 'Please try again.';
  }
}
