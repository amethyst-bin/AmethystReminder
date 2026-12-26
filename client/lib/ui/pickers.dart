import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/widgets.dart';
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
      icon: Icon(
        step < 0 ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
        size: 20,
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
                  child: Text(
                    '${const ['Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь', 'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь'][month.month - 1]} ${month.year} ▾',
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
          for (int i = 1 - offset; i <= 42 - offset; i += 7)
            Row(
              children: [
                for (int j = i; j < i + 7; j++)
                  Expanded(
                    child: j < 1 || j > days
                        ? const SizedBox(height: 40)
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
          height: 40,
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

  @override
  Widget build(BuildContext context) {
    final s = p.Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 356),
          child: Pane(
            radius: 32,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: s.surface.withValues(alpha: .62),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: s.onSurface.withValues(alpha: .09)),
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
                    if (widget.time)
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
                          Text(
                            ':',
                            style: TextStyle(fontSize: 28, color: s.primary),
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
                      )
                    else
                      calendar(s),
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
      height: 210,
      child: CupertinoPicker.builder(
        scrollController: controller,
        itemExtent: 44,
        childCount: widget.count,
        selectionOverlay: Container(
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: ShapeDecoration(
            shape: continuous(18),
            color: s.primary.withValues(alpha: .14),
          ),
        ),
        onSelectedItemChanged: (v) => widget.onChanged(v + widget.first),
        itemBuilder: (_, i) => Center(
          child: Text(
            '${i + widget.first}'.padLeft(2, '0'),
            style: TextStyle(
              fontSize: 26,
              fontFeatures: figures,
              color: s.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
