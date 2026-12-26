import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:floop_feedback_example/main.dart';
import 'package:floop_feedback/floop_feedback.dart';

class FakeClient implements FloopFeedbackClient {
  final ids = <String>[];
  @override
  Future<String> submit(
      {required String body,
      String? feedbackId,
      Map<String, Object?> context = const {},
      FloopSelection? selection,
      List<FloopAttachment> attachments = const []}) async {
    ids.add(feedbackId!);
    expect(body, 'Move the gate label');
    expect(context['category'], 'Bug');
    expect(selection!.element, 'gate');
    expect(selection.page, '/trips/AE208');
    if (ids.length == 1) throw StateError('offline');
    return feedbackId;
  }

  @override
  void close() {}
}

void main() {
  Future<void> start(WidgetTester tester, [FakeClient? client]) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(DemoApp(client: client));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester t, String label) async {
    await t.tap(find.text(label));
    await t.pumpAndSettle();
  }

  testWidgets('choose a seat and review local feedback', (t) async {
    await start(t);
    await press(t, 'Change seat');
    expect(find.text('18C'), findsOneWidget);
    await press(t, 'Feedback');
    await t.tapAt(t.getCenter(find.text('18C')));
    await t.pumpAndSettle();
    expect(find.textContaining('seat  ·'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Include the seat map');
    await t.pumpAndSettle();
    await press(t, 'Save locally');
    await press(t, 'View');
    expect(find.text('Include the seat map'), findsOneWidget);
  });
  testWidgets('region selection can be dismissed', (t) async {
    await start(t);
    await press(t, 'Feedback');
    await t.dragFrom(const Offset(90, 160), const Offset(160, 90));
    await t.pumpAndSettle();
    expect(find.textContaining('region  ·'), findsOneWidget);
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();
    expect(find.text('Feedback'), findsOneWidget);
  });
  testWidgets('send and retry with stable ID', (t) async {
    final client = FakeClient();
    await start(t, client);
    await press(t, 'Feedback');
    await t.tapAt(t.getCenter(find.text('B12')));
    await t.pumpAndSettle();
    await press(t, 'Bug');
    await t.enterText(find.byType(TextField), 'Move the gate label');
    await t.pumpAndSettle();
    await press(t, 'Send feedback');
    await press(t, 'Retry');
    expect(client.ids.length, 2);
    expect(client.ids.first, client.ids.last);
    expect(find.text('Feedback sent'), findsOneWidget);
  });
}
