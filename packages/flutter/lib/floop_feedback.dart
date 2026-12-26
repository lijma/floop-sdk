export 'errors.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

class FloopFeedbackClient {
  FloopFeedbackClient({
    required Uri serverUrl,
    required String projectId,
    required String versionId,
    required String feedbackKey,
    http.Client? client,
  }) : _uri = serverUrl.resolve(
          '/api/v1/feedback/${Uri.encodeComponent(projectId)}/${Uri.encodeComponent(versionId)}'),
       _key = feedbackKey,
       _client = client ?? http.Client(),
       _ownsClient = client == null;

  final Uri _uri;
  final String _key;
  final http.Client _client;
  final bool _ownsClient;

  Future<String> submit({
    required String body,
    String? feedbackId,
    Map<String, Object?> context = const {},
    FloopSelection? selection,
    List<FloopAttachment> attachments = const [],
  }) async {
    final id = feedbackId ?? const Uuid().v4();
    final exception = context['floopError'];
    final anchor = selection?.toJson();
    final response = await _client.post(
      _uri,
      headers: {'Authorization': 'Bearer $_key', 'Content-Type': 'application/json'},
      body: jsonEncode({
        'id': 'sdk:$id',
        'type': exception == null ? 'feedback' : 'error',
        'anchor': anchor,
        'exception': exception,
        // Aliases for servers predating the unified model.
        'feedbackId': id,
        'body': body,
        'context': context,
        if (anchor != null) 'selection': anchor,
        'attachments': attachments.map((attachment) => attachment.toJson()).toList(),
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('Feedback submission failed (${response.statusCode})');
    }
    return (jsonDecode(response.body) as Map<String, Object?>)['feedbackId'] as String;
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}

class FloopAttachment {
  const FloopAttachment({required this.id, required this.contentType, required this.bytes});
  final String id;
  final String contentType;
  final Uint8List bytes;
  Map<String, Object?> toJson() => {'id': id, 'contentType': contentType, 'data': base64Encode(bytes)};
}

class FloopSelection {
  const FloopSelection({required this.element, required this.rect, required this.viewport, this.page});
  final String element;
  final Rect rect;
  final Size viewport;
  final String? page;
  Map<String, Object?> toJson() => {
    'element': element,
    'rect': {'x': rect.left, 'y': rect.top, 'width': rect.width, 'height': rect.height},
    'viewport': {'width': viewport.width, 'height': viewport.height},
    if (page != null) 'page': page,
  };
}

/// Add to the host app's Stack when selection mode is active.
/// The host controls the entry, highlight renderer, feedback form and submission.
class FloopSelectionLayer extends StatefulWidget {
  const FloopSelectionLayer({
    super.key,
    this.targetKeys = const {},
    required this.onSelected,
    required this.child,
    this.page,
    this.highlightColor = const Color(0xFF2196F3),
  });

  final Map<String, GlobalKey> targetKeys;
  final ValueChanged<FloopSelection> onSelected;
  final Widget child;
  final String? page;
  final Color highlightColor;

  @override
  State<FloopSelectionLayer> createState() => _FloopSelectionLayerState();
}

class _FloopSelectionLayerState extends State<FloopSelectionLayer> {
  final GlobalKey _contentKey = GlobalKey();
  Rect? _highlight;
  Offset? _dragStart;
  Offset? _dragEnd;
  Offset? _layerOrigin;

  FloopSelection _hitTest(Offset point, Size viewport) {
    FloopSelection? match;
    final area = Rect.fromCenter(center: point, width: 1, height: 1);
    for (final entry in widget.targetKeys.entries) {
      final render = entry.value.currentContext?.findRenderObject();
      if (render is RenderBox && render.hasSize && render.attached) {
        final rect = render.localToGlobal(Offset.zero) & render.size;
        if (rect.contains(point) &&
            (match == null || rect.width * rect.height < match.rect.width * match.rect.height)) {
          match = FloopSelection(element: entry.key, rect: rect, viewport: viewport, page: widget.page);
        }
      }
    }
    if (match != null) return match;

    // Hit-test only the application's content, bypassing our selection overlay.
    // Registered keys supply stable IDs; other rendered widgets supply a box type.
    final content = _contentKey.currentContext?.findRenderObject();
    if (content is RenderBox && content.attached && content.hasSize) {
      final result = BoxHitTestResult();
      content.hitTest(result, position: content.globalToLocal(point));
      for (final entry in result.path) {
        final target = entry.target;
        if (target is RenderBox && target.attached && target.hasSize) {
          final rect = target.localToGlobal(Offset.zero) & target.size;
          if (rect.contains(point)) {
            return FloopSelection(element: target.runtimeType.toString(), rect: rect,
              viewport: viewport, page: widget.page);
          }
        }
      }
    }
    return FloopSelection(element: 'region', rect: area, viewport: viewport, page: widget.page);
  }

  void _select(FloopSelection selection, Offset origin) {
    setState(() => _highlight = selection.rect.shift(-origin));
    widget.onSelected(selection);
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      KeyedSubtree(key: _contentKey, child: widget.child),
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onTapUp: (details) {
            final hit = _hitTest(details.globalPosition, MediaQuery.sizeOf(context));
            _select(hit, details.globalPosition - details.localPosition);
          },
          onPanStart: (details) {
            _dragStart = details.globalPosition;
            _dragEnd = details.globalPosition;
            _layerOrigin = details.globalPosition - details.localPosition;
          },
          onPanUpdate: (details) {
            _dragEnd = details.globalPosition;
            setState(() => _highlight = Rect.fromPoints(_dragStart!, _dragEnd!).shift(-_layerOrigin!));
          },
          onPanEnd: (_) {
            final area = Rect.fromPoints(_dragStart!, _dragEnd!);
            final rect = Rect.fromLTWH(area.left, area.top,
              area.width < 1 ? 1 : area.width, area.height < 1 ? 1 : area.height);
            _select(FloopSelection(element: 'region', rect: rect,
              viewport: MediaQuery.sizeOf(context), page: widget.page), _layerOrigin!);
          },
          child: CustomPaint(painter: _HighlightPainter(_highlight, widget.highlightColor)),
        ),
      ),
    ],
  );
}

class _HighlightPainter extends CustomPainter {
  _HighlightPainter(this.rect, this.color);
  final Rect? rect;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (rect == null) return;
    canvas.drawRect(rect!, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant _HighlightPainter oldDelegate) => oldDelegate.rect != rect || oldDelegate.color != color;
}
