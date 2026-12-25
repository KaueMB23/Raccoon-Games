import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../dados/nivel.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';
import 'blocos.dart';
import 'icone.dart';

/// As conquistas que mais ajudam a subir de nível agora, um jogo por vez. Não
/// ocupa espaço quando não há nenhuma para sugerir.
class ProximaCacada extends StatefulWidget {
  const ProximaCacada({super.key});

  @override
  State<ProximaCacada> createState() => _ProximaCacadaState();
}

class _ProximaCacadaState extends State<ProximaCacada> {
  int _vez = 0;

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    final cacadas = [
      for (final cacada in estado.cacadas)
        if (estado.jogo(cacada.jogo) case final jogo?) (cacada, jogo),
    ];
    if (cacadas.isEmpty) return const SizedBox.shrink();
    final (cacada, jogo) = cacadas[_vez % cacadas.length];
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Próxima caçada', style: Textos.secao)),
              if (cacadas.length > 1)
                BotaoDeTexto('Ver outra', aoTocar: () => setState(() => _vez++))
              else
                const SizedBox(height: alturaDeToque),
            ],
          ),
          Cartao(
            aoTocar: () => context.go(Rotas.jogo(jogo.id)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _JogoDaCacada(jogo, _promessa(cacada, estado)),
                const SizedBox(height: 6),
                const Divisoria(),
                ComDivisorias(
                  children: [
                    for (final conquista in cacada.conquistas)
                      LinhaDeConquista(
                        conquista: conquista,
                        detalhe: Text(
                          conquista.comoGanhar ?? conquista.raridade.nome,
                        ),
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

  /// O que muda no nível se a pessoa conseguir todas.
  String _promessa(Cacada cacada, EstadoDoApp estado) {
    final nivel = estado.nivel;
    final depois = Nivel.dosPontos(estado.perfil.pontos + cacada.pontos).numero;
    if (depois > nivel.numero) {
      return switch (cacada.conquistas.length) {
        1 => 'Com esta você chega ao nível $depois',
        final n => 'Com estas $n você chega ao nível $depois',
      };
    }
    return 'Vale ${milhar(cacada.pontos)} dos ${milhar(nivel.faltam)} pontos '
        'até o nível ${nivel.numero + 1}';
  }
}

class _JogoDaCacada extends StatelessWidget {
  const _JogoDaCacada(this.jogo, this.promessa);

  final Jogo jogo;
  final String promessa;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 14,
    children: [
      Capa(jogo.capa, nome: jogo.nome),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(jogo.nome, style: Textos.nomeDoJogo),
            Text(
              promessa,
              style: Textos.corpoForte.copyWith(
                height: 1.25,
                color: Cores.dourado,
              ),
            ),
          ],
        ),
      ),
      Icone(Icones.avancar, tamanho: 22, cor: Cores.textoSuave),
    ],
  );
}
