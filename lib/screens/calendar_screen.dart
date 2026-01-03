import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import '../models/goal.dart';
import '../providers/party_provider.dart';
import '../providers/goal_provider.dart';
import '../theme/app_theme.dart';

class CalendarScreen extends StatefulWidget {
  final String partyId;

  const CalendarScreen({super.key, required this.partyId});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  String? _selectedGoalId; // null = all goals
  Map<DateTime, Map<String, bool>> _completionsCache = {};

  @override
  void initState() {
    super.initState();
    _loadCompletions();
  }

  Future<void> _loadCompletions() async {
    final goalProvider = context.read<GoalProvider>();
    
    // Load completions for the current month
    final firstDay = DateTime(_focusedDay.year, _focusedDay.month, 1);
    final lastDay = DateTime(_focusedDay.year, _focusedDay.month + 1, 0);
    
    for (var day = firstDay; day.isBefore(lastDay.add(const Duration(days: 1))); day = day.add(const Duration(days: 1))) {
      final completions = await goalProvider.getCompletionsForDate(widget.partyId, day);
      final normalizedDay = DateTime(day.year, day.month, day.day);
      _completionsCache[normalizedDay] = completions;
    }
    
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final party = context.read<PartyProvider>().getParty(widget.partyId);
    
    return Scaffold(
      appBar: AppBar(
        title: Text('${party?.name ?? "Party"} Calendar'),
      ),
      body: Consumer<GoalProvider>(
        builder: (context, goalProvider, _) {
          final goals = goalProvider.goalsByParty[widget.partyId] ?? [];
          
          return Column(
            children: [
              // Goal filter
              _GoalFilter(
                goals: goals,
                selectedGoalId: _selectedGoalId,
                onSelect: (goalId) {
                  setState(() => _selectedGoalId = goalId);
                },
              ),
              
              // Calendar
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _buildCalendar(goals),
                      const Divider(),
                      _buildDayDetails(goals, goalProvider),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCalendar(List<Goal> goals) {
    return TableCalendar(
      firstDay: DateTime.utc(2024, 1, 1),
      lastDay: DateTime.utc(2030, 12, 31),
      focusedDay: _focusedDay,
      selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
      onDaySelected: (selectedDay, focusedDay) {
        setState(() {
          _selectedDay = selectedDay;
          _focusedDay = focusedDay;
        });
      },
      onPageChanged: (focusedDay) {
        setState(() => _focusedDay = focusedDay);
        _loadCompletions();
      },
      calendarStyle: CalendarStyle(
        defaultTextStyle: const TextStyle(color: AppTheme.textPrimary),
        weekendTextStyle: const TextStyle(color: AppTheme.textPrimary),
        outsideTextStyle: TextStyle(color: AppTheme.textSecondary.withOpacity(0.5)),
        todayDecoration: BoxDecoration(
          color: AppTheme.primary.withOpacity(0.3),
          shape: BoxShape.circle,
        ),
        selectedDecoration: const BoxDecoration(
          color: AppTheme.primary,
          shape: BoxShape.circle,
        ),
      ),
      headerStyle: HeaderStyle(
        formatButtonVisible: false,
        titleCentered: true,
        titleTextStyle: const TextStyle(
          color: AppTheme.textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        leftChevronIcon: const Icon(Icons.chevron_left, color: AppTheme.textPrimary),
        rightChevronIcon: const Icon(Icons.chevron_right, color: AppTheme.textPrimary),
      ),
      daysOfWeekStyle: DaysOfWeekStyle(
        weekdayStyle: TextStyle(color: AppTheme.textSecondary),
        weekendStyle: TextStyle(color: AppTheme.textSecondary),
      ),
      calendarBuilders: CalendarBuilders(
        markerBuilder: (context, date, events) {
          final normalizedDate = DateTime(date.year, date.month, date.day);
          final completions = _completionsCache[normalizedDate];
          
          if (completions == null || completions.isEmpty) return null;
          
          // Filter by selected goal if any
          final relevantGoals = _selectedGoalId != null
              ? goals.where((g) => g.id == _selectedGoalId).toList()
              : goals;
          
          if (relevantGoals.isEmpty) return null;
          
          final completedCount = relevantGoals.where((g) => completions[g.id] == true).length;
          final totalCount = relevantGoals.length;
          
          if (completedCount == 0) return null;
          
          Color markerColor;
          if (completedCount == totalCount) {
            markerColor = AppTheme.success;
          } else if (completedCount > 0) {
            markerColor = AppTheme.warning;
          } else {
            markerColor = AppTheme.error;
          }
          
          return Positioned(
            bottom: 4,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: markerColor,
                shape: BoxShape.circle,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDayDetails(List<Goal> goals, GoalProvider goalProvider) {
    final normalizedDate = DateTime(_selectedDay.year, _selectedDay.month, _selectedDay.day);
    final completions = _completionsCache[normalizedDate] ?? {};
    
    final relevantGoals = _selectedGoalId != null
        ? goals.where((g) => g.id == _selectedGoalId).toList()
        : goals;
    
    final dateFormat = DateFormat('EEEE, MMMM d');
    
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            dateFormat.format(_selectedDay),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          
          if (relevantGoals.isEmpty)
            Text(
              'No goals to show',
              style: TextStyle(color: AppTheme.textSecondary),
            )
          else
            ...relevantGoals.map((goal) {
              final isCompleted = completions[goal.id] == true;
              return _DayGoalItem(
                goal: goal,
                isCompleted: isCompleted,
              );
            }),
          
          const SizedBox(height: 8),
          
          // Legend
          Wrap(
            spacing: 16,
            children: [
              _LegendItem(color: AppTheme.success, label: 'Complete'),
              _LegendItem(color: AppTheme.warning, label: 'Partial'),
              _LegendItem(color: AppTheme.textSecondary, label: 'Missed'),
            ],
          ),
        ],
      ),
    );
  }
}

class _GoalFilter extends StatelessWidget {
  final List<Goal> goals;
  final String? selectedGoalId;
  final Function(String?) onSelect;

  const _GoalFilter({
    required this.goals,
    required this.selectedGoalId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.border)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            _FilterChip(
              label: 'All Goals',
              isSelected: selectedGoalId == null,
              onTap: () => onSelect(null),
            ),
            const SizedBox(width: 8),
            ...goals.map((goal) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _FilterChip(
                label: goal.title,
                isSelected: selectedGoalId == goal.id,
                onTap: () => onSelect(goal.id),
                emoji: goal.typeEmoji,
              ),
            )),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final String? emoji;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.emoji,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary : AppTheme.surfaceLight,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppTheme.primary : AppTheme.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (emoji != null) ...[
              Text(emoji!, style: const TextStyle(fontSize: 14)),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: isSelected ? Colors.white : AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayGoalItem extends StatelessWidget {
  final Goal goal;
  final bool isCompleted;

  const _DayGoalItem({
    required this.goal,
    required this.isCompleted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: isCompleted 
                  ? AppTheme.success.withOpacity(0.15)
                  : AppTheme.textSecondary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Center(
              child: Icon(
                isCompleted ? Icons.check : Icons.close,
                size: 16,
                color: isCompleted ? AppTheme.success : AppTheme.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              goal.title,
              style: TextStyle(
                fontSize: 14,
                color: isCompleted ? AppTheme.textPrimary : AppTheme.textSecondary,
                fontWeight: isCompleted ? FontWeight.w500 : FontWeight.normal,
              ),
            ),
          ),
          Text(
            goal.typeEmoji,
            style: const TextStyle(fontSize: 16),
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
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
