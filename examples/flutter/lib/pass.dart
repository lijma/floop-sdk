import 'dart:math' as math;
import 'package:flutter/material.dart';

const ink = Color(0xff192240);
const accent = Color(0xff3458dc);
const muted = Color(0xff64708a);
const paper = Color(0xffeff2fa);

class BoardingPass extends StatelessWidget {
  const BoardingPass(
      {super.key,
      required this.targets,
      required this.window,
      required this.onSeat});
  final Map<String, GlobalKey> targets;
  final bool window;
  final VoidCallback onSeat;

  Widget field(String id, String label, String value) => Expanded(
        child: Padding(
            key: targets[id],
            padding: const EdgeInsets.symmetric(vertical: 6),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(color: muted, fontSize: 13)),
              const SizedBox(height: 4),
              Text(value,
                  style: const TextStyle(
                      fontSize: 21, fontWeight: FontWeight.w700)),
            ])),
      );

  Widget city(String code, String city, String time) => Column(children: [
        Text(code,
            style: const TextStyle(
                fontSize: 36,
                height: 1.15,
                fontWeight: FontWeight.w800,
                letterSpacing: -1)),
        Text(city,
            style: const TextStyle(fontSize: 13, color: Color(0xffe1eaff))),
        const SizedBox(height: 12),
        Text(time,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      ]);

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x14153070),
                  blurRadius: 28,
                  offset: Offset(0, 10))
            ]),
        child: Column(children: [
          ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(26)),
              child: DecoratedBox(
                  key: targets['route'],
                  decoration: const BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                        Color(0xff213dbe),
                        Color(0xff527bf4),
                        Color(0xff97c6ff)
                      ])),
                  child: CustomPaint(
                      painter: _Sky(),
                      child: DefaultTextStyle(
                        style:
                            const TextStyle(color: Colors.white, fontSize: 14),
                        child: Padding(
                            padding: const EdgeInsets.fromLTRB(22, 20, 22, 44),
                            child: Column(children: [
                              const Row(children: [
                                Icon(Icons.air_rounded,
                                    color: Colors.white, size: 26),
                                SizedBox(width: 6),
                                Text('Aero',
                                    style: TextStyle(
                                        fontSize: 21,
                                        fontWeight: FontWeight.bold,
                                        fontStyle: FontStyle.italic)),
                                SizedBox(width: 12),
                                Expanded(
                                    child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerRight,
                                        child: Text('AE 208  ·  06 JUL'))),
                              ]),
                              const SizedBox(height: 24),
                              Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: city('SHA', 'Shanghai', '10:15'))),
                                    const Expanded(
                                        child: Column(children: [
                                      Row(children: [
                                        Expanded(
                                            child: Divider(
                                                color: Colors.white54,
                                                indent: 8,
                                                endIndent: 6)),
                                        RotatedBox(
                                            quarterTurns: 1,
                                            child: Icon(Icons.flight,
                                                size: 27, color: Colors.white)),
                                        Expanded(
                                            child: Divider(
                                                color: Colors.white54,
                                                indent: 6,
                                                endIndent: 8)),
                                      ]),
                                      SizedBox(height: 6),
                                      Text('2h 40m',
                                          style: TextStyle(fontSize: 12)),
                                    ])),
                                    Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: city('HND', 'Tokyo', '13:55'))),
                                  ]),
                            ])),
                      )))),
          Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 10),
              child: Column(children: [
                Row(key: targets['passenger'], children: [
                  const Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('Passenger',
                            style: TextStyle(color: muted, fontSize: 13)),
                        SizedBox(height: 4),
                        Text('Alex Chen',
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w700)),
                      ])),
                  DecoratedBox(
                      decoration: BoxDecoration(
                          color: paper,
                          borderRadius: BorderRadius.circular(20)),
                      child: const Padding(
                          padding:
                              EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: Text('Economy',
                              style: TextStyle(
                                  color: accent,
                                  fontWeight: FontWeight.w600)))),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  field('boarding', 'Boarding', '09:35'),
                  field('gate', 'Gate', 'B12'),
                  field('seat', 'Seat', window ? '18A' : '18C')
                ]),
              ])),
          Row(children: [
            const _Notch(),
            Expanded(
                child: LayoutBuilder(
                    builder: (_, c) => Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: List.generate(
                            (c.maxWidth / 10).floor(),
                            (_) => const SizedBox(
                                width: 5,
                                child: Divider(color: Color(0xffc7cfdf))))))),
            const RotatedBox(quarterTurns: 2, child: _Notch()),
          ]),
          Padding(
              key: targets['barcode'],
              padding: const EdgeInsets.fromLTRB(28, 10, 28, 20),
              child: Column(children: [
                CustomPaint(
                    size: const Size(double.infinity, 55), painter: _Barcode()),
                const SizedBox(height: 8),
                Text('AE208   06JUL   SHA–HND   ${window ? "18A" : "18C"}',
                    style: const TextStyle(
                        fontSize: 11, letterSpacing: 1.6, color: muted)),
              ])),
          const Divider(height: 1, color: paper),
          TextButton.icon(
              key: targets['change-seat'],
              onPressed: onSeat,
              icon: const Icon(Icons.airline_seat_recline_normal, size: 20),
              label: const Text('Change seat')),
        ]),
      );
}

class _Notch extends StatelessWidget {
  const _Notch();
  @override
  Widget build(BuildContext context) => const SizedBox(
      width: 12,
      height: 24,
      child: DecoratedBox(
          decoration: BoxDecoration(
              color: paper,
              borderRadius:
                  BorderRadius.horizontal(right: Radius.circular(12)))));
}

class _Sky extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    for (final (color, points) in [
      (0x407daaff, [.84, .89, .76, .9, .88, .79, .84, .68, .78, .62, .75]),
      (0x775479e3, [.74, .81, .9, .85, .92, .89, .8, .87, .79, .87, .77]),
      (0xff3759c8, [.83, .9, .86, .93, .95, .9, .94, .87, .92, .83, .88]),
    ]) {
      final path = Path()..moveTo(0, h);
      for (var i = 0; i < points.length; i++) {
        path.lineTo(i * w / (points.length - 1), h * points[i]);
      }
      canvas.drawPath(
          path
            ..lineTo(w, h)
            ..close(),
          Paint()..color = Color(color));
    }
  }

  @override
  bool shouldRepaint(_Sky oldDelegate) => false;
}

// Decorative sample, not a real boarding credential.
class _Barcode extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(208);
    final paint = Paint()..color = ink;
    for (double x = 0; x < size.width;) {
      final width = 1.0 + random.nextInt(4);
      canvas.drawRect(
          Rect.fromLTWH(x, 0, math.min(width, size.width - x), size.height),
          paint);
      x += width + 1 + random.nextInt(3);
    }
  }

  @override
  bool shouldRepaint(_Barcode oldDelegate) => false;
}
