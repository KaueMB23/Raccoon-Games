import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/icone.dart';
import '../componentes/painel_de_plataformas.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

const _ordemDosFiltros = [
  Plataforma.steam,
  Plataforma.playstation,
  Plataforma.xbox,
  Plataforma.epic,
];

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
    final busca = paraBusca(_busca);
    final jogos = [
      for (final jogo in EstadoDoApp.of(context).jogos)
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
                20,
                margemDaTela,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  Text('Jogos', style: Textos.titulo),
                  _CampoDeBusca(aoDigitar: (t) => setState(() => _busca = t)),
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
                  for (final plataforma in _ordemDosFiltros)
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
          if (jogos.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: margemDaTela,
                  vertical: 40,
                ),
                child: Text(
                  'Nenhum jogo com esse nome aqui. Tente outra conta ou outra '
                  'busca.',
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
      builder: (_) => _DescricaoDoJogo(jogo),
    );
    if (destino != null && context.mounted) context.go(destino);
  }
}

class _CampoDeBusca extends StatelessWidget {
  const _CampoDeBusca({required this.aoDigitar});

  final ValueChanged<String> aoDigitar;

  @override
  Widget build(BuildContext context) {
    final borda = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(width: larguraContorno),
    );
    return TextField(
      onChanged: aoDigitar,
      textInputAction: TextInputAction.search,
      style: Textos.corpo,
      decoration: InputDecoration(
        filled: true,
        fillColor: Cores.cartao,
        hintText: 'Buscar em todas as contas',
        hintStyle: Textos.corpo.copyWith(color: Cores.textoSuave),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        isDense: true,
        prefixIcon: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Padding(
            padding: const EdgeInsets.only(left: 14, right: 10),
            child: Icone(Icones.buscar, tamanho: 22, cor: Cores.textoSuave),
          ),
        ),
        prefixIconConstraints: const BoxConstraints(),
        enabledBorder: borda,
        focusedBorder: borda.copyWith(
          borderSide: const BorderSide(
            width: larguraContorno,
            color: Cores.lavanda,
          ),
        ),
      ),
    );
  }
}

class _LinhaDoJogo extends StatelessWidget {
  const _LinhaDoJogo(this.jogo, {super.key, required this.aoTocar});

  final Jogo jogo;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final progresso = jogo.edicaoPrincipal.progresso!;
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
              Capa(jogo.capa),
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
                        Text('${jogo.horas} h', style: Textos.pequeno),
                      ],
                    ),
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
  const _DescricaoDoJogo(this.jogo);

  final Jogo jogo;

  @override
  Widget build(BuildContext context) {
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
                  Capa(jogo.capa, largura: 81, altura: 108, raio: 12),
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
                        Text('${jogo.genero}, ${jogo.ano}', style: suave),
                        Text('${jogo.horas} h jogadas', style: suave),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(jogo.descricao, style: Textos.corpo.copyWith(height: 1.4)),
              const SizedBox(height: 16),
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
