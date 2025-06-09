import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart'; // <--- ADD THIS IMPORT for Firebase Auth
import '../models/air_quality_data.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';

class FirebaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance; // <--- ADD THIS LINE for Firebase Auth

  // --- Firebase Authentication Methods ---
  /// Provides a stream of Firebase Authentication state changes.
  /// Useful for determining if a user is logged in or out.
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Signs in a user with their email and password.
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

  /// Registers a new user with their email and password.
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

  /// Sends a password reset email to the specified email address.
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

  /// Signs out the currently authenticated user.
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


  // --- Firebase Firestore Methods (Your Existing Methods) ---
  // Save air quality data to Firestore
  Future<void> saveAirQualityData(AirQualityData data) async {
    debugPrint('FirebaseService: saveAirQualityData START');
    try {
      debugPrint('FirebaseService: saveAirQualityData - Calling firestore.collection(\'air_quality_data\').doc(${data.id}).set(...)');
      await _firestore.collection('air_quality_data').doc(data.id).set(data.toJson());
      debugPrint('FirebaseService: saveAirQualityData - Firestore set operation completed.');
    } catch (e) {
      debugPrint('FirebaseService: saveAirQualityData - CAUGHT ERROR!');
      debugPrint('Error saving air quality data: ${e.toString()}');
      throw Exception('Failed to save data to Firebase');
    }
     debugPrint('FirebaseService: saveAirQualityData END');
  }

  // Get the latest air quality data from Firestore
  Future<AirQualityData?> getLatestAirQualityData() async {
    debugPrint('FirebaseService: getLatestAirQualityData START');
    try {
      debugPrint('FirebaseService: getLatestAirQualityData - Calling firestore.collection(\'air_quality_data\').orderBy(\'timestamp\', descending: true).limit(1).get()');
      final snapshot = await _firestore
          .collection('air_quality_data')
          .orderBy('timestamp', descending: true)
          .limit(1)
          .get();
      debugPrint('FirebaseService: getLatestAirQualityData - Firestore get operation completed.');

      debugPrint('FirebaseService: getLatestAirQualityData - Received ${snapshot.docs.length} documents.');
      if (snapshot.docs.isNotEmpty) {
         debugPrint('FirebaseService: getLatestAirQualityData - Document found. Mapping to AirQualityData.');
        return AirQualityData.fromJson(snapshot.docs.first.data());
      }

      debugPrint('FirebaseService: getLatestAirQualityData - No documents found.');
      return null;
    } catch (e) {
      debugPrint('FirebaseService: getLatestAirQualityData - CAUGHT ERROR!');
      debugPrint('Error getting latest air quality data: ${e.toString()}');
      return null;
    }
     debugPrint('FirebaseService: getLatestAirQualityData END');
  }

  // Get air quality history for a specific time range
  Future<List<AirQualityData>> getAirQualityHistory(
    DateTime startDate,
    DateTime endDate
  ) async {
    debugPrint('FirebaseService: getAirQualityHistory START');
    try {
      debugPrint('FirebaseService: getAirQualityHistory - Inside try block.');
      debugPrint('FirebaseService: getAirQualityHistory - Query parameters: Start=${startDate.toIso8601String()}, End=${endDate.toIso8601String()}');
      debugPrint('FirebaseService: getAirQualityHistory - ABOUT TO EXECUTE Firestore query...');

      final snapshot = await _firestore
          .collection('air_quality_data')
          .where('timestamp', isGreaterThanOrEqualTo: startDate.toIso8601String())
          .where('timestamp', isLessThanOrEqualTo: endDate.toIso8601String())
          .orderBy('timestamp', descending: true)
          .get();
      debugPrint('FirebaseService: getAirQualityHistory - Firestore query EXECUTED.');

      debugPrint('FirebaseService: getAirQualityHistory - Query returned snapshot. Processing...');
      debugPrint('FirebaseService: getAirQualityHistory - Number of documents in snapshot: ${snapshot.docs.length}');

      if (snapshot.docs.isNotEmpty) {
           debugPrint('FirebaseService: getAirQualityHistory - Example doc data: ${jsonEncode(snapshot.docs.first.data())}');
      }

      debugPrint('FirebaseService: getAirQualityHistory - Mapping documents to AirQualityData...');
      return snapshot.docs
          .map((doc) {
             debugPrint('FirebaseService: getAirQualityHistory - Mapping doc ${doc.id}');
             return AirQualityData.fromJson(doc.data());
          })
          .toList();
      debugPrint('FirebaseService: getAirQualityHistory - Mapping complete.');

    } on FirebaseException catch (e) { // Catch specific FirebaseExceptions first
      debugPrint('FirebaseService: getAirQualityHistory - CAUGHT FIREBASE ERROR! Code: ${e.code}, Message: ${e.message}');
      // A common error here is FAILED_PRECONDITION for range queries without index
      if (e.code == 'failed-precondition') {
          debugPrint('FirebaseService: getAirQualityHistory - Firestore index missing!');
          debugPrint('Please check your Firebase console for a suggested index to create:');
          debugPrint('Collection: air_quality_data, Fields: timestamp (ascending), timestamp (descending)');
      }
      return []; // Return empty list on error
    } catch (e) {
      debugPrint('FirebaseService: getAirQualityHistory - CAUGHT GENERIC ERROR!');
      debugPrint('FirebaseService: getAirQualityHistory - Error: ${e.toString()}');
      return [];
    } finally {
       debugPrint('FirebaseService: getAirQualityHistory - FINALLY block reached.');
    }
     debugPrint('FirebaseService: getAirQualityHistory END');
  }

  // Delete air quality data older than specified days
  Future<void> deleteOldData(int olderThanDays) async {
     debugPrint('FirebaseService: deleteOldData START');
    try {
      final cutoffDate = DateTime.now().subtract(Duration(days: olderThanDays));
      debugPrint('FirebaseService: deleteOldData - Cutoff date: ${cutoffDate.toIso8601String()}');

      debugPrint('FirebaseService: deleteOldData - Querying for old data...');
      final snapshot = await _firestore
          .collection('air_quality_data')
          .where('timestamp', isLessThan: cutoffDate.toIso8601String())
          .get();
      debugPrint('FirebaseService: deleteOldData - Query completed. Found ${snapshot.docs.length} documents to delete.');

      if (snapshot.docs.isNotEmpty) {
         debugPrint('FirebaseService: deleteOldData - Creating batch delete operation.');
        final batch = _firestore.batch();
        for (var doc in snapshot.docs) {
          batch.delete(doc.reference);
        }
        debugPrint('FirebaseService: deleteOldData - Committing batch.');
        await batch.commit();
        debugPrint('FirebaseService: deleteOldData - Batch commit completed.');
      } else {
        debugPrint('FirebaseService: deleteOldData - No old data found to delete.');
      }

    } catch (e) {
      debugPrint('FirebaseService: deleteOldData - CAUGHT ERROR!');
      debugPrint('Error deleting old data: ${e.toString()}');
      throw Exception('Failed to delete old data from Firebase');
    }
     debugPrint('FirebaseService: deleteOldData END');
  }
}