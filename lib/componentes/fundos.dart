import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../tema/cores.dart';

/// Xadrez roxo do cachecol, usado atrás do nível e da review em destaque.
class Xadrez extends StatelessWidget {
  const Xadrez({super.key});

  @override
  Widget build(BuildContext context) => const RepaintBoundary(
    child: CustomPaint(painter: _PintorDeXadrez(), size: Size.infinite),
  );
}

class _PintorDeXadrez extends CustomPainter {
  const _PintorDeXadrez();

  static const _lado = 34.0;
  static const _giro = 8 * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(Cores.xadrezEscuro, BlendMode.src)
      ..rotate(_giro);
    final claro = Paint()..color = Cores.xadrezClaro;
    // Girado, o canto de cima à direita sobe: por isso começa acima do zero.
    final acima = size.width * math.sin(_giro);
    final linhas = (size.height / _lado).ceil() + 1;
    final colunas = ((size.width + size.height * math.sin(_giro)) / _lado)
        .ceil();
    for (var y = -(acima / _lado).ceil(); y < linhas; y++) {
      for (var x = 0; x <= colunas; x++) {
        if ((x + y).isEven) {
          canvas.drawRect(
            Rect.fromLTWH(x * _lado, y * _lado, _lado, _lado),
            claro,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PintorDeXadrez anterior) => false;
}

/// Uma lua no céu. A posição horizontal é medida a partir da direita quando
/// [direita] é usada, para acompanhar telas mais largas.
typedef LuaNoCeu = ({
  double? esquerda,
  double? direita,
  double topo,
  double raio,
});

/// Espaço com estrelas, nebulosas e luas.
class Ceu extends StatelessWidget {
  const Ceu({super.key, required this.semente, this.luas = const []});

  /// A mesma semente desenha sempre o mesmo céu.
  final int semente;
  final List<LuaNoCeu> luas;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _PintorDeCeu(semente)),
          for (final lua in luas)
            Positioned(
              left: lua.esquerda == null ? null : lua.esquerda! - lua.raio,
              right: lua.direita == null ? null : lua.direita! - lua.raio,
              top: lua.topo - lua.raio,
              child: Lua(raio: lua.raio),
            ),
        ],
      ),
    ),
  );
}

class Lua extends StatelessWidget {
  const Lua({super.key, required this.raio});

  final double raio;

  @override
  Widget build(BuildContext context) {
    // O desenho tem raio 50 em um quadro de 124, com sobra para os riscos.
    final lado = raio * 124 / 50;
    return SizedBox.square(
      dimension: raio * 2,
      child: OverflowBox(
        minWidth: lado,
        maxWidth: lado,
        minHeight: lado,
        maxHeight: lado,
        child: SvgPicture.asset(
          'assets/mascote/lua.svg',
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}

class _PintorDeCeu extends CustomPainter {
  const _PintorDeCeu(this.semente);

  final int semente;

  @override
  void paint(Canvas canvas, Size size) {
    final sorte = math.Random(semente);
    Offset ponto() => Offset(
      sorte.nextDouble() * size.width,
      sorte.nextDouble() * size.height,
    );
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(Cores.espaco, BlendMode.src);
    final nebulosa = Paint()..color = Cores.nebulosa.withValues(alpha: .55);
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(ponto(), 14 + sorte.nextDouble() * 30, nebulosa);
    }
    final estrelas = size.width * size.height ~/ 1500;
    for (var i = 0; i < estrelas; i++) {
      final brilho = Paint()
        ..color = Cores.estrela.withValues(
          alpha: const [.3, .5, .8][sorte.nextInt(3)],
        );
      canvas.drawOval(
        Rect.fromCenter(
          center: ponto(),
          width: const [2.0, 3.0, 4.0, 6.0][sorte.nextInt(4)],
          height: sorte.nextBool() ? 2 : 2.6,
        ),
        brilho,
      );
    }
  }

  @override
  bool shouldRepaint(_PintorDeCeu anterior) => anterior.semente != semente;
}
