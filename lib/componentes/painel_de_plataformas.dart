import 'package:material_ui/material_ui.dart';

import '../dados/modelos.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';
import 'blocos.dart';
import 'fundos.dart';
import 'icone.dart';

/// Em quais plataformas o jogo existe e as conquistas da pessoa em cada uma.
class PainelDePlataformas extends StatefulWidget {
  const PainelDePlataformas({
    super.key,
    required this.jogo,
    required this.aoIrParaDesejos,
    this.corDosCartoes = Cores.cartao,
    this.mostrarFaltam = false,
  });

  final Jogo jogo;
  final VoidCallback aoIrParaDesejos;
  final Color corDosCartoes;
  final bool mostrarFaltam;

  @override
  State<PainelDePlataformas> createState() => _PainelDePlataformasState();
}

class _PainelDePlataformasState extends State<PainelDePlataformas> {
  late Edicao _escolhida = widget.jogo.edicaoPrincipal;

  @override
  Widget build(BuildContext context) {
    final jogo = widget.jogo;
    final progresso = _escolhida.progresso;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (jogo.exclusivo)
          _Exclusivo(jogo.edicoes.single)
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                for (final edicao in jogo.edicoes)
                  Expanded(
                    child: _CartaoDePlataforma(
                      edicao: edicao,
                      escolhida: edicao == _escolhida,
                      cor: widget.corDosCartoes,
                      aoTocar: () => setState(() => _escolhida = edicao),
                    ),
                  ),
              ],
            ),
          ),
        if (progresso == null)
          _NaoTenho(_escolhida.plataforma, widget.aoIrParaDesejos)
        else ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Suas conquistas ${_escolhida.plataforma.onde}',
                  style: Textos.nomeDoJogo,
                ),
              ),
              Text('${progresso.porcento}%', style: Textos.pequeno),
            ],
          ),
          const SizedBox(height: 8),
          Barra(progresso.fracao, altura: 8),
          ComDivisorias(
            children: [
              for (final conquista in progresso.conquistas)
                _conquistaGanha(conquista),
            ],
          ),
          if (widget.mostrarFaltam && progresso.faltam.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Ainda faltam', style: Textos.nomeDoJogo),
            ComDivisorias(
              children: [
                for (final conquista in progresso.faltam)
                  LinhaDeConquista(
                    conquista: conquista,
                    detalhe: Text(
                      [
                        ?conquista.comoGanhar,
                        conquista.raridade.nome,
                      ].join('. '),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  Widget _conquistaGanha(Conquista conquista) {
    final antes = widget.jogo.jaContouEm(_escolhida, conquista);
    final raridade = conquista.raridade.nome;
    return LinhaDeConquista(
      conquista: conquista,
      detalhe: Text(
        antes == null ? raridade : '$raridade. Já contou ${antes.onde}',
      ),
      jaContou: antes != null,
    );
  }
}

class _Exclusivo extends StatelessWidget {
  const _Exclusivo(this.edicao);

  final Edicao edicao;

  @override
  Widget build(BuildContext context) => Cartao(
    fundo: const Xadrez(),
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
    child: Row(
      spacing: 14,
      children: [
        Icone.plataforma(edicao.plataforma, tamanho: 40),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Exclusivo ${edicao.plataforma.nome}',
                style: Textos.secao.copyWith(fontWeight: FontWeight.w800),
              ),
              Text(
                '${edicao.progresso!.ganhas} de ${edicao.progresso!.total} '
                'conquistas',
                style: Textos.pequeno.copyWith(
                  fontSize: 15,
                  color: Cores.textoSobreXadrez,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _CartaoDePlataforma extends StatelessWidget {
  const _CartaoDePlataforma({
    required this.edicao,
    required this.escolhida,
    required this.cor,
    required this.aoTocar,
  });

  final Edicao edicao;
  final bool escolhida;
  final Color cor;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final corDoTexto = escolhida ? Cores.tinta : Cores.texto;
    final progresso = edicao.progresso;
    return Semantics(
      button: true,
      selected: escolhida,
      child: Cartao(
        aoTocar: aoTocar,
        cor: escolhida ? Cores.lavanda : cor,
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 3,
          children: [
            Icone.plataforma(edicao.plataforma, tamanho: 28, cor: corDoTexto),
            // Nomes compridos encolhem em vez de quebrar em telas estreitas.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                edicao.plataforma.nome,
                style: Textos.corpo.copyWith(
                  color: corDoTexto,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                progresso == null
                    ? 'Não tenho'
                    : '${progresso.ganhas} de ${progresso.total}',
                style: Textos.pequeno.copyWith(color: corDoTexto, height: 1.2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NaoTenho extends StatelessWidget {
  const _NaoTenho(this.plataforma, this.aoIrParaDesejos);

  final Plataforma plataforma;
  final VoidCallback aoIrParaDesejos;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 16),
    child: Column(
      spacing: 14,
      children: [
        Text(
          'Você ainda não tem este jogo ${plataforma.onde}.',
          textAlign: TextAlign.center,
          style: Textos.corpo,
        ),
        Pilula(
          aoTocar: aoIrParaDesejos,
          cor: Cores.texto,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Icone(Icones.desejos, tamanho: 20, cor: Cores.tinta),
              const Text('Ir para Desejos'),
            ],
          ),
        ),
      ],
    ),
  );
}
