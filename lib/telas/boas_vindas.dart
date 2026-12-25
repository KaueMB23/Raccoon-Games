import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/fundos.dart';
import '../componentes/icone.dart';
import '../componentes/mascote.dart';
import '../dados/modelos.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

class TelaBoasVindas extends StatefulWidget {
  const TelaBoasVindas({super.key, required this.aoContinuar});

  final VoidCallback aoContinuar;

  @override
  State<TelaBoasVindas> createState() => _TelaBoasVindasState();
}

class _TelaBoasVindasState extends State<TelaBoasVindas> {
  final _conectadas = <Plataforma>{};

  void _alternar(Plataforma plataforma) => setState(() {
    if (!_conectadas.remove(plataforma)) _conectadas.add(plataforma);
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: _Topo()),
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              margemDaTela,
              14,
              margemDaTela,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final plataforma in Plataforma.comLigacao) ...[
                  _LinhaDaPlataforma(
                    plataforma,
                    conectada: _conectadas.contains(plataforma),
                    aoTocar: () => _alternar(plataforma),
                  ),
                  const Divisoria(),
                ],
                for (final plataforma in Plataforma.semLigacao) ...[
                  _LinhaDaPlataforma(plataforma),
                  const Divisoria(),
                ],
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: [
                    Icone(Icones.cadeado, tamanho: 20, cor: Cores.textoSuave),
                    Expanded(
                      child: Text(
                        'O app só lê seus jogos e conquistas. A compra '
                        'acontece sempre na loja. Nesta versão de teste, os '
                        'botões acima são só um exemplo.',
                        style: Textos.pequeno.copyWith(fontSize: 15),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Spacer(),
                Pilula.larga(
                  cor: Cores.texto,
                  aoTocar: widget.aoContinuar,
                  child: Text(
                    _conectadas.isEmpty ? 'Conectar depois' : 'Continuar',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _Topo extends StatelessWidget {
  const _Topo();

  @override
  Widget build(BuildContext context) {
    final topo = MediaQuery.paddingOf(context).top;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(width: 4)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Ceu(
              semente: 9,
              luas: [
                (esquerda: 62, direita: null, topo: topo + 224, raio: 38),
                (esquerda: null, direita: 22, topo: topo + 22, raio: 26),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              margemDaTela,
              topo + 20,
              margemDaTela,
              4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Raccoon Games',
                  style: Textos.secao.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                Text(
                  'Todas as suas contas, um nível só',
                  style: Textos.titulo.copyWith(fontSize: 38, height: 1.02),
                ),
                const SizedBox(height: 10),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: const Mascote(
                      progresso: 0,
                      descricao:
                          'Guaxinim detetive segurando um controle, no espaço. '
                          'A cauda ainda está vazia',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LinhaDaPlataforma extends StatelessWidget {
  const _LinhaDaPlataforma(
    this.plataforma, {
    this.conectada = false,
    this.aoTocar,
  });

  final Plataforma plataforma;
  final bool conectada;

  /// Nulo nas plataformas em que os jogos entram à mão.
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 60),
    child: Row(
      spacing: 12,
      children: [
        Icone.plataforma(plataforma, tamanho: 26),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(plataforma.nome, style: Textos.nomeDoJogo),
              Text(switch (plataforma) {
                Plataforma.steam => 'Jogos, horas e conquistas',
                Plataforma.xbox => 'Jogos que você já jogou',
                _ => 'Você adiciona os jogos à mão, sem pontos',
              }, style: Textos.pequeno),
            ],
          ),
        ),
        if (aoTocar case final aoTocar?)
          Semantics(
            label: plataforma.nome,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 116),
              child: Pilula(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                cor: conectada ? Cores.cartao : Cores.lavanda,
                corDoTexto: conectada ? Cores.texto : Cores.tinta,
                aoTocar: aoTocar,
                child: Text(conectada ? 'Conectada' : 'Conectar'),
              ),
            ),
          ),
      ],
    ),
  );
}
