import 'package:amethyst_reminder/main.dart';
import 'package:amethyst_reminder/model.dart';
import 'package:amethyst_reminder/notifications.dart';
import 'package:amethyst_reminder/store.dart';
import 'package:amethyst_reminder/ui/motion.dart';
import 'package:flutter/material.dart' as m;
import 'package:flutter_test/flutter_test.dart';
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
      await tester.tap(find.text('Группы'));
      await tester.pumpAndSettle();
      expect(find.text('Мои группы'), findsWidgets);
      expect(find.text('Моя группа'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('История'));
      await tester.pumpAndSettle();
      expect(find.text('История пока пуста'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Устройства'));
      await tester.pumpAndSettle();
      expect(find.text('Локальный режим'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const m.SizedBox.shrink());
      store.dispose();
    });
  }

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
    await tester.tap(find.text('Добавить'));
    await tester.pumpAndSettle();
    expect(find.byType(m.BottomSheet), findsOneWidget);
    expect(find.byType(EditorPanel), findsOneWidget);
    expect(find.text('Новое напоминание'), findsOneWidget);
    final field = find.byType(m.EditableText).first;
    await tester.enterText(field, 'Новая задача');
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(store.reminders.any((e) => e.title == 'Новая задача'), isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const m.SizedBox.shrink());
    store.dispose();
  });
}
