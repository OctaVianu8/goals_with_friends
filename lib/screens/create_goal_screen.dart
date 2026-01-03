import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/goal.dart';
import '../providers/goal_provider.dart';
import '../theme/app_theme.dart';

class CreateGoalScreen extends StatefulWidget {
  final String partyId;

  const CreateGoalScreen({super.key, required this.partyId});

  @override
  State<CreateGoalScreen> createState() => _CreateGoalScreenState();
}

class _CreateGoalScreenState extends State<CreateGoalScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  
  GoalType _goalType = GoalType.doSomething;
  bool _requiresProof = false;
  TimeOfDay? _notificationTime;
  bool _isCreating = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _createGoal() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isCreating = true);

    final goal = await context.read<GoalProvider>().createGoal(
      partyId: widget.partyId,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim().isNotEmpty
          ? _descriptionController.text.trim()
          : null,
      type: _goalType,
      requiresProof: _requiresProof,
      notificationTime: _notificationTime,
    );

    if (!mounted) return;

    if (goal != null) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Goal created successfully!'),
          backgroundColor: AppTheme.success,
        ),
      );
    } else {
      setState(() => _isCreating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.read<GoalProvider>().error ?? 'Failed to create goal'),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  Future<void> _pickNotificationTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _notificationTime ?? const TimeOfDay(hour: 9, minute: 0),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            timePickerTheme: TimePickerThemeData(
              backgroundColor: AppTheme.surface,
            ),
          ),
          child: child!,
        );
      },
    );

    if (time != null) {
      setState(() => _notificationTime = time);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Goal'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Goal type selector
              const Text(
                'Goal Type',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _TypeOption(
                      icon: Icons.check_circle_rounded,
                      label: 'DO',
                      description: 'Something to do daily',
                      color: AppTheme.success,
                      isSelected: _goalType == GoalType.doSomething,
                      onTap: () => setState(() {
                        _goalType = GoalType.doSomething;
                      }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _TypeOption(
                      icon: Icons.block_rounded,
                      label: "DON'T",
                      description: 'Something to avoid',
                      color: AppTheme.error,
                      isSelected: _goalType == GoalType.dontDoSomething,
                      onTap: () => setState(() {
                        _goalType = GoalType.dontDoSomething;
                        _requiresProof = false;
                        _notificationTime = null;
                      }),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Goal title
              const Text(
                'Goal Title',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  hintText: _goalType == GoalType.doSomething
                      ? 'e.g., Do 100 push-ups'
                      : 'e.g., No junk food',
                  prefixIcon: const Icon(Icons.flag_rounded),
                ),
                textCapitalization: TextCapitalization.sentences,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a goal title';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 20),

              // Description (optional)
              const Text(
                'Description (Optional)',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  hintText: 'Add more details...',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
              ),

              // DO-specific options
              if (_goalType == GoalType.doSomething) ...[
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),

                // Requires proof toggle
                _OptionTile(
                  icon: Icons.camera_alt_rounded,
                  title: 'Requires Proof',
                  subtitle: 'Upload photo/video as proof of completion',
                  trailing: Switch(
                    value: _requiresProof,
                    onChanged: (value) => setState(() => _requiresProof = value),
                    activeColor: AppTheme.primary,
                  ),
                ),

                const SizedBox(height: 12),

                // Notification time
                _OptionTile(
                  icon: Icons.notifications_active_rounded,
                  title: 'Daily Reminder',
                  subtitle: _notificationTime != null
                      ? 'Reminder at ${_notificationTime!.format(context)}'
                      : 'No reminder set',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_notificationTime != null)
                        IconButton(
                          onPressed: () => setState(() => _notificationTime = null),
                          icon: const Icon(Icons.close, size: 20),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _pickNotificationTime,
                        child: Text(_notificationTime != null ? 'Change' : 'Set Time'),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 40),

              // Create button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isCreating ? null : _createGoal,
                  child: _isCreating
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Create Goal'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypeOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _TypeOption({
    required this.icon,
    required this.label,
    required this.description,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.15) : AppTheme.surfaceLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? color : AppTheme.border,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: isSelected ? color : AppTheme.textSecondary, size: 32),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isSelected ? color : AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              description,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;

  const _OptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.textSecondary),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}
