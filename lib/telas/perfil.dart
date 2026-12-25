import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/fundos.dart';
import '../componentes/icone.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

class TelaPerfil extends StatelessWidget {
  const TelaPerfil({super.key, required this.aoSair});

  final VoidCallback aoSair;

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _Topo(estado),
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
              Text('Contas ligadas', style: Textos.secao),
              for (final conta in estado.contas) ...[
                _LinhaDaConta(
                  conta,
                  aoReconectar: () {
                    estado.reconectar(conta.plataforma);
                    // A ligação real com as lojas ainda não existe.
                    avisar(
                      context,
                      'Só um exemplo: a ligação de verdade ainda vai chegar.',
                    );
                  },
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
              Text('Avisos', style: Textos.secao),
              LinhaDeMarcar(
                titulo: const Text('Promoção na lista de desejos'),
                marcada: estado.avisarPromocao,
                aoMudar: (v) => estado.avisarPromocao = v,
              ),
              const Divisoria(),
              LinhaDeMarcar(
                titulo: const Text('Quando eu subir de nível'),
                marcada: estado.avisarNivel,
                aoMudar: (v) => estado.avisarNivel = v,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Semantics(
                  button: true,
                  child: InkWell(
                    onTap: aoSair,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Text(
                        'Sair do app',
                        style: Textos.corpoForte.copyWith(
                          color: Cores.lavanda,
                          decoration: TextDecoration.underline,
                          decorationColor: Cores.lavanda,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Versão de teste: jogos, preços, pontos e reviews são exemplos '
                'inventados.',
                style: Textos.pequeno,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Topo extends StatelessWidget {
  const _Topo(this.estado);

  final EstadoDoApp estado;

  @override
  Widget build(BuildContext context) {
    final perfil = estado.perfil;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(width: 4)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Ceu(
              semente: 5,
              luas: [
                (
                  esquerda: null,
                  direita: 38,
                  topo: MediaQuery.paddingOf(context).top + 34,
                  raio: 34,
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              margemDaTela,
              MediaQuery.paddingOf(context).top + 24,
              margemDaTela,
              28,
            ),
            child: Row(
              spacing: 16,
              children: [
                Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: Cores.lavanda, width: 4),
                    image: const DecorationImage(
                      image: AssetImage('assets/mascote/avatar.webp'),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(perfil.nome, style: Textos.titulo),
                      const SizedBox(height: 6),
                      Text(
                        'Nível ${estado.nivel.numero}',
                        style: Textos.corpoForte.copyWith(fontSize: 17),
                      ),
                      Text(
                        '${milhar(perfil.conquistas)} conquistas',
                        style: Textos.corpo.copyWith(color: Cores.textoSuave),
                      ),
                    ],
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

class _LinhaDaConta extends StatelessWidget {
  const _LinhaDaConta(this.conta, {required this.aoReconectar});

  final ContaLigada conta;
  final VoidCallback aoReconectar;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 68),
    child: Row(
      spacing: 12,
      children: [
        Icone.plataforma(conta.plataforma, tamanho: 28),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(conta.plataforma.nome, style: Textos.nomeDoJogo),
              Text(conta.situacao, style: Textos.pequeno),
            ],
          ),
        ),
        if (conta.vencida)
          Pilula(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            aoTocar: aoReconectar,
            child: const Text('Reconectar'),
          )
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
          aoTocar: () => context.go(Rotas.adicionar(plataforma)),
          child: const Text('Adicionar'),
        ),
      ],
    ),
  );
}
