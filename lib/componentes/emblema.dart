import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../tema/cores.dart';
import '../tema/tema.dart';

/// O nome do app como um letreiro. É um desenho: não segue o tamanho de letra do
/// sistema e encolhe em telas estreitas.
class Emblema extends StatelessWidget {
  const Emblema({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    header: true,
    label: 'Raccoon Games',
    excludeSemantics: true,
    child: MediaQuery.withNoTextScaling(
      child: const FittedBox(
        alignment: Alignment.centerLeft,
        fit: BoxFit.scaleDown,
        child: Row(spacing: 12, children: [_Raccoon(), _Games()]),
      ),
    ),
  );
}

/// Letras com contorno grosso por trás e sombra dura para baixo.
class _Raccoon extends StatelessWidget {
  const _Raccoon();

  static const _nome = 'Raccoon';

  @override
  Widget build(BuildContext context) {
    final letras = Textos.titulo.copyWith(fontSize: 56, height: 1);
    final contorno = Text(
      _nome,
      style: letras.copyWith(
        foreground: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11
          ..strokeJoin = StrokeJoin.round
          ..color = Cores.contorno,
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Transform.translate(offset: const Offset(0, 4), child: contorno),
        contorno,
        Text(_nome, style: letras),
      ],
    );
  }
}

/// Plaquinha dourada, meio torta.
class _Games extends StatelessWidget {
  const _Games();

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -7 * pi / 180,
    child: Container(
      padding: const EdgeInsets.fromLTRB(12, 5, 12, 6),
      decoration: BoxDecoration(
        color: Cores.dourado,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(width: larguraContorno),
        boxShadow: const [BoxShadow(offset: Offset(0, 4))],
      ),
      child: Text(
        'Games',
        style: Textos.titulo.copyWith(
          fontSize: 28,
          height: 1,
          color: Cores.tinta,
        ),
      ),
    ),
  );
}
