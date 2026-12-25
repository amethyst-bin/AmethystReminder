import 'package:amethyst_reminder/main.dart';
import 'package:amethyst_reminder/model.dart';
import 'package:amethyst_reminder/notifications.dart';
import 'package:amethyst_reminder/store.dart';
import 'package:amethyst_reminder/ui/forms.dart';
import 'package:flutter/material.dart' as m;
import 'package:flutter_test/flutter_test.dart';
import 'package:amethyst_reminder/sound.dart';
import 'package:prism_ui/prism_ui.dart' as p;
import 'package:timezone/data/latest_all.dart' as tz;

// No host notifications, network, or filesystem writes in widget tests.
class _MemoryStore extends ReminderStore {
  @override
  Future<void> importBackgroundInbox() async {}
  @override
  Future<void> sync() async {}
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

_MemoryStore fixture() {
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
      final store = fixture();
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
      final filter = find.byType(p.SegmentedControl<String>);
      expect(filter, findsOneWidget);
      expect(
        tester.getTopLeft(filter).dy,
        greaterThan(tester.getBottomLeft(find.byType(p.SearchField)).dy),
      );
      await tester.enterText(find.byType(m.EditableText).first, 'книгу');
      await tester.pumpAndSettle();
      tester.widget<p.SegmentedControl<String>>(filter).onChanged('personal');
      await tester.pumpAndSettle();
      expect(
        tester.widget<p.SegmentedControl<String>>(filter).value,
        'personal',
      );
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
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip('Назад').first);
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const m.SizedBox.shrink());
      store.dispose();
    });
  }

  testWidgets(
    'desktop form validates and cancels without changing the schedule',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const m.Size(920, 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final store = fixture()..glass = false;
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

  testWidgets('mobile editor saves through modal sheet', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const m.Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final store = fixture();
    await tester.pumpWidget(
      ReminderApp(store: store, notifier: _SilentNotifier()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Добавить'));
    await tester.pumpAndSettle();
    expect(find.byType(m.BottomSheet), findsNothing);
    expect(find.byType(EditorPanel), findsOneWidget);
    expect(find.text('Новое напоминание'), findsOneWidget);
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
        (e) => e.title == 'Новая задача' && e.repeat == 'daily',
      ),
      isTrue,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const m.SizedBox.shrink());
    store.dispose();
  });
}
