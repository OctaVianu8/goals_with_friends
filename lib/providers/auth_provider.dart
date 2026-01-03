import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user.dart';

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? _firebaseUser;
  AppUser? _appUser;
  bool _isLoading = true;
  String? _error;

  User? get firebaseUser => _firebaseUser;
  AppUser? get user => _appUser;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _firebaseUser != null;

  AuthProvider() {
    _init();
  }

  void _init() {
    _auth.authStateChanges().listen((User? user) async {
      _firebaseUser = user;
      if (user != null) {
        await _loadOrCreateAppUser(user);
      } else {
        _appUser = null;
      }
      _isLoading = false;
      notifyListeners();
    });
  }

  Future<void> _loadOrCreateAppUser(User firebaseUser) async {
    try {
      final docRef = _firestore.collection('users').doc(firebaseUser.uid);
      final doc = await docRef.get();
      
      if (doc.exists) {
        _appUser = AppUser.fromFirestore(doc);
      } else {
        // Create new user document
        _appUser = AppUser(
          id: firebaseUser.uid,
          email: firebaseUser.email ?? '',
          displayName: firebaseUser.displayName ?? 'User',
          photoUrl: firebaseUser.photoURL,
          createdAt: DateTime.now(),
          partyIds: [],
        );
        await docRef.set(_appUser!.toFirestore());
      }
    } catch (e) {
      debugPrint('Error loading user: $e');
      _error = 'Failed to load user data';
    }
  }

  Future<bool> signInWithGoogle() async {
    try {
      _error = null;
      _isLoading = true;
      notifyListeners();

      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        _isLoading = false;
        notifyListeners();
        return false;
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      await _auth.signInWithCredential(credential);
      return true;
    } catch (e) {
      debugPrint('Google sign-in error: $e');
      _error = 'Failed to sign in with Google';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
      await _auth.signOut();
      _appUser = null;
      notifyListeners();
    } catch (e) {
      debugPrint('Sign out error: $e');
      _error = 'Failed to sign out';
      notifyListeners();
    }
  }

  /// Update user's party list
  Future<void> addPartyToUser(String partyId) async {
    if (_appUser == null) return;
    
    final newPartyIds = [..._appUser!.partyIds, partyId];
    _appUser = _appUser!.copyWith(partyIds: newPartyIds);
    
    await _firestore.collection('users').doc(_appUser!.id).update({
      'partyIds': newPartyIds,
    });
    
    notifyListeners();
  }

  Future<void> removePartyFromUser(String partyId) async {
    if (_appUser == null) return;
    
    final newPartyIds = _appUser!.partyIds.where((id) => id != partyId).toList();
    _appUser = _appUser!.copyWith(partyIds: newPartyIds);
    
    await _firestore.collection('users').doc(_appUser!.id).update({
      'partyIds': newPartyIds,
    });
    
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
