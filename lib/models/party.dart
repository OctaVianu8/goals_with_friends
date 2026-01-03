import 'package:cloud_firestore/cloud_firestore.dart';

class Party {
  final String id;
  final String name;
  final String code; // 6-char join code
  final String createdBy;
  final DateTime createdAt;
  final List<String> memberIds;

  Party({
    required this.id,
    required this.name,
    required this.code,
    required this.createdBy,
    required this.createdAt,
    this.memberIds = const [],
  });

  factory Party.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Party(
      id: doc.id,
      name: data['name'] ?? '',
      code: data['code'] ?? '',
      createdBy: data['createdBy'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      memberIds: List<String>.from(data['memberIds'] ?? []),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'code': code,
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      'memberIds': memberIds,
    };
  }

  Party copyWith({
    String? id,
    String? name,
    String? code,
    String? createdBy,
    DateTime? createdAt,
    List<String>? memberIds,
  }) {
    return Party(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      memberIds: memberIds ?? this.memberIds,
    );
  }
}
