import '../../../../core/widgets/planner_components.dart';
import '../widgets/planner_pickers.dart';
import '../../../locations/presentation/pages/saved_locations_page.dart';
import '../../../alerts/planner_reminders.dart' show malaysiaNow;

import 'dart:io';

import '../../../locations/presentation/pages/map_pin_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../app/app_theme.dart';
import '../../data/models/task_model.dart' as model;
import 'location_picker_screen.dart';
import '../../data/repositories/task_store.dart';
import '../../data/repositories/live_planner.dart';

class AddTaskScreen extends StatefulWidget {
  final model.Task? task; // null = add, non-null with id = edit
  final TaskStore? store;
  const AddTaskScreen({super.key, this.store, this.task});

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen> {
  late final List<model.Subtask> _subtasks;
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;

  // 'routine' or 'deadline'
  String _entryType = 'deadline';
  String _selectedCategory = 'Study';
  String _selectedPriority = 'medium';
  DateTime _selectedDate = malaysiaNow();
  TimeOfDay? _dueTime;
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 11, minute: 0);

  // Repeat options for Routine: 'never', 'daily', 'weekdays' (weekly)
  DateTime? _repeatUntil;
  String _repeatRule = 'never';
  Set<int> _selectedWeekdays = {1}; // Monday=1 .. Sunday=7

  // Reminder options: null (Off), 15, or 30
  int? _reminderMinutes = 30;

  String? _facilityId;
  String? _locationName;
  double? _latitude;
  double? _longitude;
  String? _photoPath;

  final List<String> _categories = [
    'Study',
    'Assignment',
    'Health',
    'Personal',
  ];

  bool get isEditing => widget.task != null && widget.task!.id != null;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.task?.title ?? '');
    _descriptionController = TextEditingController(
      text: widget.task?.description ?? '',
    );

    final existing = widget.task;
    _subtasks = [...?existing?.subtasks];
    final store = widget.store;
    if (existing?.id == null && store != null) {
      _reminderMinutes = store.notificationsEnabled
          ? store.defaultReminderMinutes
          : null;
    }
    if (existing != null) {
      _entryType = existing.type;
      _selectedCategory = _categories.contains(existing.category)
          ? existing.category
          : 'Study';
      _selectedPriority = existing.priority;
      _selectedDate = DateTime(
        existing.dueDate.year,
        existing.dueDate.month,
        existing.dueDate.day,
      );

      final due = existing.dueTime;
      if (due != null) _dueTime = TimeOfDay(hour: due.hour, minute: due.minute);
      if (existing.startTime != null) {
        _startTime = TimeOfDay(
          hour: existing.startTime!.hour,
          minute: existing.startTime!.minute,
        );
      }
      if (existing.endTime != null) {
        _endTime = TimeOfDay(
          hour: existing.endTime!.hour,
          minute: existing.endTime!.minute,
        );
      }

      _repeatUntil = existing.repeatUntil;
      _repeatRule = existing.repeatRule ?? 'never';
      if (existing.weekdays.isNotEmpty) {
        _selectedWeekdays = existing.weekdays.toSet();
      } else {
        _selectedWeekdays = {_selectedDate.weekday};
      }

      if (existing.id != null) {
        _reminderMinutes =
            existing.reminderMinutes ?? (existing.reminderEnabled ? 15 : null);
      }
      _facilityId = existing.facilityId;
      _locationName = existing.locationName;
      _latitude = existing.latitude;
      _longitude = existing.longitude;
      _photoPath = existing.photoPath;
    } else {
      _selectedWeekdays = {_selectedDate.weekday};
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Task' : 'Add New Task'),
        backgroundColor: AppColors.surface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: PlannerButton(
                onPressed: _saveTask,
                child: Text(
                  isEditing
                      ? 'Update Task'
                      : (_entryType == 'routine'
                            ? 'Save Routine Activity'
                            : 'Save Deadline Task'),
                ),
              ),
            ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isEditing) ...[
                _buildEntryTypeSwitcher(),
                const SizedBox(height: 20),
              ],

              _buildSectionLabel(
                _entryType == 'routine' ? 'ROUTINE TITLE' : 'TASK TITLE',
              ),
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  hintText: _entryType == 'routine'
                      ? 'e.g. Monday study'
                      : 'e.g. Submit report',
                  prefixIcon: const Icon(
                    Icons.task_alt_outlined,
                    color: AppColors.textHint,
                  ),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Title is required'
                    : null,
              ),
              const SizedBox(height: 18),

              _buildSectionLabel('DESCRIPTION'),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Add notes or details about this task...',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 18),

              _buildSectionLabel('SUBTASKS (OPTIONAL)'),
              for (final item in _subtasks)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.title),
                  leading: const Icon(Icons.checklist_rounded),
                  onTap: () => _editSubtask(item),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Rename subtask',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _editSubtask(item),
                      ),
                      IconButton(
                        tooltip: 'Remove subtask',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _subtasks.remove(item)),
                      ),
                    ],
                  ),
                ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: const Color(0xff064e3b),
                  minimumSize: const Size(0, 44),
                ),
                onPressed: _subtasks.length < 50
                    ? () => _editSubtask(null)
                    : null,
                icon: const Icon(Icons.add),
                label: Text(
                  _subtasks.length < 50 ? 'Add subtask' : '50 subtask limit',
                ),
              ),
              const SizedBox(height: 18),

              _buildSectionLabel('CATEGORY'),
              _buildCategorySelector(),
              const SizedBox(height: 18),

              _buildSectionLabel('PRIORITY LEVEL'),
              _buildPrioritySelector(),
              const SizedBox(height: 18),

              if (_entryType == 'routine') ...[
                _buildSectionLabel('TIME'),
                Row(
                  children: [
                    Expanded(
                      child: _buildTimeBox(
                        label: 'Start Time',
                        time: _startTime,
                        onTap: () => _pickCustomTime(isStart: true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildTimeBox(
                        label: 'End Time',
                        time: _endTime,
                        onTap: () => _pickCustomTime(isStart: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _buildSectionLabel('REPEAT'),
                _buildRepeatSelector(),
                if (_repeatRule == 'weekdays') ...[
                  const SizedBox(height: 14),
                  _buildSectionLabel('REPEAT DAYS'),
                  _buildWeekdaySelector(),
                ],
                const SizedBox(height: 14),
                _buildSectionLabel(
                  _repeatRule == 'never' ? 'DATE' : 'STARTS FROM',
                ),
                _buildDatePicker(),
                if (_repeatRule != 'never') ...[
                  const SizedBox(height: 14),
                  _buildSectionLabel('REPEAT UNTIL (OPTIONAL)'),
                  _buildDatePicker(end: true),
                ],
              ] else ...[
                _buildSectionLabel('DUE DATE'),
                _buildDatePicker(),
                const SizedBox(height: 10),
                Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  child: ListTile(
                    leading: const Icon(
                      Icons.schedule,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      _dueTime == null
                          ? 'Add due time (optional)'
                          : 'Due at ${_dueTime!.format(context)} MYT',
                    ),
                    subtitle: _dueTime == null
                        ? const Text('Reminders use 11:59 PM MYT by default')
                        : null,
                    trailing: _dueTime == null
                        ? null
                        : IconButton(
                            tooltip: 'Clear due time',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() => _dueTime = null),
                          ),
                    onTap: () async {
                      final picked = await plannerTime(
                        context: context,
                        helpText: 'Due time (MYT)',
                        initialTime:
                            _dueTime ?? const TimeOfDay(hour: 15, minute: 0),
                      );
                      if (mounted && picked != null) {
                        setState(() => _dueTime = picked);
                      }
                    },
                  ),
                ),
              ],
              const SizedBox(height: 18),

              _buildSectionLabel('REMINDER'),
              _buildReminderSelector(),
              const SizedBox(height: 18),

              _buildLocationPicker(),
              const SizedBox(height: 12),

              _buildPhotoPicker(),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEntryTypeSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: isEditing
                  ? null
                  : () => setState(() => _entryType = 'routine'),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _entryType == 'routine'
                      ? AppColors.primary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Routine Activity',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _entryType == 'routine'
                        ? Colors.white
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: isEditing
                  ? null
                  : () => setState(() => _entryType = 'deadline'),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _entryType == 'deadline'
                      ? AppColors.primary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Deadline Task',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _entryType == 'deadline'
                        ? Colors.white
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label[0] + label.substring(1).toLowerCase(),
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
          letterSpacing: 0,
        ),
      ),
    );
  }

  Widget _buildCategorySelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _categories.map((cat) {
        final isSelected = _selectedCategory == cat;
        return GestureDetector(
          onTap: () => setState(() => _selectedCategory = cat),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primary : AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected
                    ? AppColors.primary
                    : AppColors.textHint.withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              cat,
              style: TextStyle(
                color: isSelected ? Colors.white : AppColors.textSecondary,
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPrioritySelector() {
    final priorities = [
      ('high', AppColors.error),
      ('medium', AppColors.warning),
      ('low', AppColors.success),
    ];

    return Row(
      children: priorities.map((p) {
        final (value, color) = p;
        final isSelected = _selectedPriority == value;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => setState(() => _selectedPriority = value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: isSelected ? 0.16 : 0.075),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? color
                        : AppColors.textHint.withValues(alpha: 0.3),
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(
                      isSelected ? Icons.check_circle : Icons.circle,
                      size: isSelected ? 15 : 9,
                      color: isSelected
                          ? Color.lerp(color, Colors.black, 0.42)
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      value[0].toUpperCase() + value.substring(1),
                      style: TextStyle(
                        color: isSelected
                            ? Color.lerp(color, Colors.black, 0.42)
                            : AppColors.textSecondary,
                        fontSize: 13,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRepeatSelector() {
    final options = [
      ('never', 'Never'),
      ('daily', 'Daily'),
      ('weekdays', 'Weekly'),
    ];
    return Row(
      children: options.map((opt) {
        final (val, label) = opt;
        final isSelected = _repeatRule == val;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => setState(() => _repeatRule = val),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primaryLight
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primary
                        : const Color(0xFFE5E7EB),
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected
                        ? FontWeight.w600
                        : FontWeight.normal,
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildWeekdaySelector() {
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(7, (i) {
        final day = i + 1;
        final isSelected = _selectedWeekdays.contains(day);
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  if (isSelected && _selectedWeekdays.length > 1) {
                    _selectedWeekdays.remove(day);
                  } else {
                    _selectedWeekdays.add(day);
                  }
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primary
                        : const Color(0xFFE5E7EB),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildDatePicker({bool end = false}) {
    final date = end ? _repeatUntil : _selectedDate;
    return GestureDetector(
      onTap: () => _pickDate(end: end),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              size: 16,
              color: AppColors.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                date == null
                    ? 'No end date'
                    : '${date.day} ${_monthName(date.month)} ${date.year}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (end && date != null)
              IconButton(
                tooltip: 'Clear end date',
                onPressed: () => setState(() => _repeatUntil = null),
                icon: const Icon(Icons.close, size: 18),
                constraints: const BoxConstraints(),
                padding: EdgeInsets.zero,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeBox({
    required String label,
    required TimeOfDay time,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(
                  Icons.access_time,
                  size: 15,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  time.format(context),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReminderSelector() {
    final options = <(int?, String)>[
      (null, 'Off'),
      (15, '15 min'),
      (30, '30 min'),
    ];
    return Row(
      children: options.map((opt) {
        final (val, label) = opt;
        final isSelected = _reminderMinutes == val;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => setState(() => _reminderMinutes = val),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primaryLight
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primary
                        : const Color(0xFFE5E7EB),
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected
                        ? FontWeight.w600
                        : FontWeight.normal,
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLocationPicker() {
    return GestureDetector(
      onTap: _pickLocation,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.location_on_outlined,
              color: AppColors.primary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _locationName ?? 'Attach Location',
                style: TextStyle(
                  fontSize: 14,
                  color: _locationName != null
                      ? AppColors.textPrimary
                      : AppColors.textHint,
                ),
              ),
            ),
            if (_locationName != null)
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => setState(() {
                  _facilityId = null;
                  _locationName = null;
                  _latitude = null;
                  _longitude = null;
                }),
              )
            else
              Text(
                'Optional',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textHint.withValues(alpha: 0.7),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoPicker() {
    return GestureDetector(
      onTap: _pickPhoto,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: _photoPath != null
            ? Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(_photoPath!),
                      errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Photo attached',
                      style: TextStyle(fontSize: 14),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _photoPath = null),
                  ),
                ],
              )
            : Row(
                children: [
                  const Icon(
                    Icons.photo_camera_outlined,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Attach Photo / Note',
                      style: TextStyle(fontSize: 14, color: AppColors.textHint),
                    ),
                  ),
                  Text(
                    'Optional',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textHint.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Future<void> _pickDate({bool end = false}) async {
    final start = DateUtils.dateOnly(_selectedDate);
    final initial = end ? (_repeatUntil ?? start) : start;
    final first = malaysiaNow().subtract(const Duration(days: 365));
    final last = malaysiaNow().add(const Duration(days: 365 * 2));
    final picked = await plannerDate(
      tasks: (widget.store ?? TaskStore.instance).tasks,
      monday: (widget.store ?? TaskStore.instance).weekStartsMonday,
      context: context,
      helpText: end ? 'Repeat until (inclusive)' : null,
      initialDate: initial,
      firstDate: end ? start : (start.isBefore(first) ? start : first),
      lastDate: initial.isAfter(last) ? initial : last,
    );
    if (!mounted || picked == null) return;
    setState(() {
      if (end) {
        _repeatUntil = picked;
        return;
      }
      _selectedDate = picked;
      if (_repeatUntil?.isBefore(picked) ?? false) {
        _repeatUntil = null;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('End date cleared because the new start is later.'),
          ),
        );
      }
    });
  }

  Future<void> _pickCustomTime({required bool isStart}) async {
    final picked = await plannerTime(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
    );
    if (mounted && picked != null) {
      setState(() {
        if (isStart) {
          _startTime = picked;
        } else {
          _endTime = picked;
        }
      });
    }
  }

  Future<void> _pickLocation() async {
    final store = widget.store;
    if (store is LivePlanner) {
      final source = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.add_location_alt_outlined),
                title: const Text('Pin on map'),
                subtitle: const Text('Choose a place without using GPS'),
                onTap: () => Navigator.pop(ctx, 'map'),
              ),
              ListTile(
                leading: const Icon(Icons.my_location),
                title: const Text('Nearby facilities'),
                subtitle: const Text('Search within 5 km using GPS'),
                onTap: () => Navigator.pop(ctx, 'gps'),
              ),
              ListTile(
                leading: const Icon(Icons.bookmark_border),
                title: const Text('Saved locations'),
                subtitle: const Text('Use a favourite without GPS'),
                onTap: () => Navigator.pop(ctx, 'saved'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || source == null) return;
      final pin = await Navigator.push<MapPin>(
        context,
        MaterialPageRoute(
          builder: (_) => source == 'saved'
              ? SavedLocationsPage(api: store.api)
              : MapPinPage(
                  api: store.api,
                  locateOnOpen: source == 'gps',
                  latitude: _latitude,
                  longitude: _longitude,
                  initialName: _locationName,
                  initialId: _facilityId,
                ),
        ),
      );
      if (mounted && pin != null) {
        setState(() {
          _facilityId = pin.id;
          _locationName = pin.name;
          _latitude = pin.point.latitude;
          _longitude = pin.point.longitude;
        });
        _feedback('Location added successfully.');
      }
      return;
    }
    final result = await Navigator.push<SelectedFacility>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(initialLocation: _locationName),
      ),
    );
    if (mounted && result != null) {
      setState(() {
        _locationName = result.name;
        _latitude = result.latitude;
        _longitude = result.longitude;
      });
      _feedback('Location added successfully.');
    }
  }

  void _feedback(String message, {bool error = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          content: Row(
            children: [
              Icon(
                error ? Icons.error_outline : Icons.check_circle_outline,
                color: Theme.of(context).colorScheme.onInverseSurface,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      );
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt, color: AppColors.primary),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library,
                color: AppColors.primary,
              ),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (!mounted || source == null) return;
    try {
      final img = await picker.pickImage(source: source);
      if (!mounted || img == null) return;
      setState(() => _photoPath = img.path);
      _feedback('Photo attached successfully.');
    } catch (_) {
      if (mounted) {
        _feedback(
          'Could not attach photo. Check permissions and try again.',
          error: true,
        );
      }
    }
  }

  Future<void> _editSubtask(model.Subtask? item) async {
    final form = GlobalKey<FormState>();
    var title = item?.title ?? '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) {
        void submit() {
          if (form.currentState!.validate()) {
            Navigator.pop(dialog, title.trim());
          }
        }

        return AlertDialog(
          scrollable: true,
          title: Text(item == null ? 'Add subtask' : 'Rename subtask'),
          content: Form(
            key: form,
            child: TextFormField(
              initialValue: title,
              autofocus: true,
              maxLength: 150,
              decoration: const InputDecoration(hintText: 'Subtask title'),
              onChanged: (text) => title = text,
              onFieldSubmitted: (_) => submit(),
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'Enter a subtask title'
                  : value!.trim().length > 150
                  ? 'Shorten this title'
                  : null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: submit,
              child: Text(item == null ? 'Add' : 'Save'),
            ),
          ],
        );
      },
    );
    if (!mounted || result == null) return;
    setState(() {
      if (item == null) {
        _subtasks.add(model.Subtask(result));
      } else {
        _subtasks[_subtasks.indexOf(item)] = item.renamed(result);
      }
    });
  }

  void _saveTask() {
    if (_formKey.currentState!.validate()) {
      final dateOnly = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
      );

      final isRoutine = _entryType == 'routine';
      if (isRoutine) {
        if (_repeatRule == 'weekdays' &&
            _repeatUntil != null &&
            !_selectedWeekdays.any((day) {
              final first = DateTime(
                dateOnly.year,
                dateOnly.month,
                dateOnly.day + (day - dateOnly.weekday + 7) % 7,
              );
              return !first.isAfter(_repeatUntil!);
            })) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Choose a repeat day within the date range.'),
            ),
          );
          return;
        }
        final startMins = _startTime.hour * 60 + _startTime.minute;
        final endMins = _endTime.hour * 60 + _endTime.minute;
        if (endMins <= startMins) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('End time must be after start time.')),
          );
          return;
        }
      }

      final sortedWeekdays = _selectedWeekdays.toList()..sort();

      final task = model.Task(
        id: widget.task?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
        subtasks: List.unmodifiable(_subtasks),
        checklistVersion: widget.task?.checklistVersion ?? 0,
        type: _entryType,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _selectedCategory,
        priority: _selectedPriority,
        dueDate: dateOnly,
        dueTime: isRoutine || _dueTime == null
            ? null
            : model.TimeOfDay(hour: _dueTime!.hour, minute: _dueTime!.minute),
        startTime: isRoutine
            ? model.TimeOfDay(hour: _startTime.hour, minute: _startTime.minute)
            : null,
        endTime: isRoutine
            ? model.TimeOfDay(hour: _endTime.hour, minute: _endTime.minute)
            : null,
        repeatRule: isRoutine ? _repeatRule : null,
        weekdays: isRoutine && _repeatRule == 'weekdays'
            ? sortedWeekdays
            : const [],
        isCompleted: widget.task?.isCompleted ?? false,
        completedDates: widget.task?.completedDates ?? const {},
        reminderEnabled: _reminderMinutes != null,
        reminderMinutes: _reminderMinutes,
        locationName: _locationName,
        facilityId: _facilityId,
        repeatUntil: isRoutine && _repeatRule != 'never' ? _repeatUntil : null,
        latitude: _latitude,
        longitude: _longitude,
        photoPath: _photoPath,
        isSynced: false,
      );

      Navigator.pop(context, task);
    }
  }

  String _monthName(int month) {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month];
  }
}
