import 'package:material_ui/material_ui.dart';

import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../dados/nivel.dart';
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
    this.aoRemover,
  });

  final Jogo jogo;
  final VoidCallback aoIrParaDesejos;
  final Color corDosCartoes;
  final bool mostrarFaltam;

  /// Tira da lista um jogo adicionado à mão. Sem isto, o botão não aparece.
  final ValueChanged<Plataforma>? aoRemover;

  @override
  State<PainelDePlataformas> createState() => _PainelDePlataformasState();
}

class _PainelDePlataformasState extends State<PainelDePlataformas> {
  late Plataforma _escolhida = widget.jogo.edicaoPrincipal.plataforma;

  @override
  Widget build(BuildContext context) {
    final jogo = widget.jogo;
    final edicao = jogo.edicoes.firstWhere(
      (e) => e.plataforma == _escolhida,
      orElse: () => jogo.edicaoPrincipal,
    );
    final progresso = edicao.progresso;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (jogo.edicoes.length == 1)
          _UmaPlataforma(edicao, exclusivo: jogo.exclusivo)
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                for (final opcao in jogo.edicoes)
                  Expanded(
                    child: _CartaoDePlataforma(
                      edicao: opcao,
                      escolhida: opcao == edicao,
                      cor: widget.corDosCartoes,
                      aoTocar: () =>
                          setState(() => _escolhida = opcao.plataforma),
                    ),
                  ),
              ],
            ),
          ),
        if (edicao.aMao)
          _AMao(edicao.plataforma, aoRemover: widget.aoRemover)
        else if (progresso == null)
          _NaoTenho(edicao.plataforma, widget.aoIrParaDesejos)
        else if (!progresso.semConquistas) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Suas conquistas ${edicao.plataforma.onde}',
                  style: Textos.nomeDoJogo,
                ),
              ),
              Text('${progresso.porcento}%', style: Textos.pequeno),
            ],
          ),
          const SizedBox(height: 8),
          Barra(progresso.fracao, altura: 8),
          if (progresso.faltaSoExtra) ...[
            const SizedBox(height: 8),
            Text(
              'Com a platina, o jogo já está completo. O que falta é de DLC ou '
              'de outro conteúdo extra.',
              style: Textos.pequeno,
            ),
          ],
          if (progresso.pontos >= Nivel.limitePorJogo) ...[
            const SizedBox(height: 8),
            Text(
              'Este jogo já deu o máximo de ${milhar(Nivel.limitePorJogo)} '
              'pontos. O resto é só pela glória.',
              style: Textos.pequeno,
            ),
          ],
          ListaComMais(
            key: ValueKey(edicao.plataforma),
            quantos: progresso.conquistas.length,
            linha: (i) => _conquistaGanha(edicao, progresso.conquistas[i]),
          ),
          if (widget.mostrarFaltam && progresso.faltam.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Ainda faltam', style: Textos.nomeDoJogo),
            ListaComMais(
              key: ValueKey(('faltam', edicao.plataforma)),
              quantos: progresso.faltam.length,
              linha: (i) => _conquistaQueFalta(progresso.faltam[i]),
            ),
          ],
        ],
      ],
    );
  }

  Widget _conquistaQueFalta(Conquista conquista) => LinhaDeConquista(
    conquista: conquista,
    detalhe: Text([?conquista.comoGanhar, conquista.raridade.nome].join('. ')),
  );

  Widget _conquistaGanha(Edicao edicao, Conquista conquista) {
    final antes = widget.jogo.jaContouEm(edicao, conquista);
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

/// Faixa no lugar dos cartões quando só se conhece uma plataforma do jogo.
class _UmaPlataforma extends StatelessWidget {
  const _UmaPlataforma(this.edicao, {required this.exclusivo});

  final Edicao edicao;
  final bool exclusivo;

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
                exclusivo
                    ? 'Exclusivo ${edicao.plataforma.nome}'
                    : edicao.plataforma.nome,
                style: Textos.secao.copyWith(fontWeight: FontWeight.w800),
              ),
              Text(
                switch (edicao.progresso) {
                  final p? when p.semConquistas => 'Sem conquistas',
                  final p? => '${p.ganhas} de ${p.total} conquistas',
                  null => 'Adicionado à mão',
                },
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
                switch (edicao) {
                  Edicao(progresso: Progresso(semConquistas: true)) => 'Tenho',
                  Edicao(:final progresso?) =>
                    '${progresso.ganhas} de ${progresso.total}',
                  Edicao(aMao: true) => 'À mão',
                  // O Xbox só informa o que a pessoa já jogou.
                  Edicao(plataforma: Plataforma.xbox) => 'Não joguei',
                  _ => 'Não tenho',
                },
                style: Textos.pequeno.copyWith(color: corDoTexto, height: 1.2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AMao extends StatelessWidget {
  const _AMao(this.plataforma, {this.aoRemover});

  final Plataforma plataforma;
  final ValueChanged<Plataforma>? aoRemover;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 4),
    child: Column(
      spacing: 14,
      children: [
        Text(
          'Você adicionou este jogo à mão ${plataforma.onde}. Ele não mostra '
          'conquistas nem dá pontos de nível.',
          textAlign: TextAlign.center,
          style: Textos.corpo.copyWith(color: Cores.textoSuave),
        ),
        if (aoRemover case final remover?)
          Pilula(
            cor: Cores.linha,
            corDoTexto: Cores.texto,
            aoTocar: () => remover(plataforma),
            child: const Text('Tirar da lista'),
          ),
      ],
    ),
  );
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
          plataforma == Plataforma.xbox
              ? 'Você ainda não jogou este jogo no Xbox.'
              : 'Você ainda não tem este jogo ${plataforma.onde}.',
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
