import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart'; // For Realtime Database
import '../models/air_quality_data.dart';
import 'package:flutter/foundation.dart'; // For debugPrint
import 'dart:convert'; // For jsonEncode/jsonDecode
import 'dart:async'; // Required for Stream

class FirebaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseDatabase _realtimeDb = FirebaseDatabase.instance;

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

  // --- Firebase Realtime Database Methods (RAW Data from MCU, PROCESSED Data from App) ---

  /// Provides a stream of the latest RAW air quality data for a specific device from RTDB.
  Stream<AirQualityData?> getLatestRawAirQualityDataStream(String deviceId) {
    debugPrint('FirebaseService: Subscribing to RTDB latest RAW status for device: $deviceId');
    return _realtimeDb.ref('devices/$deviceId/latestRawStatus').onValue.map((event) {
      if (event.snapshot.exists && event.snapshot.value != null) {
        final Map<dynamic, dynamic> data = event.snapshot.value as Map<dynamic, dynamic>;
        final Map<String, dynamic> stringData = data.map((key, value) => MapEntry(key.toString(), value));
        debugPrint('FirebaseService: Received RTDB latest RAW status: ${jsonEncode(stringData)}');
        return AirQualityData.fromJson(stringData); // Model must be able to parse raw Rs, R0, timestamp
      }
      debugPrint('FirebaseService: No RTDB latest RAW status data for device: $deviceId');
      return null;
    });
  }

  /// Fetches historical RAW air quality data for a specific device and time range from RTDB.
  Future<List<AirQualityData>> getHistoricalRawAirQualityData(
    String deviceId, DateTime startDate, DateTime endDate
  ) async {
    debugPrint('FirebaseService: Fetching RTDB historical RAW data for device: $deviceId from ${startDate.toIso8601String()} to ${endDate.toIso8601String()}');
    try {
      final startMillis = startDate.millisecondsSinceEpoch;
      final endMillis = endDate.millisecondsSinceEpoch;

      final snapshot = await _realtimeDb.ref('devices/$deviceId/rawSensorData')
          .orderByChild('timestamp') 
          .startAt(startMillis)
          .endAt(endMillis)
          .get();

      List<AirQualityData> history = [];
      if (snapshot.exists && snapshot.value != null) {
        Map<dynamic, dynamic> values = snapshot.value as Map<dynamic, dynamic>;
        values.forEach((key, value) {
          final Map<String, dynamic> data = (value as Map<dynamic, dynamic>).map((k, v) => MapEntry(k.toString(), v));
          history.add(AirQualityData.fromJson({'id': key.toString(), ...data})); // Model must parse raw
        });
      }
      history.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      debugPrint('FirebaseService: Fetched ${history.length} RTDB historical RAW records for device: $deviceId');
      return history;
    } catch (e) {
      debugPrint('FirebaseService: Error fetching RTDB historical RAW data: $e');
      rethrow; 
    }
  }

  /// Saves processed air quality data to RTDB for historical logging (ignores rs == 0).
  Future<void> saveProcessedData(AirQualityData processedData, String deviceId) async {
    if (processedData.rs == 0) {
      debugPrint('FirebaseService: RS = 0, skipping saveProcessedData for device: $deviceId');
      return;
    }
    debugPrint('FirebaseService: Saving processed data to RTDB for device: $deviceId');
    try {
      final path = 'devices/$deviceId/processedSensorData'; // Separate path for processed history
      await _realtimeDb.ref(path).push().set(processedData.toJson()); // Push generates a unique key.
      debugPrint('FirebaseService: Processed data saved successfully.');
    } catch (e) {
      debugPrint('FirebaseService: Error saving processed data: $e');
      rethrow;
    }
  }

  /// Updates the latest processed status in RTDB (for dashboard).
  Future<void> updateLatestProcessedStatus(AirQualityData processedData, String deviceId) async {
    debugPrint('FirebaseService: Updating latest processed status for device: $deviceId');
    try {
      final path = 'devices/$deviceId/latestProcessedStatus'; // Dedicated path for latest processed status
      await _realtimeDb.ref(path).set(processedData.toJson()); // Use .set() to overwrite
      debugPrint('FirebaseService: Latest processed status updated.');
    } catch (e) {
      debugPrint('FirebaseService: Error updating latest processed status: $e');
      rethrow;
    }
  }

  /// Deletes old RAW and PROCESSED data from RTDB.
  Future<void> deleteOldData(int olderThanDays) async {
     debugPrint('FirebaseService: Deleting old RTDB data START. Older than $olderThanDays days.');
    try {
      final cutoffDate = DateTime.now().subtract(Duration(days: olderThanDays));
      final cutoffMillis = cutoffDate.millisecondsSinceEpoch;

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
        String deviceId = deviceDoc.id;
        
        // Delete old RAW data
        final deviceRawHistoryRef = _realtimeDb.ref('devices/$deviceId/rawSensorData');
        final oldRawDataSnapshot = await deviceRawHistoryRef
            .orderByChild('timestamp')
            .endAt(cutoffMillis)
            .get();

        if (oldRawDataSnapshot.exists && oldRawDataSnapshot.value != null) {
          Map<dynamic, dynamic> oldValues = oldRawDataSnapshot.value as Map<dynamic, dynamic>;
          debugPrint('FirebaseService: Found ${oldValues.length} old RAW RTDB records for device $deviceId.');
          
          Map<String, dynamic> updates = {};
          oldValues.forEach((key, value) { updates['$key'] = null; });
          await deviceRawHistoryRef.update(updates);
          debugPrint('FirebaseService: Deleted old RAW RTDB data for device $deviceId.');
        } else {
          debugPrint('FirebaseService: No old RAW RTDB data found for device $deviceId.');
        }

        // Delete old PROCESSED data (if app is saving it)
        final deviceProcessedHistoryRef = _realtimeDb.ref('devices/$deviceId/processedSensorData'); 
        final oldProcessedDataSnapshot = await deviceProcessedHistoryRef
            .orderByChild('timestamp')
            .endAt(cutoffMillis)
            .get();
        if (oldProcessedDataSnapshot.exists && oldProcessedDataSnapshot.value != null) {
            Map<dynamic, dynamic> oldValues = oldProcessedDataSnapshot.value as Map<dynamic, dynamic>;
            debugPrint('FirebaseService: Found ${oldValues.length} old PROCESSED RTDB records for device $deviceId.');
            Map<String, dynamic> updates = {};
            oldValues.forEach((key, value) { updates['$key'] = null; });
            await deviceProcessedHistoryRef.update(updates);
            debugPrint('FirebaseService: Deleted old PROCESSED RTDB data for device $deviceId.');
        } else {
            debugPrint('FirebaseService: No old PROCESSED RTDB data found for device $deviceId.');
        }
      }

    } catch (e) {
      debugPrint('FirebaseService: Error deleting old RTDB data: $e');
      throw Exception('Failed to delete old RTDB data: ${e.toString()}');
    }
     debugPrint('FirebaseService: Deleting old RTDB data END.');
  }

  // --- Firebase Firestore Methods (User-Device Association) ---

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
  }

  // --- Your Original Firestore Methods (now secondary, consider removing if no longer primary) ---
  // These are kept for completeness, but likely won't be used for main sensor data operations.
  // Primary flow: MCU -> RTDB (raw) -> App (process) -> RTDB (processed).

  Future<void> saveAirQualityData(AirQualityData data) async {
    debugPrint('FirebaseService: saveAirQualityData (Firestore) START');
    try {
      await _firestore.collection('air_quality_data').add(data.toJson());
      debugPrint('FirebaseService: saveAirQualityData (Firestore) - Firestore add operation completed.');
    } catch (e) {
      debugPrint('FirebaseService: saveAirQualityData (Firestore) - CAUGHT ERROR!');
      throw Exception('Failed to save data to Firestore');
    }
  }

  Future<AirQualityData?> getLatestAirQualityData() async {
    debugPrint('FirebaseService: getLatestAirQualityData (Firestore) START');
    try {
      final snapshot = await _firestore
          .collection('air_quality_data')
          .orderBy('timestamp', descending: true)
          .limit(1)
          .get();
      if (snapshot.docs.isNotEmpty) {
        return AirQualityData.fromJson(snapshot.docs.first.data());
      }
      return null;
    } catch (e) {
      debugPrint('FirebaseService: Error getting latest air quality data from Firestore: ${e.toString()}');
      return null;
    }
  }

  Future<List<AirQualityData>> getAirQualityHistory(
    DateTime startDate, DateTime endDate
  ) async {
    debugPrint('FirebaseService: getAirQualityHistory (Firestore) START');
    try {
      final snapshot = await _firestore
          .collection('air_quality_data')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(endDate))
          .orderBy('timestamp', descending: true)
          .get();
      return snapshot.docs.map((doc) => AirQualityData.fromJson(doc.data())).toList();
    } on FirebaseException catch (e) {
      debugPrint('FirebaseService: getAirQualityHistory (Firestore) - CAUGHT FIREBASE ERROR! Code: ${e.code}, Message: ${e.message}');
      return [];
    } catch (e) {
      debugPrint('FirebaseService: getAirQualityHistory (Firestore) - CAUGHT GENERIC ERROR! $e');
      return [];
    }
  }
}
