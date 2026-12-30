// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there.
import 'package:material_ui/material_ui.dart';

import 'feedback.dart';
import 'feedback_view.dart';

/// Blacks out parts of a picture before it leaves the device: drag a box over them.
class FeedbackRedact extends StatefulWidget {
  const FeedbackRedact({super.key, required this.file});
  final FeedbackFile file;

  @override
  State<FeedbackRedact> createState() => _FeedbackRedactState();
}

class _FeedbackRedactState extends State<FeedbackRedact> {
  /// Boxes as shares of the picture, so they fit in any size.
  final _boxes = <Rect>[];
  Offset? _from;
  Rect? _drawing;
  var _busy = false, _failed = false;

  Future<void> _done() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final file = await widget.file.redact(_boxes);
      if (mounted) Navigator.of(context).pop(file);
    } on Object {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FeedbackScaffold(
    title: feedbackText('Schwärzen', 'Black out'),
    children: [
      Text(
        feedbackText(
          'Zieh ein Feld über alles, was wir nicht sehen sollen.',
          'Drag a box over everything we should not see.',
          'Ziehen Sie ein Feld über alles, was wir nicht sehen sollen.',
        ),
      ),
      Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .55),
          child: Stack(
            children: [
              Image.memory(
                widget.file.bytes,
                fit: BoxFit.contain,
                semanticLabel: feedbackText('Bild zum Schwärzen', 'Picture to black out'),
              ),
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, c) {
                    Offset share(Offset p) =>
                        Offset((p.dx / c.maxWidth).clamp(0.0, 1.0), (p.dy / c.maxHeight).clamp(0.0, 1.0));
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      // Down already counts: the page must not scroll away below the finger.
                      onVerticalDragDown: (d) => _from = share(d.localPosition),
                      onVerticalDragUpdate: (d) => _drag(share(d.localPosition)),
                      onVerticalDragEnd: (_) => _drop(),
                      onVerticalDragCancel: _drop,
                      onHorizontalDragDown: (d) => _from = share(d.localPosition),
                      onHorizontalDragUpdate: (d) => _drag(share(d.localPosition)),
                      onHorizontalDragEnd: (_) => _drop(),
                      onHorizontalDragCancel: _drop,
                      child: CustomPaint(painter: _Boxes([..._boxes, ?_drawing])),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      if (_failed)
        Semantics(
          liveRegion: true,
          child: Text(
            feedbackText(
              'Das Schwärzen hat nicht geklappt, das Bild ist unverändert. Versuch es noch einmal oder nimm es heraus.',
              'Blacking out did not work, the picture is unchanged. Please try again or remove it.',
              'Das Schwärzen hat nicht geklappt, das Bild ist unverändert. Versuchen Sie es noch einmal oder nehmen Sie es heraus.',
            ),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          OutlinedButton.icon(
            onPressed: _boxes.isEmpty || _busy ? null : () => setState(_boxes.removeLast),
            icon: const Icon(Icons.undo_rounded),
            label: Text(feedbackText('Letztes Feld weg', 'Undo last box')),
          ),
          FilledButton(
            onPressed: _boxes.isEmpty || _busy ? null : _done,
            child: Text(feedbackText('Übernehmen', 'Apply')),
          ),
        ],
      ),
    ],
  );

  void _drag(Offset to) => setState(() => _drawing = Rect.fromPoints(_from ?? to, to));

  void _drop() {
    final b = _drawing;
    if (b == null) return;
    setState(() {
      _drawing = null;
      if (b.width > .01 && b.height > .005) _boxes.add(b);
    });
  }
}

class _Boxes extends CustomPainter {
  const _Boxes(this.boxes);
  final List<Rect> boxes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in boxes) {
      canvas.drawRect(
        Rect.fromLTRB(b.left * size.width, b.top * size.height, b.right * size.width, b.bottom * size.height),
        Paint()..color = Colors.black,
      );
    }
  }

  @override
  bool shouldRepaint(_Boxes old) => true;
}
