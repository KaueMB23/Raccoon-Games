import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/icone.dart';
import '../componentes/tela_com_voltar.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

/// Os jogos em que a pessoa fez todas as conquistas ou ganhou a platina.
class TelaCasosEncerrados extends StatelessWidget {
  const TelaCasosEncerrados({super.key});

  @override
  Widget build(BuildContext context) {
    final jogos = EstadoDoApp.of(context).casosEncerrados;
    return TelaComVoltar(
      voltarPara: Rotas.perfil,
      children: [
        Text('Casos encerrados', style: Textos.titulo),
        const SizedBox(height: 6),
        Text(
          jogos.isEmpty
              ? 'Faça todas as conquistas de um jogo, ou a platina dele, para '
                    'ganhar o carimbo.'
              : 'Jogos em que você fez todas as conquistas ou ganhou a platina.',
          style: Textos.pequeno.copyWith(fontSize: 15),
        ),
        const SizedBox(height: 10),
        ListaComMais(quantos: jogos.length, linha: (i) => _Caso(jogos[i])),
      ],
    );
  }
}

class _Caso extends StatelessWidget {
  const _Caso(this.jogo);

  final Jogo jogo;

  @override
  Widget build(BuildContext context) {
    final completas = jogo.edicoes.where((e) => e.progresso?.completo ?? false);
    final progresso = completas
        .map((e) => e.progresso!)
        .reduce((a, b) => a.faltaSoExtra ? b : a);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => context.go(Rotas.caso(jogo.id)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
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
                        for (final edicao in completas)
                          NomeDaPlataforma(edicao.plataforma),
                        if (jogo.horas case final horas?)
                          Text(tempoDeJogo(horas), style: Textos.pequeno),
                      ],
                    ),
                    Text(switch (progresso) {
                      Progresso(faltaSoExtra: true) =>
                        'Platina, ${progresso.ganhas} de '
                            '${progresso.total} conquistas',
                      Progresso(total: 1) => '1 conquista',
                      _ => '${milhar(progresso.total)} conquistas',
                    }, style: Textos.pequeno.copyWith(color: Cores.dourado)),
                  ],
                ),
              ),
              Icone(Icones.avancar, tamanho: 22, cor: Cores.textoSuave),
            ],
          ),
        ),
      ),
    );
  }
}
