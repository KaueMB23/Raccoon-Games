import 'package:material_ui/material_ui.dart';

import '../dados/ordens.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';
import 'blocos.dart';
import 'icone.dart';

/// Pílula que mostra a opção que está valendo e abre as outras para trocar.
class Escolha<T extends Opcao> extends StatelessWidget {
  const Escolha({
    super.key,
    required this.titulo,
    required this.icone,
    required this.opcoes,
    required this.atual,
    required this.aoEscolher,
    this.acesa = false,
  });

  final String titulo;
  final Icones icone;
  final List<T> opcoes;
  final T atual;
  final ValueChanged<T> aoEscolher;

  /// Lavanda como um [Filtro] escolhido, para lembrar que há itens escondidos.
  final bool acesa;

  Future<void> _abrir(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final nova = await showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Cores.cartao,
      builder: (_) => _Opcoes(titulo: titulo, opcoes: opcoes, atual: atual),
    );
    if (nova != null && context.mounted) aoEscolher(nova);
  }

  @override
  Widget build(BuildContext context) {
    final cor = acesa ? Cores.tinta : Cores.texto;
    return Pilula(
      aoTocar: () => _abrir(context),
      cor: acesa ? Cores.lavanda : Cores.cartao,
      corDoTexto: cor,
      peso: FontWeight.w600,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icone(icone, tamanho: 18, cor: cor),
          Flexible(
            child: Text(atual.nome, semanticsLabel: '$titulo: ${atual.nome}'),
          ),
        ],
      ),
    );
  }
}

class _Opcoes<T extends Opcao> extends StatelessWidget {
  const _Opcoes({
    required this.titulo,
    required this.opcoes,
    required this.atual,
  });

  final String titulo;
  final List<T> opcoes;
  final T atual;

  @override
  Widget build(BuildContext context) => ListView(
    shrinkWrap: true,
    padding: EdgeInsets.only(
      top: 20,
      bottom: 12 + MediaQuery.viewPaddingOf(context).bottom,
    ),
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(margemDaTela, 0, margemDaTela, 10),
        child: Text(titulo, style: Textos.secao),
      ),
      for (final opcao in opcoes)
        Semantics(
          button: true,
          selected: opcao == atual,
          child: InkWell(
            onTap: () => Navigator.pop(context, opcao),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: margemDaTela,
                vertical: 13,
              ),
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(
                      opcao.nome,
                      style: Textos.nomeDoJogo.copyWith(
                        color: opcao == atual ? Cores.lavanda : null,
                      ),
                    ),
                  ),
                  if (opcao == atual)
                    Icone(Icones.certo, tamanho: 22, cor: Cores.lavanda),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}
