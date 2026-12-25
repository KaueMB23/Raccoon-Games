import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/emblema.dart';
import '../componentes/fundos.dart';
import '../componentes/icone.dart';
import '../componentes/ligar_steam.dart';
import '../componentes/mascote.dart';
import '../componentes/proxima_cacada.dart';
import '../componentes/rank.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../dados/nivel.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

class TelaInicio extends StatelessWidget {
  const TelaInicio({super.key});

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    final quase = estado.quaseCompleto;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _TopoDoNivel(estado.nivel),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            margemDaTela,
            20,
            margemDaTela,
            16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!estado.temConta) ...[
                const ConviteDaSteam(
                  'Suas conquistas viram pontos, e os pontos fazem você subir '
                  'de nível.',
                ),
                const SizedBox(height: 20),
              ],
              const ProximaCacada(),
              if (quase != null) ...[
                Text('Quase completo', style: Textos.secao),
                const SizedBox(height: 10),
                _QuaseCompleto(quase),
                const SizedBox(height: 20),
              ],
              if (estado.recentes.isNotEmpty)
                Text('Conquistas recentes', style: Textos.secao),
              ComDivisorias(
                children: [
                  for (final recente in estado.recentes)
                    LinhaDeConquista(
                      conquista: recente.conquista,
                      detalhe: Wrap(
                        spacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(recente.jogo),
                          NomeDaPlataforma(recente.plataforma),
                          Text(recente.conquista.raridade.nome),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TopoDoNivel extends StatelessWidget {
  const _TopoDoNivel(this.nivel);

  final Nivel nivel;

  @override
  Widget build(BuildContext context) {
    final proximo = nivel.numero + 1;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(width: 4)),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: Xadrez()),
          Padding(
            padding: EdgeInsets.fromLTRB(
              margemDaTela,
              MediaQuery.paddingOf(context).top + 16,
              margemDaTela,
              22,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Emblema(),
                const SizedBox(height: 14),
                _NumeroEMascote(nivel),
                const SizedBox(height: 12),
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(
                        'Faltam ${milhar(nivel.faltam)} pontos\n'
                        'para o nível $proximo',
                        style: Textos.corpoForte.copyWith(
                          fontSize: 17,
                          height: 1.25,
                        ),
                      ),
                    ),
                    Pilula(
                      cor: Cores.tinta,
                      corDoTexto: Cores.texto,
                      peso: FontWeight.w600,
                      aoTocar: () => context.go(Rotas.nivel),
                      child: const Text('Ver meu nível'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// O número grande fica atrás do guaxinim, como um cartaz. O conjunto escala
/// junto com a largura da tela, então não segue o tamanho de letra do sistema.
class _NumeroEMascote extends StatelessWidget {
  const _NumeroEMascote(this.nivel);

  final Nivel nivel;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: AspectRatio(
        aspectRatio: 358 / 226,
        child: FittedBox(
          child: SizedBox(
            width: 358,
            height: 226,
            child: MediaQuery.withNoTextScaling(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Semantics(
                      container: true,
                      label: 'Nível ${nivel.numero}, rank ${nivel.rank.nome}',
                      excludeSemantics: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            spacing: 8,
                            children: [
                              Text(
                                'Nível',
                                style: Textos.secao.copyWith(
                                  fontSize: 22,
                                  height: 1,
                                ),
                              ),
                              SeloDoRank(nivel.rank),
                            ],
                          ),
                          // Com três dígitos, encolhe para não sumir atrás
                          // do guaxinim.
                          SizedBox(
                            width: 168,
                            height: 138,
                            child: FittedBox(
                              alignment: Alignment.centerLeft,
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${nivel.numero}',
                                style: Textos.titulo.copyWith(
                                  fontSize: 138,
                                  height: 1,
                                  letterSpacing: -5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Mascote(
                    progresso: nivel.progresso,
                    descricao:
                        'Guaxinim detetive segurando um controle. A cauda '
                        'listrada mostra ${(nivel.progresso * 100).round()}% '
                        'do caminho até o nível ${nivel.numero + 1}',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _QuaseCompleto extends StatelessWidget {
  const _QuaseCompleto(this.jogo);

  final Jogo jogo;

  @override
  Widget build(BuildContext context) {
    final edicao = jogo.edicaoPrincipal;
    final progresso = edicao.progresso!;
    return Cartao(
      aoTocar: () => context.go(Rotas.jogo(jogo.id)),
      child: Row(
        spacing: 14,
        children: [
          Capa(jogo.capa, nome: jogo.nome),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Text(jogo.nome, style: Textos.nomeDoJogo),
                Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${progresso.ganhas} de ${progresso.total} conquistas',
                      style: Textos.pequeno,
                    ),
                    NomeDaPlataforma(edicao.plataforma),
                  ],
                ),
                Barra(progresso.fracao),
              ],
            ),
          ),
          Icone(Icones.avancar, tamanho: 22, cor: Cores.textoSuave),
        ],
      ),
    );
  }
}
