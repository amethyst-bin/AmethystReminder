import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'model.dart';
import 'store.dart';
import 'sound.dart';

int notificationId(String value) {
  var h = 2166136261;
  for (final c in value.codeUnits) {
    h = ((h ^ c) * 16777619) & 0x7fffffff;
  }
  return h;
}

class RemindersNotifier {
  final plugin = FlutterLocalNotificationsPlugin();
  String zone = 'UTC';
  bool available = false;
  bool? androidAllowed;
  String? error;
  bool _busy = false;
  DateTime _lastTick = DateTime.now().subtract(const Duration(minutes: 1));
  static NotificationDetails details(bool sound, {bool fallback = false}) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          sound ? 'reminders' : 'reminders_quiet',
          sound ? 'Напоминания' : 'Без звука',
          playSound: sound,
          importance: Importance.high,
          priority: Priority.high,
          visibility: NotificationVisibility.private,
        ),
        linux: LinuxNotificationDetails(
          suppressSound: !sound || !fallback,
          sound: sound && fallback
              ? ThemeLinuxSound('message-new-instant')
              : null,
        ),
      );

  Future<void> _show(int id, String title, String body, bool sound) async {
    final fallback = Platform.isLinux && sound && !await playLinuxBell();
    await plugin.show(id, title, body, details(sound, fallback: fallback));
  }

  Future<void> preview(bool sound) async {
    if (!available) throw StateError('Уведомления недоступны');
    await _show(
      notificationId('preview'),
      'Amethyst Reminder',
      'Проверка уведомлений',
      sound,
    );
  }

  Future<void> initialize() async {
    tzdata.initializeTimeZones();
    try {
      zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone));
    } catch (_) {
      zone = 'UTC';
    }
    try {
      await plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          linux: LinuxInitializationSettings(defaultActionName: 'Открыть'),
        ),
      );
      available = true;
      if (Platform.isAndroid) {
        androidAllowed = await plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.areNotificationsEnabled();
      }
    } catch (e) {
      error = 'Уведомления недоступны: $e';
    }
  }

  Future<void> permissions() async {
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      androidAllowed = await android.requestNotificationsPermission();
      await android.requestExactAlarmsPermission();
    }
  }

  Future<void> update(ReminderStore store) async {
    if (!available || _busy) return;
    _busy = true;
    try {
      final now = DateTime.now();
      if (Platform.isAndroid) {
        androidAllowed = await plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.areNotificationsEnabled();
        // Keep messages in the inbox until the OS allows displaying them.
        if (androidAllowed == false) return;
      }
      for (final msg in store.inbox) {
        final id = msg['id'] as String;
        if (!store.seenNotifications.contains(id)) {
          await _show(
            notificationId('message:$id'),
            'Напоминание · ${msg['fromName']}',
            msg['text'] as String,
            store.sound,
          );
          await store.markDelivered(id);
        }
      }
      if (Platform.isAndroid) {
        final candidates = <({Entry record, DateTime date, String key})>[];
        for (final r in store.reminders) {
          for (final date in upcoming(r, now)) {
            if (!store.done(r, date)) {
              candidates.add((
                record: r,
                date: date,
                key:
                    '${store.sound ? 'ring' : 'quiet'}|${occurrenceId(r.id, date)}|${r.title}|${r.data['note'] ?? ''}',
              ));
            }
          }
        }
        candidates.sort((a, b) => a.date.compareTo(b.date));
        final desired = candidates.take(400).toList();
        final keys = desired.map((e) => e.key).toSet();
        final existing = (await plugin.pendingNotificationRequests())
            .map((e) => e.id)
            .toSet();
        for (final old in store.scheduled.difference(keys)) {
          await plugin.cancel(notificationId(old));
        }
        for (final item in desired) {
          final id = notificationId(item.key);
          if (store.scheduled.contains(item.key) && existing.contains(id)) {
            continue;
          }
          final time = tz.TZDateTime.from(item.date, tz.local);
          try {
            await plugin.zonedSchedule(
              id,
              item.record.title,
              item.record.data['note'] as String? ?? '',
              time,
              details(store.sound),
              androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            );
          } on PlatformException {
            await plugin.zonedSchedule(
              id,
              item.record.title,
              item.record.data['note'] as String? ?? '',
              time,
              details(store.sound),
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            );
          }
        }
        if (store.scheduled.length != keys.length ||
            !store.scheduled.containsAll(keys)) {
          store.scheduled
            ..clear()
            ..addAll(keys);
          await store.persist();
        }
      } else if (Platform.isLinux) {
        for (final r in store.reminders) {
          final due = occurrenceOn(r, now);
          if (due != null &&
              !due.isAfter(now) &&
              due.isAfter(_lastTick) &&
              !store.done(r, due)) {
            final key = 'local:${occurrenceId(r.id, due)}';
            if (!store.seenNotifications.contains(key)) {
              await _show(
                notificationId(key),
                r.title,
                r.data['note'] as String? ?? '',
                store.sound,
              );
              store.seenNotifications.add(key);
              await store.persist();
            }
          }
        }
      }
      _lastTick = now;
      error = null;
    } catch (e) {
      error = 'Не удалось обновить уведомления: $e';
    } finally {
      _busy = false;
    }
  }
}
