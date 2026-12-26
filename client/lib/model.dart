import 'dart:math';

import 'package:timezone/timezone.dart' as tz;

typedef Json = Map<String, dynamic>;

String newId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

class Entry {
  Entry({
    required this.id,
    required this.kind,
    required this.data,
    this.deleted = false,
    this.revision = 0,
    this.actor = '',
    this.actorName = '',
  });
  final String id, kind, actor, actorName;
  final Json data;
  final bool deleted;
  final int revision;
  bool get shared => data['shared'] == true;
  String get title => (data['title'] ?? data['name'] ?? '') as String;
  String get groupId => data['groupId'] as String? ?? '';
  String get icon => data['icon'] as String? ?? 'bell';
  DateTime get due => DateTime.parse(data['due'] as String).toLocal();
  String get repeat => data['repeat'] as String? ?? 'once';
  factory Entry.fromJson(Json j) => Entry(
    id: j['id'] as String,
    kind: j['kind'] as String,
    data: Map<String, dynamic>.from(j['data'] as Map? ?? {}),
    deleted: j['deleted'] == true,
    revision: j['revision'] as int? ?? 0,
    actor: j['actor'] as String? ?? '',
    actorName: j['actorName'] as String? ?? '',
  );
  Json toJson() => {
    'id': id,
    'kind': kind,
    'data': data,
    'deleted': deleted,
    'revision': revision,
    'actor': actor,
    'actorName': actorName,
  };
}

// A recurring reminder is anchored in its creation timezone, so devices
// in different zones calculate the same occurrence ID and share completion.
tz.Location reminderZone(Entry r) {
  try {
    return tz.getLocation(r.data['zone'] as String? ?? 'UTC');
  } catch (_) {
    return tz.UTC;
  }
}

DateTime? occurrenceOn(Entry r, DateTime day) {
  final location = reminderZone(r);
  final start = tz.TZDateTime.from(r.due, location);
  final localDay = DateTime(day.year, day.month, day.day);
  final zoneDay = tz.TZDateTime.from(localDay, location);
  final first = DateTime.utc(start.year, start.month, start.day);
  for (var offset = -1; offset <= 2; offset++) {
    final date = DateTime.utc(
      zoneDay.year,
      zoneDay.month,
      zoneDay.day + offset,
    );
    if (date.isBefore(first)) continue;
    if (r.repeat == 'once' && date != first) continue;
    if (r.repeat == 'weekly' && date.weekday != first.weekday) continue;
    // The device calendar follows Dart's local zone. tz.local can still be
    // UTC if platform zone detection failed or the device changed zone.
    final value = r.repeat == 'once'
        ? r.due
        : tz.TZDateTime(
            location,
            date.year,
            date.month,
            date.day,
            start.hour,
            start.minute,
          ).native.toLocal();
    if (value.year == day.year &&
        value.month == day.month &&
        value.day == day.day) {
      return value;
    }
  }
  return null;
}

String occurrenceId(String reminderId, DateTime due) =>
    '$reminderId:${due.toUtc().millisecondsSinceEpoch}';

Iterable<DateTime> upcoming(Entry r, DateTime now, {int days = 30}) sync* {
  if (r.repeat == 'once') {
    if (r.due.isAfter(now)) yield r.due;
    return;
  }
  for (var i = 0; i <= days; i++) {
    final date = DateTime(now.year, now.month, now.day + i);
    final occurrence = occurrenceOn(r, date);
    if (occurrence != null && occurrence.isAfter(now)) yield occurrence;
  }
}

String dateLabel(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
String timeLabel(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
