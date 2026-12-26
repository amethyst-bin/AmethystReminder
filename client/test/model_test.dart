import 'package:amethyst_reminder/model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as zones;

void main() {
  setUpAll(tz.initializeTimeZones);
  Entry reminder(String repeat) => Entry(
    id: 'r',
    kind: 'reminder',
    data: {
      'due': DateTime(2026, 12, 25, 9, 30).toUtc().toIso8601String(),
      'repeat': repeat,
      'zone': 'UTC',
    },
  );
  test('one-time reminders only appear on their scheduled day', () {
    final r = reminder('once');
    expect(occurrenceOn(r, DateTime(2026, 12, 25)), r.due);
    expect(occurrenceOn(r, DateTime(2026, 12, 26)), isNull);
  });
  test('daily and weekly occurrences use separate completion identifiers', () {
    final r = reminder('daily');
    final a = occurrenceOn(r, DateTime(2026, 12, 25))!;
    final b = occurrenceOn(r, DateTime(2026, 12, 26))!;
    expect(occurrenceId(r.id, a), isNot(occurrenceId(r.id, b)));
    expect(occurrenceOn(reminder('weekly'), DateTime(2026, 12, 26)), isNull);
    expect(occurrenceOn(reminder('weekly'), DateTime(2027, 1, 1)), isNotNull);
  });
  test('local midnight uses device calendar even with stale plugin zone', () {
    final previous = zones.local;
    addTearDown(() => zones.setLocalLocation(previous));
    for (final zone in ['Pacific/Kiritimati', 'Pacific/Honolulu']) {
      zones.setLocalLocation(zones.getLocation(zone));
      final local = DateTime(2026, 1, 3, 0, 5);
      final r = Entry(
        id: 'night',
        kind: 'reminder',
        data: {
          'due': local.toUtc().toIso8601String(),
          'repeat': 'daily',
          'zone': 'UTC',
        },
      );
      final occurrence = occurrenceOn(r, local)!;
      expect(occurrenceId(r.id, occurrence), occurrenceId(r.id, local.toUtc()));
      expect(occurrence.hour, 0);
    }
  });
  test('record scope and tombstone round-trip', () {
    final e = Entry(
      id: 'g',
      kind: 'group',
      deleted: true,
      data: {'shared': false, 'name': 'Private'},
    );
    final restored = Entry.fromJson(e.toJson());
    expect(restored.shared, isFalse);
    expect(restored.deleted, isTrue);
  });
}
