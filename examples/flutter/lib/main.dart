import 'dart:async';
import 'package:flutter/material.dart';
import 'package:floop_feedback/floop_feedback.dart';
import 'package:uuid/uuid.dart';
import 'pass.dart';
import 'runtime_stub.dart' if (dart.library.io) 'runtime.dart';

void main() => runApp(const DemoApp());

class DemoApp extends StatelessWidget {
  const DemoApp({super.key, this.client});
  final FloopFeedbackClient? client;
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            useMaterial3: true,
            scaffoldBackgroundColor: paper,
            colorScheme: ColorScheme.fromSeed(seedColor: accent)
                .copyWith(primary: accent, onSurface: ink)),
        home: DemoPage(client: client),
      );
}

class DemoPage extends StatefulWidget {
  const DemoPage({super.key, this.client});
  final FloopFeedbackClient? client;
  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _PreviewSink implements FloopFeedbackClient {
  @override
  Future<String> submit({required String body, String? feedbackId,
    Map<String, Object?> context = const {}, FloopSelection? selection,
    List<FloopAttachment> attachments = const []}) async => const Uuid().v4();
  @override
  void close() {}
}

class _DemoPageState extends State<DemoPage> {
  final safeCard = GlobalKey();
  bool testing = false;
  late final errors = FloopErrors(client ?? _PreviewSink(),
    safeBoundary: safeCard, allowed: () => mounted && testing);

  Future<void> testError() async {
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Test a timeout'),
      content: Text('Capture the sample boarding pass and stack locations once. '
         'No keyboard or feedback form is included. '
        + (client == null ? 'Local preview only.' : 'Send to the configured Floop version.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('Run test')),
      ],
    ));
    if (accepted != true || !mounted) return;
    testing = true;
    try {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      throw TimeoutException('Seat availability');
    } on TimeoutException catch (error, stack) {
      if (!mounted) return;
      setState(() {});
      await WidgetsBinding.instance.endOfFrame;
      final id = await errors.record(error, stack);
      if (!mounted) return;
      setState(() {
        testing = false;
        if (id != null) reports.insert(0,(text:'Seat check timed out',target:'TimeoutException',id:id));
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(id == null ? 'Not sent. Check connection or wait 60s.' :
          client == null ? 'Timeout captured locally' : 'Timeout reported to Floop'),
        action: SnackBarAction(label:'View', onPressed:history)));
    }
  }
  final targets = {
    for (final id in [
      'route',
      'passenger',
      'boarding',
      'seat',
      'gate',
      'barcode',
      'change-seat'
    ])
      id: GlobalKey()
  };
  final scroll = ScrollController();
  bool selecting = false, window = true;
  final reports = <({String text, String target, String id})>[];
  late final FloopFeedbackClient? client = widget.client ?? configuredClient();

  FloopFeedbackClient? configuredClient() {
    const projectDefine = String.fromEnvironment('FLOOP_PROJECT_ID');
    final project = projectDefine.isNotEmpty
        ? projectDefine
        : runtimeValue('FLOOP_PROJECT_ID');
    const versionDefine = String.fromEnvironment('FLOOP_VERSION_ID');
    final version = versionDefine.isNotEmpty
        ? versionDefine
        : runtimeValue('FLOOP_VERSION_ID');
    const keyDefine = String.fromEnvironment('FLOOP_FEEDBACK_KEY');
    final key =
        keyDefine.isNotEmpty ? keyDefine : runtimeValue('FLOOP_FEEDBACK_KEY');
    if (project.isEmpty || version.isEmpty || key.isEmpty) return null;
    return FloopFeedbackClient(
        serverUrl: Uri.parse(const String.fromEnvironment('FLOOP_SERVER_URL',
            defaultValue: 'http://127.0.0.1:14900')),
        projectId: project,
        versionId: version,
        feedbackKey: key);
  }

  @override
  void dispose() {
    scroll.dispose();
    if (widget.client == null) client?.close();
    super.dispose();
  }

  Future<void> compose(FloopSelection selection) async {
    final report =
        await showModalBottomSheet<({String text, String target, String id})>(
            context: context,
            isScrollControlled: true,
            enableDrag: false,
            isDismissible: false,
            useSafeArea: true,
            backgroundColor: Colors.white,
            builder: (_) => Composer(selection: selection, client: client));
    if (!mounted) return;
    setState(() {
      selecting = false;
      if (report != null) reports.insert(0, report);
    });
    if (report != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              client == null ? 'Saved in this demo only' : 'Feedback sent'),
          action: SnackBarAction(label: 'View', onPressed: history)));
    }
  }

  void history() => showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (_) => SafeArea(
              child: ListView(shrinkWrap: true, children: [
            ListTile(
                title: const Text('My feedback',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 22)),
                subtitle: Text(client == null
                    ? 'Demo only · Cleared when the app restarts'
                    : 'Sent to Floop this session')),
            if (reports.isEmpty)
              const ListTile(title: Text('Tap Feedback to select a widget.')),
            for (final r in reports)
              ListTile(
                  leading: const Icon(Icons.chat_bubble_outline, color: accent),
                  title: Text(r.text),
                  subtitle: Text('${r.target}  ·  ${r.id.split('-').first}')),
          ])));

  @override
  Widget build(BuildContext context) {
    final pass = SingleChildScrollView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        child: RepaintBoundary(key:safeCard,child: Column(children:[
            if(testing) const Padding(padding:EdgeInsets.only(bottom:10),child:Text("Seat availability timed out",style:TextStyle(color:Colors.red))),
            BoardingPass(
            targets: targets,
            window: window,
            onSeat: () => setState(() => window = !window))])));
    return Scaffold(
        resizeToAvoidBottomInset: false,
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(children: [
                      Padding(
                          padding: const EdgeInsets.fromLTRB(22, 12, 14, 4),
                          child: Row(children: [
                            const Expanded(
                                child: Text('Boarding pass',
                                    style: TextStyle(
                                        fontSize: 23,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -.8))),
                            IconButton(
                                tooltip: 'Test error',
                                onPressed: selecting || testing ? null : testError,
                                icon: const Icon(Icons.bug_report_outlined, color: ink)),
                            IconButton(
                                tooltip: 'My feedback',
                                onPressed: history,
                                icon: Badge(
                                    isLabelVisible: reports.isNotEmpty,
                                    label: Text('${reports.length}'),
                                    child: const Icon(Icons.forum_outlined,
                                        color: ink))),
                          ])),
                      Expanded(
                          child: selecting
                              ? FloopSelectionLayer(
                                  targetKeys: targets,
                                  page: '/trips/AE208',
                                  highlightColor: const Color(0xffff7033),
                                  onSelected: compose,
                                  child: pass)
                              : pass),
                      Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                          child: Row(children: [
                            Expanded(
                                child: Text(
                                    selecting
                                        ? 'Tap a widget or drag a region'
                                        : client == null
                                            ? 'Local demo'
                                            : 'Floop · SDK',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: selecting ? ink : muted))),
                            FilledButton.icon(
                                style: FilledButton.styleFrom(
                                    backgroundColor: ink,
                                    minimumSize: const Size(0, 48),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 18)),
                                onPressed: testing ? null : () {
                                  ScaffoldMessenger.of(context)
                                      .hideCurrentSnackBar();
                                  setState(() => selecting = !selecting);
                                },
                                icon: Icon(
                                    selecting
                                        ? Icons.close
                                        : Icons.add_comment_outlined,
                                    size: 19),
                                label: Text(selecting ? 'Cancel' : 'Feedback')),
                          ])),
                    ])))));
  }
}

class Composer extends StatefulWidget {
  const Composer({super.key, required this.selection, this.client});
  final FloopSelection selection;
  final FloopFeedbackClient? client;
  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final text = TextEditingController();
  String category = 'Suggestion';
  String id = const Uuid().v4();
  bool busy = false, failed = false;
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void edit() {
    if (failed) id = const Uuid().v4();
    setState(() => failed = false);
  }

  Future<void> send() async {
    final body = text.text.trim();
    if (busy || body.isEmpty) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final receipt = await widget.client?.submit(
          body: body,
          feedbackId: id,
          selection: widget.selection,
          context: {
            'category': category,
            'platform': 'flutter'
          }).timeout(const Duration(seconds: 15));
      if (mounted)
        Navigator.pop(context,
            (text: body, target: widget.selection.element, id: receipt ?? id));
    } catch (_) {
      if (mounted)
        setState(() {
          failed = true;
          busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.selection;
    return PopScope(
        canPop: !busy,
        child: SafeArea(
            child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                    22, 16, 22, 18 + MediaQuery.viewInsetsOf(context).bottom),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(children: [
                        const Expanded(
                            child: Text('Your feedback',
                                style: TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w700))),
                        IconButton(
                            onPressed:
                                busy ? null : () => Navigator.pop(context),
                            icon: const Icon(Icons.close),
                            tooltip: 'Close'),
                      ]),
                      Text(
                          '${s.element}  ·  ${s.rect.width.round()} × ${s.rect.height.round()}',
                          style: const TextStyle(
                              color: accent, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, children: [
                        for (final option in ['Suggestion', 'Bug', 'Other'])
                          ChoiceChip(
                              label: Text(option),
                              showCheckmark: false,
                              selected: category == option,
                              onSelected: busy
                                  ? null
                                  : (_) {
                                      category = option;
                                      edit();
                                    })
                      ]),
                      const SizedBox(height: 12),
                      TextField(
                          controller: text,
                          enabled: !busy,
                          onChanged: (_) => edit(),
                          minLines: 3,
                          maxLines: 5,
                          maxLength: 1000,
                          decoration: InputDecoration(
                              hintText: 'What could we improve?',
                              filled: true,
                              fillColor: paper,
                              border: OutlineInputBorder(
                                  borderSide: BorderSide.none,
                                  borderRadius: BorderRadius.circular(16)))),
                      if (failed)
                        const Text(
                            'Could not send. Check your connection and retry.',
                            style: TextStyle(color: Colors.red)),
                      FilledButton(
                          style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 50)),
                          onPressed:
                              busy || text.text.trim().isEmpty ? null : send,
                          child: Text(busy
                              ? 'Sending…'
                              : failed
                                  ? 'Retry'
                                  : widget.client == null
                                      ? 'Save locally'
                                      : 'Send feedback')),
                    ]))));
  }
}
