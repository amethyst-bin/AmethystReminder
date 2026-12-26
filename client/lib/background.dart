import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:workmanager/workmanager.dart';

import 'model.dart';
import 'notifications.dart';

const _job = 'amethyst-inbox-v1';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      final dir = await getApplicationSupportDirectory();
      final file = File('${dir.path}/amethyst.json');
      if (!await file.exists()) return true;
      final data = jsonDecode(await file.readAsString()) as Json;
      if (data['enabled'] != true) return true;
      final token = await const FlutterSecureStorage().read(
        key: 'device_token',
      );
      final url = data['url'] as String? ?? '';
      if (token == null || url.isEmpty) return true;
      Future<Json> post(List<String> ack, {bool pull = false}) async {
        final response = await http
            .post(
              Uri.parse('$url/v1/${pull ? 'sync' : 'inbox'}'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'ack': ack,
                if (pull) 'cursor': data['cursor'] ?? 0,
              }),
            )
            .timeout(const Duration(seconds: 15));
        if (response.statusCode != 200) throw Exception('Inbox unavailable');
        return jsonDecode(response.body) as Json;
      }

      // Fetch the same mailbox plus changes since the foreground cursor.
      // Never send the outbox or advance that cursor from this isolate.
      final result = await post([], pull: true);
      final completions = (result['records'] as List)
          .where((record) => record['kind'] == 'completion')
          .toList();
      final cache = File('${dir.path}/background-completions.json');
      final temp = File('${cache.path}.tmp');
      await temp.writeAsString(
        jsonEncode({'deviceId': data['deviceId'], 'records': completions}),
        flush: true,
      );
      await temp.rename(cache.path);
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
        ),
      );
      final android = plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (await android?.areNotificationsEnabled() != true) return true;
      final received = Directory('${dir.path}/background-inbox');
      await received.create(recursive: true);
      final seen = (data['seenNotifications'] as List? ?? [])
          .cast<String>()
          .toSet();
      final ack = <String>[];
      for (final raw in result['messages'] as List) {
        final msg = Map<String, dynamic>.from(raw as Map);
        final id = msg['id'] as String;
        final name = base64Url.encode(utf8.encode(id)).replaceAll('=', '');
        final entry = File('${received.path}/$name.json');
        if (!seen.contains(id) && !await entry.exists()) {
          await plugin.show(
            notificationId('message:$id'),
            'Напоминание · ${msg['fromName']}',
            msg['text'] as String,
            RemindersNotifier.details(data['sound'] != false),
          );
          final tmp = File('${entry.path}.tmp');
          await tmp.writeAsString(jsonEncode(msg), flush: true);
          await tmp.rename(entry.path);
        }
        ack.add(id);
      }
      for (var i = 0; i < ack.length; i += 250) {
        await post(ack.skip(i).take(250).toList());
      }
      return true;
    } catch (_) {
      return false;
    }
  });
}

Future<void> initializeBackgroundInbox() async {
  if (!Platform.isAndroid) return;
  await Workmanager().initialize(callbackDispatcher);
  await Workmanager().registerPeriodicTask(
    _job,
    _job,
    frequency: const Duration(minutes: 15),
    constraints: Constraints(networkType: NetworkType.connected),
  );
}
