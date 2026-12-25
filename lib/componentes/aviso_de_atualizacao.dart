import 'package:material_ui/material_ui.dart';

import '../dados/atualizacao.dart';
import '../dados/repositorio.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';
import 'blocos.dart';
import 'fundos.dart';

/// Faixa que aparece em todas as abas enquanto há uma versão nova do app para
/// instalar.
class AvisoDeAtualizacao extends StatelessWidget {
  const AvisoDeAtualizacao({super.key});

  Future<void> _atualizar(BuildContext context, Atualizador atualizador) async {
    try {
      await atualizador.atualizar();
    } on ErroDeDados catch (erro) {
      if (context.mounted) avisar(context, erro.mensagem);
    }
  }

  @override
  Widget build(BuildContext context) {
    final atualizador = Atualizador.of(context);
    final nova = atualizador.nova;
    if (nova == null) return const SizedBox.shrink();
    final baixado = atualizador.baixado;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(width: larguraContorno)),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: Xadrez()),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              margemDaTela,
              10 + larguraContorno,
              margemDaTela,
              10,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: alturaDeToque),
              child: baixado == null
                  ? _Disponivel(
                      nova,
                      aoAtualizar: () => _atualizar(context, atualizador),
                    )
                  : _Baixando(nova, baixado),
            ),
          ),
        ],
      ),
    );
  }
}

class _Disponivel extends StatelessWidget {
  const _Disponivel(this.nova, {required this.aoAtualizar});

  final VersaoPublicada nova;
  final VoidCallback aoAtualizar;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Expanded(
        child: Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Atualização disponível', style: Textos.corpoForte),
              Text(
                'Versão ${nova.nome}, ${(nova.tamanho / 1e6).round()} MB',
                style: Textos.pequeno.copyWith(color: Cores.textoSobreXadrez),
              ),
            ],
          ),
        ),
      ),
      Pilula(aoTocar: aoAtualizar, child: const Text('Atualizar')),
    ],
  );
}

class _Baixando extends StatelessWidget {
  const _Baixando(this.nova, this.fracao);

  final VersaoPublicada nova;
  final double fracao;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Row(
        spacing: 12,
        children: [
          Expanded(
            child: Text(
              fracao < 1
                  ? 'Baixando a versão ${nova.nome}'
                  : 'Instalando a versão ${nova.nome}',
              style: Textos.corpoForte,
            ),
          ),
          Text('${(fracao * 100).floor()}%', style: Textos.corpoForte),
        ],
      ),
      Barra(fracao),
      Text(
        'O app fecha no fim para atualizar. É só abrir de novo.',
        style: Textos.pequeno.copyWith(color: Cores.textoSobreXadrez),
      ),
    ],
  );
}
