import 'package:material_ui/material_ui.dart';

import '../../../../app/app_theme.dart';
import '../../../../core/widgets/planner_components.dart';
import '../../../alerts/planner_reminders.dart' show malaysiaNow;
import '../../data/models/task_model.dart' show Task;

Widget _sheet(
  BuildContext context,
  String title,
  Widget content,
  String label,
  VoidCallback confirm,
) => SafeArea(
  top: false,
  child: SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 4,
          width: 38,
          decoration: BoxDecoration(
            color: const Color(0xffdbe0ec),
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            CloseButton(onPressed: () => Navigator.pop(context)),
          ],
        ),
        content,
        const SizedBox(height: 12),
        PlannerButton(onPressed: confirm, child: Text(label)),
      ],
    ),
  ),
);

Widget _choice(String label, bool selected, VoidCallback? action) => ChoiceChip(
  showCheckmark: false,
  padding: const EdgeInsets.symmetric(horizontal: 6),
  labelPadding: const EdgeInsets.symmetric(horizontal: 3),
  selected: selected,
  onSelected: action == null ? null : (_) => action(),
  backgroundColor: AppColors.background,
  selectedColor: AppColors.primaryLight,
  side: BorderSide(color: selected ? AppColors.primary : Colors.transparent),
  label: Text(
    label,
    style: TextStyle(
      fontFamily: "Poppins",
      fontSize: 11,
      color: action == null
          ? AppColors.textHint
          : selected
          ? AppColors.primaryDark
          : AppColors.textPrimary,
    ),
  ),
);

Future<DateTime?> plannerDate({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
  required List<Task> tasks,
  required bool monday,
}) {
  var selected = DateUtils.dateOnly(initialDate);
  var month = DateTime(selected.year, selected.month);
  final today = DateUtils.dateOnly(malaysiaNow());
  bool valid(DateTime date) =>
      !date.isBefore(DateUtils.dateOnly(firstDate)) &&
      !date.isAfter(DateUtils.dateOnly(lastDate));
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        void choose(DateTime date) => update(() {
          selected = date;
          month = DateTime(date.year, date.month);
        });
        final offset = (month.weekday - (monday ? 1 : 0)) % 7;
        final count = DateUtils.getDaysInMonth(month.year, month.month);
        final locale = MaterialLocalizations.of(ctx);
        final next = DateTime(month.year, month.month + 1);
        Widget cell(int index) {
          final day = index - offset + 1;
          if (day < 1 || day > count) return const SizedBox.shrink();
          final date = DateTime(month.year, month.month, day);
          final active = date == selected;
          final marked = tasks.any((t) => t.occursOn(date));
          return Semantics(
            selected: active,
            label: locale.formatFullDate(date),
            child: InkWell(
              onTap: valid(date) ? () => choose(date) : null,
              child: Container(
                height: 40,
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: active ? AppColors.primary : null,
                  borderRadius: BorderRadius.circular(14),
                  border: date == today
                      ? Border.all(color: AppColors.primary)
                      : null,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Text(
                      '$day',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: active
                            ? Colors.white
                            : valid(date)
                            ? AppColors.textPrimary
                            : AppColors.textHint,
                      ),
                    ),
                    if (marked)
                      Positioned(
                        bottom: 3,
                        child: CircleAvatar(
                          radius: 2,
                          backgroundColor: active
                              ? Colors.white
                              : AppColors.success,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }

        return _sheet(
          ctx,
          helpText ?? 'Select Date',
          Column(
            children: [
              ColoredBox(
                color: AppColors.background,
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous month',
                      onPressed: valid(DateTime(month.year, month.month, 0))
                          ? () => update(
                              () =>
                                  month = DateTime(month.year, month.month - 1),
                            )
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final date = await showDatePicker(
                            context: ctx,
                            initialDate: month.isBefore(firstDate)
                                ? firstDate
                                : month,
                            firstDate: firstDate,
                            lastDate: lastDate,
                            initialEntryMode: DatePickerEntryMode.inputOnly,
                          );
                          if (ctx.mounted && date != null) choose(date);
                        },
                        child: Text(
                          locale.formatMonthYear(month),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next month',
                      onPressed: valid(next)
                          ? () => update(() => month = next)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (int i = 0; i < 7; i++)
                    Expanded(
                      child: Center(
                        child: Text(
                          const [
                            'SUN',
                            'MON',
                            'TUE',
                            'WED',
                            'THU',
                            'FRI',
                            'SAT',
                          ][(i + (monday ? 1 : 0)) % 7],
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              for (int row = 0; row < count + offset; row += 7)
                SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      for (int i = 0; i < 7; i++)
                        Expanded(child: cell(row + i)),
                    ],
                  ),
                ),
              Wrap(
                spacing: 5,
                children: [
                  for (final item in [
                    ('Today', 0),
                    ('Tomorrow', 1),
                    ('Next Week', 7),
                  ])
                    Builder(
                      builder: (_) {
                        final date = DateTime(
                          today.year,
                          today.month,
                          today.day + item.$2,
                        );
                        return _choice(
                          item.$1,
                          selected == date,
                          valid(date) ? () => choose(date) : null,
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
          'Confirm Date',
          () => Navigator.pop(ctx, selected),
        );
      },
    ),
  );
}

Future<TimeOfDay?> plannerTime({
  required BuildContext context,
  required TimeOfDay initialTime,
  String? helpText,
}) => showModalBottomSheet<TimeOfDay>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.white,
  builder: (_) => _TimeSheet(initialTime, helpText ?? 'Select Time'),
);

class _TimeSheet extends StatefulWidget {
  const _TimeSheet(this.initial, this.title);
  final TimeOfDay initial;
  final String title;
  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  late final hours = FixedExtentScrollController(
    initialItem: (widget.initial.hour + 11) % 12,
  );
  late final minutes = FixedExtentScrollController(
    initialItem: widget.initial.minute,
  );
  late bool pm = widget.initial.hour >= 12;
  late int hour = (widget.initial.hour + 11) % 12,
      minute = widget.initial.minute;
  int get value => (hour + 1) % 12 + (pm ? 12 : 0);
  @override
  void dispose() {
    hours.dispose();
    minutes.dispose();
    super.dispose();
  }

  Widget wheel(bool h) => Expanded(
    child: SizedBox(
      height: 144,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.primary),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          Semantics(
            label: h ? 'Hour' : 'Minute',
            child: ListWheelScrollView.useDelegate(
              controller: h ? hours : minutes,
              itemExtent: 48,
              physics: const FixedExtentScrollPhysics(),
              diameterRatio: 1.7,
              onSelectedItemChanged: (i) => setState(() {
                if (h) {
                  hour = i % 12;
                } else {
                  minute = i % 60;
                }
              }),
              childDelegate: ListWheelChildBuilderDelegate(
                // Repeat wheel labels through the 12/1 and 59/00 boundaries.
                builder: (_, index) {
                  final i = index % (h ? 12 : 60);
                  final active = i == (h ? hour : minute);
                  return Center(
                    child: Text(
                      (h ? i + 1 : i).toString().padLeft(2, '0'),
                      style: TextStyle(
                        fontSize: active ? 24 : 16,
                        fontWeight: active
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: active
                            ? AppColors.primaryDark
                            : AppColors.textSecondary,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => _sheet(
    context,
    widget.title,
    Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              wheel(true),
              const Text(
                ' : ',
                style: TextStyle(fontSize: 24, color: AppColors.primary),
              ),
              wheel(false),
              const SizedBox(width: 12),
              Column(
                children: [
                  for (final afternoon in [false, true])
                    _choice(
                      afternoon ? 'PM' : 'AM',
                      pm == afternoon,
                      () => setState(() => pm = afternoon),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 4,
          children: [
            for (final h in [9, 12, 15, 20])
              _choice(
                '${(h + 11) % 12 + 1}:00 ${h >= 12 ? "PM" : "AM"}',
                value == h && minute == 0,
                () {
                  setState(() {
                    pm = h >= 12;
                    hour = (h + 11) % 12;
                    minute = 0;
                  });
                  hours.jumpToItem(hour);
                  minutes.jumpToItem(0);
                },
              ),
          ],
        ),
      ],
    ),
    'Confirm Time',
    () => Navigator.pop(context, TimeOfDay(hour: value, minute: minute)),
  );
}
