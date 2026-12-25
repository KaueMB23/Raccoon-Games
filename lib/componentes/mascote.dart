import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../tema/cores.dart';
import 'fundos.dart';

/// Guaxinim com o controle. A cauda listrada é a barra do nível: [progresso]
/// vai de 0 (vazia) a 1 (cheia).
class Mascote extends StatelessWidget {
  const Mascote({super.key, required this.progresso, required this.descricao});

  final double progresso;
  final String descricao;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: descricao,
    child: FittedBox(
      child: SizedBox(
        width: 358,
        height: 226,
        child: ClipRect(
          child: Stack(
            children: [
              const Positioned(left: 184, top: 8, child: Lua(raio: 84)),
              Positioned.fill(
                child: CustomPaint(painter: _PintorDaCauda(progresso)),
              ),
              Positioned(
                left: 162,
                top: 0,
                child: SvgPicture.asset(
                  'assets/mascote/guaxinim.svg',
                  width: 200,
                  height: 226,
                  excludeFromSemantics: true,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PintorDaCauda extends CustomPainter {
  const _PintorDaCauda(this.progresso);

  final double progresso;

  static final _cauda = Path()
    ..moveTo(226, 222)
    ..lineTo(34, 222)
    ..cubicTo(12, 222, 4, 210, 4, 198)
    ..cubicTo(4, 184, 16, 173, 38, 172)
    ..cubicTo(100, 168, 170, 172, 226, 184)
    ..close();

  void _listras(Canvas canvas, double opacidade) {
    for (var i = 0; i < 12; i++) {
      final x = i * 24.0;
      canvas.drawPath(
        Path()
          ..moveTo(x, 150)
          ..lineTo(x + 24, 150)
          ..lineTo(x + 18, 232)
          ..lineTo(x - 6, 232)
          ..close(),
        Paint()
          ..color = (i.isEven ? Cores.caudaEscura : Cores.caudaClara)
              .withValues(alpha: opacidade),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipPath(_cauda)
      ..drawColor(Cores.caudaVazia, BlendMode.src);
    _listras(canvas, .18);
    canvas.clipRect(
      Rect.fromLTRB(0, 150, 4 + 190 * progresso.clamp(0, 1), 230),
    );
    _listras(canvas, 1);
    canvas
      ..restore()
      ..drawPath(
        _cauda,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeJoin = StrokeJoin.round
          ..color = Cores.contorno,
      );
  }

  @override
  bool shouldRepaint(_PintorDaCauda anterior) =>
      anterior.progresso != progresso;
}
