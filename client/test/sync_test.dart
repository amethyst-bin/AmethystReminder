import 'dart:convert';

import 'package:amethyst_reminder/model.dart';
import 'package:amethyst_reminder/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:timezone/data/latest_all.dart' as tz;

class _Client extends ReminderStore {
  _Client(String name) {
    deviceName = name;
    url = 'https://sync.invalid';
    token = newId();
    enabled = true;
  }
  @override
  Future<void> persist() async {}
}

void main() {
  setUpAll(tz.initializeTimeZones);
  test(
    'desktop completion, background preview and undo converge on phone',
    () async {
      final pc = _Client('Desktop'), phone = _Client('Phone');
      final records = <String, Json>{};
      var revision = 0;
      var offline = false;
      await http.runWithClient(
        () async {
          final due = DateTime.utc(2026, 1, 2, 6, 30);
          await pc.change(
            Entry(
              id: 'g',
              kind: 'group',
              data: {'name': 'Test', 'shared': true},
            ),
          );
          await pc.change(
            Entry(
              id: 'r',
              kind: 'reminder',
              data: {
                'groupId': 'g',
                'title': 'Example',
                'repeat': 'daily',
                'zone': 'Asia/Tokyo',
                'due': due.toIso8601String(),
                'shared': true,
              },
            ),
          );
          await pc.sync();
          await phone.sync();
          final reminder = phone.reminders.single;
          final date = occurrenceOn(reminder, due.toLocal())!;
          expect(date.millisecondsSinceEpoch, due.millisecondsSinceEpoch);
          await pc.toggle(pc.reminders.single, due);
          offline = true;
          await pc.sync();
          expect(pc.pending, hasLength(1));
          offline = false;
          await pc.sync();
          expect(pc.pending, isEmpty);
          final cache = {
            'deviceId': phone.deviceId,
            'records': records.values.toList(),
          };
          phone.mergeBackgroundCompletions(cache);
          expect(phone.done(reminder, date), isTrue);
          expect(phone.cursor, 2);
          await phone.sync();
          expect(phone.done(reminder, date), isTrue);
          expect(phone.completion(reminder, date)?.actorName, 'Desktop');
          expect(
            phone.done(reminder, date.add(const Duration(days: 1))),
            isFalse,
          );
          await pc.toggle(pc.reminders.single, due);
          await pc.sync();
          await phone.sync();
          phone.mergeBackgroundCompletions(cache);
          expect(phone.done(reminder, date), isFalse);
          await phone.toggle(reminder, date);
          await pc.toggle(pc.reminders.single, due);
          await pc.toggle(pc.reminders.single, due);
          await pc.sync();
          phone.mergeBackgroundCompletions({
            'deviceId': phone.deviceId,
            'records': records.values.toList(),
          });
          expect(phone.done(reminder, date), isTrue);
          expect(phone.pending, hasLength(1));
          await phone.sync();
          await pc.sync();
          expect(pc.done(reminder, due), isTrue);
        },
        () => MockClient((request) async {
          if (offline) throw http.ClientException('offline');
          final body = jsonDecode(request.body) as Json;
          for (final op in body['operations'] as List) {
            final record = op['record'] as Json;
            records[record['id'] as String] = {
              ...record,
              'revision': ++revision,
            };
          }
          return http.Response(
            jsonEncode({
              'cursor': revision,
              'devices': [],
              'messages': [],
              'records': records.values
                  .where((r) => r['revision'] > body['cursor'])
                  .toList(),
            }),
            200,
          );
        }),
      );
    },
  );
}
