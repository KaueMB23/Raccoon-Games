import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/icone.dart';
import '../componentes/painel_de_plataformas.dart';
import '../componentes/tela_com_voltar.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

class TelaDetalheDoJogo extends StatelessWidget {
  const TelaDetalheDoJogo({super.key, required this.jogo});

  final Jogo jogo;

  @override
  Widget build(BuildContext context) {
    final topo = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.zero,
          children: [
            SizedBox(
              height: 160 + topo,
              child: SvgPicture.asset(
                jogo.cena ?? jogo.capa,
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
                  const SizedBox(height: 4),
                  Text(
                    '${jogo.genero}, ${jogo.ano}. ${jogo.horas} h jogadas',
                    style: Textos.corpo.copyWith(color: Cores.textoSuave),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    jogo.descricao,
                    style: Textos.corpo.copyWith(height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  PainelDePlataformas(
                    jogo: jogo,
                    mostrarFaltam: true,
                    aoIrParaDesejos: () => context.go(Rotas.desejos),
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
