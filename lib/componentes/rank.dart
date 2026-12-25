import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/nivel.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';
import 'blocos.dart';
import 'icone.dart';

const _cores = {
  Rank.filhote: Color(0xFFB9B2C4),
  Rank.farejador: Color(0xFF7FD18B),
  Rank.explorador: Color(0xFF6FC3FF),
  Rank.rastreador: Color(0xFFFF9AD5),
  Rank.detetive: Color(0xFFFF9D4D),
  Rank.veterano: Color(0xFFFF6B6B),
  Rank.mestre: Cores.dourado,
  // A patinha dela é roxa com este contorno.
  Rank.lenda: Cores.dourado,
};

class _PataDoRank extends StatelessWidget {
  const _PataDoRank(this.rank, {required this.tamanho});

  final Rank rank;
  final double tamanho;

  @override
  Widget build(BuildContext context) => rank == Rank.lenda
      ? SvgPicture.asset(
          'assets/icones/pata_lenda.svg',
          width: tamanho,
          height: tamanho,
          excludeFromSemantics: true,
        )
      : Icone(Icones.pata, tamanho: tamanho, cor: _cores[rank]!);
}

/// Patinha e nome do rank em uma etiqueta pequena.
class SeloDoRank extends StatelessWidget {
  const SeloDoRank(this.rank, {super.key});

  final Rank rank;

  @override
  Widget build(BuildContext context) => Container(
    height: 24,
    padding: const EdgeInsets.fromLTRB(4, 0, 6, 0),
    decoration: BoxDecoration(
      color: rank == Rank.lenda ? const Color(0xFF4A2F86) : Cores.tinta,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _cores[rank]!, width: 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        _PataDoRank(rank, tamanho: 14),
        Text(
          rank.nome,
          style: Textos.pequeno.copyWith(
            height: 1,
            color: Cores.texto,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

/// Todos os ranks, com o [atual] em destaque.
class CartaoDosRanks extends StatelessWidget {
  const CartaoDosRanks(this.atual, {super.key});

  final Rank atual;

  static const _espaco = 6.0;

  @override
  Widget build(BuildContext context) => Cartao(
    raio: 18,
    padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              Text('Rank ${atual.nome}', style: Textos.secao),
              Text(
                'A patinha muda de cor a cada ${Rank.niveis} níveis. '
                '${switch (atual.proximo) {
                  final proximo? => 'No ${proximo.comeco} você vira ${proximo.nome}.',
                  null => 'Você chegou ao último rank.',
                }}',
                style: Textos.pequeno.copyWith(fontSize: 15),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, espaco) {
            // Quatro por linha, ou dois se os nomes não couberem.
            final letra = MediaQuery.textScalerOf(context).scale(14);
            final porLinha = espaco.maxWidth < letra * 20 ? 2 : 4;
            return Column(
              spacing: _espaco,
              children: [
                for (var i = 0; i < Rank.values.length; i += porLinha)
                  Row(
                    spacing: _espaco,
                    children: [
                      for (final rank in Rank.values.skip(i).take(porLinha))
                        Expanded(child: _Quadro(rank, atual: rank == atual)),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _Quadro extends StatelessWidget {
  const _Quadro(this.rank, {required this.atual});

  final Rank rank;
  final bool atual;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      selected: atual,
      child: Container(
        padding: const EdgeInsets.fromLTRB(0, 5, 0, 4),
        decoration: BoxDecoration(
          color: atual ? Cores.tinta : null,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: atual ? _cores[rank]! : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          spacing: 2,
          children: [
            _PataDoRank(rank, tamanho: 28),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                rank.nome,
                style: Textos.pequeno.copyWith(
                  color: Cores.texto,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                rank.faixa,
                style: Textos.pequeno.copyWith(fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
