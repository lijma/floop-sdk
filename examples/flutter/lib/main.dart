import 'package:flutter/material.dart';
import 'package:floop_feedback/floop_feedback.dart';

void main() => runApp(const MaterialApp(home: DemoPage()));

class DemoPage extends StatefulWidget {
  const DemoPage({super.key});

  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  final _buttonKey = GlobalKey();
  final _body = TextEditingController();
  bool _selecting = false;
  final _feedback = FloopFeedbackClient(
    serverUrl: Uri.parse(const String.fromEnvironment(
      'FLOOP_SERVER_URL',
      defaultValue: 'http://127.0.0.1:14900',
    )),
    projectId: const String.fromEnvironment('FLOOP_PROJECT_ID'),
    versionId: const String.fromEnvironment('FLOOP_VERSION_ID'),
    feedbackKey: const String.fromEnvironment('FLOOP_FEEDBACK_KEY'),
  );

  @override
  void dispose() {
    _body.dispose();
    _feedback.close();
    super.dispose();
  }

  Future<void> _openForm(FloopSelection selection) async {
    setState(() => _selecting = false);
    _body.clear();
    final body = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tell us what happened'),
        content: TextField(
          controller: _body,
          decoration: const InputDecoration(labelText: 'Your feedback'),
          maxLines: 5,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, _body.text.trim()),
            child: const Text('Send feedback'),
          ),
        ],
      ),
    );
    if (body == null || body.isEmpty || !mounted) return;
    try {
      final feedbackId = await _feedback.submit(body: body, selection: selection);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Submitted: $feedbackId')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Example product', style: Theme.of(context).textTheme.headlineSmall),
              const Text('Select any widget or drag a region.'),
              FilledButton(key: _buttonKey, onPressed: () {}, child: const Text('Continue')),
            ],
          ),
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Host feedback integration')),
      body: _selecting
          ? FloopSelectionLayer(
              targetKeys: {'continue-button': _buttonKey},
              page: '/demo',
              onSelected: _openForm,
              child: content,
            )
          : content,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => setState(() => _selecting = !_selecting),
        label: Text(_selecting ? 'Cancel selection' : 'Give feedback'),
        icon: Icon(_selecting ? Icons.close : Icons.feedback_outlined),
      ),
    );
  }
}
