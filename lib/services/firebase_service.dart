import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart'; // NEW: For Realtime Database
import '../models/air_quality_data.dart';
import 'package:flutter/foundation.dart'; // For debugPrint
import 'dart:convert'; // For jsonEncode/jsonDecode
import 'dart:async'; // Required for Stream

class FirebaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseDatabase _realtimeDb = FirebaseDatabase.instance; // NEW: Realtime Database instance

  // --- Firebase Authentication Methods ---
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<UserCredential> signInWithEmail(String email, String password) async {
    debugPrint('FirebaseService: Attempting sign in for email: $email');
    try {
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      debugPrint('FirebaseService: Sign in successful for user: ${userCredential.user?.uid}');
      return userCredential;
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseService: Sign in failed: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('FirebaseService: An unexpected error occurred during sign in: $e');
      rethrow;
    }
  }

  Future<UserCredential> signUpWithEmail(String email, String password) async {
    debugPrint('FirebaseService: Attempting sign up for email: $email');
    try {
      UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      debugPrint('FirebaseService: Sign up successful for user: ${userCredential.user?.uid}');
      // Optional: Send email verification right after signup
      // await userCredential.user?.sendEmailVerification();
      return userCredential;
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseService: Sign up failed: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('FirebaseService: An unexpected error occurred during sign up: $e');
      rethrow;
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    debugPrint('FirebaseService: Attempting to send password reset email to: $email');
    try {
      await _auth.sendPasswordResetEmail(email: email);
      debugPrint('FirebaseService: Password reset email sent successfully.');
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseService: Sending password reset email failed: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('FirebaseService: An unexpected error occurred sending reset email: $e');
      rethrow;
    }
  }

  Future<void> signOut() async {
    debugPrint('FirebaseService: Attempting sign out.');
    try {
      await _auth.signOut();
      debugPrint('FirebaseService: Sign out successful.');
    } catch (e) {
      debugPrint('FirebaseService: Error signing out: $e');
      rethrow;
    }
  }

  // --- Firebase Realtime Database Methods (NEW for processed sensor data) ---

  /// Provides a stream of the latest processed air quality data for a specific device from RTDB.
  Stream<AirQualityData?> getLatestProcessedAirQualityDataStream(String deviceId) {
    debugPrint('FirebaseService: Subscribing to RTDB latest status for device: $deviceId');
    return _realtimeDb.ref('devices/$deviceId/latestStatus').onValue.map((event) {
      if (event.snapshot.exists && event.snapshot.value != null) {
        final Map<dynamic, dynamic> data = event.snapshot.value as Map<dynamic, dynamic>;
        final Map<String, dynamic> stringData = data.map((key, value) => MapEntry(key.toString(), value));
        debugPrint('FirebaseService: Received RTDB latest status: ${jsonEncode(stringData)}');
        return AirQualityData.fromJson(stringData);
      }
      debugPrint('FirebaseService: No RTDB latest status data for device: $deviceId');
      return null;
    });
    // .onError() is handled by the StreamSubscription.listen() method.
  }

  /// Fetches historical processed air quality data for a specific device and time range from RTDB.
  Future<List<AirQualityData>> getHistoricalProcessedAirQualityData(
    String deviceId, DateTime startDate, DateTime endDate
  ) async {
    debugPrint('FirebaseService: Fetching RTDB historical data for device: $deviceId from ${startDate.toIso8601String()} to ${endDate.toIso8601String()}');
    try {
      final startMillis = startDate.millisecondsSinceEpoch;
      final endMillis = endDate.millisecondsSinceEpoch;

      final snapshot = await _realtimeDb.ref('devices/$deviceId/processedSensorData')
          .orderByChild('timestamp') // Order by the original sensor timestamp
          .startAt(startMillis)
          .endAt(endMillis)
          .get();

      List<AirQualityData> history = [];
      if (snapshot.exists && snapshot.value != null) {
        Map<dynamic, dynamic> values = snapshot.value as Map<dynamic, dynamic>;
        values.forEach((key, value) {
          final Map<String, dynamic> data = (value as Map<dynamic, dynamic>).map((k, v) => MapEntry(k.toString(), v));
          // Add the unique pushId (key) as the 'id' for AirQualityData
          history.add(AirQualityData.fromJson({'id': key.toString(), ...data}));
        });
      }
      // Ensure history is sorted by timestamp if not guaranteed by orderByChild
      history.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      debugPrint('FirebaseService: Fetched ${history.length} RTDB history records for device: $deviceId');
      return history;
    } catch (e) {
      debugPrint('FirebaseService: Error fetching RTDB history data: $e');
      rethrow; // Re-throw to be caught by provider
    }
  }

  /// Deletes air quality data older than specified days from RTDB for all associated devices.
  Future<void> deleteOldData(int olderThanDays) async {
     debugPrint('FirebaseService: Deleting old RTDB data START. Older than $olderThanDays days.');
    try {
      final cutoffDate = DateTime.now().subtract(Duration(days: olderThanDays));
      final cutoffMillis = cutoffDate.millisecondsSinceEpoch;

      // Fetch all device IDs that the current user has access to from Firestore
      // Only delete data for devices linked to the current user to prevent accidental mass deletion
      final userId = _auth.currentUser?.uid;
      if (userId == null) {
        debugPrint('FirebaseService: Cannot delete old data, no authenticated user.');
        return;
      }
      final userDevicesSnapshot = await _firestore.collection('users').doc(userId).collection('devices').get();
      
      if (userDevicesSnapshot.docs.isEmpty) {
        debugPrint('FirebaseService: No devices linked to current user, skipping old data deletion.');
        return;
      }

      for (var deviceDoc in userDevicesSnapshot.docs) {
        String deviceId = deviceDoc.id; // Get deviceId from the user's linked devices
        
        final deviceHistoryRef = _realtimeDb.ref('devices/$deviceId/processedSensorData');
        final oldDataSnapshot = await deviceHistoryRef
            .orderByChild('timestamp')
            .endAt(cutoffMillis)
            .get();

        if (oldDataSnapshot.exists && oldDataSnapshot.value != null) {
          Map<dynamic, dynamic> oldValues = oldDataSnapshot.value as Map<dynamic, dynamic>;
          debugPrint('FirebaseService: Found ${oldValues.length} old RTDB records for device $deviceId.');
          
          Map<String, dynamic> updates = {};
          oldValues.forEach((key, value) {
            updates['$key'] = null; // Setting to null deletes the path
          });
          await deviceHistoryRef.update(updates);
          debugPrint('FirebaseService: Deleted old RTDB data for device $deviceId.');
        } else {
          debugPrint('FirebaseService: No old RTDB data found for device $deviceId.');
        }
      }

    } catch (e) {
      debugPrint('FirebaseService: Error deleting old RTDB data: $e');
      throw Exception('Failed to delete old RTDB data: ${e.toString()}');
    }
     debugPrint('FirebaseService: Deleting old RTDB data END.');
  }

  // --- Firebase Firestore Methods (User-Device Association & Original Data Storage) ---

  /// Saves an association between a user and a provisioned device in Firestore.
  Future<void> saveUserDeviceAssociation(String userId, String deviceId, String deviceName, String macAddress) async {
    debugPrint('FirebaseService: Saving user-device association: $userId -> $deviceId');
    try {
      await _firestore.collection('users').doc(userId).collection('devices').doc(deviceId).set({
        'name': deviceName,
        'macAddress': macAddress,
        'addedAt': FieldValue.serverTimestamp(), // Firestore specific timestamp
      });
      debugPrint('FirebaseService: User-device association saved successfully.');
    } catch (e) {
      debugPrint('FirebaseService: Error saving user-device association: $e');
      rethrow;
    }
  }

  /// Provides a stream of devices associated with a specific user from Firestore.
  Stream<List<Map<String, dynamic>>> getUserDevices(String userId) {
    debugPrint('FirebaseService: Subscribing to user devices for UID: $userId');
    return _firestore.collection('users').doc(userId).collection('devices')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
        // .onError() is handled by the StreamSubscription.listen() method.
  }

  // --- Your Original Firestore Methods (retained for backward compatibility if needed) ---
  // Note: These are distinct from the RTDB methods for processed data.
  // Decide if your app needs to write/read raw sensor data directly to Firestore anymore,
  // or if all sensor data flow should be MCU -> RTDB -> Cloud Function -> Processed RTDB.

  Future<void> saveAirQualityData(AirQualityData data) async {
    debugPrint('FirebaseService: saveAirQualityData (Firestore) START');
    try {
      // If data.id is null, Firestore will auto-generate it.
      await _firestore.collection('air_quality_data').add(data.toJson()); // Using .add() for auto-ID
      debugPrint('FirebaseService: saveAirQualityData (Firestore) - Firestore add operation completed.');
    } catch (e) {
      debugPrint('FirebaseService: saveAirQualityData (Firestore) - CAUGHT ERROR!');
      debugPrint('Error saving air quality data to Firestore: ${e.toString()}');
      throw Exception('Failed to save data to Firestore');
    }
     debugPrint('FirebaseService: saveAirQualityData (Firestore) END');
  }

  Future<AirQualityData?> getLatestAirQualityData() async {
    debugPrint('FirebaseService: getLatestAirQualityData (Firestore) START');
    try {
      final snapshot = await _firestore
          .collection('air_quality_data')
          .orderBy('timestamp', descending: true)
          .limit(1)
          .get();
      debugPrint('FirebaseService: getLatestAirQualityData (Firestore) - Firestore get operation completed.');

      if (snapshot.docs.isNotEmpty) {
        return AirQualityData.fromJson(snapshot.docs.first.data());
      }
      debugPrint('FirebaseService: getLatestAirQualityData (Firestore) - No documents found.');
      return null;
    } catch (e) {
      debugPrint('FirebaseService: getLatestAirQualityData (Firestore) - CAUGHT ERROR!');
      debugPrint('Error getting latest air quality data from Firestore: ${e.toString()}');
      return null;
    }
  }

  Future<List<AirQualityData>> getAirQualityHistory(
    DateTime startDate,
    DateTime endDate
  ) async {
    debugPrint('FirebaseService: getAirQualityHistory (Firestore) START');
    try {
      final snapshot = await _firestore
          .collection('air_quality_data')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(endDate))
          .orderBy('timestamp', descending: true)
          .get();
      debugPrint('FirebaseService: getAirQualityHistory (Firestore) - Firestore query EXECUTED.');

      return snapshot.docs
          .map((doc) => AirQualityData.fromJson(doc.data()))
          .toList();
    } on FirebaseException catch (e) {
      debugPrint('FirebaseService: getAirQualityHistory (Firestore) - CAUGHT FIREBASE ERROR! Code: ${e.code}, Message: ${e.message}');
      if (e.code == 'failed-precondition') {
          debugPrint('Firestore Index Missing! Check Firebase console for suggested index.');
      }
      return [];
    } catch (e) {
      debugPrint('FirebaseService: getAirQualityHistory (Firestore) - CAUGHT GENERIC ERROR! $e');
      return [];
    }
  }
}