import 'package:material_ui/material_ui.dart';

import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';
import 'blocos.dart';
import 'icone.dart';

/// Capa, plataformas, horas e progresso, de uma ponta à outra da tela.
class LinhaDoJogo extends StatelessWidget {
  const LinhaDoJogo(this.jogo, {super.key, this.aoTocar});

  final Jogo jogo;

  /// Nulo nos jogos de outra pessoa, que não abrem.
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final progresso = jogo.edicaoPrincipal.progresso;
    return Semantics(
      button: aoTocar != null,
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
                              progresso.faltaSoExtra
                                  ? 'Platina'
                                  : '${progresso.ganhas}/${progresso.total}',
                              semanticsLabel:
                                  '${progresso.faltaSoExtra ? 'Platina, ' : ''}'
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
