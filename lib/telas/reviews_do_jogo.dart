import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/cartao_da_review.dart';
import '../componentes/icone.dart';
import '../componentes/tela_com_voltar.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

/// O que todo mundo achou de um jogo.
class TelaReviewsDoJogo extends StatelessWidget {
  const TelaReviewsDoJogo({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    final jogo = estado.jogo(id);
    // O jogo saiu da lista enquanto a tela estava aberta.
    if (jogo == null) {
      return const TelaComVoltar(voltarPara: Rotas.jogos, children: []);
    }
    final lista = estado.reviewsDosOutros(jogo.nome);
    final reviews = estado.reviews(jogo.nome);
    return TelaComVoltar(
      voltarPara: Rotas.jogo(id),
      children: [
        Text(jogo.nome, style: Textos.titulo),
        const SizedBox(height: 10),
        if (lista.media case final media?)
          MergeSemantics(
            child: Row(
              spacing: 10,
              children: [
                Text(
                  umaCasa(media),
                  style: Textos.secao.copyWith(
                    color: Cores.dourado,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Patas(media.round()),
                Expanded(
                  child: Text(
                    quantasReviews(lista.quantas),
                    style: Textos.corpo.copyWith(color: Cores.textoSuave),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        for (final review in reviews)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CartaoDaReview(review),
          ),
        if (estado.temConta) FimDasReviews(lista),
        if (estado.minhaReviewDe(jogo) == null) ...[
          const SizedBox(height: 6),
          Pilula.larga(
            aoTocar: () => context.go(Rotas.escrever(jogo.id)),
            child: const Text('Escrever a minha'),
          ),
        ],
      ],
    );
  }
}
