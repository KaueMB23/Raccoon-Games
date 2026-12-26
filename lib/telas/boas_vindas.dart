import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/fundos.dart';
import '../componentes/icone.dart';
import '../componentes/conectar.dart';
import '../componentes/mascote.dart';
import '../dados/modelos.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

class TelaBoasVindas extends StatelessWidget {
  const TelaBoasVindas({super.key, required this.aoContinuar});

  /// A pessoa ligou a conta ou preferiu deixar para depois.
  final VoidCallback aoContinuar;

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
                    acao: plataforma == Plataforma.steam
                        ? BotaoDeConectar(aoEntrar: aoContinuar)
                        : Text('Depois, no Perfil', style: Textos.pequeno),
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
                        'Você entra na página da própria Steam, e o app não vê '
                        'sua senha. Ele lê seus jogos, conquistas e desejos, e '
                        'guarda na sua conta os amigos, as reviews e os jogos '
                        'que você adicionar. Quem usa o app vê seu nome, foto, '
                        'nível e conquistas. Seus jogos, só os amigos.',
                        style: Textos.pequeno.copyWith(fontSize: 15),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Spacer(),
                Pilula.larga(
                  cor: Cores.texto,
                  aoTocar: aoContinuar,
                  child: const Text('Conectar depois'),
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
  const _LinhaDaPlataforma(this.plataforma, {this.acao});

  final Plataforma plataforma;

  /// Nula nas plataformas em que os jogos entram à mão.
  final Widget? acao;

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
                Plataforma.playstation => 'Jogos e troféus',
                _ => 'Você adiciona os jogos à mão, sem pontos',
              }, style: Textos.pequeno),
            ],
          ),
        ),
        ?acao,
      ],
    ),
  );
}
