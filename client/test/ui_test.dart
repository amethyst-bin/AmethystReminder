import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:amethyst_reminder/main.dart';
import 'package:amethyst_reminder/model.dart';
import 'package:amethyst_reminder/notifications.dart';
import 'package:amethyst_reminder/store.dart';
import 'package:amethyst_reminder/ui/forms.dart';
import 'package:amethyst_reminder/ui/theme_preview.dart';
import 'package:flutter/material.dart' as m;
import 'package:flutter_test/flutter_test.dart';
import 'package:amethyst_reminder/sound.dart';
import 'package:prism_ui/prism_ui.dart' as p;
import 'package:timezone/data/latest_all.dart' as tz;

// No host notifications, network, or filesystem writes in widget tests.
class _MemoryStore extends ReminderStore {
  @override
  Future<void> persist() async {}
  @override
  Future<void> importBackgroundInbox() async {}
  @override
  Future<void> sync() async {
    onSync?.call();
  }

  void Function()? onSync;
  @override
  Future<void> change(Entry e) async {
    entries[e.id] = e;
    notifyListeners();
  }
}

class _SilentNotifier extends RemindersNotifier {
  _SilentNotifier() {
    available = true;
  }
  @override
  Future<void> update(ReminderStore store) async {}
}

_MemoryStore _fixture() {
  final store = _MemoryStore();
  store.entries['personal'] = Entry(
    id: 'personal',
    kind: 'group',
    data: {'name': 'Моя группа', 'shared': false, 'icon': 'book'},
  );
  final now = DateTime.now();
  store.entries['reminder'] = Entry(
    id: 'reminder',
    kind: 'reminder',
    data: {
      'title': 'Прочитать книгу',
      'groupId': 'personal',
      'shared': false,
      'due': DateTime(
        now.year,
        now.month,
        now.day,
        12,
      ).toUtc().toIso8601String(),
      'repeat': 'once',
      'zone': 'UTC',
      'icon': 'book',
    },
  );
  return store;
}

void main() {
  setUpAll(tz.initializeTimeZones);
  test('bell is a non-silent PCM wave and quiet channel is distinct', () {
    final wave = bellWave();
    expect(String.fromCharCodes(wave.take(4)), 'RIFF');
    expect(wave.skip(44).any((b) => b != 0), isTrue);
    expect(RemindersNotifier.details(true).android!.playSound, isTrue);
    expect(RemindersNotifier.details(false).android!.playSound, isFalse);
    expect(
      RemindersNotifier.details(true).android!.channelId,
      isNot(RemindersNotifier.details(false).android!.channelId),
    );
  });

  for (final (width, height) in [
    (390.0, 844.0),
    (320.0, 650.0),
    (1150.0, 800.0),
  ]) {
    testWidgets('dashboard and navigation fit $width x $height', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = m.Size(width, height);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final store = _fixture();
      await tester.pumpWidget(
        ReminderApp(store: store, notifier: _SilentNotifier()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Прогресс дня'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (width >= 760) {
        await tester.tap(find.byKey(const m.ValueKey('Группы')));
      } else {
        tester
            .widget<p.NavigationDock>(find.byType(p.NavigationDock))
            .onSelected(1);
      }
      await tester.pumpAndSettle();
      expect(find.text('История'), findsNothing);
      final filter = find.byKey(const m.ValueKey('group-filter'));
      expect(filter, findsOneWidget);
      expect(
        find.descendant(
          of: filter,
          matching: find.byType(p.SegmentedControl<String>),
        ),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(filter).dy,
        greaterThan(tester.getBottomLeft(find.byType(p.SearchField)).dy),
      );
      await tester.enterText(find.byType(m.EditableText).first, 'книгу');
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(find.text('Моя группа').first));
      await tester.pumpAndSettle();
      expect(find.text('Моя группа'), findsNWidgets(2));
      expect(find.byIcon(icons['book']!), findsWidgets);
      expect(find.text('Прочитать книгу'), findsOneWidget);
      expect(
        tester
            .widget<m.EditableText>(find.byType(m.EditableText).first)
            .controller
            .text,
        'книгу',
      );
      expect(tester.takeException(), isNull);
      if (width >= 760) {
        await tester.tap(find.byKey(const m.ValueKey('Настройки')));
      } else {
        final dock = tester.widget<p.NavigationDock>(
          find.byType(p.NavigationDock),
        );
        expect(dock.destinations, hasLength(3));
        dock.onSelected(2);
      }
      await tester.pumpAndSettle();
      for (final (label, expected) in [
        ('Устройства', 'Подключённые устройства'),
        ('Оформление', 'Liquid Glass'),
        ('Уведомления', 'Проверить уведомление'),
      ]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(find.text(expected), findsOneWidget);
        if (label == 'Оформление') {
          await tester.tap(find.byType(ThemePreview).at(2));
          await tester.pumpAndSettle();
          expect(store.systemTheme, isFalse);
          expect(store.dark, isTrue);
        }
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip('Назад').first);
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const m.SizedBox.shrink());
      store.dispose();
    });
  }

  testWidgets('phone shows desktop completion on resume', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const m.Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final store = _fixture()..enabled = true;
    final r = store.reminders.single;
    r.data['shared'] = true;
    store.groups.single.data['shared'] = true;
    await tester.pumpWidget(
      ReminderApp(store: store, notifier: _SilentNotifier()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Выполнено'), findsNothing);
    tester.binding.handleAppLifecycleStateChanged(m.AppLifecycleState.paused);
    store.onSync = () => store.mergeBackgroundCompletions({
      'deviceId': store.deviceId,
      'records': [
        Entry(
          id: occurrenceId(r.id, r.due.toUtc()),
          kind: 'completion',
          data: {'shared': true, 'done': true},
          actorName: 'Desktop',
          revision: 1,
        ).toJson(),
      ],
    });
    tester.binding.handleAppLifecycleStateChanged(m.AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.textContaining('✓ Desktop'), findsOneWidget);
    expect(tester.widget<p.Checkbox>(find.byType(p.Checkbox)).value, isTrue);
    await tester.pumpWidget(const m.SizedBox.shrink());
    store.dispose();
  });

  testWidgets(
    'desktop form validates and cancels without changing the schedule',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const m.Size(920, 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final store = _fixture()..glass = false;
      await tester.pumpWidget(
        ReminderApp(store: store, notifier: _SilentNotifier()),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Добавить'));
      await tester.pumpAndSettle();
      expect(find.byType(EditorPanel), findsOneWidget);
      await tester.tap(find.byTooltip('Сохранить'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Введи название'), findsOneWidget);
      await tester.tap(find.byTooltip('Закрыть').last);
      await tester.pumpAndSettle();
      expect(find.byType(EditorPanel), findsNothing);
      expect(store.reminders, hasLength(1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const m.SizedBox.shrink());
      store.dispose();
    },
  );

  testWidgets('visual accent editor previews, validates and remembers colors', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const m.Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final store = _fixture();
    await tester.pumpWidget(
      ReminderApp(store: store, notifier: _SilentNotifier()),
    );
    await tester.pumpAndSettle();
    tester
        .widget<p.NavigationDock>(find.byType(p.NavigationDock))
        .onSelected(2);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Оформление'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Свой цвет'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Свой цвет'));
    await tester.pumpAndSettle();
    final field = find.byType(m.EditableText).last;
    await tester.tap(find.byKey(const m.ValueKey('hue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const m.ValueKey('saturation-value')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<m.EditableText>(field).controller.text,
      isNot('#9568CE'),
    );
    expect(store.savedColors, isEmpty);
    await tester.enterText(field, '#zz');
    await tester.tap(find.byTooltip('Сохранить'));
    await tester.pumpAndSettle();
    expect(find.textContaining('шесть цифр'), findsOneWidget);
    await tester.enterText(field, '#123ABC');
    await tester.tap(find.byTooltip('Сохранить'));
    await tester.pumpAndSettle();
    expect(store.accentColor, 0xff123abc);
    expect(store.savedColors, [0xff123abc]);
    await tester.pumpWidget(const m.SizedBox.shrink());
    store.dispose();
  });

  testWidgets('mobile editor saves through modal sheet', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const m.Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final store = _fixture();
    await tester.pumpWidget(
      ReminderApp(store: store, notifier: _SilentNotifier()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Добавить'));
    await tester.pumpAndSettle();
    expect(find.byType(m.BottomSheet), findsNothing);
    expect(find.byType(EditorPanel), findsOneWidget);
    expect(find.text('Новое напоминание'), findsOneWidget);
    await tester.tap(find.text('Группа'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(p.PopupMenu),
        matching: find.byIcon(icons['book']!),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Моя группа').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Дата'));
    await tester.pumpAndSettle();
    expect(find.text('Пн'), findsWidgets);
    final weekday = tester.renderObject<RenderParagraph>(find.text('Пн').last);
    expect(weekday.text.style?.decoration, isNot(m.TextDecoration.underline));
    await tester.tap(find.text('17').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Время'));
    await tester.pumpAndSettle();
    expect(find.byType(m.ListWheelScrollView), findsNWidgets(2));
    await tester.drag(
      find.byType(m.ListWheelScrollView).first,
      const m.Offset(0, 88),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('18:00').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    final field = find.byType(m.EditableText).first;
    await tester.enterText(field, 'Новая задача');
    await tester.tap(find.text('Повторение'));
    await tester.pumpAndSettle();
    expect(find.byType(p.PopupMenu), findsWidgets);
    await tester.tap(find.text('Каждый день').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Сохранить'));
    await tester.pumpAndSettle();
    expect(
      store.reminders.any(
        (e) =>
            e.title == 'Новая задача' &&
            e.repeat == 'daily' &&
            e.due.day == 17 &&
            e.due.hour == 18 &&
            e.due.minute == 0,
      ),
      isTrue,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const m.SizedBox.shrink());
    store.dispose();
  });
}
