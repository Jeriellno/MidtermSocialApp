// features/auth/auth.dart
import 'dart:io';

import 'package:flutter/foundation.dart'; // For kIsWeb
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart'; // Add this for XFile
import 'package:linkedout_v2/models/user_model.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart' as storage;

class AuthProvider extends ChangeNotifier {
  // Singleton pattern -gamit ito para pareho ang instance sa buong app
  static final AuthProvider _instance = AuthProvider._internal();
  factory AuthProvider() => _instance;
  AuthProvider._internal();

  // Theme mode - shared across app
  double _uploadProgress = 0.0;
  double get uploadProgress => _uploadProgress;
  ThemeMode _themeMode = ThemeMode.light;
  ThemeMode get themeMode => _themeMode;

  void toggleTheme() {
    _themeMode =
        _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  User? _currentUser;

  User? get currentUser => _currentUser;
  bool get isLoggedIn => firebase.FirebaseAuth.instance.currentUser != null;

  /// Sign Up Logic - Dito nase-save ang account mo
  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required Gender gender,
  }) async {
    // Password validation should happen BEFORE creating the user.
    if (!_isStrongPassword(password)) {
      throw Exception(
          'Password must be 8+ chars with uppercase, lowercase, number, and symbol');
    }
    try {
      // Create user in Firebase Auth
      final credential = await firebase.FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: password);

      final firebaseUser = credential.user;
      if (firebaseUser == null) throw Exception("Sign up failed");

      // Update Display Name sa Firebase Auth mismo para mabilis ang loading
      await firebaseUser.updateDisplayName(name);

      final String avatarStyle =
          gender == Gender.male ? 'adventurer' : 'lorelei';

      // Create local profile model
      final newUser = User(
        id: firebaseUser.uid,
        email: email,
        name: name,
        gender: gender,
        avatarUrl:
            "https://api.dicebear.com/8.x/$avatarStyle/png?seed=${name.replaceAll(' ', '')}&backgroundColor=ffffff&c=${DateTime.now().millisecondsSinceEpoch}",
      );

      // Save to Firestore Database permanently
      await FirebaseFirestore.instance
          .collection('users')
          .doc(firebaseUser.uid)
          .set({
        ...newUser.toMap(),
        'isOnline': true,
      });

      _currentUser = newUser;

      notifyListeners();
    } on firebase.FirebaseAuthException catch (e) {
      throw Exception(e.message ?? "Registration failed");
    }
  }

  /// Updates the current user's profile data
  Future<void> updateUser(User updatedUser) async {
    final firebaseUser = firebase.FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) return;

    // Update local state
    _currentUser = updatedUser;
    notifyListeners();

    // Update Firestore Database
    await FirebaseFirestore.instance
        .collection('users')
        .doc(firebaseUser.uid)
        .update(updatedUser.toMap());
  }

  /// Uploads a file to Firebase Storage and returns the download URL.
  /// Accepts [XFile] to support both Mobile (Path) and Web (Bytes).
  Future<String> uploadFile(XFile file, String path) async {
    _uploadProgress = 0.0;
    try {
      final ref = storage.FirebaseStorage.instance
          .ref(path); // TODO: Add video thumbnail
      storage.UploadTask uploadTask;

      if (kIsWeb) {
        uploadTask = ref.putData(await file.readAsBytes());
      } else {
        uploadTask = ref.putFile(File(file.path));
      }

      // FIX: Increased timeout to 120 seconds (2 mins) to avoid error on slow connections.
      uploadTask.snapshotEvents.listen((storage.TaskSnapshot snapshot) {
        _uploadProgress = snapshot.bytesTransferred / snapshot.totalBytes;
        notifyListeners();
      });

      final snapshot = await uploadTask
          .whenComplete(() => _uploadProgress = 1.0)
          .timeout(const Duration(seconds: 120),
              onTimeout: () => throw Exception(
                  "Upload took too long. Please check your signal and try again."));
      notifyListeners();
      final downloadUrl = await snapshot.ref.getDownloadURL();
      return downloadUrl;
    } on firebase.FirebaseException catch (e) {
      // Handle Firebase-specific errors
      throw Exception('File Upload Error: ${e.message}');
    } catch (e) {
      // Handle other errors
      throw Exception('An unexpected error occurred during file upload: $e');
    }
  }

  /// Login Logic - Dito papasok sa Dashboard
  Future<void> login({required String email, required String password}) async {
    try {
      final credential = await firebase.FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email, password: password);

      if (credential.user != null) {
        // UPDATE: Don't await strictly. Fire and forget so login isn't blocked by slow network.
        FirebaseFirestore.instance
            .collection('users')
            .doc(credential.user!.uid)
            .update({'isOnline': true}).catchError(
                (e) => debugPrint("Status update error: $e"));
      }
      // Note: fetchUserProfile() is called by AuthGate automatically
      notifyListeners();
    } on firebase.FirebaseAuthException catch (e) {
      throw Exception(e.message ?? "Login failed");
    }
  }

  Future<void> logout() async {
    try {
      final user = firebase.FirebaseAuth.instance.currentUser;
      if (user != null) {
        // UPDATE: Handle potential errors gracefully during logout
        FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'isOnline': false}).catchError(
                (e) => debugPrint("Status update error: $e"));
      }
      await firebase.FirebaseAuth.instance.signOut();
    } catch (e) {
      debugPrint("Logout error: $e");
    } finally {
      _currentUser = null;
      notifyListeners();
    }
  }

  /// Syncs the app's User model with the Firebase Login state. Returns true on success.
  Future<bool> fetchUserProfile() async {
    final firebaseUser = firebase.FirebaseAuth.instance.currentUser;
    if (firebaseUser != null) {
      try {
        // Ensure user is online when app starts
        // UPDATE: Non-blocking call to prevent app from hanging on splash screen
        FirebaseFirestore.instance
            .collection('users')
            .doc(firebaseUser.uid)
            .update({'isOnline': true}).catchError(
                (e) => debugPrint("Status update error: $e"));

        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(firebaseUser.uid)
            .get()
            .timeout(const Duration(
                seconds:
                    10)); // ADD TIMEOUT: 10 seconds lang maghihintay sa profile

        if (doc.exists && doc.data() != null) {
          _currentUser = User.fromMap(doc.data()!, doc.id);
        } else {
          // Fallback if document doesn't exist yet
          _currentUser = User(
            id: firebaseUser.uid,
            email: firebaseUser.email ?? "",
            name: firebaseUser.displayName ?? "User",
            gender: Gender.male,
          );
        }
        notifyListeners();
        return true;
      } catch (e) {
        debugPrint("Error fetching profile: $e");
        // If fetching fails, it's better to log out to avoid an inconsistent state.
        await logout();
        return false;
      }
    }
    return false;
  }

  /// Deletes the user's account and all associated data.
  /// Requires the user's current password for security.
  Future<void> deleteAccount(String password) async {
    if (password.trim().isEmpty) {
      throw Exception("Please enter your password to confirm deletion.");
    }

    final firebaseUser = firebase.FirebaseAuth.instance.currentUser;
    if (firebaseUser == null || firebaseUser.email == null) {
      throw Exception("No user is currently logged in.");
    }

    try {
      // Step 1: Re-authenticate the user. This is a security measure.
      final cred = firebase.EmailAuthProvider.credential(
        email: firebaseUser.email!,
        password: password,
      );

      // SOLUSYON 3: Lagyan ng timeout (10 seconds) para hindi ma-stuck sa loading
      await firebaseUser.reauthenticateWithCredential(cred).timeout(
            const Duration(seconds: 10),
            onTimeout: () =>
                throw Exception("Connection timed out. Please try again."),
          );

      // Step 2: If re-authentication is successful, delete Firestore data.
      await FirebaseFirestore.instance
          .collection('users')
          .doc(firebaseUser.uid)
          .delete();

      // Step 3: Delete the user from Firebase Authentication.
      await firebaseUser.delete();

      // Step 4: Clear local state
      _currentUser = null;
      notifyListeners();
    } on firebase.FirebaseAuthException catch (e) {
      // Handle specific errors like wrong password
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        throw Exception('Incorrect password. Please try again.');
      }
      throw Exception(e.message ?? 'Failed to delete account.');
    } catch (e) {
      throw Exception('An unexpected error occurred: $e');
    }
  }

  // Password Validation Logic
  bool _isStrongPassword(String pw) {
    if (pw.length < 8) return false;
    bool hasUpper = pw.contains(RegExp(r'[A-Z]'));
    bool hasLower = pw.contains(RegExp(r'[a-z]'));
    bool hasDigit = pw.contains(RegExp(r'\d'));
    bool hasSpecial = pw.contains(RegExp(r'[\W_]'));
    return hasUpper && hasLower && hasDigit && hasSpecial;
  }
}
