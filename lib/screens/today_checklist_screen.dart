import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/goal.dart';
import '../providers/party_provider.dart';
import '../providers/goal_provider.dart';
import '../services/file_service.dart';
import '../theme/app_theme.dart';

class TodayChecklistScreen extends StatefulWidget {
  const TodayChecklistScreen({super.key});

  @override
  State<TodayChecklistScreen> createState() => _TodayChecklistScreenState();
}

class _TodayChecklistScreenState extends State<TodayChecklistScreen> {
  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final partyProvider = context.read<PartyProvider>();
    final goalProvider = context.read<GoalProvider>();
    final partyIds = partyProvider.parties.map((p) => p.id).toList();
    
    for (final partyId in partyIds) {
      await goalProvider.loadPartyGoals(partyId);
    }
    await goalProvider.loadTodayCompletions(partyIds);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Today's Checklist"),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadData,
          ),
        ],
      ),
      body: Consumer2<PartyProvider, GoalProvider>(
        builder: (context, partyProvider, goalProvider, _) {
          if (partyProvider.isLoading || goalProvider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          final partyIds = partyProvider.parties.map((p) => p.id).toList();
          
          // Get all DO type goals from all parties
          final allGoals = <MapEntry<String, Goal>>[];
          for (final partyId in partyIds) {
            final goals = goalProvider.goalsByParty[partyId] ?? [];
            for (final goal in goals) {
              allGoals.add(MapEntry(partyId, goal));
            }
          }

          if (allGoals.isEmpty) {
            return _EmptyChecklist();
          }

          // Separate DO and DON'T goals
          final doGoals = allGoals.where((e) => e.value.type == GoalType.doSomething).toList();
          final dontGoals = allGoals.where((e) => e.value.type == GoalType.dontDoSomething).toList();

          // Calculate progress for DO goals
          final completedCount = doGoals.where((e) => goalProvider.isGoalCompletedToday(e.value.id)).length;
          final progress = doGoals.isNotEmpty ? completedCount / doGoals.length : 0.0;

          return RefreshIndicator(
            onRefresh: _loadData,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Progress header
                _ProgressHeader(
                  completed: completedCount,
                  total: doGoals.length,
                  progress: progress,
                ),
                
                const SizedBox(height: 24),
                
                // DO Goals section
                if (doGoals.isNotEmpty) ...[
                  _SectionTitle(title: 'DO Today', emoji: '✅', count: doGoals.length),
                  const SizedBox(height: 12),
                  ...doGoals.map((entry) {
                    final party = partyProvider.getParty(entry.key);
                    return _GoalCheckItem(
                      goal: entry.value,
                      partyName: party?.name ?? 'Unknown',
                      isCompleted: goalProvider.isGoalCompletedToday(entry.value.id),
                      proofPath: goalProvider.getTodayCompletion(entry.value.id)?.proofPath,
                      onToggle: () => _toggleGoal(entry.value, entry.key),
                      onUploadProof: entry.value.requiresProof 
                          ? () => _uploadProof(entry.value, entry.key)
                          : null,
                    );
                  }),
                  const SizedBox(height: 24),
                ],
                
                // DON'T Goals section
                if (dontGoals.isNotEmpty) ...[
                  _SectionTitle(title: "DON'T Today", emoji: '🚫', count: dontGoals.length),
                  const SizedBox(height: 12),
                  ...dontGoals.map((entry) {
                    final party = partyProvider.getParty(entry.key);
                    return _DontGoalItem(
                      goal: entry.value,
                      partyName: party?.name ?? 'Unknown',
                      isCompleted: goalProvider.isGoalCompletedToday(entry.value.id),
                      onToggle: () => _toggleGoal(entry.value, entry.key),
                    );
                  }),
                ],
                
                const SizedBox(height: 40),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _toggleGoal(Goal goal, String partyId) async {
    final goalProvider = context.read<GoalProvider>();
    final isCompleted = goalProvider.isGoalCompletedToday(goal.id);
    
    if (isCompleted) {
      await goalProvider.uncompleteGoal(goal.id);
    } else {
      // If requires proof and not completed, show proof picker
      if (goal.requiresProof) {
        _uploadProof(goal, partyId);
      } else {
        await goalProvider.completeGoal(goalId: goal.id, partyId: partyId);
      }
    }
  }

  Future<void> _uploadProof(Goal goal, String partyId) async {
    final option = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Upload Proof',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.camera_alt_rounded, color: AppTheme.primary),
              ),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(context, 'camera_photo'),
            ),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.accent.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.videocam_rounded, color: AppTheme.accent),
              ),
              title: const Text('Record Video'),
              onTap: () => Navigator.pop(context, 'camera_video'),
            ),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.warning.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.photo_library_rounded, color: AppTheme.warning),
              ),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );

    if (option == null || !mounted) return;

    File? file;
    final fileService = FileService.instance;

    switch (option) {
      case 'camera_photo':
        file = await fileService.pickImage(fromCamera: true);
        break;
      case 'camera_video':
        file = await fileService.pickVideo(fromCamera: true);
        break;
      case 'gallery':
        file = await fileService.pickImage(fromCamera: false);
        break;
    }

    if (file != null && mounted) {
      final savedPath = await fileService.saveProofFile(
        file: file,
        goalId: goal.id,
        date: DateTime.now(),
      );

      await context.read<GoalProvider>().completeGoal(
        goalId: goal.id,
        partyId: partyId,
        proofPath: savedPath,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Proof uploaded! Goal completed 🎉'),
            backgroundColor: AppTheme.success,
          ),
        );
      }
    }
  }
}

class _EmptyChecklist extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppTheme.surfaceLight,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_circle_outline_rounded,
                size: 48,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'No Goals Yet',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Join a party and add some goals\nto see them here!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressHeader extends StatelessWidget {
  final int completed;
  final int total;
  final double progress;

  const _ProgressHeader({
    required this.completed,
    required this.total,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primary.withOpacity(0.15),
            AppTheme.accent.withOpacity(0.15),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$completed',
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
              Text(
                ' / $total',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            progress >= 1.0 ? 'All done! 🎉' : 'DO goals completed today',
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppTheme.surfaceLight,
              valueColor: AlwaysStoppedAnimation<Color>(
                progress >= 1.0 ? AppTheme.success : AppTheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String emoji;
  final int count;

  const _SectionTitle({
    required this.title,
    required this.emoji,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 20)),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: AppTheme.surfaceLight,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _GoalCheckItem extends StatelessWidget {
  final Goal goal;
  final String partyName;
  final bool isCompleted;
  final String? proofPath;
  final VoidCallback onToggle;
  final VoidCallback? onUploadProof;

  const _GoalCheckItem({
    required this.goal,
    required this.partyName,
    required this.isCompleted,
    this.proofPath,
    required this.onToggle,
    this.onUploadProof,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Checkbox
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: isCompleted ? AppTheme.success : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isCompleted ? AppTheme.success : AppTheme.border,
                    width: 2,
                  ),
                ),
                child: isCompleted
                    ? const Icon(Icons.check, color: Colors.white, size: 18)
                    : null,
              ),
              const SizedBox(width: 16),
              // Goal info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: isCompleted 
                            ? AppTheme.textSecondary 
                            : AppTheme.textPrimary,
                        decoration: isCompleted 
                            ? TextDecoration.lineThrough 
                            : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      partyName,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              // Proof indicator or upload button
              if (goal.requiresProof) ...[
                if (isCompleted && proofPath != null)
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.success.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.image,
                      color: AppTheme.success,
                      size: 20,
                    ),
                  )
                else if (!isCompleted)
                  TextButton.icon(
                    onPressed: onUploadProof,
                    icon: const Icon(Icons.camera_alt_rounded, size: 18),
                    label: const Text('Proof'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.primary,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DontGoalItem extends StatelessWidget {
  final Goal goal;
  final String partyName;
  final bool isCompleted;
  final VoidCallback onToggle;

  const _DontGoalItem({
    required this.goal,
    required this.partyName,
    required this.isCompleted,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Icon
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: isCompleted 
                      ? AppTheme.success.withOpacity(0.15)
                      : AppTheme.error.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    isCompleted ? '✅' : '🚫',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      partyName,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                isCompleted ? 'Avoided!' : 'Tap to confirm',
                style: TextStyle(
                  fontSize: 12,
                  color: isCompleted ? AppTheme.success : AppTheme.textSecondary,
                  fontWeight: isCompleted ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
