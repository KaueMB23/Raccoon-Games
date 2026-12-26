import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/amizade.dart';
import '../componentes/blocos.dart';
import '../componentes/carimbo.dart';
import '../componentes/icone.dart';
import '../componentes/conectar.dart';
import '../componentes/topo_do_perfil.dart';
import '../dados/amizades.dart';
import '../dados/atualizacao.dart';
import '../dados/avisos.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../dados/novidades.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

class TelaPerfil extends StatelessWidget {
  const TelaPerfil({
    super.key,
    required this.aoSair,
    required this.aoApagarConta,
  });

  final VoidCallback aoSair;
  final Future<void> Function() aoApagarConta;

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        TopoDoPerfil(
          nome: estado.perfil.nome,
          foto: estado.perfil.foto,
          nivel: estado.nivel.numero,
          conquistas: estado.perfil.conquistas,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            margemDaTela,
            24,
            margemDaTela,
            16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (estado.temConta && !estado.esperando) ...[
                _CasosEncerrados(estado.casosEncerrados.length),
                const SizedBox(height: 12),
                _Amigos(estado.amizades),
                const SizedBox(height: 10),
                Pilula.larga(
                  aoTocar: () => context.go(Rotas.adicionarAmigo),
                  child: const Text('Adicionar amigo'),
                ),
                const SizedBox(height: 24),
              ],
              Text('Contas ligadas', style: Textos.secao),
              for (final plataforma in Plataforma.comLigacao) ...[
                _LinhaDaConta(
                  plataforma,
                  estado.conta(plataforma),
                  podeLigar: plataforma == Plataforma.steam || estado.temConta,
                ),
                const Divisoria(),
              ],
              const SizedBox(height: 24),
              Text('Jogos adicionados à mão', style: Textos.secao),
              for (final plataforma in Plataforma.semLigacao) ...[
                _LinhaDeJogosAMao(
                  plataforma,
                  quantos: estado.quantosAMao(plataforma),
                ),
                const Divisoria(),
              ],
              const SizedBox(height: 24),
              if (estado.amizades.carregou) ...[
                Text('Quem vê seus jogos', style: Textos.secao),
                LinhaDeMarcar(
                  titulo: const Text('Perfil público'),
                  marcada: estado.amizades.perfilPublico,
                  aoMudar: (v) => tentar(
                    context,
                    () => estado.amizades.mudarPerfilPublico(v),
                  ),
                ),
                Text(
                  estado.amizades.perfilPublico
                      ? 'Todo mundo no app vê sua lista de jogos.'
                      : 'Só seus amigos veem sua lista de jogos. Nome, foto, '
                            'nível, conquistas e reviews aparecem para todos.',
                  style: Textos.pequeno,
                ),
                const SizedBox(height: 24),
              ],
              if (estado.avisos case final avisos?) ...[
                _Avisos(avisos),
                const SizedBox(height: 8),
              ],
              if (estado.temConta) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: BotaoDeTexto('Sair da conta', aoTocar: aoSair),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _ApagarConta(aoApagarConta),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Versão ${Atualizador.of(context).versao}, de teste. '
                '${_ondeFicaGuardado(estado)}',
                style: Textos.pequeno,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// O que vira notificação no celular.
class _Avisos extends StatelessWidget {
  const _Avisos(this.avisos);

  final Avisos avisos;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Avisos', style: Textos.secao),
      if (avisos.bloqueados) ...[
        const SizedBox(height: 4),
        Text(
          'O Android não está deixando o app mandar avisos.',
          style: Textos.pequeno,
        ),
        const SizedBox(height: 10),
        Pilula.larga(
          aoTocar: avisos.abrirAjustes,
          child: const Text('Permitir avisos'),
        ),
      ] else ...[
        ComDivisorias(
          children: [
            for (final tipo in TipoDeAviso.values)
              LinhaDeMarcar(
                titulo: Text(tipo.nome),
                marcada: avisos.ligado(tipo),
                aoMudar: (v) => avisos.ligar(tipo, v),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'O app confere suas contas quando você o abre e, com ele fechado, a '
          'cada 3 horas mais ou menos.',
          style: Textos.pequeno,
        ),
      ],
    ],
  );
}

class _ApagarConta extends StatelessWidget {
  const _ApagarConta(this.apagar);

  final Future<void> Function() apagar;

  @override
  Widget build(BuildContext context) => UmDeCadaVez(
    construir: (fazer) => BotaoDeTexto(
      'Apagar minha conta',
      aoTocar: () => fazer(() async {
        final confirmou = await confirmar(
          context,
          titulo: 'Apagar sua conta?',
          texto:
              'Seu perfil, seus amigos, suas reviews e os jogos adicionados à '
              'mão somem do Raccoon Games para sempre. Suas contas da Steam, do '
              'Xbox e do PlayStation não mudam.',
          sim: 'Apagar',
        );
        if (confirmou && context.mounted) await tentar(context, apagar);
      }),
    ),
  );
}

/// Onde estão os jogos adicionados à mão e as reviews.
String _ondeFicaGuardado(EstadoDoApp estado) {
  if (!estado.temConta) {
    return 'Suas reviews e os jogos adicionados à mão ficam só neste celular. '
        'Ligue a Steam para guardar na sua conta.';
  }
  return estado.copiaEmDia
      ? 'Suas reviews e os jogos adicionados à mão estão guardados na sua '
            'conta: se trocar de celular, é só entrar de novo.'
      : 'Suas últimas mudanças ainda não foram guardadas na conta. Puxe a tela '
            'para baixo para tentar de novo.';
}

/// Quantos amigos a pessoa tem e se alguém espera resposta. Abre a lista.
class _Amigos extends StatelessWidget {
  const _Amigos(this.amizades);

  final Amizades amizades;

  @override
  Widget build(BuildContext context) {
    final amigos = amizades.amigos.length;
    final pedidos = amizades.pedidosRecebidos.length;
    return MergeSemantics(
      child: Cartao(
        aoTocar: () => context.go(Rotas.amigos),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        child: Row(
          spacing: 16,
          children: [
            SizedBox(
              width: 48,
              child: Center(
                child: Icone(Icones.amigos, tamanho: 34, cor: Cores.lavanda),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(switch (amigos) {
                    _ when !amizades.carregou => 'Amigos',
                    0 => 'Nenhum amigo ainda',
                    1 => '1 amigo',
                    _ => '${milhar(amigos)} amigos',
                  }, style: Textos.nomeDoJogo),
                  if (pedidos > 0)
                    Text(
                      pedidos == 1
                          ? '1 pedido de amizade'
                          : '${milhar(pedidos)} pedidos de amizade',
                      style: Textos.pequeno.copyWith(color: Cores.dourado),
                    )
                  else
                    Text(
                      amizades.erro == null
                          ? 'Ver amigos e pedidos'
                          : 'Não deu para carregar. Puxe a tela para baixo.',
                      style: Textos.pequeno,
                    ),
                ],
              ),
            ),
            Icone(Icones.avancar, tamanho: 22, cor: Cores.textoSuave),
          ],
        ),
      ),
    );
  }
}

/// Quantos carimbos a pessoa juntou. Abre a lista dos jogos, se houver algum.
class _CasosEncerrados extends StatelessWidget {
  const _CasosEncerrados(this.quantos);

  final int quantos;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Cartao(
      aoTocar: quantos == 0 ? null : () => context.go(Rotas.casos),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: Row(
        spacing: 16,
        children: [
          ExcludeSemantics(
            child: Opacity(
              opacity: quantos == 0 ? .4 : 1,
              child: const CarimboCasoEncerrado(),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(casosEncerrados(quantos), style: Textos.nomeDoJogo),
                Text(
                  quantos == 0
                      ? 'Faça todas as conquistas de um jogo, ou a platina '
                            'dele, para ganhar o carimbo'
                      : 'Ver os jogos completos',
                  style: Textos.pequeno,
                ),
              ],
            ),
          ),
          if (quantos > 0)
            Icone(Icones.avancar, tamanho: 22, cor: Cores.textoSuave),
        ],
      ),
    ),
  );
}

class _LinhaDaConta extends StatelessWidget {
  const _LinhaDaConta(this.plataforma, this.conta, {required this.podeLigar});

  final Plataforma plataforma;

  /// Nula se a pessoa ainda não ligou a conta.
  final ContaLigada? conta;

  /// A conta no app é a da Steam, então as outras só entram depois dela.
  final bool podeLigar;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 68),
    child: Row(
      spacing: 12,
      children: [
        Icone.plataforma(plataforma, tamanho: 28),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(plataforma.nome, style: Textos.nomeDoJogo),
              Text(
                conta?.situacao ??
                    (podeLigar ? 'Ainda não ligada' : 'Conecte a Steam antes'),
                style: Textos.pequeno,
              ),
            ],
          ),
        ),
        if (conta == null || conta!.vencida) ...[
          if (podeLigar) _botaoDeLigar(context),
        ] else if (plataforma != Plataforma.steam)
          _Desligar(plataforma)
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Icone(Icones.certo, tamanho: 20, cor: Cores.lavanda),
              Text(
                'Conectada',
                style: Textos.pequeno.copyWith(
                  color: Cores.texto,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
      ],
    ),
  );

  Widget _botaoDeLigar(BuildContext context) {
    final texto = conta == null ? 'Conectar' : 'Reconectar';
    // O PlayStation não tem página de login: a pessoa segue uns passos no app.
    return plataforma == Plataforma.playstation
        ? Pilula(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            aoTocar: () => context.go(Rotas.ligarPlayStation),
            child: Text(texto),
          )
        : BotaoDeConectar(plataforma: plataforma, texto: texto);
  }
}

class _Desligar extends StatelessWidget {
  const _Desligar(this.plataforma);

  final Plataforma plataforma;

  @override
  Widget build(BuildContext context) => UmDeCadaVez(
    construir: (fazer) => BotaoDeTexto(
      'Desligar',
      aoTocar: () => fazer(() async {
        final estado = EstadoDoApp.ler(context);
        final confirmou = await confirmar(
          context,
          titulo: 'Desligar o ${plataforma.nome}?',
          texto:
              'Os jogos e os pontos que vieram dele saem do seu nível. Se ligar '
              'de novo, eles voltam.',
          sim: 'Desligar',
        );
        if (confirmou && context.mounted) {
          await tentar(context, () => estado.desligar(plataforma));
        }
      }),
    ),
  );
}

class _LinhaDeJogosAMao extends StatelessWidget {
  const _LinhaDeJogosAMao(this.plataforma, {required this.quantos});

  final Plataforma plataforma;
  final int quantos;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 68),
    child: Row(
      spacing: 12,
      children: [
        Icone.plataforma(plataforma, tamanho: 28),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(plataforma.nome, style: Textos.nomeDoJogo),
              Text(switch (quantos) {
                0 => 'Nenhum jogo ainda',
                1 => '1 jogo, sem pontos',
                _ => '$quantos jogos, sem pontos',
              }, style: Textos.pequeno),
            ],
          ),
        ),
        Pilula(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          aoTocar: () => context.go(Rotas.adicionar),
          child: const Text('Adicionar'),
        ),
      ],
    ),
  );
}
