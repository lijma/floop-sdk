import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'floop_feedback.dart' show FloopAttachment, FloopFeedbackClient;

/// Opt-in QA collector. Only wrap a safe, non-sensitive subtree in the
/// RepaintBoundary. No boundary means no screenshot.
class FloopErrors {
  FloopErrors(this.client, {this.safeBoundary, required this.allowed});

  final FloopFeedbackClient client;
  final GlobalKey? safeBoundary;
  final bool Function() allowed;
  bool _busy = false;
  final _recent = <String, DateTime>{};
  VoidCallback? _restore;

  void install() {
    if (_restore != null) return;
    final previous = FlutterError.onError;
    final dispatcher = ui.PlatformDispatcher.instance;
    final uncaught = dispatcher.onError;
    void framework(FlutterErrorDetails details) {
      unawaited(record(details.exception, details.stack ?? StackTrace.empty,
          source: 'framework'));
      previous?.call(details);
    }
    bool asynchronous(Object error, StackTrace stack) {
      unawaited(record(error, stack, source: 'async'));
      return uncaught?.call(error, stack) ?? false;
    }
    FlutterError.onError = framework;
    dispatcher.onError = asynchronous;
    _restore = () {
      if (FlutterError.onError == framework) FlutterError.onError = previous;
      if (dispatcher.onError == asynchronous) dispatcher.onError = uncaught;
    };
  }

  void uninstall() {
    _restore?.call();
    _restore = null;
  }

  Future<FloopAttachment?> _capture() async {
    final layer = safeBoundary?.currentContext?.findRenderObject();
    if (layer is! RenderRepaintBoundary || !layer.attached || !layer.hasSize ||
        layer.size.isEmpty) return null;
    final ratio = (1080 / layer.size.longestSide).clamp(0.0, 1.0);
    final image = await layer.toImage(pixelRatio: ratio);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null || bytes.lengthInBytes > 2000000) return null;
      return FloopAttachment(id: 'screenshot', contentType: 'image/png',
          bytes: bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
    } finally {
      image.dispose();
    }
  }

  /// Call from a catch block for errors already handled by the host.
  Future<String?> record(Object error, StackTrace stack, {String source = 'caught'}) async {
    if (_busy) return null;
    _busy = true;
    try {
      if (!allowed()) return null;
      final type = error is TimeoutException ? 'TimeoutException' :
          error is FormatException ? 'FormatException' :
          error is StateError ? 'StateError' :
          error is TypeError ? 'TypeError' :
          error is RangeError ? 'RangeError' :
          error is FlutterError ? 'FlutterError' : 'Exception';
      final frames = RegExp(r'([A-Za-z0-9_.-]{1,90}\.(?:dart|js):\d{1,8}:\d{1,8})')
          .allMatches(stack.toString()).take(24).map((m) => m[1]!).toList();
      final signature = '$type:${frames.take(1).join()}';
      final now = DateTime.now();
      _recent.removeWhere((_, at) => now.difference(at).inSeconds >= 60);
      if (_recent.containsKey(signature) || _recent.length >= 5) return null;
      _recent[signature] = now;
      FloopAttachment? screenshot;
      try {
        screenshot = await _capture().timeout(const Duration(seconds: 2));
      } catch (_) {
        // A missing frame or a failed rasterization must not lose the trace.
      }
      if (!allowed()) return null;
      return await client.submit(
        body: 'Flutter: $type',
        context: {'floopError': {'platform': 'flutter', 'source': source,
          'type': type, 'frames': frames}},
        attachments: [if (screenshot != null) screenshot],
      ).timeout(const Duration(seconds: 15));
    } catch (_) {
      return null;
    } finally {
      _busy = false;
    }
  }
}
