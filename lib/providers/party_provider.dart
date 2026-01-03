import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/party.dart';
import '../models/user.dart';
import 'auth_provider.dart';

class PartyProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  AuthProvider? _authProvider;
  List<Party> _parties = [];
  Map<String, List<AppUser>> _partyMembers = {};
  bool _isLoading = false;
  String? _error;

  List<Party> get parties => _parties;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void updateAuth(AuthProvider auth) {
    _authProvider = auth;
    if (auth.user != null) {
      loadUserParties();
    } else {
      _parties = [];
      _partyMembers = {};
      notifyListeners();
    }
  }

  String? get _userId => _authProvider?.user?.id;

  /// Generate a random 6-character party code
  String _generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    return List.generate(6, (_) => chars[random.nextInt(chars.length)]).join();
  }

  /// Load all parties the user is a member of
  Future<void> loadUserParties() async {
    if (_userId == null) return;
    
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final partyIds = _authProvider?.user?.partyIds ?? [];
      if (partyIds.isEmpty) {
        _parties = [];
        _isLoading = false;
        notifyListeners();
        return;
      }

      // Firestore 'whereIn' is limited to 30 items
      final chunks = <List<String>>[];
      for (var i = 0; i < partyIds.length; i += 30) {
        chunks.add(partyIds.sublist(i, i + 30 > partyIds.length ? partyIds.length : i + 30));
      }

      _parties = [];
      for (final chunk in chunks) {
        final snapshot = await _firestore
            .collection('parties')
            .where(FieldPath.documentId, whereIn: chunk)
            .get();
        _parties.addAll(snapshot.docs.map((doc) => Party.fromFirestore(doc)));
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading parties: $e');
      _error = 'Failed to load parties';
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Create a new party
  Future<Party?> createParty(String name) async {
    if (_userId == null) return null;
    
    try {
      _error = null;
      final code = _generateCode();
      
      final party = Party(
        id: '',
        name: name,
        code: code,
        createdBy: _userId!,
        createdAt: DateTime.now(),
        memberIds: [_userId!],
      );
      
      final docRef = await _firestore.collection('parties').add(party.toFirestore());
      final newParty = party.copyWith(id: docRef.id);
      
      // Add party to user's list
      await _authProvider?.addPartyToUser(docRef.id);
      
      _parties.insert(0, newParty);
      notifyListeners();
      
      return newParty;
    } catch (e) {
      debugPrint('Error creating party: $e');
      _error = 'Failed to create party';
      notifyListeners();
      return null;
    }
  }

  /// Join a party by code
  Future<Party?> joinParty(String code) async {
    if (_userId == null) return null;
    
    try {
      _error = null;
      
      // Find party by code
      final snapshot = await _firestore
          .collection('parties')
          .where('code', isEqualTo: code.toUpperCase())
          .limit(1)
          .get();
      
      if (snapshot.docs.isEmpty) {
        _error = 'Party not found. Check the code and try again.';
        notifyListeners();
        return null;
      }
      
      final party = Party.fromFirestore(snapshot.docs.first);
      
      // Check if already a member
      if (party.memberIds.contains(_userId)) {
        _error = 'You are already a member of this party!';
        notifyListeners();
        return null;
      }
      
      // Add user to party
      final newMemberIds = [...party.memberIds, _userId!];
      await _firestore.collection('parties').doc(party.id).update({
        'memberIds': newMemberIds,
      });
      
      // Add party to user's list
      await _authProvider?.addPartyToUser(party.id);
      
      final updatedParty = party.copyWith(memberIds: newMemberIds);
      _parties.insert(0, updatedParty);
      notifyListeners();
      
      return updatedParty;
    } catch (e) {
      debugPrint('Error joining party: $e');
      _error = 'Failed to join party';
      notifyListeners();
      return null;
    }
  }

  /// Leave a party
  Future<bool> leaveParty(String partyId) async {
    if (_userId == null) return false;
    
    try {
      final partyIndex = _parties.indexWhere((p) => p.id == partyId);
      if (partyIndex == -1) return false;
      
      final party = _parties[partyIndex];
      final newMemberIds = party.memberIds.where((id) => id != _userId).toList();
      
      if (newMemberIds.isEmpty) {
        // Delete party if no members left
        await _firestore.collection('parties').doc(partyId).delete();
      } else {
        await _firestore.collection('parties').doc(partyId).update({
          'memberIds': newMemberIds,
        });
      }
      
      // Remove party from user's list
      await _authProvider?.removePartyFromUser(partyId);
      
      _parties.removeAt(partyIndex);
      notifyListeners();
      
      return true;
    } catch (e) {
      debugPrint('Error leaving party: $e');
      _error = 'Failed to leave party';
      notifyListeners();
      return false;
    }
  }

  /// Get members of a party
  Future<List<AppUser>> getPartyMembers(String partyId) async {
    if (_partyMembers.containsKey(partyId)) {
      return _partyMembers[partyId]!;
    }
    
    try {
      final party = _parties.firstWhere((p) => p.id == partyId);
      final memberIds = party.memberIds;
      
      if (memberIds.isEmpty) return [];
      
      // Fetch member documents
      final chunks = <List<String>>[];
      for (var i = 0; i < memberIds.length; i += 10) {
        chunks.add(memberIds.sublist(i, i + 10 > memberIds.length ? memberIds.length : i + 10));
      }
      
      List<AppUser> members = [];
      for (final chunk in chunks) {
        final snapshot = await _firestore
            .collection('users')
            .where(FieldPath.documentId, whereIn: chunk)
            .get();
        members.addAll(snapshot.docs.map((doc) => AppUser.fromFirestore(doc)));
      }
      
      _partyMembers[partyId] = members;
      return members;
    } catch (e) {
      debugPrint('Error getting party members: $e');
      return [];
    }
  }

  /// Get a single party by ID
  Party? getParty(String partyId) {
    try {
      return _parties.firstWhere((p) => p.id == partyId);
    } catch (_) {
      return null;
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
