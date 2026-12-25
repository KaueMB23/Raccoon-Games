import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/conectar.dart';
import '../componentes/mascote.dart';
import '../dados/estado.dart';
import '../dados/repositorio.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

final _privacidadeDaSteam = Uri.https(
  'steamcommunity.com',
  '/my/edit/settings',
);

/// Fica no lugar das abas enquanto os dados da conta não chegam, e explica o que
/// fazer se eles não vierem.
class TelaEsperaDosDados extends StatelessWidget {
  const TelaEsperaDosDados({super.key, required this.aoSair});

  final VoidCallback aoSair;

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    final erro = estado.erro;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(margemDaTela),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Mascote(
                progresso: 0,
                descricao: 'Guaxinim detetive segurando um controle',
              ),
              const SizedBox(height: 20),
              Semantics(
                liveRegion: true,
                child: Text(
                  switch (erro?.motivo) {
                    null => 'Buscando seus jogos',
                    MotivoDoErro.semLogin => 'Entre de novo',
                    MotivoDoErro.perfilPrivado => 'Seu perfil está privado',
                    MotivoDoErro.falha => 'Não deu desta vez',
                  },
                  textAlign: TextAlign.center,
                  style: Textos.titulo.copyWith(fontSize: 28),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                switch (erro) {
                  null => 'Lendo seus jogos e conquistas.',
                  ErroDeDados(motivo: MotivoDoErro.perfilPrivado) =>
                    'Na página da Steam, deixe "Meu perfil" e "Detalhes dos '
                        'jogos" como Público. Depois volte aqui e tente de '
                        'novo.',
                  ErroDeDados(:final mensagem) => mensagem,
                },
                textAlign: TextAlign.center,
                style: Textos.corpo.copyWith(color: Cores.textoSuave),
              ),
              const SizedBox(height: 24),
              if (erro == null)
                const Center(
                  child: CircularProgressIndicator(color: Cores.lavanda),
                )
              else ...[
                if (erro.motivo == MotivoDoErro.semLogin)
                  const BotaoDeConectar(
                    texto: 'Entrar com a Steam',
                    largo: true,
                  )
                else ...[
                  if (erro.motivo == MotivoDoErro.perfilPrivado) ...[
                    Pilula.larga(
                      aoTocar: () => abrirPagina(context, _privacidadeDaSteam),
                      child: const Text('Abrir privacidade da Steam'),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Pilula.larga(
                    cor: Cores.texto,
                    aoTocar: estado.atualizar,
                    child: const Text('Tentar de novo'),
                  ),
                ],
                const SizedBox(height: 10),
                BotaoDeTexto('Sair da conta', aoTocar: aoSair),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
