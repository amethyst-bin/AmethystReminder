import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart' as m;
import 'package:flutter/widgets.dart';
import 'ui/pickers.dart';
import 'ui/accent_picker.dart';
import 'ui/theme_preview.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as p;

import 'l10n.dart';
import 'background.dart';
import 'model.dart';
import 'notifications.dart';
import 'store.dart';
import 'ui/dashboard.dart';
import 'ui/motion.dart';
import 'ui/forms.dart';
import 'ui/app_glyphs.dart';

import 'package:prism_ui/icons/icons.dart' show Glyph, GlyphIcon;

const amethyst = Color(0xFF9568CE);
const icons = <String, IconData>{
  'bell': LucideIcons.bell,
  'pill': LucideIcons.pill,
  'heart': LucideIcons.heart,
  'sparkles': LucideIcons.sparkles,
  'book': LucideIcons.bookOpen,
  'coffee': LucideIcons.coffee,
  'water': LucideIcons.droplet,
  'work': LucideIcons.briefcase,
  'home': LucideIcons.house,
  'exercise': LucideIcons.dumbbell,
  'calendar': LucideIcons.calendar,
  'moon': LucideIcons.moon,
  'sun': LucideIcons.sun,
  'shopping': LucideIcons.shoppingBag,
  'pet': LucideIcons.pawPrint,
};
const glyphChoices = {
  'sparkles': AppGlyphs.sparkle,
  'sun': AppGlyphs.sun,
  'work': AppGlyphs.tools,
  'water': AppGlyphs.liquidGlass,
  'clock': AppGlyphs.clock,
  'target': AppGlyphs.target,
  'star': AppGlyphs.star,
  'bolt': AppGlyphs.bolt,
  'devices': AppGlyphs.devices,
  'camera': AppGlyphs.camera,
  'pin': AppGlyphs.pin,
  'lock': AppGlyphs.lock,
  'palette': AppGlyphs.palette,
  'puzzle': AppGlyphs.puzzle,
  'layers': AppGlyphs.layers,
  'power': AppGlyphs.power,
};
Widget reminderIcon(
  String id,
  Color color,
  double size, {
  bool selected = false,
}) {
  final glyph = glyphChoices[id];
  return glyph == null
      ? Icon(icons[id] ?? LucideIcons.bell, color: color, size: size)
      : Center(
          child: GlyphIcon(
            glyph,
            color: color,
            size: size,
            fill: selected ? 1 : 0,
          ),
        );
}

Widget groupIcon(Entry g) => reminderIcon(
  g.icon,
  Color(g.data['color'] as int? ?? amethyst.toARGB32()),
  18,
);
const colors = [
  amethyst,
  Color(0xFF76A5DC),
  Color(0xFF6EBAA0),
  Color(0xFFE59B73),
  Color(0xFFD98DAA),
  Color(0xFF94A2B0),
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = ReminderStore();
  final notifier = RemindersNotifier();
  try {
    await notifier.initialize();
    await store.open();
    try {
      await initializeBackgroundInbox();
    } catch (_) {
      /* foreground sync stays available */
    }
    runApp(ReminderApp(store: store, notifier: notifier));
  } catch (e) {
    runApp(
      m.MaterialApp(
        home: m.Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Не удалось открыть локальные данные. Файл не был перезаписан.\n$e',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ReminderApp extends StatelessWidget {
  const ReminderApp({super.key, required this.store, required this.notifier});
  final ReminderStore store;
  final RemindersNotifier notifier;
  // Stable theme objects prevent each sync tick from restarting theme motion.
  static final _themes = <(int, Brightness, String), p.ThemeData>{};
  p.ThemeData themeFor(Brightness brightness) {
    final key = (store.accentColor, brightness, store.font);
    // Limit the cache if a configuration file was manually customized.
    if (_themes.length > 16) _themes.clear();
    return _themes.putIfAbsent(
      key,
      () => p.ThemeData(
        fontFamily: store.font == ReminderStore.fonts.first ? null : store.font,
        colorScheme: p.ColorScheme.fromSeed(
          seedColor: Color(store.accentColor),
          style: p.ColorStyle.soft,
          brightness: brightness,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => p.PrismApp(
      title: 'Amethyst Reminder',
      debugShowCheckedModeBanner: false,
      textScale: store.textPercent == 0 ? null : store.textPercent / 100,
      liquidGlass: !store.glass
          ? null
          : store.ultra
          ? p.LiquidGlassQuality.ultra
          : p.LiquidGlassQuality.standard,
      theme: themeFor(Brightness.light),
      darkTheme: themeFor(Brightness.dark),
      themeMode: store.systemTheme
          ? p.ThemeMode.system
          : store.dark
          ? p.ThemeMode.dark
          : p.ThemeMode.light,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('en')],
      localizationsDelegates: const [
        PrismStringsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => p.ViewScope(
        size: MediaQuery.sizeOf(context),
        isMobile: MediaQuery.sizeOf(context).width < 700,
        child: m.Theme(
          data: m.ThemeData(
            colorScheme: m.ColorScheme.fromSeed(
              seedColor: Color(store.accentColor),
              brightness: p.Theme.of(context).brightness,
            ),
            useMaterial3: true,
            dialogTheme: m.DialogThemeData(shape: continuous(30)),
            inputDecorationTheme: m.InputDecorationThemeData(
              filled: true,
              border: m.OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          child: m.ScaffoldMessenger(child: child!),
        ),
      ),
      home: Home(store: store, notifier: notifier),
    ),
  );
}

class Home extends StatefulWidget {
  const Home({super.key, required this.store, required this.notifier});
  final ReminderStore store;
  final RemindersNotifier notifier;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  ReminderStore get store => widget.store;
  RemindersNotifier get notifier => widget.notifier;
  DateTime day = DateTime.now();
  late DateTime lastToday;

  String page = 'today';
  String? group;
  String search = '';
  Timer? timer;
  bool ticking = false, tickRequested = false;
  bool showDone = true;
  @override
  void initState() {
    super.initState();
    lastToday = day;
    WidgetsBinding.instance.addObserver(this);
    store.addListener(_changed);
    timer = Timer.periodic(const Duration(seconds: 15), (_) => _tick());
    unawaited(_tick());
  }

  @override
  void dispose() {
    timer?.cancel();
    store.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_tick());
  }

  void _changed() {
    if (mounted) {
      setState(() {
        if (group != null && store.entries[group]?.deleted != false) {
          group = null;
        }
      });
    }
  }

  Future<void> _tick() async {
    final today = DateTime.now();
    if (!sameDay(lastToday, today)) {
      if (sameDay(day, lastToday) && mounted) setState(() => day = today);
      lastToday = today;
    }
    if (ticking) {
      tickRequested = true;
      return;
    }
    ticking = true;
    try {
      try {
        await store.importBackgroundInbox();
      } catch (_) {
        // A damaged background cache must never block the full exchange.
      }
      await store.sync();
      await notifier.update(store);
    } catch (e) {
      if (mounted) setState(() => store.status = 'Ошибка синхронизации: $e');
    } finally {
      ticking = false;
      if (mounted && tickRequested) {
        tickRequested = false;
        unawaited(_tick());
      }
      if (mounted) setState(() {});
    }
  }

  Future<void> action(Future<void> Function() f) async {
    try {
      await f();
      unawaited(_tick());
      await notifier.update(store);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        m.ScaffoldMessenger.of(context).showSnackBar(
          m.SnackBar(content: Text('Не удалось выполнить действие: $e')),
        );
      }
    }
  }

  p.ColorScheme get scheme => p.Theme.of(context).colorScheme;
  TextStyle get muted =>
      TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);
  static const subpages = {'devices', 'appearance', 'alerts', 'privacy'};
  void go(String value) {
    if (value == page) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      page = value;
      group = null;
      search = '';
    });
  }

  Future<void> editReminder([Entry? e]) async {
    if (store.groups.isEmpty) {
      await editGroup();
      if (store.groups.isEmpty) return;
    }
    if (!mounted) return;
    final result = await showEditor<Entry>(
      context,
      (_) => ReminderEditor(
        groups: store.groups,
        existing: e,
        initialGroup: group,
        zone: notifier.zone,
        initialDay: day,
      ),
    );
    if (result != null) await action(() => store.change(result));
  }

  Future<void> editGroup([Entry? e]) async {
    final result = await showEditor<Entry>(
      context,
      (_) => GroupEditor(existing: e, paired: store.paired),
    );
    if (result != null) await action(() => store.change(result));
  }

  Future<void> remove(Entry e) async {
    final yes = await p.showFloatingDialog<bool>(
      context: context,
      child: p.AlertDialog(
        title: 'Удалить «${e.title}»?',
        destructive: true,
        actions: [
          p.TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          p.TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
        child: Text(
          e.kind == 'group'
              ? 'Напоминания этой группы также будут удалены.'
              : 'Это удалит расписание напоминания.',
        ),
      ),
    );
    if (yes == true) {
      await action(() => store.delete(e));
      if (e.kind == 'group' && group == e.id && mounted) {
        setState(() => group = null);
      }
    }
  }

  Future<void> copyGroup(Entry e) async {
    final yes = await p.showFloatingDialog<bool>(
      context: context,
      child: p.AlertDialog(
        title: e.shared
            ? 'Создать локальную копию?'
            : 'Копировать группу на сервер?',
        actions: [
          p.TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          p.TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Копировать'),
          ),
        ],
        child: Text(
          e.shared
              ? 'Копия будет храниться только здесь. Оригинал и его история останутся на сервере.'
              : 'Названия, заметки и расписания копии станут доступны всем доверенным устройствам. История выполнения останется в оригинале.',
        ),
      ),
    );
    if (yes == true) {
      await action(() async {
        final id = await store.copyGroup(e);
        if (mounted) setState(() => group = id);
      });
    }
  }

  bool expanded = false;
  static const destinations = [
    ('today', 'Сегодня', AppGlyphs.dashboard),
    ('all', 'Группы', AppGlyphs.profiles),
    ('settings', 'Настройки', AppGlyphs.settings),
  ];
  int get selected => destinations.indexWhere(
    (item) => item.$1 == (subpages.contains(page) ? 'settings' : page),
  );
  void navigate(int i) => go(destinations[i].$1);
  Widget sidebar() {
    final bar = p.NavigationSidebar(
      destinations: [
        for (final item in destinations)
          p.SidebarDestination(glyph: item.$3, label: item.$2),
      ],
      selectedIndex: selected,
      expanded: expanded,
      onSelected: navigate,
      onToggle: () => setState(() => expanded = !expanded),
    );
    if (!store.sidebarGlass || !store.glass) return bar;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Pane(radius: 24, child: bar),
    );
  }

  Widget bottomNav() => !store.floatingBar
      ? p.NavigationBar(
          destinations: [
            for (final item in destinations)
              p.NavigationDestination(
                icon: GlyphIcon(item.$3, size: 24),
                label: item.$2,
              ),
          ],
          selectedIndex: selected,
          onDestinationSelected: navigate,
        )
      : p.NavigationDock(
          destinations: [
            for (final item in destinations)
              p.NavigationDockDestination(glyph: item.$3, label: item.$2),
          ],
          selectedIndex: selected,
          onSelected: navigate,
        );
  Widget glassButton(
    String label,
    Glyph glyph,
    VoidCallback tap, {
    bool filled = false,
  }) {
    final content = SizedBox.square(
      dimension: 48,
      child: Center(
        child: GlyphIcon(
          glyph,
          size: 24,
          color: filled ? scheme.onPrimary : scheme.onSurface,
        ),
      ),
    );
    return m.Tooltip(
      message: label,
      child: Semantics(
        label: label,
        button: true,
        child: SpringPress(
          shape: const CircleBorder(),
          onTap: tap,
          child: store.glass && !filled
              ? p.LiquidGlass(
                  style: p.LiquidGlassStyle.regular(scheme),
                  child: content,
                )
              : DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled
                        ? scheme.primary
                        : scheme.surfaceContainerHighest,
                  ),
                  child: content,
                ),
        ),
      ),
    );
  }

  Widget title(String heading, {String? subtitle, Widget? trailing}) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              heading,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -.55,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 5),
              Text(subtitle, style: muted),
            ],
          ],
        ),
      ),
      ?trailing,
    ],
  );
  Widget card(Widget child, {EdgeInsets padding = const EdgeInsets.all(18)}) =>
      MotionCard(padding: padding, child: child);
  Widget empty(IconData icon, String heading, String body) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
    child: Column(
      children: [
        Container(
          width: 76,
          height: 76,
          decoration: ShapeDecoration(
            color: scheme.primaryContainer,
            shape: continuous(27),
          ),
          child: Icon(icon, color: scheme.onPrimaryContainer, size: 36),
        ),
        const SizedBox(height: 15),
        Text(
          heading,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 7),
        Text(body, style: muted, textAlign: TextAlign.center),
      ],
    ),
  );
  Widget row(Entry r, DateTime? due) {
    final d =
        due ??
        occurrenceOn(r, DateTime.now()) ??
        upcoming(r, DateTime.now()).firstOrNull ??
        r.due;
    final completed = store.done(r, d);
    final g = store.entries[r.groupId];
    final col = Color(g?.data['color'] as int? ?? amethyst.toARGB32());
    final c = store.completion(r, d);
    final detail = [
      if (due == null) dateLabel(d),
      if (r.repeat != 'once') r.repeat == 'daily' ? 'Ежедневно' : 'Еженедельно',
      if (g != null) g.title,
      if (completed && c != null) '✓ ${c.actorName}',
      if ((r.data['note'] as String? ?? '').isNotEmpty)
        r.data['note'] as String,
    ].join(' · ');
    return Padding(
      key: ValueKey(occurrenceId(r.id, d)),
      padding: const EdgeInsets.only(bottom: 9),
      child: MotionCard(
        radius: 23,
        padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
        child: Row(
          children: [
            Expanded(
              child: SpringPress(
                onTap: () => editReminder(r),
                shape: continuous(18),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: motionDuration(context),
                      height: 44,
                      width: 44,
                      decoration: ShapeDecoration(
                        color: completed
                            ? scheme.primaryContainer
                            : col.withValues(alpha: .18),
                        shape: continuous(15),
                      ),
                      child: AnimatedSwitcher(
                        duration: motionDuration(context, 200),
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(scale: animation, child: child),
                        child: KeyedSubtree(
                          key: ValueKey(completed),
                          child: completed
                              ? Center(
                                  child: GlyphIcon(
                                    AppGlyphs.check,
                                    color: scheme.onPrimaryContainer,
                                    size: 23,
                                  ),
                                )
                              : reminderIcon(r.icon, col, 23),
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                timeLabel(d),
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: figures,
                                ),
                              ),
                              if (r.shared) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  LucideIcons.cloud,
                                  size: 13,
                                  color: scheme.onSurfaceVariant,
                                  semanticLabel: 'Синхронизация',
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          AnimatedDefaultTextStyle(
                            duration: motionDuration(context),
                            style: TextStyle(
                              color: completed
                                  ? scheme.onSurfaceVariant
                                  : scheme.onSurface,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              decoration: completed
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                            ),
                            child: Text(
                              r.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (detail.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              detail,
                              style: muted,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            p.Checkbox(
              value: completed,
              isCircle: true,
              onChanged: (_) => action(() => store.toggle(r, d)),
            ),
            moreMenu([
              p.PopupMenuItem(
                label: 'Изменить',
                glyph: AppGlyphs.edit,
                onPressed: () => editReminder(r),
              ),
              if (store.paired)
                p.PopupMenuItem(
                  label: 'Напомнить устройству',
                  glyph: AppGlyphs.send,
                  onPressed: () => sendDialog(r.title),
                ),
              p.PopupMenuItem(
                label: 'Удалить',
                glyph: AppGlyphs.delete,
                danger: true,
                onPressed: () => remove(r),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget section(String text, int count) => Padding(
    padding: const EdgeInsets.fromLTRB(3, 14, 3, 9),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: ShapeDecoration(
            shape: continuous(14),
            color: scheme.primaryContainer,
          ),
          child: Text(
            '$count',
            style: muted.copyWith(
              color: scheme.onPrimaryContainer,
              fontFeatures: figures,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  Widget addButton() => glassButton(
    'Добавить',
    AppGlyphs.add,
    () => editReminder(),
    filled: true,
  );

  Widget today() {
    final all = <({Entry r, DateTime due})>[];
    for (final r in store.reminders) {
      final due = occurrenceOn(r, day);
      if (due != null) all.add((r: r, due: due));
    }
    all.sort((a, b) => a.due.compareTo(b.due));
    final now = DateTime.now();
    final finished = all.where((e) => store.done(e.r, e.due)).toList();
    final pending = all.where((e) => !store.done(e.r, e.due)).toList();
    final late = pending.where((e) => e.due.isBefore(now)).toList();
    final upcoming = pending.where((e) => !e.due.isBefore(now)).toList();
    final next = upcoming.firstOrNull;
    final isToday = sameDay(day, now);
    final progress = ProgressCard(done: finished.length, total: all.length);
    final nextCard = NextCard(
      title: next?.r.title ?? 'Нет новых задач',
      subtitle: next == null ? 'На выбранный день' : timeLabel(next.due),
      icon: next == null
          ? GlyphIcon(
              AppGlyphs.checkCircle,
              color: scheme.onPrimaryContainer,
              size: 25,
            )
          : reminderIcon(next.r.icon, scheme.onPrimaryContainer, 25),
      onTap: next == null ? null : () => editReminder(next.r),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title(
          isToday ? 'Сегодня' : dateLabel(day),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              addButton(),
              const SizedBox(width: 10),
              glassButton(
                showDone ? 'Скрыть выполненные' : 'Показать выполненные',
                showDone ? AppGlyphs.eye : AppGlyphs.eyeOff,
                () => setState(() => showDone = !showDone),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        if (notifier.androidAllowed == false || !notifier.available) ...[
          card(
            p.ListRow(
              leading: Icon(LucideIcons.bellOff, color: scheme.primary),
              title: const Text('Уведомления отключены'),
              subtitle: const Text(
                'Разреши уведомления в системе, чтобы получать напоминания.',
              ),
              trailing: p.TextButton(
                onPressed: () => action(notifier.permissions),
                child: const Text('Разрешить'),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        LayoutBuilder(
          builder: (context, box) {
            final calendar = WeekStrip(
              day: day,
              onChanged: (value) {
                if (mounted) setState(() => day = value);
              },
            );
            final schedule = Row(
              children: [
                const Expanded(
                  child: Text(
                    'Расписание',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                  ),
                ),
                if (!isToday)
                  p.TextButton(
                    onPressed: () => setState(() => day = now),
                    child: const Text('Сегодня'),
                  ),
              ],
            );
            final summary = MotionCard(
              radius: 30,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GlyphIcon(
                        AppGlyphs.clock,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 7),
                      Text('На день', style: muted),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${pending.length}',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      fontFeatures: figures,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('Просрочено: ${late.length}', style: muted),
                ],
              ),
            );
            final roomy =
                box.maxWidth >= 720 &&
                MediaQuery.textScalerOf(context).scale(14) < 18;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (roomy)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 2, child: progress),
                        const SizedBox(width: 16),
                        Expanded(child: summary),
                        const SizedBox(width: 16),
                        Expanded(child: nextCard),
                      ],
                    ),
                  )
                else ...[
                  progress,
                  const SizedBox(height: 12),
                  nextCard,
                ],
                const SizedBox(height: 16),
                calendar,
                const SizedBox(height: 20),
                schedule,
              ],
            );
          },
        ),
        if (all.isEmpty)
          empty(
            LucideIcons.calendar,
            'Свободный день',
            'Добавь первое напоминание, чтобы оно появилось здесь.',
          ),
        if (late.isNotEmpty) ...[
          section('Просрочено', late.length),
          for (final e in late) row(e.r, e.due),
        ],
        if (upcoming.isNotEmpty) ...[
          section('Запланировано', upcoming.length),
          for (final e in upcoming) row(e.r, e.due),
        ],
        if (showDone && finished.isNotEmpty) ...[
          section('Выполнено', finished.length),
          for (final e in finished) row(e.r, e.due),
        ],
        if (!showDone && all.isNotEmpty && pending.isEmpty)
          empty(
            LucideIcons.circleCheck,
            'Всё готово',
            'На этот день больше нет незавершённых задач.',
          ),
      ],
    );
  }

  Widget groupLabel(Entry? group, bool selected) {
    final ink = selected ? scheme.onPrimary : scheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (group == null)
            Icon(LucideIcons.layers, size: 17, color: ink)
          else
            reminderIcon(group.icon, ink, 17, selected: selected),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              group?.title ?? 'Все',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: ink,
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget categories(List<Entry> groups, Entry? active) => LayoutBuilder(
    builder: (context, box) {
      // Keep the selected group visible even when the list is much wider than the screen.
      final slots =
          ((box.maxWidth - 44) / MediaQuery.textScalerOf(context).scale(92))
              .floor()
              .clamp(2, 7);
      final visible = groups.take(slots - 1).toList();
      if (active != null && !visible.contains(active)) visible.last = active;
      return Row(
        children: [
          Expanded(
            child: Stack(
              key: const ValueKey('group-filter'),
              alignment: Alignment.center,
              children: [
                // Prism owns the spring, drag gestures and liquid lens. Keep
                // the icon labels above it since its painter accepts text only.
                ExcludeSemantics(
                  child: p.SegmentedControl<String>(
                    segments: [('', ''), for (final g in visible) (g.id, '')],
                    value: active?.id ?? '',
                    onChanged: (id) =>
                        setState(() => group = id.isEmpty ? null : id),
                  ),
                ),
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      children: [
                        for (final g in <Entry?>[null, ...visible])
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: active == g,
                              label: g?.title ?? 'Все',
                              onTap: () => setState(() => group = g?.id),
                              child: ExcludeSemantics(
                                child: IgnorePointer(
                                  child: groupLabel(g, active == g),
                                ),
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
          const SizedBox(width: 8),
          moreMenu([
            p.PopupMenuItem(
              label: 'Создать группу',
              glyph: AppGlyphs.add,
              onPressed: () => editGroup(),
            ),
            if (active != null) ...[
              p.PopupMenuItem(
                label: 'Изменить группу',
                glyph: AppGlyphs.edit,
                onPressed: () => editGroup(active),
              ),
              if (active.shared || store.paired)
                p.PopupMenuItem(
                  label: active.shared ? 'Локальная копия' : 'Копия на сервер',
                  glyph: AppGlyphs.copy,
                  onPressed: () => copyGroup(active),
                ),
              p.PopupMenuItem(
                label: 'Удалить группу',
                glyph: AppGlyphs.delete,
                danger: true,
                onPressed: () => remove(active),
              ),
            ],
            for (final g in groups)
              p.PopupMenuItem(
                label: g.title,
                leading: groupIcon(g),
                subtitle: g.shared ? 'Сервер' : 'Локально',
                checked: g.id == active?.id,
                onPressed: () => setState(() => group = g.id),
              ),
          ]),
        ],
      );
    },
  );

  Widget all() {
    final groups = store.groups;
    final active = groups.where((g) => g.id == group).firstOrNull;
    final query = search.trim().toLowerCase();
    final rs =
        store.reminders
            .where(
              (r) =>
                  (active == null || r.groupId == active.id) &&
                  r.title.toLowerCase().contains(query),
            )
            .toList()
          ..sort((a, b) => a.due.compareTo(b.due));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title('Группы', trailing: addButton()),
        const SizedBox(height: 16),
        Pane(
          radius: 22,
          child: p.SearchField(
            hintText: 'Поиск напоминаний',
            glyph: AppGlyphs.search,
            fill: const Color(0x00000000),
            onChanged: (v) => setState(() => search = v),
          ),
        ),
        const SizedBox(height: 12),
        if (groups.isNotEmpty)
          categories(groups, active)
        else
          p.TextButton(
            onPressed: () => editGroup(),
            child: const Text('Создать группу'),
          ),
        const SizedBox(height: 8),
        section(active?.title ?? 'Все напоминания', rs.length),
        if (rs.isEmpty)
          empty(
            LucideIcons.listTodo,
            query.isEmpty ? 'Нет напоминаний' : 'Ничего не найдено',
            query.isEmpty
                ? 'Добавь напоминание с помощью плюса.'
                : 'Измени запрос или выбери другую группу.',
          ),
        for (final r in rs) row(r, null),
      ],
    );
  }

  Future<void> rename(String id, String old) async {
    final name = await inputDialog('Имя устройства', 'Имя', initial: old);
    if (name != null) await action(() => store.renameDevice(id, name));
  }

  Future<String?> inputDialog(
    String title,
    String hint, {
    String initial = '',
  }) async {
    return showEditor<String>(
      context,
      (_) => SingleInput(title: title, label: hint, initial: initial),
    );
  }

  Future<void> revoke(Json d) async {
    final result = await showEditor<String>(
      context,
      (_) => SingleInput(
        title: 'Отключить «${d['name']}»?',
        label: 'Секрет',
        secret: true,
      ),
    );
    if (result != null) {
      await action(() => store.revokeDevice(d['id'] as String, result));
    }
  }

  Future<void> connect() async {
    final result = await showEditor<Json>(
      context,
      (_) => PairEditor(name: store.deviceName, address: store.url),
    );
    if (result != null) {
      await action(
        () => store.pair(
          result['url'] as String,
          result['secret'] as String,
          result['name'] as String,
        ),
      );
    }
  }

  Future<void> sendDialog([String initial = '']) async {
    final targets = store.devices
        .where((d) => d['id'] != store.deviceId)
        .toList();
    if (targets.isEmpty) {
      m.ScaffoldMessenger.of(context).showSnackBar(
        const m.SnackBar(content: Text('Другие устройства ещё не подключены')),
      );
      return;
    }
    final result = await showEditor<Json>(
      context,
      (_) => MessageEditor(targets: targets, initial: initial),
    );
    if (result != null) {
      await action(() async {
        await store.send(result['to'] as String, result['text'] as String);
        if (mounted) {
          m.ScaffoldMessenger.of(context).showSnackBar(
            const m.SnackBar(content: Text('Уведомление поставлено в очередь')),
          );
        }
      });
    }
  }

  Widget devices() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      detailHeader(
        'Устройства',
        trailing: store.paired
            ? glassButton('Напомнить', AppGlyphs.send, () => sendDialog())
            : null,
      ),
      const SizedBox(height: 24),
      card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  store.paired ? LucideIcons.cloud : LucideIcons.hardDrive,
                  color: scheme.primary,
                  size: 26,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    store.paired ? store.status : 'Локальный режим',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              store.paired
                  ? store.url
                  : 'Свяжи несколько устройств с собственным HTTPS-сервером. Локальные группы никогда не отправляются.',
              style: muted,
            ),
            const SizedBox(height: 14),
            if (store.paired)
              Wrap(
                spacing: 10,
                children: [
                  p.FilledButton(
                    onPressed: store.syncing || !store.enabled
                        ? null
                        : () => _tick(),
                    child: const Text('Синхронизировать'),
                  ),
                  p.TextButton(
                    onPressed: () =>
                        action(() => store.setSync(!store.enabled)),
                    child: Text(
                      store.enabled ? 'Приостановить' : 'Возобновить',
                    ),
                  ),
                ],
              )
            else
              p.FilledButton(
                onPressed: connect,
                child: const Text('Подключить сервер'),
              ),
          ],
        ),
      ),
      const SizedBox(height: 22),
      const Text(
        'Подключённые устройства',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      for (final d
          in (store.devices.isEmpty
              ? [
                  {
                    'id': store.deviceId,
                    'name': store.deviceName,
                    'platform': Platform.operatingSystem,
                  },
                ]
              : store.devices))
        Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: card(
            p.ListRow(
              leading: Icon(
                d['platform'] == 'android'
                    ? LucideIcons.smartphone
                    : LucideIcons.monitor,
                size: 24,
                color: scheme.primary,
              ),
              title: Text(d['name'] as String),
              subtitle: Text(
                '${d['platform']}${d['id'] == store.deviceId ? ' · Это устройство' : ''}',
              ),
              trailing: moreMenu([
                p.PopupMenuItem(
                  label: 'Переименовать',
                  glyph: AppGlyphs.edit,
                  onPressed: () =>
                      rename(d['id'] as String, d['name'] as String),
                ),
                if (store.paired && d['id'] != store.deviceId)
                  p.PopupMenuItem(
                    label: 'Отключить устройство',
                    glyph: AppGlyphs.delete,
                    danger: true,
                    onPressed: () => revoke(d),
                  ),
              ]),
            ),
          ),
        ),
      const SizedBox(height: 22),
      const Text(
        'Входящие',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      if (store.inbox.isEmpty) Text('Нет входящих уведомлений', style: muted),
      for (final msg in store.inbox.reversed)
        Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: card(
            p.ListRow(
              leading: Icon(LucideIcons.bell, color: scheme.primary),
              title: Text(msg['text'] as String),
              subtitle: Text(msg['fromName'] as String),
            ),
          ),
        ),
    ],
  );
  Widget setting(
    Glyph glyph,
    Color tone,
    String label,
    Widget control, {
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
    child: Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: ShapeDecoration(shape: continuous(10), color: tone),
          child: Center(
            child: GlyphIcon(
              glyph,
              fill: store.filledIcons ? 1 : 0,
              size: 22,
              color: const Color(0xffffffff),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (hint != null) Text(hint, style: muted),
            ],
          ),
        ),
        const SizedBox(width: 6),
        control,
      ],
    ),
  );
  Widget settingsGroup(String label, List<Widget> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 22, 12, 8),
        child: Text(label, style: muted.copyWith(fontWeight: FontWeight.w600)),
      ),
      Pane(
        radius: 22,
        child: Column(
          children: [
            for (final (i, row) in rows.indexed) ...[
              if (i > 0)
                m.Divider(
                  height: 1,
                  indent: 58,
                  color: scheme.outlineVariant.withValues(alpha: .45),
                ),
              row,
            ],
          ],
        ),
      ),
    ],
  );
  Widget detailHeader(String label, {Widget? trailing}) => Row(
    children: [
      glassButton('Назад', AppGlyphs.chevronBack, () => go('settings')),
      const SizedBox(width: 12),
      Expanded(child: title(label, trailing: trailing)),
    ],
  );

  Widget settingLink(
    String id,
    String label,
    Glyph glyph,
    Color color,
    String? hint,
  ) => p.PressSurface(
    shape: continuous(18),
    fill: const Color(0x00000000),
    childFills: true,
    onPressed: () => go(id),
    child: setting(
      glyph,
      color,
      label,
      GlyphIcon(
        AppGlyphs.chevronForward,
        size: 17,
        color: scheme.onSurfaceVariant,
      ),
      hint: hint,
    ),
  );

  Widget settings() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      title('Настройки'),
      settingsGroup('Приложение', [
        settingLink(
          'appearance',
          'Оформление',
          AppGlyphs.palette,
          Color(store.accentColor),
          store.systemTheme
              ? 'Системная тема'
              : store.dark
              ? 'Тёмная тема'
              : 'Светлая тема',
        ),
        settingLink(
          'alerts',
          'Уведомления',
          AppGlyphs.bolt,
          const Color(0xffe95351),
          store.sound ? 'Со звуком' : 'Без звука',
        ),
      ]),
      settingsGroup('Синхронизация', [
        settingLink(
          'devices',
          'Устройства',
          AppGlyphs.devices,
          const Color(0xff3386dc),
          store.paired ? store.status : 'Локальный режим',
        ),
      ]),
      settingsGroup('Другое', [
        settingLink(
          'privacy',
          'Конфиденциальность',
          AppGlyphs.lock,
          const Color(0xff657482),
          null,
        ),
      ]),
    ],
  );

  Future<void> customAccent() async {
    final accent = await showEditor<int>(
      context,
      (_) => AccentPicker(
        initial: Color(store.accentColor),
        black: store.pureBlack,
        floating: store.floatingBar,
      ),
    );
    if (accent != null && mounted) {
      await store.setAppearance(
        accent: accent,
        remember: !colors.contains(Color(accent)),
      );
    }
  }

  Widget choices(
    String title,
    List<String> items,
    int current,
    Future<void> Function(int) change, {
    Widget Function(int)? preview,
  }) => Padding(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 10),
        if (preview != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                for (final (i, label) in items.indexed)
                  Expanded(
                    child: Center(
                      child: Semantics(
                        label: label,
                        child: SpringPress(
                          selected: current == i,
                          onTap: () => action(() => change(i)),
                          child: AnimatedContainer(
                            duration: motionDuration(context),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                width: 2,
                                color: current == i
                                    ? scheme.primary
                                    : scheme.outlineVariant,
                              ),
                            ),
                            child: preview(i),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        p.SegmentedControl<int>(
          segments: [for (final (i, label) in items.indexed) (i, label)],
          value: current,
          onChanged: (i) => action(() => change(i)),
        ),
      ],
    ),
  );
  Widget appearance() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      detailHeader('Оформление'),
      const SizedBox(height: 16),
      MotionCard(
        color: scheme.primaryContainer,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Сегодня',
              style: TextStyle(
                color: scheme.onPrimaryContainer,
                fontSize: 21,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Pane(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    GlyphIcon(
                      AppGlyphs.sun,
                      fill: store.filledIcons ? 1 : 0,
                      size: 24,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Прогулка',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text('09:30', style: muted),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      settingsGroup('Тема', [
        choices(
          'Режим',
          const ['Авто', 'Светлая', 'Тёмная'],
          store.systemTheme
              ? 0
              : store.dark
              ? 2
              : 1,
          (i) => store.setAppearance(system: i == 0, darkMode: i == 2),
          preview: (i) => ThemePreview(
            mode: p.ThemeMode.values[i],
            seed: Color(store.accentColor),
            black: store.pureBlack,
            floating: store.floatingBar,
          ),
        ),
        setting(
          AppGlyphs.sun,
          scheme.primary,
          'Чёрный фон',
          p.Switch(
            value: store.pureBlack,
            onChanged: (v) => action(() => store.setAppearance(black: v)),
          ),
          hint: 'В тёмной теме',
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            setting(
              AppGlyphs.palette,
              amethyst,
              'Цвет интерфейса',
              const SizedBox.shrink(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  m.Tooltip(
                    message: 'Свой цвет',
                    child: SpringPress(
                      shape: const CircleBorder(),
                      onTap: customAccent,
                      child: Container(
                        height: 48,
                        width: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(store.accentColor),
                        ),
                        child: Icon(
                          LucideIcons.pipette,
                          size: 19,
                          color:
                              Color(store.accentColor).computeLuminance() > .18
                              ? m.Colors.black
                              : m.Colors.white,
                        ),
                      ),
                    ),
                  ),
                  for (final (i, c) in [
                    ...colors,
                    ...store.savedColors.map(Color.new),
                  ].indexed)
                    m.Tooltip(
                      message: i >= colors.length
                          ? "#${c.toARGB32().toRadixString(16).substring(2).toUpperCase()}"
                          : const [
                              'Аметист',
                              'Голубой',
                              'Мятный',
                              'Персик',
                              'Роза',
                              'Графит',
                            ][i],
                      child: SpringPress(
                        selected: store.accentColor == c.toARGB32(),
                        shape: const CircleBorder(),
                        onTap: () => store.setAppearance(accent: c.toARGB32()),
                        child: AnimatedContainer(
                          duration: motionDuration(context),
                          height: 48,
                          width: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: c,
                            border: Border.all(
                              width: 2,
                              color: store.accentColor == c.toARGB32()
                                  ? scheme.onSurface
                                  : const Color(0x00000000),
                            ),
                          ),
                          child: store.accentColor == c.toARGB32()
                              ? Center(
                                  child: GlyphIcon(
                                    AppGlyphs.check,
                                    color: c.computeLuminance() > .18
                                        ? m.Colors.black
                                        : m.Colors.white,
                                    size: 22,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ]),
      settingsGroup('Интерфейс', [
        choices(
          'Liquid Glass',
          const ['Выкл.', 'Обычное', 'Ультра'],
          !store.glass
              ? 0
              : store.ultra
              ? 2
              : 1,
          (i) => store.setAppearance(glassLevel: i),
        ),
        choices(
          'Панель навигации на телефоне',
          const ['Плавающая', 'Обычная'],
          store.floatingBar ? 0 : 1,
          (i) => store.setAppearance(floating: i == 0),
          preview: (i) => ThemePreview(
            mode: scheme.brightness == Brightness.dark
                ? p.ThemeMode.dark
                : p.ThemeMode.light,
            seed: Color(store.accentColor),
            black: store.pureBlack,
            floating: i == 0,
          ),
        ),
        if (MediaQuery.sizeOf(context).width >= 760)
          setting(
            AppGlyphs.computer,
            scheme.primary,
            'Стеклянная боковая панель',
            p.Switch(
              value: store.sidebarGlass,
              onChanged: (v) => action(() => store.setAppearance(sidebar: v)),
            ),
            hint: 'При включённом Liquid Glass',
          ),
        choices(
          'Смена вкладок',
          const ['Сдвиг', 'Затухание'],
          store.slideTabs ? 0 : 1,
          (i) => store.setAppearance(slide: i == 0),
        ),
        setting(
          AppGlyphs.star,
          scheme.primary,
          'Заливка значков в настройках',
          p.Switch(
            value: store.filledIcons,
            onChanged: (v) => action(() => store.setAppearance(filled: v)),
          ),
        ),
      ]),
      settingsGroup('Текст', [
        options('Размер', store.textPercent.toString(), const {
          '0': 'Системный',
          '90': '90%',
          '100': '100%',
          '110': '110%',
          '120': '120%',
        }, (v) => action(() => store.setAppearance(scale: int.parse(v)))),
        options('Шрифт', store.font, const {
          'Системный': 'Системный',
          'serif': 'С засечками',
          'monospace': 'Моноширинный',
        }, (v) => action(() => store.setAppearance(family: v))),
      ]),
    ],
  );
  Widget alerts() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      detailHeader('Уведомления'),
      settingsGroup('Оповещения', [
        setting(
          AppGlyphs.bolt,
          const Color(0xffe95351),
          'Звук',
          p.Switch(
            value: store.sound,
            onChanged: (v) => action(() => store.setEffects(soundEnabled: v)),
          ),
        ),
        SpringPress(
          onTap: () => action(() => notifier.preview(store.sound)),
          child: setting(
            AppGlyphs.checkCircle,
            const Color(0xff32a867),
            'Проверить уведомление',
            GlyphIcon(
              AppGlyphs.chevronForward,
              color: scheme.onSurfaceVariant,
              size: 18,
            ),
          ),
        ),
        if (Platform.isAndroid)
          SpringPress(
            onTap: () => action(notifier.permissions),
            child: setting(
              AppGlyphs.lock,
              const Color(0xff777782),
              'Разрешения',
              GlyphIcon(
                AppGlyphs.chevronForward,
                color: scheme.onSurfaceVariant,
                size: 18,
              ),
            ),
          ),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
        child: Text(
          notifier.error ??
              (Platform.isLinux
                  ? 'Оставь приложение запущенным. Звук воспроизводится через аудиосистему Linux.'
                  : 'Громкость и звук канала можно изменить в настройках Android.'),
          style: muted,
        ),
      ),
    ],
  );
  Widget privacy() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      detailHeader('Конфиденциальность'),
      settingsGroup('Хранение данных', [
        setting(
          AppGlyphs.lock,
          const Color(0xff657482),
          'На устройстве',
          const SizedBox.shrink(),
          hint: 'Локальные группы остаются на этом устройстве.',
        ),
        setting(
          AppGlyphs.devices,
          const Color(0xff3386dc),
          'На сервере',
          const SizedBox.shrink(),
          hint:
              'Общие группы доступны всем доверенным устройствам. Сквозного шифрования нет.',
        ),
      ]),
      Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          'Для критически важных напоминаний используй резервный будильник.',
          style: muted,
        ),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final content = switch (page) {
      'today' => today(),
      'all' => all(),
      'appearance' => appearance(),
      'alerts' => alerts(),
      'privacy' => privacy(),
      'devices' => devices(),
      _ => settings(),
    };
    final canvas = store.pureBlack && scheme.brightness == Brightness.dark
        ? const Color(0xff000000)
        : scheme.surfaceContainerLow;
    return PopScope<Object?>(
      canPop: !subpages.contains(page),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && subpages.contains(page)) go('settings');
      },
      child: m.Scaffold(
        backgroundColor: canvas,
        body: p.Surface(
          color: canvas,
          child: SafeArea(
            child: Row(
              children: [
                if (wide) sidebar(),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PageMotion(
                        slide: store.slideTabs,
                        child: Align(
                          key: ValueKey(page),
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth:
                                  subpages.contains(page) || page == "settings"
                                  ? 760
                                  : 1180,
                            ),
                            child: ListView(
                              key: PageStorageKey(page),
                              padding: EdgeInsets.fromLTRB(
                                16,
                                14,
                                16,
                                wide
                                    ? 24
                                    : p.NavigationDock.insetOf(context) + 24,
                              ),
                              children: [content],
                            ),
                          ),
                        ),
                      ),
                      if (!wide)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: bottomNav(),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SingleInput extends StatefulWidget {
  const SingleInput({
    super.key,
    required this.title,
    required this.label,
    this.initial = '',
    this.secret = false,
  });
  final String title, label, initial;
  final bool secret;
  @override
  State<SingleInput> createState() => _SingleInputState();
}

class _SingleInputState extends State<SingleInput> {
  late final value = TextEditingController(text: widget.initial);
  String? error;
  @override
  void dispose() {
    value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EditorPanel(
    title: widget.title,
    saveLabel: widget.secret ? 'Отключить' : 'Сохранить',
    error: error,
    onSave: () {
      if (value.text.trim().isEmpty) {
        setState(() => error = 'Заполни поле');
        return;
      }
      Navigator.pop(context, widget.secret ? value.text : value.text.trim());
    },
    children: [
      sectionPanel(null, [
        InlineField(
          value,
          widget.label,
          secret: widget.secret,
          autofocus: true,
        ),
      ]),
      if (widget.secret)
        const Padding(
          padding: EdgeInsets.all(14),
          child: Text(
            'Устройство потеряет доступ к серверу. Загруженные на него данные останутся.',
          ),
        ),
    ],
  );
}

Widget iconPicker(String value, ValueChanged<String> select) => Builder(
  builder: (context) {
    final s = p.Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final e in const {
            'bell': 'Колокольчик',
            'pill': 'Таблетка',
            'heart': 'Сердце',
            'sparkles': 'Искры',
            'book': 'Книга',
            'coffee': 'Кофе',
            'water': 'Вода',
            'work': 'Работа',
            'home': 'Дом',
            'exercise': 'Спорт',
            'calendar': 'Календарь',
            'moon': 'Луна',
            'sun': 'Солнце',
            'shopping': 'Покупки',
            'pet': 'Питомец',
            'clock': 'Часы',
            'target': 'Цель',
            'star': 'Звезда',
            'bolt': 'Молния',
            'devices': 'Устройства',
            'camera': 'Камера',
            'pin': 'Булавка',
            'lock': 'Замок',
            'palette': 'Палитра',
            'puzzle': 'Пазл',
            'layers': 'Слои',
            'power': 'Питание',
          }.entries)
            m.Tooltip(
              message: e.value,
              child: SpringPress(
                selected: e.key == value,
                onTap: () => select(e.key),
                child: AnimatedContainer(
                  duration: motionDuration(context),
                  width: 42,
                  height: 42,
                  decoration: ShapeDecoration(
                    shape: continuous(15),
                    color: e.key == value ? s.primary : const Color(0x00000000),
                  ),
                  child: reminderIcon(
                    e.key,
                    e.key == value ? s.onPrimary : s.onSurface,
                    23,
                    selected: e.key == value,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  },
);

class ReminderEditor extends StatefulWidget {
  const ReminderEditor({
    super.key,
    required this.groups,
    required this.zone,
    required this.initialDay,
    this.existing,
    this.initialGroup,
  });
  final List<Entry> groups;
  final Entry? existing;
  final String? initialGroup;
  final String zone;
  final DateTime initialDay;
  @override
  State<ReminderEditor> createState() => _ReminderEditorState();
}

class _ReminderEditorState extends State<ReminderEditor> {
  late final TextEditingController title, note;
  late String group, repeat, icon;
  late DateTime date;
  String? error;
  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    title = TextEditingController(text: e?.title ?? '');
    note = TextEditingController(text: e?.data['note'] as String? ?? '');
    group = e?.groupId ?? widget.initialGroup ?? widget.groups.first.id;
    if (!widget.groups.any((g) => g.id == group)) {
      group = widget.groups.first.id;
    }
    repeat = e?.repeat ?? 'once';
    icon = e?.icon ?? 'bell';
    final now = DateTime.now().add(const Duration(minutes: 10));
    date =
        e?.due ??
        DateTime(
          widget.initialDay.year,
          widget.initialDay.month,
          widget.initialDay.day,
          now.hour,
          now.minute,
        );
  }

  @override
  void dispose() {
    title.dispose();
    note.dispose();
    super.dispose();
  }

  void save() {
    if (title.text.trim().isEmpty ||
        title.text.length > 200 ||
        note.text.length > 1000) {
      setState(
        () => error =
            'Введи название (до 200 символов) и заметку до 1000 символов',
      );
      return;
    }
    final g = widget.groups.firstWhere((g) => g.id == group);
    final e = widget.existing;
    Navigator.pop(
      context,
      Entry(
        id: e?.id ?? newId(),
        kind: 'reminder',
        data: {
          'title': title.text.trim(),
          'note': note.text.trim(),
          'groupId': group,
          'shared': g.shared,
          'due': date.toUtc().toIso8601String(),
          'zone': e != null && date == e.due
              ? e.data['zone'] ?? widget.zone
              : widget.zone,
          'repeat': repeat,
          'icon': icon,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => EditorPanel(
    title: widget.existing == null
        ? 'Новое напоминание'
        : 'Изменить напоминание',
    onSave: save,
    error: error,
    children: [
      sectionPanel('Основное', [
        InlineField(title, 'Название', hint: 'Что напомнить?'),
        options(
          'Группа',
          group,
          {
            for (final g in widget.groups)
              if (widget.existing == null ||
                  g.shared == widget.existing!.shared)
                g.id: g.title,
          },
          (v) => setState(() => group = v),
          leading: groupIcon(widget.groups.firstWhere((g) => g.id == group)),
          icons: {for (final g in widget.groups) g.id: groupIcon(g)},
        ),
        InlineField(note, 'Заметка', hint: 'Необязательно', lines: 3),
      ]),
      sectionPanel('Расписание', [
        valueLine('Дата', dateLabel(date), AppGlyphs.chevronForward, () async {
          final picked = await pickDate(context, date);
          if (mounted && picked != null) {
            setState(
              () => date = DateTime(
                picked.year,
                picked.month,
                picked.day,
                date.hour,
                date.minute,
              ),
            );
          }
        }),
        valueLine('Время', timeLabel(date), AppGlyphs.clock, () async {
          final picked = await pickTime(context, date);
          if (mounted && picked != null) {
            setState(
              () => date = DateTime(
                date.year,
                date.month,
                date.day,
                picked.hour,
                picked.minute,
              ),
            );
          }
        }),
        options('Повторение', repeat, const {
          'once': 'Один раз',
          'daily': 'Каждый день',
          'weekly': 'Каждую неделю',
        }, (v) => setState(() => repeat = v)),
      ]),
      sectionPanel('Значок', [
        iconPicker(icon, (v) => setState(() => icon = v)),
      ]),
    ],
  );
}

class GroupEditor extends StatefulWidget {
  const GroupEditor({super.key, this.existing, required this.paired});
  final Entry? existing;
  final bool paired;
  @override
  State<GroupEditor> createState() => _GroupEditorState();
}

class _GroupEditorState extends State<GroupEditor> {
  late final TextEditingController name;
  late String icon;
  late bool shared;
  late Color color;
  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.existing?.title ?? '');
    icon = widget.existing?.icon ?? 'bell';
    shared = widget.existing?.shared ?? false;
    color = Color(
      widget.existing?.data['color'] as int? ?? amethyst.toARGB32(),
    );
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  String? error;
  @override
  Widget build(BuildContext context) => EditorPanel(
    title: widget.existing == null ? 'Новая группа' : 'Изменить группу',
    error: error,
    onSave: () {
      if (name.text.trim().isEmpty || name.text.length > 80) {
        setState(() => error = 'Введи название до 80 символов');
        return;
      }
      Navigator.pop(
        context,
        Entry(
          id: widget.existing?.id ?? newId(),
          kind: 'group',
          data: {
            'name': name.text.trim(),
            'icon': icon,
            'color': color.toARGB32(),
            'shared': shared,
          },
        ),
      );
    },
    children: [
      sectionPanel('Основное', [
        InlineField(name, 'Название', hint: 'Имя группы'),
        p.ListRow(
          title: const Text('Синхронизировать'),
          subtitle: Text(
            widget.existing != null
                ? 'Тип хранения задан при создании'
                : widget.paired
                ? 'Доступна доверенным устройствам'
                : 'Сначала подключи сервер',
          ),
          trailing: p.Switch(
            value: shared,
            onChanged: widget.paired && widget.existing == null
                ? (v) => setState(() => shared = v)
                : null,
          ),
        ),
      ]),
      sectionPanel('Цвет', [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in colors)
                SpringPress(
                  selected: color == c,
                  onTap: () => setState(() => color = c),
                  child: Container(
                    height: 36,
                    width: 36,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: c),
                    child: color == c
                        ? const Center(
                            child: GlyphIcon(
                              AppGlyphs.check,
                              color: Color(0xff171419),
                              size: 22,
                            ),
                          )
                        : null,
                  ),
                ),
            ],
          ),
        ),
      ]),
      sectionPanel('Значок', [
        iconPicker(icon, (v) => setState(() => icon = v)),
      ]),
    ],
  );
}

class PairEditor extends StatefulWidget {
  const PairEditor({super.key, required this.name, required this.address});
  final String name, address;
  @override
  State<PairEditor> createState() => _PairEditorState();
}

class _PairEditorState extends State<PairEditor> {
  final url = TextEditingController(), secret = TextEditingController();
  late final TextEditingController name;
  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.name);
    url.text = widget.address;
  }

  @override
  void dispose() {
    url.dispose();
    secret.dispose();
    name.dispose();
    super.dispose();
  }

  String? error;
  @override
  Widget build(BuildContext context) => EditorPanel(
    title: 'Подключить свой сервер',
    saveLabel: 'Подключить',
    error: error,
    onSave: () {
      if (url.text.trim().isEmpty ||
          secret.text.isEmpty ||
          name.text.trim().isEmpty) {
        setState(() => error = 'Заполни все поля');
        return;
      }
      Navigator.pop(context, {
        'url': url.text,
        'secret': secret.text,
        'name': name.text.trim(),
      });
    },
    children: [
      sectionPanel('Сервер', [
        InlineField(url, 'Адрес', hint: 'https://'),
        InlineField(secret, 'Секрет', secret: true, hint: 'Ключ подключения'),
        InlineField(name, 'Устройство', hint: 'Имя'),
      ]),
      const Padding(
        padding: EdgeInsets.all(14),
        child: Text(
          'Все подключённые устройства смогут видеть и изменять синхронизируемые группы. Подключай только доверенные устройства.',
        ),
      ),
    ],
  );
}

class MessageEditor extends StatefulWidget {
  const MessageEditor({
    super.key,
    required this.targets,
    required this.initial,
  });
  final List<Json> targets;
  final String initial;
  @override
  State<MessageEditor> createState() => _MessageEditorState();
}

class _MessageEditorState extends State<MessageEditor> {
  late String target;
  late final TextEditingController message;
  @override
  void initState() {
    super.initState();
    target = widget.targets.first['id'] as String;
    message = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  String? error;
  @override
  Widget build(BuildContext context) => EditorPanel(
    title: 'Отправить напоминание',
    saveLabel: 'Отправить',
    error: error,
    onSave: () {
      if (message.text.trim().isEmpty || message.text.length > 300) {
        setState(() => error = 'Введи сообщение до 300 символов');
        return;
      }
      Navigator.pop(context, {'to': target, 'text': message.text.trim()});
    },
    children: [
      sectionPanel(null, [
        options('Получатель', target, {
          for (final d in widget.targets)
            (d['id'] as String): d['name'] as String,
        }, (v) => setState(() => target = v)),
        InlineField(message, 'Сообщение', lines: 3),
      ]),
    ],
  );
}
