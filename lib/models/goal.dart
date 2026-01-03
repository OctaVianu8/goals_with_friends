import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum GoalType {
  doSomething,  // Requires action (optionally with proof)
  dontDoSomething,  // Avoid doing something (self-reported)
}

class Goal {
  final String id;
  final String partyId;
  final String title;
  final String? description;
  final GoalType type;
  final bool requiresProof;
  final TimeOfDay? notificationTime;
  final String createdBy;
  final DateTime createdAt;
  final bool isActive;

  Goal({
    required this.id,
    required this.partyId,
    required this.title,
    this.description,
    required this.type,
    this.requiresProof = false,
    this.notificationTime,
    required this.createdBy,
    required this.createdAt,
    this.isActive = true,
  });

  factory Goal.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    TimeOfDay? notifTime;
    if (data['notificationHour'] != null && data['notificationMinute'] != null) {
      notifTime = TimeOfDay(
        hour: data['notificationHour'],
        minute: data['notificationMinute'],
      );
    }
    return Goal(
      id: doc.id,
      partyId: data['partyId'] ?? '',
      title: data['title'] ?? '',
      description: data['description'],
      type: data['type'] == 'dont' ? GoalType.dontDoSomething : GoalType.doSomething,
      requiresProof: data['requiresProof'] ?? false,
      notificationTime: notifTime,
      createdBy: data['createdBy'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isActive: data['isActive'] ?? true,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'partyId': partyId,
      'title': title,
      'description': description,
      'type': type == GoalType.dontDoSomething ? 'dont' : 'do',
      'requiresProof': requiresProof,
      'notificationHour': notificationTime?.hour,
      'notificationMinute': notificationTime?.minute,
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      'isActive': isActive,
    };
  }

  String get typeLabel => type == GoalType.doSomething ? 'DO' : "DON'T";
  
  String get typeEmoji => type == GoalType.doSomething ? '✅' : '🚫';

  Goal copyWith({
    String? id,
    String? partyId,
    String? title,
    String? description,
    GoalType? type,
    bool? requiresProof,
    TimeOfDay? notificationTime,
    String? createdBy,
    DateTime? createdAt,
    bool? isActive,
  }) {
    return Goal(
      id: id ?? this.id,
      partyId: partyId ?? this.partyId,
      title: title ?? this.title,
      description: description ?? this.description,
      type: type ?? this.type,
      requiresProof: requiresProof ?? this.requiresProof,
      notificationTime: notificationTime ?? this.notificationTime,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }
}
