import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/air_quality_data.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert'; // <-- ADD THIS IMPORT

class FirebaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Save air quality data to Firestore
  Future<void> saveAirQualityData(AirQualityData data) async {
    debugPrint('FirebaseService: saveAirQualityData START'); // Added Print
    try {
      debugPrint('FirebaseService: saveAirQualityData - Calling firestore.collection(\'air_quality_data\').doc(${data.id}).set(...)'); // Added Print
      await _firestore.collection('air_quality_data').doc(data.id).set(data.toJson());
      debugPrint('FirebaseService: saveAirQualityData - Firestore set operation completed.'); // Added Print
    } catch (e) {
      debugPrint('FirebaseService: saveAirQualityData - CAUGHT ERROR!'); // Added Print
      debugPrint('Error saving air quality data: ${e.toString()}');
      throw Exception('Failed to save data to Firebase');
    }
     debugPrint('FirebaseService: saveAirQualityData END'); // Added Print
  }

  // Get the latest air quality data from Firestore
  Future<AirQualityData?> getLatestAirQualityData() async {
    debugPrint('FirebaseService: getLatestAirQualityData START'); // Added Print
    try {
      debugPrint('FirebaseService: getLatestAirQualityData - Calling firestore.collection(\'air_quality_data\').orderBy(\'timestamp\', descending: true).limit(1).get()'); // Added Print
      final snapshot = await _firestore
          .collection('air_quality_data')
          .orderBy('timestamp', descending: true)
          .limit(1)
          .get();
      debugPrint('FirebaseService: getLatestAirQualityData - Firestore get operation completed.'); // Added Print

      debugPrint('FirebaseService: getLatestAirQualityData - Received ${snapshot.docs.length} documents.'); // Added Print
      if (snapshot.docs.isNotEmpty) {
         debugPrint('FirebaseService: getLatestAirQualityData - Document found. Mapping to AirQualityData.'); // Added Print
        return AirQualityData.fromJson(snapshot.docs.first.data());
      }

      debugPrint('FirebaseService: getLatestAirQualityData - No documents found.'); // Added Print
      return null;
    } catch (e) {
      debugPrint('FirebaseService: getLatestAirQualityData - CAUGHT ERROR!'); // Added Print
      debugPrint('Error getting latest air quality data: ${e.toString()}');
      return null;
    }
     debugPrint('FirebaseService: getLatestAirQualityData END'); // Added Print
  }

  // Get air quality history for a specific time range
  Future<List<AirQualityData>> getAirQualityHistory(
    DateTime startDate,
    DateTime endDate
  ) async {
    debugPrint('FirebaseService: getAirQualityHistory START'); // Print A
    try {
      debugPrint('FirebaseService: getAirQualityHistory - Inside try block.'); // Print B
      debugPrint('FirebaseService: getAirQualityHistory - Query parameters: Start=${startDate.toIso8601String()}, End=${endDate.toIso8601String()}'); // Print C
      debugPrint('FirebaseService: getAirQualityHistory - ABOUT TO EXECUTE Firestore query...'); // Print D
      // >>> EXECUTION IS VERY LIKELY STOPPING BETWEEN PRINT D AND PRINT E <<<
      final snapshot = await _firestore
          .collection('air_quality_data')
          .where('timestamp', isGreaterThanOrEqualTo: startDate.toIso8601String())
          .where('timestamp', isLessThanOrEqualTo: endDate.toIso8601String())
          .orderBy('timestamp', descending: true)
          .get(); // <-- The problematic line
      debugPrint('FirebaseService: getAirQualityHistory - Firestore query EXECUTED.'); // Print E <-- Check if this prints

      debugPrint('FirebaseService: getAirQualityHistory - Query returned snapshot. Processing...'); // Print F
      debugPrint('FirebaseService: getAirQualityHistory - Number of documents in snapshot: ${snapshot.docs.length}'); // Print G

      if (snapshot.docs.isNotEmpty) {
           // Use jsonEncode for safe printing of potential complex map
           debugPrint('FirebaseService: getAirQualityHistory - Example doc data: ${jsonEncode(snapshot.docs.first.data())}'); // Print H
      }

      debugPrint('FirebaseService: getAirQualityHistory - Mapping documents to AirQualityData...'); // Print I
      return snapshot.docs // If the hang happens AFTER the await but BEFORE return, it might be in the map() or toJson/fromJson
          .map((doc) {
             debugPrint('FirebaseService: getAirQualityHistory - Mapping doc ${doc.id}'); // Optional: Print for each doc
             return AirQualityData.fromJson(doc.data()); // Ensure your fromJson is robust
          })
          .toList();
      debugPrint('FirebaseService: getAirQualityHistory - Mapping complete.'); // Print J

    } catch (e) {
      debugPrint('FirebaseService: getAirQualityHistory - CAUGHT ERROR!'); // Print K <-- Check if this prints INSTEAD of E through J
      debugPrint('FirebaseService: getAirQualityHistory - Error: ${e.toString()}'); // Print L
      // Do NOT re-throw the exception here, let AQProvider handle it.
      // Returning an empty list allows the UI to show "No data available"
      return [];
    } finally {
       // This block will NOT be reached if the `await` line hangs indefinitely.
       debugPrint('FirebaseService: getAirQualityHistory - FINALLY block reached.'); // Print M
    }
     debugPrint('FirebaseService: getAirQualityHistory END'); // Print N <-- Check if this prints
  }

  // Delete air quality data older than specified days
  Future<void> deleteOldData(int olderThanDays) async {
     debugPrint('FirebaseService: deleteOldData START'); // Added Print
    try {
      final cutoffDate = DateTime.now().subtract(Duration(days: olderThanDays));
      debugPrint('FirebaseService: deleteOldData - Cutoff date: ${cutoffDate.toIso8601String()}'); // Added Print

      debugPrint('FirebaseService: deleteOldData - Querying for old data...'); // Added Print
      final snapshot = await _firestore
          .collection('air_quality_data')
          .where('timestamp', isLessThan: cutoffDate.toIso8601String())
          .get();
      debugPrint('FirebaseService: deleteOldData - Query completed. Found ${snapshot.docs.length} documents to delete.'); // Added Print

      if (snapshot.docs.isNotEmpty) {
         debugPrint('FirebaseService: deleteOldData - Creating batch delete operation.'); // Added Print
        final batch = _firestore.batch();
        for (var doc in snapshot.docs) {
          batch.delete(doc.reference);
        }
        debugPrint('FirebaseService: deleteOldData - Committing batch.'); // Added Print
        await batch.commit();
        debugPrint('FirebaseService: deleteOldData - Batch commit completed.'); // Added Print
      } else {
        debugPrint('FirebaseService: deleteOldData - No old data found to delete.'); // Added Print
      }

    } catch (e) {
      debugPrint('FirebaseService: deleteOldData - CAUGHT ERROR!'); // Added Print
      debugPrint('Error deleting old data: ${e.toString()}');
      throw Exception('Failed to delete old data from Firebase');
    }
     debugPrint('FirebaseService: deleteOldData END'); // Added Print
  }
}