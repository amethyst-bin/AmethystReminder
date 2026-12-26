import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'model.dart';

class ReminderStore extends ChangeNotifier {
  final entries = <String, Entry>{};
  final pending = <Json>[];
  final devices = <Json>[];
  final inbox = <Json>[];
  final ack = <String>[];
  final seenNotifications = <String>{};
  final scheduled = <String>{};
  final _secure = const FlutterSecureStorage();
  late File _file;
  Future<void> _writes = Future.value();
  String deviceId = newId(),
      deviceName = Platform.localHostname,
      url = '',
      token = '';
  bool glass = true, sound = true;
  bool pureBlack = true, floatingBar = true, slideTabs = true;
  bool ultra = false, filledIcons = false, sidebarGlass = false;
  int textPercent = 0;
  static const fonts = ['Системный', 'serif', 'monospace'];
  String font = fonts.first;
  int cursor = 0;
  final savedColors = <int>[];
  int accentColor = 0xFF9568CE;
  bool enabled = false, syncing = false, dark = false, systemTheme = true;
  String status = 'Локальный режим';
  List<Entry> get groups =>
      entries.values.where((e) => e.kind == 'group' && !e.deleted).toList();
  List<Entry> get reminders => entries.values
      .where(
        (e) =>
            e.kind == 'reminder' &&
            !e.deleted &&
            entries[e.groupId]?.deleted == false,
      )
      .toList();
  bool get paired => url.isNotEmpty && token.isNotEmpty;

  Future<void> open() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    _file = File('${dir.path}/amethyst.json');
    if (await _file.exists()) {
      final j = jsonDecode(await _file.readAsString()) as Json;
      for (final item in j['entries'] as List? ?? []) {
        final e = Entry.fromJson(Map<String, dynamic>.from(item as Map));
        entries[e.id] = e;
      }
      pending.addAll(
        (j['pending'] as List? ?? []).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      );
      devices.addAll(
        (j['devices'] as List? ?? []).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      );
      inbox.addAll(
        (j['inbox'] as List? ?? []).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      );
      ack.addAll((j['ack'] as List? ?? []).cast<String>());
      seenNotifications.addAll(
        (j['seenNotifications'] as List? ?? []).cast<String>(),
      );
      scheduled.addAll((j['scheduled'] as List? ?? []).cast<String>());
      deviceId = j['deviceId'] as String? ?? deviceId;
      deviceName = j['deviceName'] as String? ?? deviceName;
      url = j['url'] as String? ?? '';
      cursor = j['cursor'] as int? ?? 0;
      enabled = j['enabled'] == true;
      glass = j['glass'] != false;
      sound = j['sound'] != false;
      pureBlack = j['pureBlack'] != false;
      floatingBar = j['floatingBar'] != false;
      slideTabs = j['slideTabs'] != false;
      ultra = j['ultra'] == true;
      sidebarGlass = j['sidebarGlass'] == true;
      filledIcons = j['filledIcons'] == true;
      if (fonts.contains(j['font'])) font = j['font'] as String;
      if (const [90, 100, 110, 120].contains(j['textPercent'])) {
        textPercent = j['textPercent'] as int;
      }
      dark = j['dark'] == true;
      systemTheme = j['systemTheme'] != false;
      if (j['savedColors'] case final List palette) {
        savedColors.addAll(
          palette
              .whereType<int>()
              .where((c) => c >= 0xff000000 && c <= 0xffffffff)
              .take(6),
        );
      }
      final savedAccent = j['accentColor'];
      if (savedAccent is int &&
          savedAccent >= 0xFF000000 &&
          savedAccent <= 0xFFFFFFFF) {
        accentColor = savedAccent;
      }
    }
    if (url.isNotEmpty) {
      try {
        token = await _secure.read(key: 'device_token') ?? '';
      } catch (_) {
        status = 'Не удалось прочитать ключ устройства';
      }
    }
    if (groups.isEmpty && entries.isEmpty) {
      final e = Entry(
        id: newId(),
        kind: 'group',
        data: {
          'name': 'Личное',
          'icon': 'sparkles',
          'color': 0xFF9568CE,
          'shared': false,
        },
      );
      entries[e.id] = e;
    }
    await persist();
  }

  Future<void> persist() {
    final content = jsonEncode({
      'entries': entries.values.map((e) => e.toJson()).toList(),
      'pending': pending,
      'inbox': inbox,
      'devices': devices,
      'ack': ack,
      'seenNotifications': seenNotifications.toList(),
      'scheduled': scheduled.toList(),
      'deviceId': deviceId,
      'deviceName': deviceName,
      'url': url,
      'cursor': cursor,
      'enabled': enabled,
      'glass': glass,
      'pureBlack': pureBlack,
      'floatingBar': floatingBar,
      'slideTabs': slideTabs,
      'ultra': ultra,
      'sidebarGlass': sidebarGlass,
      'filledIcons': filledIcons,
      'textPercent': textPercent,
      'font': font,
      'sound': sound,
      'dark': dark,
      'systemTheme': systemTheme,
      'accentColor': accentColor,
      'savedColors': savedColors,
    });
    final write = _writes.catchError((Object _) {}).then((_) async {
      final tmp = File('${_file.path}.tmp');
      await tmp.writeAsString(content, flush: true);
      await tmp.rename(_file.path);
    });
    _writes = write;
    return write;
  }

  Future<void> change(Entry e) async {
    final old = entries[e.id];
    if (old != null && old.shared != e.shared) {
      throw StateError('Storage scope cannot be changed in place');
    }
    final record = Entry(
      id: e.id,
      kind: e.kind,
      data: e.data,
      deleted: e.deleted,
      revision: e.revision,
      actor: deviceId,
      actorName: deviceName,
    );
    entries[e.id] = record;
    if (record.shared) {
      pending.add({'id': newId(), 'record': record.toJson()});
    }
    await persist();
    notifyListeners();
  }

  Future<void> delete(Entry e) async {
    if (e.kind == 'group') {
      for (final r in reminders.where((r) => r.groupId == e.id).toList()) {
        await delete(r);
      }
    }
    await change(Entry(id: e.id, kind: e.kind, data: e.data, deleted: true));
  }

  Entry? completion(Entry r, DateTime date) =>
      entries[occurrenceId(r.id, date)];
  bool done(Entry r, DateTime date) {
    final record = completion(r, date);
    return record != null && !record.deleted && record.data['done'] == true;
  }

  Future<void> toggle(Entry r, DateTime date) => change(
    Entry(
      id: occurrenceId(r.id, date),
      kind: 'completion',
      data: {
        'shared': r.shared,
        'reminderId': r.id,
        'title': r.title,
        'occurrence': date.toUtc().toIso8601String(),
        'completedAt': DateTime.now().toUtc().toIso8601String(),
        'done': !done(r, date),
      },
    ),
  );

  Future<Json> _post(
    String endpoint,
    Json body, {
    bool auth = true,
    String? base,
  }) async {
    final response = await http
        .post(
          Uri.parse('${base ?? url}/v1/$endpoint'),
          headers: {
            'Content-Type': 'application/json',
            if (auth) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    final result = jsonDecode(response.body) as Json;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(result['error'] ?? 'HTTP ${response.statusCode}');
    }
    return result;
  }

  Future<void> pair(String address, String secret, String name) async {
    if (paired) throw Exception('Устройство уже связано с сервером');
    final base = address.trim().replaceFirst(RegExp(r'/+$'), '');
    if (url.isNotEmpty && url != base) {
      throw Exception(
        'Повторное подключение разрешено только к прежнему серверу',
      );
    }
    final u = Uri.parse(base);
    if (u.scheme != 'https' ||
        u.host.isEmpty ||
        u.userInfo.isNotEmpty ||
        u.hasQuery ||
        u.hasFragment ||
        u.path.isNotEmpty) {
      throw Exception('Укажите HTTPS-адрес сервера без пути');
    }
    final result = await _post(
      'enroll',
      {'secret': secret, 'name': name, 'platform': Platform.operatingSystem},
      auth: false,
      base: base,
    );
    final d = result['device'] as Json;
    final key = result['token'] as String;
    await _secure.write(key: 'device_token', value: key);
    token = key;
    url = base;
    deviceId = d['id'] as String;
    deviceName = d['name'] as String;
    enabled = true;
    await persist();
    notifyListeners();
    await sync();
  }

  Future<void> setAppearance({
    bool? system,
    bool? darkMode,
    int? accent,
    bool remember = false,
    bool? black,
    bool? floating,
    bool? sidebar,
    bool? slide,
    bool? filled,
    int? glassLevel,
    int? scale,
    String? family,
  }) async {
    pureBlack = black ?? pureBlack;
    floatingBar = floating ?? floatingBar;
    sidebarGlass = sidebar ?? sidebarGlass;
    slideTabs = slide ?? slideTabs;
    filledIcons = filled ?? filledIcons;
    textPercent = scale ?? textPercent;
    font = family ?? font;
    if (glassLevel != null) {
      glass = glassLevel != 0;
      ultra = glassLevel == 2;
    }
    systemTheme = system ?? systemTheme;
    dark = darkMode ?? dark;
    if (accent != null && accent >= 0xFF000000 && accent <= 0xFFFFFFFF) {
      accentColor = accent;
      if (remember) {
        savedColors.remove(accent);
        savedColors.insert(0, accent);
        if (savedColors.length > 6) savedColors.removeLast();
      }
    }
    await persist();
    notifyListeners();
  }

  Future<void> setEffects({bool? glassEnabled, bool? soundEnabled}) async {
    glass = glassEnabled ?? glass;
    sound = soundEnabled ?? sound;
    await persist();
    notifyListeners();
  }

  Future<void> setSync(bool value) async {
    enabled = value;
    status = value ? 'Ожидание синхронизации' : 'Синхронизация приостановлена';
    await persist();
    notifyListeners();
    if (value) await sync();
  }

  // Background isolates write a separate mailbox; the main isolate alone
  // owns amethyst.json and its outbox/cursor.
  // The cache is a preview only. A normal exchange still fetches every
  // revision, including groups and reminders, before advancing the cursor.
  void mergeBackgroundCompletions(Json cache) {
    if (!enabled || cache['deviceId'] != deviceId) return;
    final dirty = pending.map((op) => (op['record'] as Map)['id']).toSet();
    var changed = false;
    for (final raw in cache['records'] as List) {
      final e = Entry.fromJson(raw as Json);
      if (e.kind != 'completion' ||
          !e.shared ||
          dirty.contains(e.id) ||
          e.revision <= cursor ||
          e.revision <= (entries[e.id]?.revision ?? 0)) {
        continue;
      }
      entries[e.id] = e;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<void> importBackgroundInbox() async {
    final cache = File('${_file.parent.path}/background-completions.json');
    if (enabled && await cache.exists()) {
      mergeBackgroundCompletions(
        jsonDecode(await cache.readAsString()) as Json,
      );
    }
    final dir = Directory('${_file.parent.path}/background-inbox');
    if (!await dir.exists()) return;
    final imported = <File>[];
    await for (final f in dir.list()) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      final msg = jsonDecode(await f.readAsString()) as Json;
      final id = msg['id'] as String;
      if (!inbox.any((e) => e['id'] == id)) inbox.add(msg);
      seenNotifications.add(id);
      imported.add(f);
    }
    if (imported.isNotEmpty) {
      await persist();
      for (final f in imported) {
        await f.delete();
      }
      notifyListeners();
    }
  }

  Future<void> sync() async {
    if (!paired || !enabled || syncing) return;
    syncing = true;
    status = 'Синхронизация…';
    notifyListeners();
    try {
      final batch = pending.take(250).toList();
      final acknowledgements = ack.take(250).toList();
      final result = await _post('sync', {
        'cursor': cursor,
        'operations': batch,
        'ack': acknowledgements,
      });
      final sent = batch.map((e) => e['id']).toSet();
      pending.removeWhere((e) => sent.contains(e['id']));
      ack.removeWhere(acknowledgements.contains);
      final dirty = pending.map((e) => (e['record'] as Map)['id']).toSet();
      for (final j in result['records'] as List) {
        final e = Entry.fromJson(Map<String, dynamic>.from(j as Map));
        if (!dirty.contains(e.id)) entries[e.id] = e;
      }
      cursor = result['cursor'] as int;
      devices
        ..clear()
        ..addAll(
          (result['devices'] as List).map(
            (e) => Map<String, dynamic>.from(e as Map),
          ),
        );
      for (final d in devices) {
        if (d['id'] == deviceId) deviceName = d['name'] as String;
      }
      for (final j in result['messages'] as List) {
        final msg = Map<String, dynamic>.from(j as Map);
        if (!inbox.any((e) => e['id'] == msg['id'])) inbox.add(msg);
      }
      status = 'Синхронизировано';
      await persist();
    } catch (_) {
      status = 'Нет связи с сервером · изменения сохранены локально';
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  Future<void> renameDevice(String id, String name) async {
    if (!paired) {
      deviceName = name;
      await persist();
      notifyListeners();
      return;
    }
    final result = await _post('rename', {'id': id, 'name': name});
    devices
      ..clear()
      ..addAll(
        (result['devices'] as List).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      );
    if (id == deviceId) deviceName = name;
    await persist();
    notifyListeners();
  }

  Future<void> revokeDevice(String id, String secret) async {
    await _post('revoke', {'id': id, 'secret': secret});
    devices.removeWhere((d) => d['id'] == id);
    await persist();
    notifyListeners();
  }

  /// Explicitly copy a group to the other storage scope. The original and
  /// its completion history stay intact. No existing local ID is uploaded.
  Future<String> copyGroup(Entry source) async {
    final shared = !source.shared;
    if (shared && !paired) throw StateError('Connect a server first');
    final id = newId();
    final list = reminders.where((r) => r.groupId == source.id).toList();
    await change(
      Entry(
        id: id,
        kind: 'group',
        data: {
          ...source.data,
          'name': '${source.title} (копия)',
          'shared': shared,
        },
      ),
    );
    for (final r in list) {
      await change(
        Entry(
          id: newId(),
          kind: 'reminder',
          data: {...r.data, 'groupId': id, 'shared': shared},
        ),
      );
    }
    return id;
  }

  Future<void> send(String target, String message) async {
    await _post('notify', {'id': newId(), 'to': target, 'text': message});
  }

  Future<void> markDelivered(String id) async {
    seenNotifications.add(id);
    if (!ack.contains(id)) ack.add(id);
    await persist();
  }
}
