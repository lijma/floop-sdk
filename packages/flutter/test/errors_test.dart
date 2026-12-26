import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:floop_feedback/floop_feedback.dart';

class Sink implements FloopFeedbackClient {
  final reports = <Map<String, Object?>>[];
  List<FloopAttachment> images = [];
  bool offline = false;
  @override
  Future<String> submit({required String body, String? feedbackId,
    Map<String, Object?> context = const {}, FloopSelection? selection,
    List<FloopAttachment> attachments = const []}) async {
    if (offline) throw StateError('offline');
    reports.add(context);
    images = attachments;
    return 'saved';
  }
  @override
  void close() {}
}

Object typeFailure() {
  dynamic value = 'wrong';
  try {
    return value as int;
  } catch (e) {
    return e;
  }
}

void main() {
  test('error submission sends canonical fields and legacy aliases', () async {
    final client = FloopFeedbackClient(
      serverUrl: Uri.parse('https://floop.test'),
      projectId: 'p', versionId: 'v', feedbackKey: 'key',
      client: MockClient((req) async {
        final data = jsonDecode(req.body);
        expect(data['type'], 'error');
        expect(data['anchor'], isNull);
        expect(data['exception'], data['context']['floopError']);
        expect(data['id'], 'sdk:${data["feedbackId"]}');
        return http.Response(jsonEncode({'feedbackId': data['feedbackId']}), 201);
      }),
    );
    final id = await FloopErrors(client, allowed: () => true)
        .record(TimeoutException('test'), StackTrace.current);
    expect(id, isNotNull);
  });

  testWidgets('automatic handlers preserve the existing callbacks and detach', (t) async {
    final sink = Sink();
    final collector = FloopErrors(sink, allowed: () => true);
    final old = FlutterError.onError;
    final dispatcher = ui.PlatformDispatcher.instance;
    final previous = dispatcher.onError;
    var forwarded = 0;
    FlutterError.onError = (_) => forwarded++;
    dispatcher.onError = (_, stack) => true;
    try {
      collector.install();
      collector.install();
      FlutterError.onError!(FlutterErrorDetails(exception: FlutterError('hidden')));
      await t.pump();
      expect(dispatcher.onError!(StateError('private'),StackTrace.current),isTrue);
      await t.pump();
      expect(forwarded,1);
      expect(sink.reports.length,2);
      collector.uninstall();
      expect(dispatcher.onError!(StateError('private'),StackTrace.empty),isTrue);
      expect(sink.reports.length,2);
    } finally {
      collector.uninstall();
      FlutterError.onError = old;
      dispatcher.onError = previous;
    }
  });

  test('limits, privacy, and reporting failures', () async {
    final sink = Sink();
    var enabled = false;
    final collector = FloopErrors(sink, allowed: () => enabled);
    final stack = StackTrace.fromString('#0 secret (/Users/user/private/view.dart:42:7)\n?token=private');
    final error = TimeoutException('user@example.test');
    expect(await collector.record(error,stack),isNull);
    enabled = true;
    final pending = collector.record(error,stack);
    expect(await collector.record(error,stack),isNull);
    expect(await pending,'saved');
    expect(await collector.record(error,stack),isNull);
    expect(sink.reports.single.toString(),contains('view.dart:42:7'));
    expect(sink.reports.single.toString(),isNot(contains('private')));
    expect(sink.reports.single.toString(),isNot(contains('user@')));
    for (final e in [const FormatException(), RangeError('bad'), typeFailure(), Exception()]) {
      await collector.record(e,stack);
    }
    await collector.record(StateError('extra'),stack);
    expect(sink.reports.length,5);
    sink.offline = true;
    expect(await FloopErrors(sink,allowed:()=>true).record(error,stack),isNull);
  });

  testWidgets('PNG is scoped to the approved boundary', (t) async {
    final key = GlobalKey();
    final sink = Sink();
    await t.pumpWidget(RepaintBoundary(key:key,child:const ColoredBox(color: Color(0xff0000ff))));
    final result = await t.runAsync(() => FloopErrors(sink,allowed:()=>true,safeBoundary:key)
      .record(StateError('test'),StackTrace.current));
    expect(result,'saved');
    expect(sink.images.single.bytes.take(4),[137,80,78,71]);
  });
}
