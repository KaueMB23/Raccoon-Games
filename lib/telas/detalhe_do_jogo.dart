import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/fundos.dart';
import '../componentes/icone.dart';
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
  Widget build(BuildContext context) {
    final jogo = EstadoDoApp.of(context).jogo(id);
    // O jogo acabou de sair da lista e a tela está fechando.
    if (jogo == null) return const SizedBox.shrink();
    final ficha = jogo.ficha;
    final imagem = jogo.cena ?? jogo.capa;
    final resumo = [
      if (ficha != null) '${ficha.genero}, ${ficha.ano}',
      if (jogo.horas case final horas?) '$horas h jogadas',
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
                  : SvgPicture.asset(
                      imagem,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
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
                  if (ficha != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      ficha.descricao,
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

class _NotaDasReviews extends StatelessWidget {
  const _NotaDasReviews(this.jogo);

  final Jogo jogo;

  @override
  Widget build(BuildContext context) {
    final nota = jogo.nota;
    final acao = Textos.corpo.copyWith(fontSize: 15);
    return Cartao(
      raio: 14,
      aoTocar: () =>
          context.go(nota == null ? Rotas.escrever(jogo.id) : Rotas.reviews),
      child: Row(
        spacing: 10,
        children: [
          if (nota == null)
            Expanded(child: Text('Escrever a primeira review', style: acao))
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
                'Ler reviews',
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
