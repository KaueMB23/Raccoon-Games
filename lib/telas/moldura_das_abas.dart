import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/icone.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

const _abas = [
  ('Início', Icones.inicio),
  ('Jogos', Icones.jogos),
  ('Desejos', Icones.desejos),
  ('Reviews', Icones.reviews),
  ('Perfil', Icones.perfil),
];

/// Barra de baixo com as cinco abas. Cada aba guarda onde a pessoa parou.
class MolduraDasAbas extends StatelessWidget {
  const MolduraDasAbas({super.key, required this.abas});

  final StatefulNavigationShell abas;

  // Tocar na aba em que já se está volta para o começo dela.
  void _abrir(int i) =>
      abas.goBranch(i, initialLocation: i == abas.currentIndex);

  @override
  Widget build(BuildContext context) => PopScope(
    // O voltar do Android leva ao Início antes de fechar o app.
    canPop: abas.currentIndex == 0,
    onPopInvokedWithResult: (saiu, _) {
      if (!saiu) abas.goBranch(0);
    },
    child: Scaffold(
      body: abas,
      bottomNavigationBar: DecoratedBox(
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
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Aba extends StatelessWidget {
  const _Aba({
    required this.nome,
    required this.icone,
    required this.ativa,
    required this.aoTocar,
  });

  final String nome;
  final Icones icone;
  final bool ativa;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: ativa,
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
            child: Icone(icone, cor: ativa ? Cores.tinta : Cores.textoSuave),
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
