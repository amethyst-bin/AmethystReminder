import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/widgets.dart';
import 'package:flutter/material.dart' as m;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as p;

import '../model.dart';
import 'forms.dart';
import 'motion.dart';

Future<DateTime?> pickDate(BuildContext context, DateTime initial) =>
    p.showFloatingDialog<DateTime>(
      context: context,
      child: _Picker(initial: initial, time: false),
    );

Future<DateTime?> pickTime(BuildContext context, DateTime initial) =>
    p.showFloatingDialog<DateTime>(
      context: context,
      child: _Picker(initial: initial, time: true),
    );

class _Picker extends StatefulWidget {
  const _Picker({required this.initial, required this.time});
  final DateTime initial;
  final bool time;
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  late DateTime selected = widget.time
      ? widget.initial
      : DateTime(
          widget.initial.year.clamp(2020, 2100),
          widget.initial.month,
          widget.initial.day,
        );
  late DateTime month = DateTime(selected.year, selected.month);
  late int hour = selected.hour, minute = selected.minute;
  bool years = false;
  static const months = [
    'Январь',
    'Февраль',
    'Март',
    'Апрель',
    'Май',
    'Июнь',
    'Июль',
    'Август',
    'Сентябрь',
    'Октябрь',
    'Ноябрь',
    'Декабрь',
  ];

  Widget calendar(p.ColorScheme s) {
    final offset = month.weekday - 1;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final now = DateTime.now();
    Widget move(int step) => p.IconButton(
      onPressed: () {
        final next = DateTime(month.year, month.month + step);
        if (next.year >= 2020 && next.year <= 2100) {
          setState(() => month = next);
        }
      },
      icon: Semantics(
        label: step < 0 ? 'Предыдущий месяц' : 'Следующий месяц',
        child: Icon(
          step < 0 ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
          size: 20,
        ),
      ),
    );
    return Column(
      children: [
        Row(
          children: [
            move(-1),
            Expanded(
              child: Center(
                child: p.TextButton(
                  onPressed: () => setState(() => years = !years),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          '${months[month.month - 1]} ${month.year}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        years ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                        size: 16,
                        color: s.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            move(1),
          ],
        ),
        if (years)
          _Wheel(
            initial: month.year - 2020,
            count: 81,
            first: 2020,
            onChanged: (v) => setState(() => month = DateTime(v, month.month)),
          )
        else ...[
          Row(
            children: [
              for (final name in const [
                'Пн',
                'Вт',
                'Ср',
                'Чт',
                'Пт',
                'Сб',
                'Вс',
              ])
                Expanded(
                  child: Center(
                    child: Text(
                      name,
                      style: TextStyle(fontSize: 12, color: s.onSurfaceVariant),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (int i = 1 - offset; i <= days; i += 7)
            Row(
              children: [
                for (int j = i; j < i + 7; j++)
                  Expanded(
                    child: j < 1 || j > days
                        ? const SizedBox(height: 46)
                        : dayButton(
                            DateTime(month.year, month.month, j),
                            now,
                            s,
                          ),
                  ),
              ],
            ),
        ],
      ],
    );
  }

  Widget dayButton(DateTime date, DateTime now, p.ColorScheme s) {
    bool matches(DateTime d) =>
        d.year == date.year && d.month == date.month && d.day == date.day;
    final active = matches(selected);
    return Semantics(
      label: dateLabel(date),
      child: SpringPress(
        selected: active,
        onTap: () => setState(() => selected = date),
        child: AnimatedContainer(
          duration: motionDuration(context, 150),
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? s.primary : null,
            border: matches(now) ? Border.all(color: s.primary) : null,
          ),
          child: Text(
            '${date.day}',
            style: TextStyle(
              fontFeatures: figures,
              fontWeight: active || matches(now) ? FontWeight.bold : null,
              color: active
                  ? s.onPrimary
                  : matches(now)
                  ? s.primary
                  : s.onSurface,
            ),
          ),
        ),
      ),
    );
  }

  void selectTime(int h, int m) => setState(() {
    hour = h;
    minute = m;
    selected = DateTime(
      widget.initial.year,
      widget.initial.month,
      widget.initial.day,
      h,
      m,
    );
  });

  Widget timeWheels(p.ColorScheme s) {
    final label = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: s.onSurfaceVariant,
    );
    return Column(
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            for (final name in ['Часы', 'Минуты'])
              Expanded(
                child: Center(child: Text(name, style: label)),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: 52,
              decoration: ShapeDecoration(
                shape: continuous(
                  24,
                  side: BorderSide(color: s.primary.withValues(alpha: .24)),
                ),
                color: s.primary.withValues(alpha: .13),
              ),
            ),
            Row(
              key: ObjectKey(selected),
              children: [
                Expanded(
                  child: Semantics(
                    label: 'Часы',
                    child: _Wheel(
                      initial: hour,
                      count: 24,
                      onChanged: (v) => hour = v,
                    ),
                  ),
                ),
                Expanded(
                  child: Semantics(
                    label: 'Минуты',
                    child: _Wheel(
                      initial: minute,
                      count: 60,
                      onChanged: (v) => minute = v,
                    ),
                  ),
                ),
              ],
            ),
            IgnorePointer(
              child: Text(
                ':',
                style: TextStyle(
                  height: 1,
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: s.primary,
                ),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final h in [8, 12, 18])
              SpringPress(
                onTap: () => selectTime(h, 0),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: ShapeDecoration(
                    shape: continuous(24),
                    color: s.surfaceContainerHighest,
                  ),
                  child: Text(
                    "${h.toString().padLeft(2, '0')}:00",
                    style: TextStyle(
                      fontFeatures: figures,
                      fontWeight: FontWeight.w600,
                      color: s.onSurface,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = p.Theme.of(context).colorScheme;
    // Floating routes do not inherit the editor's Material text style.
    return m.Material(
      type: m.MaterialType.transparency,
      child: DefaultTextStyle(
        style: p.Theme.of(context).bodyTextStyle.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: s.onSurface,
          decoration: TextDecoration.none,
          fontFeatures: figures,
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 356),
              child: Pane(
                radius: 32,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: s.surface.withValues(alpha: .80),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(
                      color: s.onSurface.withValues(alpha: .09),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Icon(
                              widget.time
                                  ? LucideIcons.clock
                                  : LucideIcons.calendarDays,
                              color: s.primary,
                              size: 21,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                widget.time ? 'Время' : dateLabel(selected),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                            p.TextButton(
                              onPressed: () => setState(() {
                                final now = DateTime.now();
                                selected = now;
                                month = DateTime(now.year, now.month);
                                years = false;
                                hour = now.hour;
                                minute = now.minute;
                              }),
                              child: Text(widget.time ? 'Сейчас' : 'Сегодня'),
                            ),
                          ],
                        ),
                        if (widget.time) timeWheels(s) else calendar(s),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            p.TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Отмена'),
                            ),
                            SpringPress(
                              onTap: () {
                                if (years) {
                                  setState(() => years = false);
                                  return;
                                }
                                Navigator.pop(
                                  context,
                                  widget.time
                                      ? DateTime(
                                          widget.initial.year,
                                          widget.initial.month,
                                          widget.initial.day,
                                          hour,
                                          minute,
                                        )
                                      : DateTime(
                                          selected.year,
                                          selected.month,
                                          selected.day,
                                        ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                  horizontal: 20,
                                ),
                                decoration: ShapeDecoration(
                                  shape: continuous(24),
                                  color: s.primary,
                                ),
                                child: Text(
                                  years ? 'К месяцу' : 'Готово',
                                  style: TextStyle(
                                    color: s.onPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Wheel extends StatefulWidget {
  const _Wheel({
    required this.initial,
    required this.count,
    required this.onChanged,
    this.first = 0,
  });
  final int initial, count, first;
  final ValueChanged<int> onChanged;
  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  late int current = widget.initial;
  late final controller = FixedExtentScrollController(
    initialItem: widget.initial,
  );
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = p.Theme.of(context).colorScheme;
    return SizedBox(
      height: 232,
      child: CupertinoPicker.builder(
        scrollController: controller,
        itemExtent: 52,
        diameterRatio: 2.1,
        squeeze: 1.04,
        childCount: widget.count,
        selectionOverlay: widget.first == 0
            ? null
            : Container(
                decoration: ShapeDecoration(
                  shape: continuous(20),
                  color: s.primary.withValues(alpha: .15),
                ),
              ),
        onSelectedItemChanged: (v) {
          setState(() => current = v);
          widget.onChanged(v + widget.first);
        },
        itemBuilder: (_, i) => Center(
          child: Text(
            '${i + widget.first}'.padLeft(2, '0'),
            style: p.Theme.of(context).bodyTextStyle.copyWith(
              fontSize: current == i ? 31 : 23,
              fontFeatures: figures,
              color: current == i ? s.primary : s.onSurfaceVariant,
              fontWeight: current == i ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}
