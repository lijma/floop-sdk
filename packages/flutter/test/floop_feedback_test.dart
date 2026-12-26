import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:floop_feedback/floop_feedback.dart';

void main() {
  test('submits version feedback including context, selection and attachment', () async {
    final client = FloopFeedbackClient(
      serverUrl: Uri.parse('https://floop.test'),
      projectId: 'project', versionId: 'version', feedbackKey: 'key',
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/feedback/project/version');
        expect(request.headers['authorization'], 'Bearer key');
        final data = jsonDecode(request.body) as Map<String, dynamic>;
        expect(data['body'], 'feedback');
        expect(data['id'], 'sdk:id');
        expect(data['type'], 'feedback');
        expect(data['anchor'], data['selection']);
        expect(data['exception'], isNull);
        expect(data['selection']['element'], 'button');
        expect(data['attachments'][0]['data'], 'aGk=');
        return http.Response(jsonEncode({'feedbackId': data['feedbackId']}), 201);
      }),
    );
    final id = await client.submit(
      body: 'feedback', feedbackId: 'id',
      context: {'route': '/home'},
      selection: const FloopSelection(element: 'button', rect: Rect.fromLTWH(1,2,3,4), viewport: Size(100,100), page: '/home'),
      attachments: [FloopAttachment(id: 'image',contentType: 'image/png',bytes: Uint8List.fromList([104,105]))],
    );
    expect(id, 'id');
    client.close();
  });
  test('generates IDs and reports errors', () async {
    final client = FloopFeedbackClient(
      serverUrl: Uri.parse('https://floop.test'),
      projectId: 'project', versionId: 'version', feedbackKey: 'key',
      client: MockClient((request) async {
        expect((jsonDecode(request.body) as Map)['feedbackId'], isA<String>());
        return http.Response('error', 401);
      }),
    );
    await expectLater(client.submit(body:'feedback'), throwsStateError);
    client.close();
    FloopFeedbackClient(serverUrl:Uri.parse('https://floop.test'),projectId:'p',versionId:'v',feedbackKey:'k').close();
  });
  testWidgets('host-controlled element and region selection', (tester) async {
    final target = GlobalKey();
    final outer = GlobalKey();
    final other = GlobalKey();
    final selected = <FloopSelection>[];
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(800, 600)),
        child: FloopSelectionLayer(
          targetKeys: {'outer': outer, 'button': target, 'missing': GlobalKey()},
          page: '/home',
          onSelected: selected.add,
          child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(key:outer, width: 200, height: 200, child: Center(child:SizedBox(key:target,width:100,height:100))),
            SizedBox(key:other,width:100,height:100,child:const ColoredBox(color:Color(0xFF2196F3))),
          ])),
        ),
      ),
    ));
    final point = tester.getCenter(find.byKey(target));
    await tester.tapAt(point);
    await tester.pump();
    expect(selected.last.element,'button');
    expect(selected.last.page,'/home');
    await tester.tapAt(tester.getCenter(find.byKey(other)));
    await tester.pump();
    expect(selected.last.element,isNot('region'));
    expect(selected.last.element,isNot('button'));
    await tester.tapAt(const Offset(20,20));
    await tester.pump();
    expect(selected.last.element,isNot('button'));
    await tester.dragFrom(const Offset(20,20),const Offset(100,80));
    await tester.pump();
    expect(selected.last.element,'region');
    expect(selected.last.rect, const Rect.fromLTWH(20, 20, 100, 80));
    final quick = await tester.startGesture(const Offset(160, 100));
    await quick.moveTo(const Offset(80, 60));
    await quick.up();
    await tester.pump();
    expect(selected.last.rect, const Rect.fromLTWH(80, 60, 80, 40));
  });
}
