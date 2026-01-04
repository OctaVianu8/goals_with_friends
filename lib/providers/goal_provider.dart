import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/goal.dart';
import '../models/goal_completion.dart';
import '../models/streak.dart';
import '../services/notification_service.dart';
import 'auth_provider.dart';

class GoalProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  AuthProvider? _authProvider;
  Map<String, List<Goal>> _goalsByParty = {};
  Map<String, GoalCompletion> _todayCompletions = {};
  Map<String, List<GoalCompletion>> _completionsByGoal = {};
  bool _isLoading = false;
  String? _error;

  Map<String, List<Goal>> get goalsByParty => _goalsByParty;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void updateAuth(AuthProvider auth) {
    _authProvider = auth;
    if (auth.user == null) {
      _goalsByParty = {};
      _todayCompletions = {};
      _completionsByGoal = {};
      notifyListeners();
    }
  }

  String? get _userId => _authProvider?.user?.id;

  /// Load goals for a party
  Future<void> loadPartyGoals(String partyId) async {
    try {
      _isLoading = true;
      notifyListeners();

      final snapshot = await _firestore
          .collection('goals')
          .where('partyId', isEqualTo: partyId)
          .where('isActive', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .get();

      _goalsByParty[partyId] = snapshot.docs.map((doc) => Goal.fromFirestore(doc)).toList();
      
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading goals: $e');
      _error = 'Failed to load goals';
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Load today's completions for the user
  Future<void> loadTodayCompletions(List<String> partyIds) async {
    if (_userId == null || partyIds.isEmpty) return;

    try {
      final today = GoalCompletion.normalizeDate(DateTime.now());
      
      for (final partyId in partyIds) {
        final snapshot = await _firestore
            .collection('completions')
            .where('partyId', isEqualTo: partyId)
            .where('userId', isEqualTo: _userId)
            .where('date', isEqualTo: Timestamp.fromDate(today))
            .get();

        for (final doc in snapshot.docs) {
          final completion = GoalCompletion.fromFirestore(doc);
          _todayCompletions['${completion.goalId}_${_userId}'] = completion;
        }
      }
      
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading completions: $e');
    }
  }

  /// Get all goals for today across all parties
  List<Goal> getTodaysGoals(List<String> partyIds) {
    final goals = <Goal>[];
    for (final partyId in partyIds) {
      goals.addAll(_goalsByParty[partyId] ?? []);
    }
    // Only return DO type goals for the checklist
    return goals.where((g) => g.type == GoalType.doSomething).toList();
  }

  /// Create a new goal
  Future<Goal?> createGoal({
    required String partyId,
    required String title,
    String? description,
    required GoalType type,
    bool requiresProof = false,
    TimeOfDay? notificationTime,
  }) async {
    if (_userId == null) return null;

    try {
      _error = null;
      
      final goal = Goal(
        id: '',
        partyId: partyId,
        title: title,
        description: description,
        type: type,
        requiresProof: requiresProof,
        notificationTime: notificationTime,
        createdBy: _userId!,
        createdAt: DateTime.now(),
      );

      final docRef = await _firestore.collection('goals').add(goal.toFirestore());
      final newGoal = goal.copyWith(id: docRef.id);

      // Schedule notification if set (don't fail if notification fails)
      if (notificationTime != null && type == GoalType.doSomething) {
        try {
          await NotificationService.instance.scheduleGoalReminder(
            goalId: docRef.id,
            goalTitle: title,
            time: notificationTime,
          );
        } catch (notifError) {
          debugPrint('Notification scheduling failed: $notifError');
          // Don't fail goal creation if notification fails
        }
      }

      // Add to local cache
      _goalsByParty[partyId] = [newGoal, ...(_goalsByParty[partyId] ?? [])];
      notifyListeners();

      return newGoal;
    } catch (e) {
      debugPrint('Error creating goal: $e');
      _error = 'Failed to create goal: $e';
      notifyListeners();
      return null;
    }
  }

  /// Mark a goal as complete for today
  Future<bool> completeGoal({
    required String goalId,
    required String partyId,
    String? proofPath,
  }) async {
    if (_userId == null) return false;

    try {
      final today = GoalCompletion.normalizeDate(DateTime.now());
      final completionKey = '${goalId}_$_userId';

      // Check if already completed today
      if (_todayCompletions.containsKey(completionKey) && 
          _todayCompletions[completionKey]!.completed) {
        return true;
      }

      final completion = GoalCompletion(
        id: '',
        goalId: goalId,
        partyId: partyId,
        userId: _userId!,
        date: today,
        completed: true,
        proofPath: proofPath,
        completedAt: DateTime.now(),
      );

      // Check if document exists for today
      final existingQuery = await _firestore
          .collection('completions')
          .where('goalId', isEqualTo: goalId)
          .where('userId', isEqualTo: _userId)
          .where('date', isEqualTo: Timestamp.fromDate(today))
          .limit(1)
          .get();

      String docId;
      if (existingQuery.docs.isNotEmpty) {
        // Update existing
        docId = existingQuery.docs.first.id;
        await _firestore.collection('completions').doc(docId).update({
          'completed': true,
          'proofPath': proofPath,
          'completedAt': Timestamp.now(),
        });
      } else {
        // Create new
        final docRef = await _firestore.collection('completions').add(completion.toFirestore());
        docId = docRef.id;
      }

      _todayCompletions[completionKey] = completion.copyWith(id: docId);
      notifyListeners();

      return true;
    } catch (e) {
      debugPrint('Error completing goal: $e');
      _error = 'Failed to mark goal as complete';
      notifyListeners();
      return false;
    }
  }

  /// Uncomplete a goal for today
  Future<bool> uncompleteGoal(String goalId) async {
    if (_userId == null) return false;

    try {
      final today = GoalCompletion.normalizeDate(DateTime.now());
      final completionKey = '${goalId}_$_userId';

      final existingQuery = await _firestore
          .collection('completions')
          .where('goalId', isEqualTo: goalId)
          .where('userId', isEqualTo: _userId)
          .where('date', isEqualTo: Timestamp.fromDate(today))
          .limit(1)
          .get();

      if (existingQuery.docs.isNotEmpty) {
        await _firestore.collection('completions').doc(existingQuery.docs.first.id).update({
          'completed': false,
          'proofPath': null,
          'completedAt': null,
        });
      }

      _todayCompletions.remove(completionKey);
      notifyListeners();

      return true;
    } catch (e) {
      debugPrint('Error uncompleting goal: $e');
      return false;
    }
  }

  /// Check if goal is completed today by current user
  bool isGoalCompletedToday(String goalId) {
    final completionKey = '${goalId}_$_userId';
    return _todayCompletions[completionKey]?.completed ?? false;
  }

  /// Get completion for goal today
  GoalCompletion? getTodayCompletion(String goalId) {
    final completionKey = '${goalId}_$_userId';
    return _todayCompletions[completionKey];
  }

  /// Load completions for a goal (for calendar view)
  Future<List<GoalCompletion>> loadGoalCompletions(String goalId, {String? userId}) async {
    final targetUserId = userId ?? _userId;
    if (targetUserId == null) return [];

    try {
      final snapshot = await _firestore
          .collection('completions')
          .where('goalId', isEqualTo: goalId)
          .where('userId', isEqualTo: targetUserId)
          .where('completed', isEqualTo: true)
          .orderBy('date', descending: true)
          .limit(90) // Last 90 days
          .get();

      final completions = snapshot.docs.map((doc) => GoalCompletion.fromFirestore(doc)).toList();
      _completionsByGoal['${goalId}_$targetUserId'] = completions;
      return completions;
    } catch (e) {
      debugPrint('Error loading goal completions: $e');
      return [];
    }
  }

  /// Calculate streak for a goal
  Future<Streak> calculateStreak(String goalId, {String? userId}) async {
    final targetUserId = userId ?? _userId;
    if (targetUserId == null) return Streak();

    final cacheKey = '${goalId}_$targetUserId';
    List<GoalCompletion> completions = _completionsByGoal[cacheKey] ?? 
        await loadGoalCompletions(goalId, userId: targetUserId);

    if (completions.isEmpty) return Streak();

    completions.sort((a, b) => b.date.compareTo(a.date));

    // Calculate current streak
    int currentStreak = 0;
    DateTime expectedDate = GoalCompletion.normalizeDate(DateTime.now());
    
    for (final completion in completions) {
      final completionDate = GoalCompletion.normalizeDate(completion.date);
      
      if (completionDate == expectedDate || 
          completionDate == expectedDate.subtract(const Duration(days: 1))) {
        currentStreak++;
        expectedDate = completionDate.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }

    // Find longest streak
    int longestStreak = currentStreak;
    int tempStreak = 0;
    DateTime? lastDate;
    
    for (final completion in completions.reversed) {
      final completionDate = GoalCompletion.normalizeDate(completion.date);
      
      if (lastDate == null || 
          completionDate.difference(lastDate).inDays == 1) {
        tempStreak++;
        longestStreak = tempStreak > longestStreak ? tempStreak : longestStreak;
      } else if (completionDate.difference(lastDate).inDays > 1) {
        tempStreak = 1;
      }
      lastDate = completionDate;
    }

    return Streak(
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      lastCompletedDate: completions.isNotEmpty ? completions.first.date : null,
    );
  }

  /// Get all completions for a party for a specific date (for calendar)
  Future<Map<String, bool>> getCompletionsForDate(String partyId, DateTime date) async {
    if (_userId == null) return {};

    try {
      final normalizedDate = GoalCompletion.normalizeDate(date);
      
      final snapshot = await _firestore
          .collection('completions')
          .where('partyId', isEqualTo: partyId)
          .where('userId', isEqualTo: _userId)
          .where('date', isEqualTo: Timestamp.fromDate(normalizedDate))
          .get();

      final completionMap = <String, bool>{};
      for (final doc in snapshot.docs) {
        final completion = GoalCompletion.fromFirestore(doc);
        completionMap[completion.goalId] = completion.completed;
      }

      return completionMap;
    } catch (e) {
      debugPrint('Error getting completions for date: $e');
      return {};
    }
  }

  /// Delete a goal
  Future<bool> deleteGoal(String goalId, String partyId) async {
    try {
      await _firestore.collection('goals').doc(goalId).update({'isActive': false});
      await NotificationService.instance.cancelGoalReminder(goalId);
      
      _goalsByParty[partyId]?.removeWhere((g) => g.id == goalId);
      notifyListeners();
      
      return true;
    } catch (e) {
      debugPrint('Error deleting goal: $e');
      _error = 'Failed to delete goal';
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
