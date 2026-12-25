import 'package:flutter/material.dart' as m;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' show GlyphIcon;

import 'app_glyphs.dart';

import 'package:prism_ui/prism_ui.dart' as p;

import '../model.dart';
import 'motion.dart';

const _weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
const _months = [
  'январь',
  'февраль',
  'март',
  'апрель',
  'май',
  'июнь',
  'июль',
  'август',
  'сентябрь',
  'октябрь',
  'ноябрь',
  'декабрь',
];

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

class WeekStrip extends StatelessWidget {
  const WeekStrip({super.key, required this.day, required this.onChanged});
  final DateTime day;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = p.Theme.of(context).colorScheme;
    final now = DateTime.now();
    final start = DateTime(day.year, day.month, day.day - day.weekday + 1);
    DateTime shift(int days) => DateTime(day.year, day.month, day.day + days);
    return MotionCard(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        children: [
          Row(
            children: [
              p.IconButton(
                onPressed: () => onChanged(shift(-7)),
                icon: const GlyphIcon(AppGlyphs.chevronBack, size: 20),
              ),
              Expanded(
                child: Center(
                  child: p.TextButton(
                    onPressed: () async {
                      final picked = await m.showDatePicker(
                        context: context,
                        initialDate: day,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) onChanged(picked);
                    },
                    child: Text('${_months[day.month - 1]} ${day.year}'),
                  ),
                ),
              ),
              p.IconButton(
                onPressed: () => onChanged(shift(7)),
                icon: const GlyphIcon(AppGlyphs.chevronForward, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final date = DateTime(
                        start.year,
                        start.month,
                        start.day + i,
                      );
                      final selected = sameDay(date, day);
                      final isToday = sameDay(date, now);
                      final foreground = selected ? s.onPrimary : s.onSurface;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Semantics(
                          label: dateLabel(date),
                          child: SpringPress(
                            selected: selected,
                            onTap: () => onChanged(date),
                            shape: continuous(18),
                            child: AnimatedContainer(
                              duration: motionDuration(context),
                              curve: Curves.easeOutCubic,
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: ShapeDecoration(
                                color: selected
                                    ? s.primary
                                    : const Color(0x00000000),
                                shape: continuous(18),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    _weekdays[i],
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: selected
                                          ? foreground
                                          : s.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    '${date.day}',
                                    style: TextStyle(
                                      color: foreground,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: figures,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Container(
                                    width: 4,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isToday
                                          ? (selected ? s.onPrimary : s.primary)
                                          : const Color(0x00000000),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class ProgressCard extends StatelessWidget {
  const ProgressCard({super.key, required this.done, required this.total});
  final int done, total;

  @override
  Widget build(BuildContext context) {
    final s = p.Theme.of(context).colorScheme;
    final fraction = total == 0 ? 0.0 : done / total;
    return MotionCard(
      radius: 32,
      padding: EdgeInsets.zero,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: continuous(32),
          gradient: RadialGradient(
            center: const Alignment(.76, .06),
            radius: .74,
            colors: [
              s.primary.withValues(alpha: .27),
              s.primary.withValues(alpha: 0),
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Прогресс дня',
                      style: TextStyle(
                        color: s.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: done.toDouble()),
                      duration: motionDuration(context, 450),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) => Text(
                        '${value.round()} / $total',
                        style: TextStyle(
                          color: s.onSurface,
                          fontSize: 38,
                          height: 1.05,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.6,
                          fontFeatures: figures,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      total == 0
                          ? 'Нет задач на этот день'
                          : done == total
                          ? 'Всё готово!'
                          : 'Осталось: ${total - done}',
                      style: TextStyle(color: s.onSurface),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              TweenAnimationBuilder<double>(
                tween: Tween(end: fraction),
                duration: motionDuration(context, 480),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => SizedBox(
                  height: 86,
                  width: 86,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      m.CircularProgressIndicator(
                        value: value,
                        strokeWidth: 8,
                        strokeCap: StrokeCap.round,
                        color: s.primary,
                        backgroundColor: s.onSurface.withValues(alpha: .12),
                        semanticsLabel: 'Выполнено',
                        semanticsValue: '${(fraction * 100).round()}%',
                      ),
                      Center(
                        child: Text(
                          '${(value * 100).round()}%',
                          style: TextStyle(
                            color: s.onSurface,
                            fontWeight: FontWeight.w800,
                            fontSize: 19,
                            fontFeatures: figures,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NextCard extends StatelessWidget {
  const NextCard({
    super.key,
    required this.title,
    required this.subtitle,
    this.onTap,
    required this.icon,
  });
  final String title, subtitle;
  final Widget icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = p.Theme.of(context).colorScheme;
    return MotionCard(
      radius: 32,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Row(
        children: [
          if (MediaQuery.sizeOf(context).width < 700)
            Container(
              width: 50,
              height: 50,
              decoration: ShapeDecoration(
                color: s.primaryContainer,
                shape: continuous(17),
              ),
              child: icon,
            ),
          if (MediaQuery.sizeOf(context).width < 700) const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Следующее',
                  style: TextStyle(color: s.onSurfaceVariant, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: s.onSurfaceVariant,
                    fontSize: 13,
                    fontFeatures: figures,
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null)
            GlyphIcon(
              AppGlyphs.chevronForward,
              size: 19,
              color: s.onSurfaceVariant,
            ),
        ],
      ),
    );
  }
}

class ResponsiveCards extends StatelessWidget {
  const ResponsiveCards({
    super.key,
    required this.children,
    this.minWidth = 280,
    this.gap = 12,
  });
  final List<Widget> children;
  final double minWidth, gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final count = ((constraints.maxWidth + gap) / (minWidth + gap))
          .floor()
          .clamp(1, 3);
      final width = (constraints.maxWidth - gap * (count - 1)) / count;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}
