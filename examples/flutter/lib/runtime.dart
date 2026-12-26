import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

// Local simulator builds can load a one-time configuration after installation.
// Never bundle an owner token or a feedback key into CI artifacts.
Map<String, dynamic> _readSimulatorConfig() {
  if (!kDebugMode || !Platform.isIOS) return const {};
  final file = File('${Directory.systemTemp.path}/floop-demo.json');
  if (!file.existsSync()) return const {};
  try {
    final raw = file.readAsStringSync();
    file.deleteSync();
    final config = jsonDecode(raw);
    if (config is Map<String, dynamic>) return config;
  } on FileSystemException {
    return const {};
  } on FormatException {
    return const {};
  }
  return const {};
}

final _simulator = _readSimulatorConfig();

String runtimeValue(String key) {
  final value = _simulator[key] ?? Platform.environment[key];
  return value is String ? value : '';
}
