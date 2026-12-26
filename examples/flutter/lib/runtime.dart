import 'dart:io';

String runtimeValue(String key) => Platform.environment[key] ?? '';
