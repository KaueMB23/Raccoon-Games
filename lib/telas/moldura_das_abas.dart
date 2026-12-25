import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/aviso_de_atualizacao.dart';
import '../componentes/blocos.dart';
import '../componentes/icone.dart';
import '../dados/estado.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';
import 'espera_dos_dados.dart';

const _abas = [
  ('Início', Icones.inicio),
  ('Jogos', Icones.jogos),
  ('Desejos', Icones.desejos),
  ('Reviews', Icones.reviews),
  ('Perfil', Icones.perfil),
];

/// Barra de baixo com as cinco abas. Cada aba guarda onde a pessoa parou.
class MolduraDasAbas extends StatelessWidget {
  const MolduraDasAbas({super.key, required this.abas, required this.aoSair});

  final StatefulNavigationShell abas;
  final VoidCallback aoSair;

  // Tocar na aba em que já se está volta para o começo dela.
  void _abrir(int i) =>
      abas.goBranch(i, initialLocation: i == abas.currentIndex);

  static String? _pedido(BuildContext context) =>
      EstadoDoApp.of(context).amizades.pedidosRecebidos.isEmpty
      ? null
      : 'Pedido de amizade';

  @override
  Widget build(BuildContext context) => PopScope(
    // O voltar do Android leva ao Início antes de fechar o app.
    canPop: abas.currentIndex == 0,
    onPopInvokedWithResult: (saiu, _) {
      if (!saiu) abas.goBranch(0);
    },
    child: Scaffold(
      body: _Conteudo(abas: abas, aoSair: aoSair),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AvisoDeAtualizacao(),
          DecoratedBox(
            decoration: const BoxDecoration(
              color: Cores.cartao,
              border: Border(top: BorderSide(width: larguraContorno)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 9, 8, 8),
                child: Row(
                  children: [
                    for (final (i, (nome, icone)) in _abas.indexed)
                      Expanded(
                        child: _Aba(
                          nome: nome,
                          icone: icone,
                          ativa: i == abas.currentIndex,
                          aoTocar: () => _abrir(i),
                          aviso: icone == Icones.perfil
                              ? _pedido(context)
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Conteudo extends StatelessWidget {
  const _Conteudo({required this.abas, required this.aoSair});

  final Widget abas;
  final VoidCallback aoSair;

  Future<void> _atualizar(BuildContext context) async {
    final estado = EstadoDoApp.ler(context);
    await estado.atualizar();
    if (estado.erro case final erro? when context.mounted) {
      avisar(context, erro.mensagem);
    }
  }

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        // As abas continuam montadas para a barra de baixo funcionar.
        Offstage(
          offstage: estado.esperando,
          child: RefreshIndicator(
            onRefresh: () => _atualizar(context),
            // Puxar para baixo só faz sentido com uma conta para ler.
            notificationPredicate: (n) =>
                estado.temConta && defaultScrollNotificationPredicate(n),
            edgeOffset: MediaQuery.paddingOf(context).top,
            color: Cores.tinta,
            backgroundColor: Cores.lavanda,
            child: abas,
          ),
        ),
        if (estado.esperando) TelaEsperaDosDados(aoSair: aoSair),
      ],
    );
  }
}

class _Aba extends StatelessWidget {
  const _Aba({
    required this.nome,
    required this.icone,
    required this.ativa,
    required this.aoTocar,
    this.aviso,
  });

  final String nome;
  final Icones icone;
  final bool ativa;
  final VoidCallback aoTocar;

  /// Põe um ponto dourado no ícone. O texto é lido pelo leitor de tela.
  final String? aviso;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: ativa,
    hint: aviso,
    child: InkResponse(
      onTap: aoTocar,
      radius: 40,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 56,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ativa ? Cores.lavanda : Cores.lavanda.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Badge(
              isLabelVisible: aviso != null,
              backgroundColor: Cores.dourado,
              smallSize: 10,
              child: Icone(icone, cor: ativa ? Cores.tinta : Cores.textoSuave),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              nome,
              style: Textos.pequeno.copyWith(
                fontSize: 13,
                fontWeight: ativa ? FontWeight.w700 : FontWeight.w500,
                color: ativa ? Cores.texto : Cores.textoSuave,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
