import 'dart:math';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/com_detalhes.dart';
import '../componentes/fundos.dart';
import '../componentes/icone.dart';
import '../componentes/imagem.dart';
import '../componentes/painel_de_plataformas.dart';
import '../componentes/tela_com_voltar.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

class TelaDetalheDoJogo extends StatelessWidget {
  const TelaDetalheDoJogo({super.key, required this.id});

  final String id;

  void _remover(BuildContext context, Jogo jogo, Plataforma plataforma) {
    final estado = EstadoDoApp.of(context);
    if (jogo.minhasEdicoes.length == 1) voltar(context, Rotas.jogos);
    estado.removerAMao(jogo, plataforma);
    avisar(context, '${jogo.nome} saiu da sua lista.');
  }

  @override
  Widget build(BuildContext context) => ComDetalhes(
    id: id,
    construir: (jogo, buscando) => _pagina(context, jogo, buscando),
  );

  Widget _pagina(BuildContext context, Jogo jogo, bool buscando) {
    final ficha = jogo.ficha;
    final imagem = jogo.cena ?? jogo.capa;
    final resumo = [
      if (ficha != null && ficha.resumo.isNotEmpty) ficha.resumo,
      if (jogo.horas case final horas?) '${tempoDeJogo(horas)} de jogo',
    ].join('. ');
    final topo = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.zero,
          children: [
            SizedBox(
              height: 160 + topo,
              child: imagem == null
                  ? const Xadrez()
                  : Imagem(imagem, reserva: const Xadrez()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                margemDaTela,
                18,
                margemDaTela,
                16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(jogo.nome, style: Textos.titulo),
                  if (resumo.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      resumo,
                      style: Textos.corpo.copyWith(color: Cores.textoSuave),
                    ),
                  ],
                  if (buscando || ficha?.descricao != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      ficha?.descricao ?? 'Buscando a descrição...',
                      style: Textos.corpo.copyWith(height: 1.4),
                    ),
                  ],
                  const SizedBox(height: 14),
                  PainelDePlataformas(
                    jogo: jogo,
                    mostrarFaltam: true,
                    aoIrParaDesejos: () => context.go(Rotas.desejos),
                    aoRemover: (p) => _remover(context, jogo, p),
                  ),
                  const SizedBox(height: 14),
                  _NotaDasReviews(jogo),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          left: 12,
          top: topo + 8,
          child: BotaoRedondo(
            icone: Icones.voltar,
            descricao: 'Voltar',
            cor: Cores.fundo,
            aoTocar: () => voltar(context, Rotas.jogos),
          ),
        ),
      ],
    );
  }
}

/// A nota que todo mundo deu. Tocar abre as reviews do jogo ou, se ainda não há
/// nenhuma, a tela de escrever.
class _NotaDasReviews extends StatelessWidget {
  const _NotaDasReviews(this.jogo);

  final Jogo jogo;

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    final lista = estado.reviewsDosOutros(jogo.nome);
    final quantas = max(lista.quantas, estado.reviews(jogo.nome).length);
    // Antes de publicada, a da própria pessoa só conta aqui.
    final nota = lista.media ?? estado.minhaReviewDe(jogo)?.nota.toDouble();
    final acao = Textos.corpo.copyWith(fontSize: 15);
    return Cartao(
      raio: 14,
      aoTocar: () => context.go(
        nota == null ? Rotas.escrever(jogo.id) : Rotas.reviewsDoJogo(context),
      ),
      child: Row(
        spacing: 10,
        children: [
          if (nota == null)
            Expanded(
              child: Text(
                lista.carregou
                    ? 'Escrever a primeira review'
                    : 'Escrever uma review',
                style: acao,
              ),
            )
          else ...[
            Text(
              umaCasa(nota),
              style: Textos.secao.copyWith(
                color: Cores.dourado,
                fontWeight: FontWeight.w800,
              ),
            ),
            Patas(nota.round()),
            Expanded(
              child: Text(
                'Ler ${quantasReviews(quantas)}',
                textAlign: TextAlign.right,
                style: acao,
              ),
            ),
          ],
          Icone(Icones.avancar, tamanho: 20, cor: Cores.textoSuave),
        ],
      ),
    );
  }
}
