/// Streak data with nickname based on streak length
class Streak {
  final int currentStreak;
  final int longestStreak;
  final DateTime? lastCompletedDate;

  Streak({
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.lastCompletedDate,
  });

  /// Get nickname based on current streak
  String get nickname {
    if (currentStreak >= 100) return 'Immortal';
    if (currentStreak >= 60) return 'Legend';
    if (currentStreak >= 30) return 'Superman';
    if (currentStreak >= 14) return 'Warrior';
    if (currentStreak >= 7) return 'Champion';
    if (currentStreak >= 3) return 'On Fire';
    return 'Newcomer';
  }

  /// Get emoji for nickname
  String get nicknameEmoji {
    if (currentStreak >= 100) return '🏆';
    if (currentStreak >= 60) return '👑';
    if (currentStreak >= 30) return '🦸';
    if (currentStreak >= 14) return '💪';
    if (currentStreak >= 7) return '⭐';
    if (currentStreak >= 3) return '🔥';
    return '🌱';
  }

  /// Full nickname with emoji
  String get fullNickname => '$nicknameEmoji $nickname';

  /// Check if streak is active (completed today or yesterday)
  bool get isActive {
    if (lastCompletedDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final lastDate = DateTime(
      lastCompletedDate!.year,
      lastCompletedDate!.month,
      lastCompletedDate!.day,
    );
    return lastDate == today || lastDate == yesterday;
  }
}

/// Streak milestones for UI display
class StreakMilestone {
  final int days;
  final String name;
  final String emoji;

  const StreakMilestone(this.days, this.name, this.emoji);

  static const List<StreakMilestone> milestones = [
    StreakMilestone(3, 'On Fire', '🔥'),
    StreakMilestone(7, 'Champion', '⭐'),
    StreakMilestone(14, 'Warrior', '💪'),
    StreakMilestone(30, 'Superman', '🦸'),
    StreakMilestone(60, 'Legend', '👑'),
    StreakMilestone(100, 'Immortal', '🏆'),
  ];
}
