import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/streak.dart';
import '../providers/auth_provider.dart';
import '../providers/party_provider.dart';
import '../providers/goal_provider.dart';
import '../theme/app_theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Streak? _overallStreak;
  bool _loadingStreak = true;

  @override
  void initState() {
    super.initState();
    _calculateOverallStreak();
  }

  Future<void> _calculateOverallStreak() async {
    final partyProvider = context.read<PartyProvider>();
    final goalProvider = context.read<GoalProvider>();
    
    int maxStreak = 0;
    int maxLongestStreak = 0;
    DateTime? lastCompleted;
    
    for (final party in partyProvider.parties) {
      final goals = goalProvider.goalsByParty[party.id] ?? [];
      for (final goal in goals) {
        final streak = await goalProvider.calculateStreak(goal.id);
        if (streak.currentStreak > maxStreak) {
          maxStreak = streak.currentStreak;
          lastCompleted = streak.lastCompletedDate;
        }
        if (streak.longestStreak > maxLongestStreak) {
          maxLongestStreak = streak.longestStreak;
        }
      }
    }
    
    if (mounted) {
      setState(() {
        _overallStreak = Streak(
          currentStreak: maxStreak,
          longestStreak: maxLongestStreak,
          lastCompletedDate: lastCompleted,
        );
        _loadingStreak = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => _showLogoutDialog(context),
          ),
        ],
      ),
      body: Consumer<AuthProvider>(
        builder: (context, auth, _) {
          final user = auth.user;
          if (user == null) {
            return const Center(child: CircularProgressIndicator());
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Profile header
                _ProfileHeader(
                  displayName: user.displayName,
                  email: user.email,
                  photoUrl: user.photoUrl,
                ),
                
                const SizedBox(height: 24),
                
                // Streak card
                _StreakCard(
                  streak: _overallStreak,
                  isLoading: _loadingStreak,
                  onRefresh: _calculateOverallStreak,
                ),
                
                const SizedBox(height: 24),
                
                // Milestones
                _MilestonesCard(currentStreak: _overallStreak?.currentStreak ?? 0),
                
                const SizedBox(height: 24),
                
                // Stats
                Consumer<PartyProvider>(
                  builder: (context, partyProvider, _) {
                    return _StatsCard(
                      partyCount: partyProvider.parties.length,
                      goalCount: context.read<GoalProvider>().goalsByParty.values
                          .fold(0, (sum, goals) => sum + goals.length),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              context.read<AuthProvider>().signOut();
            },
            style: TextButton.styleFrom(foregroundColor: AppTheme.error),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final String displayName;
  final String email;
  final String? photoUrl;

  const _ProfileHeader({
    required this.displayName,
    required this.email,
    this.photoUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CircleAvatar(
          radius: 50,
          backgroundColor: AppTheme.primary.withOpacity(0.2),
          backgroundImage: photoUrl != null ? NetworkImage(photoUrl!) : null,
          child: photoUrl == null
              ? Text(
                  displayName.isNotEmpty ? displayName[0].toUpperCase() : '?',
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                )
              : null,
        ),
        const SizedBox(height: 16),
        Text(
          displayName,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          email,
          style: TextStyle(
            fontSize: 14,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _StreakCard extends StatelessWidget {
  final Streak? streak;
  final bool isLoading;
  final VoidCallback onRefresh;

  const _StreakCard({
    required this.streak,
    required this.isLoading,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primary.withOpacity(0.2),
            AppTheme.accent.withOpacity(0.2),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          if (isLoading)
            const CircularProgressIndicator()
          else ...[
            Text(
              streak?.nicknameEmoji ?? '🌱',
              style: const TextStyle(fontSize: 48),
            ),
            const SizedBox(height: 8),
            Text(
              streak?.nickname ?? 'Newcomer',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _StreakStat(
                  value: streak?.currentStreak.toString() ?? '0',
                  label: 'Current Streak',
                  icon: Icons.local_fire_department_rounded,
                ),
                Container(
                  width: 1,
                  height: 40,
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  color: AppTheme.border,
                ),
                _StreakStat(
                  value: streak?.longestStreak.toString() ?? '0',
                  label: 'Best Streak',
                  icon: Icons.emoji_events_rounded,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StreakStat extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;

  const _StreakStat({
    required this.value,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppTheme.warning, size: 20),
            const SizedBox(width: 6),
            Text(
              value,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _MilestonesCard extends StatelessWidget {
  final int currentStreak;

  const _MilestonesCard({required this.currentStreak});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Milestones',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            ...StreakMilestone.milestones.map((milestone) {
              final isAchieved = currentStreak >= milestone.days;
              final progress = (currentStreak / milestone.days).clamp(0.0, 1.0);
              
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Text(
                      milestone.emoji,
                      style: TextStyle(
                        fontSize: 24,
                        color: isAchieved ? null : Colors.grey,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                milestone.name,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: isAchieved 
                                      ? AppTheme.textPrimary 
                                      : AppTheme.textSecondary,
                                ),
                              ),
                              Text(
                                '${milestone.days} days',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 6,
                              backgroundColor: AppTheme.surfaceLight,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                isAchieved ? AppTheme.success : AppTheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isAchieved) ...[
                      const SizedBox(width: 12),
                      const Icon(
                        Icons.check_circle,
                        color: AppTheme.success,
                        size: 20,
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  final int partyCount;
  final int goalCount;

  const _StatsCard({
    required this.partyCount,
    required this.goalCount,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Expanded(
              child: _StatItem(
                icon: Icons.group_rounded,
                value: partyCount.toString(),
                label: 'Parties',
              ),
            ),
            Container(
              width: 1,
              height: 50,
              color: AppTheme.border,
            ),
            Expanded(
              child: _StatItem(
                icon: Icons.flag_rounded,
                value: goalCount.toString(),
                label: 'Goals',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _StatItem({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: AppTheme.primary, size: 28),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}
