import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/campo.dart';
import '../componentes/com_detalhes.dart';
import '../componentes/icone.dart';
import '../componentes/ligar_steam.dart';
import '../componentes/painel_de_plataformas.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

class TelaJogos extends StatefulWidget {
  const TelaJogos({super.key});

  @override
  State<TelaJogos> createState() => _TelaJogosState();
}

class _TelaJogosState extends State<TelaJogos> {
  /// Nula mostra os jogos de todas as contas.
  Plataforma? _conta;
  String _busca = '';

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    final busca = paraBusca(_busca);
    final jogos = [
      for (final jogo in estado.jogos)
        if ((_conta == null || jogo.estaEm(_conta!)) &&
            paraBusca(jogo.nome).contains(busca))
          jogo,
    ];
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                margemDaTela,
                16,
                margemDaTela,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Jogos', style: Textos.titulo)),
                      Pilula(
                        cor: Cores.texto,
                        aoTocar: () => context.go(Rotas.adicionar()),
                        child: const Text('Adicionar'),
                      ),
                    ],
                  ),
                  Campo(
                    dica: 'Buscar nos seus jogos',
                    icone: Icones.buscar,
                    acao: TextInputAction.search,
                    aoDigitar: (t) => setState(() => _busca = t),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: margemDaTela,
                vertical: 12,
              ),
              child: Row(
                spacing: 6,
                children: [
                  Filtro(
                    texto: 'Todos',
                    escolhido: _conta == null,
                    aoTocar: () => setState(() => _conta = null),
                  ),
                  for (final plataforma in Plataforma.values)
                    Filtro(
                      texto: plataforma.nome,
                      plataforma: plataforma,
                      escolhido: _conta == plataforma,
                      aoTocar: () => setState(() => _conta = plataforma),
                    ),
                ],
              ),
            ),
          ),
          if (!estado.temConta)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(margemDaTela, 2, margemDaTela, 12),
                child: ConviteDaSteam(
                  'Seus jogos aparecem aqui com horas e conquistas. Se '
                  'preferir, toque em Adicionar e coloque jogos à mão.',
                ),
              ),
            ),
          if (jogos.isEmpty && (estado.temConta || estado.jogos.isNotEmpty))
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: margemDaTela,
                  vertical: 40,
                ),
                child: Text(
                  busca.isEmpty
                      ? 'Nenhum jogo aqui ainda.'
                      : 'Nenhum jogo com esse nome aqui. Tente outra conta ou '
                            'outra busca.',
                  textAlign: TextAlign.center,
                  style: Textos.corpo.copyWith(color: Cores.textoSuave),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.only(bottom: 12),
              sliver: SliverList.builder(
                itemCount: jogos.length,
                itemBuilder: (context, i) => _LinhaDoJogo(
                  jogos[i],
                  key: ValueKey(jogos[i].id),
                  aoTocar: () => _mostrarDescricao(context, jogos[i]),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _mostrarDescricao(BuildContext context, Jogo jogo) async {
    FocusScope.of(context).unfocus();
    final destino = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Cores.cartao,
      barrierColor: const Color(0xB805030A),
      barrierLabel: 'Fechar descrição',
      clipBehavior: Clip.antiAlias,
      shape: const _TopoComContorno(),
      builder: (_) => ComDetalhes(
        id: jogo.id,
        construir: (jogo, buscando) => _DescricaoDoJogo(jogo, buscando),
      ),
    );
    if (destino != null && context.mounted) context.go(destino);
  }
}

class _LinhaDoJogo extends StatelessWidget {
  const _LinhaDoJogo(this.jogo, {super.key, required this.aoTocar});

  final Jogo jogo;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final progresso = jogo.edicaoPrincipal.progresso;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: margemDaTela,
            vertical: 9,
          ),
          child: Row(
            spacing: 14,
            children: [
              Capa(jogo.capa, nome: jogo.nome),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(jogo.nome, style: Textos.nomeDoJogo),
                    Wrap(
                      spacing: 10,
                      children: [
                        for (final edicao in jogo.minhasEdicoes)
                          NomeDaPlataforma(edicao.plataforma),
                        if (jogo.horas case final horas?)
                          Text(tempoDeJogo(horas), style: Textos.pequeno),
                      ],
                    ),
                    if (progresso == null)
                      Text('Adicionado à mão', style: Textos.pequeno)
                    else if (progresso.semConquistas)
                      Text('Sem conquistas', style: Textos.pequeno)
                    else
                      Row(
                        spacing: 10,
                        children: [
                          Expanded(child: Barra(progresso.fracao)),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 42),
                            child: Text(
                              '${progresso.ganhas}/${progresso.total}',
                              semanticsLabel:
                                  '${progresso.ganhas} de ${progresso.total} '
                                  'conquistas',
                              textAlign: TextAlign.right,
                              style: Textos.pequeno.copyWith(
                                color: Cores.texto,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cantos de cima arredondados com o contorno só na borda de cima.
class _TopoComContorno extends RoundedRectangleBorder {
  const _TopoComContorno()
    : super(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      );

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    const largura = 4.0;
    final linha = Path()
      ..moveTo(rect.left, rect.top + 26)
      ..arcToPoint(
        Offset(rect.left + 26, rect.top),
        radius: const Radius.circular(26),
      )
      ..lineTo(rect.right - 26, rect.top)
      ..arcToPoint(
        Offset(rect.right, rect.top + 26),
        radius: const Radius.circular(26),
      );
    canvas.drawPath(
      linha,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = largura * 2
        ..color = Cores.contorno,
    );
  }
}

/// Painel que sobe ao tocar em um jogo. Fecha devolvendo a rota para onde a
/// pessoa quer ir, se tocou em algum botão.
class _DescricaoDoJogo extends StatelessWidget {
  const _DescricaoDoJogo(this.jogo, this.buscando);

  final Jogo jogo;
  final bool buscando;

  @override
  Widget build(BuildContext context) {
    final ficha = jogo.ficha;
    final suave = Textos.corpo.copyWith(color: Cores.textoSuave);
    return Stack(
      children: [
        SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            margemDaTela,
            22,
            margemDaTela,
            20 + MediaQuery.viewPaddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 16,
                children: [
                  Capa(
                    jogo.capa,
                    nome: jogo.nome,
                    largura: 81,
                    altura: 108,
                    raio: 12,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 4, right: 44),
                          child: Text(
                            jogo.nome,
                            style: Textos.titulo.copyWith(
                              fontSize: 26,
                              height: 1.1,
                            ),
                          ),
                        ),
                        if (ficha != null && ficha.resumo.isNotEmpty)
                          Text(ficha.resumo, style: suave),
                        if (jogo.horas case final horas?)
                          Text('${tempoDeJogo(horas)} de jogo', style: suave),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (buscando || ficha?.descricao != null) ...[
                Text(
                  ficha?.descricao ?? 'Buscando a descrição...',
                  style: Textos.corpo.copyWith(height: 1.4),
                ),
                const SizedBox(height: 16),
              ],
              PainelDePlataformas(
                jogo: jogo,
                corDosCartoes: Cores.fundo,
                aoIrParaDesejos: () => Navigator.pop(context, Rotas.desejos),
              ),
              const SizedBox(height: 10),
              Pilula.larga(
                aoTocar: () => Navigator.pop(context, Rotas.jogo(jogo.id)),
                child: const Text('Abrir página do jogo'),
              ),
            ],
          ),
        ),
        Positioned(
          right: 10,
          top: 14,
          child: BotaoRedondo(
            icone: Icones.fechar,
            descricao: 'Fechar',
            cor: Cores.linha,
            aoTocar: () => Navigator.pop(context),
          ),
        ),
      ],
    );
  }
}
