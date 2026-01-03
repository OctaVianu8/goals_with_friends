import 'package:cloud_firestore/cloud_firestore.dart';

class GoalCompletion {
  final String id;
  final String goalId;
  final String partyId;
  final String userId;
  final DateTime date; // Date only (time is midnight)
  final bool completed;
  final String? proofPath; // Local file path
  final DateTime? completedAt;

  GoalCompletion({
    required this.id,
    required this.goalId,
    required this.partyId,
    required this.userId,
    required this.date,
    this.completed = false,
    this.proofPath,
    this.completedAt,
  });

  /// Get normalized date (midnight) for comparison
  static DateTime normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  factory GoalCompletion.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return GoalCompletion(
      id: doc.id,
      goalId: data['goalId'] ?? '',
      partyId: data['partyId'] ?? '',
      userId: data['userId'] ?? '',
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      completed: data['completed'] ?? false,
      proofPath: data['proofPath'],
      completedAt: (data['completedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'goalId': goalId,
      'partyId': partyId,
      'userId': userId,
      'date': Timestamp.fromDate(date),
      'completed': completed,
      'proofPath': proofPath,
      'completedAt': completedAt != null ? Timestamp.fromDate(completedAt!) : null,
    };
  }

  GoalCompletion copyWith({
    String? id,
    String? goalId,
    String? partyId,
    String? userId,
    DateTime? date,
    bool? completed,
    String? proofPath,
    DateTime? completedAt,
  }) {
    return GoalCompletion(
      id: id ?? this.id,
      goalId: goalId ?? this.goalId,
      partyId: partyId ?? this.partyId,
      userId: userId ?? this.userId,
      date: date ?? this.date,
      completed: completed ?? this.completed,
      proofPath: proofPath ?? this.proofPath,
      completedAt: completedAt ?? this.completedAt,
    );
  }
}
