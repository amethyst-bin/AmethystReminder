import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// A short bell strike with a soft attack. No external files or network.
Uint8List bellWave() {
  const hz = 44100, samples = hz * 4 ~/ 5;
  final bytes = ByteData(44 + samples * 2);
  void tag(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  void u32(int at, int n) => bytes.setUint32(at, n, Endian.little);
  void u16(int at, int n) => bytes.setUint16(at, n, Endian.little);
  tag(0, 'RIFF');
  u32(4, bytes.lengthInBytes - 8);
  tag(8, 'WAVEfmt ');
  u32(16, 16);
  u16(20, 1);
  u16(22, 1);
  u32(24, hz);
  u32(28, 2 * hz);
  u16(32, 2);
  u16(34, 16);
  tag(36, 'data');
  u32(40, samples * 2);
  for (var i = 0; i < samples; i++) {
    final t = i / hz;
    final env = min(1.0, t * 120) * exp(-6 * t) * min(1.0, (samples - i) / 900);
    final wave =
        sin(2 * pi * 880 * t) +
        .32 * sin(2 * pi * 1320 * t) +
        .13 * sin(2 * pi * 1780 * t);
    bytes.setInt16(44 + 2 * i, (wave * env * 14500).round(), Endian.little);
  }
  return bytes.buffer.asUint8List();
}

Future<bool> playLinuxBell() async {
  Directory? dir;
  try {
    dir = await Directory.systemTemp.createTemp('amethyst-');
    final file = File('${dir.path}/bell.wav');
    await file.writeAsBytes(bellWave());
    for (final player in ['pw-play', 'paplay', 'aplay']) {
      try {
        final process = await Process.start(player, [
          file.path,
        ], mode: ProcessStartMode.normal);
        final status = await Future.wait([
          process.exitCode.timeout(
            const Duration(seconds: 4),
            onTimeout: () {
              process.kill(ProcessSignal.sigkill);
              return -1;
            },
          ),
          process.stdout.drain<int>(0),
          process.stderr.drain<int>(0),
        ]);
        if (status.first == 0) return true;
      } on ProcessException {
        continue;
      }
    }
  } on FileSystemException {
    return false;
  } finally {
    try {
      await dir?.delete(recursive: true);
    } on FileSystemException {
      /* best effort */
    }
  }
  return false;
}
