import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart' as m;
import 'package:flutter/widgets.dart';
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
  static final _themes = <(int, Brightness), p.ThemeData>{};
  p.ThemeData themeFor(Brightness brightness) {
    final key = (store.accentColor, brightness);
    // Limit the cache if a configuration file was manually customized.
    if (_themes.length > 16) _themes.clear();
    return _themes.putIfAbsent(
      key,
      () => p.ThemeData(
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
  String page = 'today';
  String? group;
  String search = '';
  Timer? timer;
  bool ticking = false;
  bool showDone = true;
  @override
  void initState() {
    super.initState();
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
    if (mounted) setState(() {});
  }

  Future<void> _tick() async {
    if (ticking) return;
    ticking = true;
    try {
      await store.importBackgroundInbox();
      await notifier.update(store);
      await store.sync();
      await notifier.update(store);
    } catch (e) {
      if (mounted) setState(() => store.status = 'Ошибка синхронизации: $e');
    } finally {
      ticking = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> action(Future<void> Function() f) async {
    try {
      await f();
      await notifier.update(store);
      unawaited(_tick());
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted)
        m.ScaffoldMessenger.of(context).showSnackBar(
          m.SnackBar(content: Text('Не удалось выполнить действие: $e')),
        );
    }
  }

  p.ColorScheme get scheme => p.Theme.of(context).colorScheme;
  TextStyle get muted =>
      TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);
  void go(String value, {String? selectedGroup}) => setState(() {
    page = value;
    group = selectedGroup;
    search = '';
  });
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
    final yes = await m.showDialog<bool>(
      context: context,
      builder: (ctx) => m.AlertDialog(
        title: Text('Удалить «${e.title}»?'),
        content: Text(
          e.kind == 'group'
              ? 'Напоминания этой группы также будут удалены.'
              : 'Это удалит расписание напоминания.',
        ),
        actions: [
          m.TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          m.FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (yes == true) {
      await action(() => store.delete(e));
      if (e.kind == 'group' && group == e.id && mounted) go('all');
    }
  }

  Future<void> copyGroup(Entry e) async {
    final yes = await m.showDialog<bool>(
      context: context,
      builder: (ctx) => m.AlertDialog(
        title: Text(
          e.shared
              ? 'Создать локальную копию?'
              : 'Копировать группу на сервер?',
        ),
        content: Text(
          e.shared
              ? 'Копия будет храниться только здесь. Оригинал и его история останутся на сервере.'
              : 'Названия, заметки и расписания копии станут доступны всем доверенным устройствам. История выполнения останется в оригинале.',
        ),
        actions: [
          p.TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          p.FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Копировать'),
          ),
        ],
      ),
    );
    if (yes == true)
      await action(() async {
        final id = await store.copyGroup(e);
        if (mounted) go('group', selectedGroup: id);
      });
  }

  Widget navItem(
    String id,
    String label,
    IconData icon, {
    String? groupId,
    Color? color,
  }) {
    final selected = page == id && group == groupId;
    final foreground = selected
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: SpringPress(
        selected: selected,
        onTap: () => go(id, selectedGroup: groupId),
        child: AnimatedContainer(
          duration: motionDuration(context),
          curve: Curves.easeOutCubic,
          decoration: ShapeDecoration(
            color: selected ? scheme.primaryContainer : const Color(0x00000000),
            shape: continuous(18),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color ?? foreground),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? foreground : scheme.onSurface,
                  ),
                ),
              ),
              AnimatedOpacity(
                duration: motionDuration(context),
                opacity: selected ? 1 : 0,
                child: Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget sidebar() => Container(
    width: 244,
    padding: const EdgeInsets.fromLTRB(17, 26, 17, 16),
    decoration: BoxDecoration(color: scheme.surfaceContainerLow),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: ShapeDecoration(
                color: scheme.primary,
                shape: continuous(15),
              ),
              child: Icon(LucideIcons.gem, color: scheme.onPrimary, size: 23),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Amethyst',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'Reminder',
                    style: TextStyle(fontSize: 12, letterSpacing: 1.5),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 32),
        navItem('today', 'Сегодня', LucideIcons.calendarDays),
        navItem('all', 'Группы', LucideIcons.layoutGrid),
        navItem('history', 'История', LucideIcons.history),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: Text(
                'Мои группы',
                style: muted.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            p.IconButton(
              onPressed: () => editGroup(),
              icon: const Icon(LucideIcons.plus, size: 18),
            ),
          ],
        ),
        Expanded(
          child: ListView(
            children: [
              for (final g in store.groups)
                navItem(
                  'group',
                  g.title,
                  icons[g.icon] ?? LucideIcons.folder,
                  groupId: g.id,
                  color: Color(g.data['color'] as int? ?? amethyst.toARGB32()),
                ),
            ],
          ),
        ),
        navItem('devices', 'Устройства', LucideIcons.smartphone),
        navItem('settings', 'Настройки', LucideIcons.settings),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(
              store.paired && store.enabled
                  ? LucideIcons.cloud
                  : LucideIcons.hardDrive,
              size: 16,
              color: scheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                store.paired ? store.status : 'Только на устройстве',
                style: muted,
                maxLines: 2,
              ),
            ),
          ],
        ),
      ],
    ),
  );
  Widget bottomNav() => Padding(
    padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
    child: MotionCard(
      radius: 34,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 5),
      child: Row(
        children: [
          for (final item in [
            ('today', 'Сегодня', LucideIcons.calendarDays),
            ('all', 'Группы', LucideIcons.layoutGrid),
            ('history', 'История', LucideIcons.history),
            ('devices', 'Устройства', LucideIcons.smartphone),
            ('settings', 'Настройки', LucideIcons.settings),
          ])
            Expanded(
              child: Builder(
                builder: (context) {
                  final selected =
                      page == item.$1 || page == 'group' && item.$1 == 'all';
                  return SpringPress(
                    selected: selected,
                    onTap: () => go(item.$1),
                    shape: continuous(24),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: motionDuration(context, 260),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: ShapeDecoration(
                              shape: continuous(18),
                              color: selected
                                  ? scheme.primaryContainer
                                  : const Color(0x00000000),
                            ),
                            child: Icon(
                              item.$3,
                              size: 23,
                              color: selected
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              color: selected
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    ),
  );
  Widget title(String heading, {String? subtitle, Widget? trailing}) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              heading,
              style: const TextStyle(
                fontSize: 31,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.1,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 5),
              Text(subtitle, style: muted),
            ],
          ],
        ),
      ),
      if (trailing != null) trailing,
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
                        child: Icon(
                          completed
                              ? LucideIcons.check
                              : icons[r.icon] ?? LucideIcons.bell,
                          key: ValueKey(completed),
                          color: completed ? scheme.onPrimaryContainer : col,
                          size: 23,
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
            m.PopupMenuButton<String>(
              tooltip: 'Действия',
              icon: const Icon(LucideIcons.ellipsis, size: 19),
              onSelected: (value) {
                if (value == 'edit') editReminder(r);
                if (value == 'delete') remove(r);
                if (value == 'send') sendDialog(r.title);
              },
              itemBuilder: (_) => [
                const m.PopupMenuItem(value: 'edit', child: Text('Изменить')),
                if (store.paired)
                  const m.PopupMenuItem(
                    value: 'send',
                    child: Text('Напомнить устройству'),
                  ),
                const m.PopupMenuItem(value: 'delete', child: Text('Удалить')),
              ],
            ),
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
        Text('$count', style: muted.copyWith(fontFeatures: figures)),
      ],
    ),
  );

  Widget addButton() => MediaQuery.sizeOf(context).width < 380
      ? m.IconButton.filled(
          onPressed: () => editReminder(),
          tooltip: 'Добавить',
          icon: const Icon(LucideIcons.plus),
        )
      : p.FilledButton.icon(
          onPressed: () => editReminder(),
          icon: const Icon(LucideIcons.plus, size: 19),
          label: const Text('Добавить'),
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
          ? LucideIcons.circleCheck
          : icons[next.r.icon] ?? LucideIcons.clock,
      onTap: next == null ? null : () => editReminder(next.r),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title(
          isToday ? 'Сегодня' : dateLabel(day),
          subtitle: isToday ? dateLabel(day) : null,
          trailing: addButton(),
        ),
        const SizedBox(height: 21),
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
          builder: (context, constraints) => constraints.maxWidth >= 630
              ? IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: progress),
                      const SizedBox(width: 14),
                      Expanded(child: nextCard),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [progress, const SizedBox(height: 12), nextCard],
                ),
        ),
        const SizedBox(height: 14),
        WeekStrip(
          day: day,
          onChanged: (value) {
            if (mounted) setState(() => day = value);
          },
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Расписание',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.5,
                ),
              ),
            ),
            if (!isToday)
              p.TextButton(
                onPressed: () => setState(() => day = now),
                child: const Text('Сегодня'),
              ),
            m.IconButton(
              tooltip: showDone ? 'Скрыть выполненные' : 'Показать выполненные',
              onPressed: () => setState(() => showDone = !showDone),
              icon: AnimatedSwitcher(
                duration: motionDuration(context),
                child: Icon(
                  showDone ? LucideIcons.eye : LucideIcons.eyeOff,
                  key: ValueKey(showDone),
                  color: scheme.primary,
                  size: 21,
                ),
              ),
            ),
          ],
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

  Widget groupTile(Entry g) {
    final col = Color(g.data['color'] as int? ?? amethyst.toARGB32());
    final count = store.reminders.where((r) => r.groupId == g.id).length;
    return MotionCard(
      radius: 25,
      onTap: () => go('group', selectedGroup: g.id),
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: ShapeDecoration(
                  color: col.withValues(alpha: .18),
                  shape: continuous(16),
                ),
                child: Icon(
                  icons[g.icon] ?? LucideIcons.folder,
                  color: col,
                  size: 22,
                ),
              ),
              const Spacer(),
              Icon(
                g.shared ? LucideIcons.cloud : LucideIcons.hardDrive,
                size: 17,
                color: scheme.onSurfaceVariant,
                semanticLabel: g.shared ? 'На сервере' : 'Локальная',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            g.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
          const SizedBox(height: 4),
          Text('Задач: $count', style: muted),
        ],
      ),
    );
  }

  Widget all() {
    final g = store.entries[group];
    final rs =
        store.reminders
            .where(
              (r) =>
                  (group == null || r.groupId == group) &&
                  r.title.toLowerCase().contains(search.toLowerCase()),
            )
            .toList()
          ..sort((a, b) => a.due.compareTo(b.due));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title(
          g?.title ?? 'Все напоминания',
          subtitle: g == null
              ? 'Группы и расписания'
              : g.shared
              ? 'Синхронизируемая группа'
              : 'Локальная группа',
          trailing: addButton(),
        ),
        const SizedBox(height: 20),
        if (g != null)
          Wrap(
            spacing: 8,
            children: [
              p.TextButton(
                onPressed: () => go('all'),
                child: const Text('Все группы'),
              ),
              p.TextButton(
                onPressed: () => editGroup(g),
                child: const Text('Изменить группу'),
              ),
              if (g.shared || store.paired)
                p.TextButton(
                  onPressed: () => copyGroup(g),
                  child: Text(g.shared ? 'Локальная копия' : 'Копия на сервер'),
                ),
              p.TextButton(
                onPressed: () => remove(g),
                child: const Text('Удалить группу'),
              ),
            ],
          )
        else ...[
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Мои группы',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                ),
              ),
              p.TextButton(
                onPressed: () => editGroup(),
                child: const Text('+ Группа'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ResponsiveCards(
            minWidth: 155,
            children: [for (final g in store.groups) groupTile(g)],
          ),
        ],
        const SizedBox(height: 16),
        p.TextField(
          decoration: const p.InputDecoration(
            hintText: 'Поиск напоминаний',
            prefixIcon: Icon(LucideIcons.search),
          ),
          onChanged: (v) => setState(() => search = v),
        ),
        const SizedBox(height: 20),
        section('Напоминания', rs.length),
        if (rs.isEmpty)
          empty(
            LucideIcons.listTodo,
            'Нет напоминаний',
            'Создай напоминание или выбери другую группу.',
          ),
        for (final r in rs) row(r, null),
      ],
    );
  }

  Widget history() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      title('История', subtitle: 'Кто и когда отметил выполнение'),
      const SizedBox(height: 24),
      if (store.history.isEmpty)
        empty(
          LucideIcons.history,
          'История пока пуста',
          'Выполненные напоминания появятся здесь.',
        ),
      for (final e in store.history)
        Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: card(
            p.ListRow(
              leading: Icon(LucideIcons.circleCheck, color: scheme.primary),
              title: Text(e.title),
              subtitle: Text(
                '${e.actorName.isEmpty ? 'Это устройство' : e.actorName} · ${dateLabel(DateTime.parse(e.data['completedAt'] as String).toLocal())} ${timeLabel(DateTime.parse(e.data['completedAt'] as String).toLocal())}',
              ),
            ),
          ),
        ),
    ],
  );
  Future<void> rename(String id, String old) async {
    final name = await inputDialog('Имя устройства', 'Имя', initial: old);
    if (name != null) await action(() => store.renameDevice(id, name));
  }

  Future<String?> inputDialog(
    String title,
    String hint, {
    String initial = '',
  }) async {
    final controller = TextEditingController(text: initial);
    final result = await m.showDialog<String>(
      context: context,
      builder: (ctx) => m.AlertDialog(
        title: Text(title),
        content: p.TextField(
          controller: controller,
          decoration: p.InputDecoration(hintText: hint),
          autofocus: true,
        ),
        actions: [
          p.TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          p.FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty)
                Navigator.pop(ctx, controller.text.trim());
            },
            child: const Text('Готово'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> revoke(Json d) async {
    final secret = TextEditingController();
    final result = await m.showDialog<String>(
      context: context,
      builder: (ctx) => m.AlertDialog(
        title: Text('Отключить «${d['name']}»?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Устройство потеряет доступ к серверу. Уже загруженные на него данные не будут удалены.',
            ),
            const SizedBox(height: 12),
            field(secret, 'Секрет подключения', secret: true),
          ],
        ),
        actions: [
          p.TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          p.FilledButton(
            onPressed: () {
              if (secret.text.isNotEmpty) Navigator.pop(ctx, secret.text);
            },
            child: const Text('Отключить'),
          ),
        ],
      ),
    );
    secret.dispose();
    if (result != null)
      await action(() => store.revokeDevice(d['id'] as String, result));
  }

  Future<void> connect() async {
    final result = await showEditor<Json>(
      context,
      (_) => PairEditor(name: store.deviceName, address: store.url),
    );
    if (result != null)
      await action(
        () => store.pair(
          result['url'] as String,
          result['secret'] as String,
          result['name'] as String,
        ),
      );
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
    if (result != null)
      await action(() async {
        await store.send(result['to'] as String, result['text'] as String);
        if (mounted)
          m.ScaffoldMessenger.of(context).showSnackBar(
            const m.SnackBar(content: Text('Уведомление поставлено в очередь')),
          );
      });
  }

  Widget devices() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      title(
        'Устройства',
        subtitle: 'Доверенное пространство синхронизации',
        trailing: store.paired
            ? p.FilledButton.icon(
                onPressed: () => sendDialog(),
                icon: const Icon(LucideIcons.send, size: 17),
                label: const Text('Напомнить'),
              )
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
              store.paired ? store.url : 'Свяжи несколько устройств с собственным HTTPS-сервером. Локальные группы никогда не отправляются.',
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
              trailing: m.PopupMenuButton<String>(
                icon: const Icon(LucideIcons.ellipsis, size: 18),
                onSelected: (value) {
                  if (value == 'rename')
                    rename(d['id'] as String, d['name'] as String);
                  if (value == 'revoke') revoke(d);
                },
                itemBuilder: (_) => [
                  const m.PopupMenuItem(
                    value: 'rename',
                    child: Text('Переименовать'),
                  ),
                  if (store.paired && d['id'] != store.deviceId)
                    const m.PopupMenuItem(
                      value: 'revoke',
                      child: Text('Отключить устройство'),
                    ),
                ],
              ),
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
  Widget settings() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      title('Настройки', subtitle: 'Amethyst Reminder · 0.1.0'),
      const SizedBox(height: 24),
      MotionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.palette, color: scheme.primary, size: 23),
                const SizedBox(width: 11),
                const Expanded(
                  child: Text(
                    'Акцент интерфейса',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final (label, color) in [
                  ('Аметист', amethyst),
                  ('Голубой', const Color(0xFF76A5DC)),
                  ('Мятный', const Color(0xFF6EBAA0)),
                  ('Персик', const Color(0xFFE59B73)),
                  ('Роза', const Color(0xFFD98DAA)),
                  ('Графит', const Color(0xFF94A2B0)),
                ])
                  m.Tooltip(
                    message: label,
                    child: Semantics(
                      label: label,
                      child: SpringPress(
                        selected: store.accentColor == color.toARGB32(),
                        onTap: () => action(
                          () => store.setAppearance(accent: color.toARGB32()),
                        ),
                        shape: continuous(17),
                        child: AnimatedContainer(
                          duration: motionDuration(context),
                          width: 43,
                          height: 43,
                          decoration: ShapeDecoration(
                            color: color,
                            shape: continuous(
                              17,
                              side: BorderSide(
                                color: store.accentColor == color.toARGB32()
                                    ? scheme.onSurface
                                    : const Color(0x00000000),
                                width: 2,
                              ),
                            ),
                          ),
                          child: store.accentColor == color.toARGB32()
                              ? const Icon(
                                  LucideIcons.check,
                                  size: 21,
                                  color: Color(0xFF21162C),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      card(
        Column(
          children: [
            p.ListRow(
              leading: Icon(LucideIcons.monitor, color: scheme.primary),
              title: const Text('Системная тема'),
              trailing: p.Switch(
                value: store.systemTheme,
                onChanged: (v) => action(() async {
                  await store.setAppearance(system: v);
                }),
              ),
            ),
            if (!store.systemTheme)
              p.ListRow(
                leading: Icon(LucideIcons.moon, color: scheme.primary),
                title: const Text('Тёмная тема'),
                trailing: p.Switch(
                  value: store.dark,
                  onChanged: (v) => action(() async {
                    await store.setAppearance(darkMode: v);
                  }),
                ),
              ),
            p.ListRow(
              leading: Icon(LucideIcons.bell, color: scheme.primary),
              title: const Text('Уведомления'),
              subtitle: Text(
                notifier.error ??
                    (Platform.isAndroid
                        ? 'Разреши уведомления и точные будильники'
                        : 'На Linux оставь приложение запущенным'),
              ),
              trailing: p.TextButton(
                onPressed: () => action(notifier.permissions),
                child: const Text('Настроить'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Конфиденциальность',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              'Данные локальных групп хранятся на устройстве. Серверные группы доступны всем доверенным устройствам. Не используй приложение как единственный источник критичных медицинских напоминаний.',
              style: muted,
            ),
          ],
        ),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final content = switch (page) {
      'today' => today(),
      'all' || 'group' => all(),
      'history' => history(),
      'devices' => devices(),
      _ => settings(),
    };
    return m.Scaffold(
      backgroundColor: scheme.surfaceContainerLow,
      body: p.Surface(
        color: scheme.surfaceContainerLow,
        child: SafeArea(
          child: Row(
            children: [
              if (wide) sidebar(),
              Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: PageMotion(
                        child: Align(
                          key: ValueKey('$page/$group'),
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1020),
                            child: ListView(
                              key: PageStorageKey('$page/$group'),
                              padding: EdgeInsets.fromLTRB(
                                wide ? 26 : 16,
                                wide ? 28 : 18,
                                wide ? 32 : 16,
                                24,
                              ),
                              children: [content],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (!wide) bottomNav(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget field(
  TextEditingController c,
  String label, {
  bool secret = false,
  int lines = 1,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
      const SizedBox(height: 6),
      p.TextField(
        controller: c,
        obscureText: secret,
        maxLines: lines,
        decoration: p.InputDecoration(hintText: label),
      ),
    ],
  ),
);
Widget iconPicker(String value, ValueChanged<String> set) => Wrap(
  spacing: 6,
  runSpacing: 6,
  children: [
    for (final e in icons.entries)
      m.ChoiceChip(
        label: Icon(e.value, size: 19),
        tooltip: e.key,
        selected: e.key == value,
        onSelected: (_) => set(e.key),
      ),
  ],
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
    if (!widget.groups.any((g) => g.id == group))
      group = widget.groups.first.id;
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
    title: Text(
      widget.existing == null ? 'Новое напоминание' : 'Изменить напоминание',
    ),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            field(title, 'Название'),
            field(note, 'Заметка (необязательно)', lines: 3),
            m.DropdownButtonFormField<String>(
              initialValue: group,
              isExpanded: true,
              decoration: const m.InputDecoration(labelText: 'Группа'),
              items: widget.groups
                  .where(
                    (g) =>
                        widget.existing == null ||
                        g.shared == widget.existing!.shared,
                  )
                  .map(
                    (g) =>
                        m.DropdownMenuItem(value: g.id, child: Text(g.title)),
                  )
                  .toList(),
              onChanged: (v) => setState(() => group = v!),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              children: [
                p.OutlinedButton.icon(
                  onPressed: () async {
                    final selected = await m.showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (selected != null)
                      setState(
                        () => date = DateTime(
                          selected.year,
                          selected.month,
                          selected.day,
                          date.hour,
                          date.minute,
                        ),
                      );
                  },
                  icon: const Icon(LucideIcons.calendar, size: 17),
                  label: Text(dateLabel(date)),
                ),
                p.OutlinedButton.icon(
                  onPressed: () async {
                    final selected = await m.showTimePicker(
                      context: context,
                      initialTime: m.TimeOfDay.fromDateTime(date),
                    );
                    if (selected != null)
                      setState(
                        () => date = DateTime(
                          date.year,
                          date.month,
                          date.day,
                          selected.hour,
                          selected.minute,
                        ),
                      );
                  },
                  icon: const Icon(LucideIcons.clock, size: 17),
                  label: Text(timeLabel(date)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            m.DropdownButtonFormField<String>(
              initialValue: repeat,
              decoration: const m.InputDecoration(labelText: 'Повторение'),
              items: const [
                m.DropdownMenuItem(value: 'once', child: Text('Один раз')),
                m.DropdownMenuItem(value: 'daily', child: Text('Каждый день')),
                m.DropdownMenuItem(
                  value: 'weekly',
                  child: Text('Каждую неделю'),
                ),
              ],
              onChanged: (v) => setState(() => repeat = v!),
            ),
            const SizedBox(height: 16),
            const Text('Иконка'),
            const SizedBox(height: 5),
            iconPicker(icon, (v) => setState(() => icon = v)),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: m.Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      p.TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      p.FilledButton(onPressed: save, child: const Text('Сохранить')),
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

  @override
  Widget build(BuildContext context) => EditorPanel(
    title: Text(widget.existing == null ? 'Новая группа' : 'Изменить группу'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            field(name, 'Название'),
            const Text('Цвет'),
            Wrap(
              spacing: 8,
              children: [
                for (final c in colors)
                  m.ChoiceChip(
                    label: Container(
                      width: 21,
                      height: 21,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                      ),
                    ),
                    selected: color == c,
                    onSelected: (_) => setState(() => color = c),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text('Иконка'),
            iconPicker(icon, (v) => setState(() => icon = v)),
            const SizedBox(height: 12),
            p.ListRow(
              title: const Text('Синхронизировать'),
              subtitle: Text(
                widget.existing != null
                    ? 'Тип группы нельзя изменить после создания'
                    : widget.paired
                    ? 'Доступна всем подключённым устройствам'
                    : 'Сначала подключи сервер',
              ),
              trailing: p.Switch(
                value: shared,
                onChanged: widget.paired && widget.existing == null
                    ? (v) => setState(() => shared = v)
                    : null,
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      p.TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      p.FilledButton(
        onPressed: () {
          if (name.text.trim().isNotEmpty && name.text.length <= 80)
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
        child: const Text('Сохранить'),
      ),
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

  @override
  Widget build(BuildContext context) => EditorPanel(
    title: const Text('Подключить свой сервер'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            field(url, 'HTTPS-адрес'),
            field(secret, 'Секрет подключения', secret: true),
            field(name, 'Имя устройства'),
            const Text(
              'Все подключённые устройства смогут видеть и изменять синхронизируемые группы. Подключай только доверенные устройства.',
            ),
          ],
        ),
      ),
    ),
    actions: [
      p.TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      p.FilledButton(
        onPressed: () {
          if (url.text.trim().isNotEmpty &&
              secret.text.isNotEmpty &&
              name.text.trim().isNotEmpty)
            Navigator.pop(context, {
              'url': url.text,
              'secret': secret.text,
              'name': name.text.trim(),
            });
        },
        child: const Text('Подключить'),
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

  @override
  Widget build(BuildContext context) => EditorPanel(
    title: const Text('Отправить напоминание'),
    content: SizedBox(
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          m.DropdownButtonFormField<String>(
            initialValue: target,
            isExpanded: true,
            items: widget.targets
                .map(
                  (d) => m.DropdownMenuItem(
                    value: d['id'] as String,
                    child: Text(
                      d['name'] as String,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => target = v!),
          ),
          const SizedBox(height: 14),
          field(message, 'Сообщение', lines: 3),
        ],
      ),
    ),
    actions: [
      p.TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      p.FilledButton(
        onPressed: () {
          if (message.text.trim().isNotEmpty && message.text.length <= 300)
            Navigator.pop(context, {'to': target, 'text': message.text.trim()});
        },
        child: const Text('Отправить'),
      ),
    ],
  );
}
