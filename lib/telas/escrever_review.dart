import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/campo.dart';
import '../componentes/icone.dart';
import '../componentes/tela_com_voltar.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

const _rotulos = [
  'Toque nas patas para dar a nota',
  'Não gostei',
  'Fraco',
  'Dá para jogar',
  'Muito bom',
  'Obra-prima',
];

/// O mesmo limite do servidor, em servidor/src/guardado.ts.
const _letras = 4000;

class TelaEscreverReview extends StatefulWidget {
  const TelaEscreverReview({super.key, this.jogo});

  /// Nulo quando a pessoa ainda vai escolher o jogo.
  final Jogo? jogo;

  @override
  State<TelaEscreverReview> createState() => _TelaEscreverReviewState();
}

class _TelaEscreverReviewState extends State<TelaEscreverReview> {
  final _texto = TextEditingController();
  Jogo? _jogo;
  int _nota = 0;
  bool _spoiler = false;
  bool _destaque = false;
  Review? _publicada;
  bool _iniciada = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_iniciada) return;
    _iniciada = true;
    if (widget.jogo case final jogo?) _escolher(jogo);
  }

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  /// Se a pessoa já avaliou o jogo, abre a review dela para editar. Se não,
  /// mantém o que ela já tiver escrito nesta tela.
  void _escolher(Jogo jogo) {
    _jogo = jogo;
    final anterior = EstadoDoApp.of(context).minhaReviewDe(jogo);
    if (anterior == null) return;
    _nota = anterior.nota;
    _texto.text = anterior.texto;
    _spoiler = anterior.spoiler;
    _destaque = anterior.destaque;
  }

  Future<void> _abrirEscolha() async {
    final jogo = await showModalBottomSheet<Jogo>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Cores.cartao,
      builder: (_) => _EscolhaDoJogo(EstadoDoApp.of(context).jogos),
    );
    if (jogo != null && mounted) setState(() => _escolher(jogo));
  }

  void _publicar() {
    final jogo = _jogo;
    final texto = _texto.text.trim();
    final String? falta;
    if (jogo == null) {
      falta = 'Escolha o jogo da review.';
    } else if (_nota == 0) {
      falta = 'Dê uma nota em patas.';
    } else if (texto.isEmpty) {
      falta = 'Conte o que você achou do jogo.';
    } else {
      falta = null;
    }
    if (falta != null) {
      avisar(context, falta);
      return;
    }
    FocusScope.of(context).unfocus();
    final estado = EstadoDoApp.of(context);
    final progresso = jogo!.edicaoPrincipal.progresso;
    final comConquistas = progresso != null && !progresso.semConquistas;
    final review = Review(
      autor: estado.perfil.nome,
      nivelDoAutor: estado.nivel.numero,
      jogo: jogo.nome,
      capa: jogo.capa,
      plataforma: jogo.edicaoPrincipal.plataforma,
      horas: jogo.horas,
      ganhas: comConquistas ? progresso.ganhas : null,
      total: comConquistas ? progresso.total : null,
      platina: progresso?.platina ?? false,
      nota: _nota,
      texto: texto,
      minha: true,
      spoiler: _spoiler,
      destaque: _destaque,
    );
    estado.publicarReview(review);
    setState(() => _publicada = review);
  }

  void _apagar(Review review) {
    FocusScope.of(context).unfocus();
    final estado = EstadoDoApp.ler(context)..apagarReview(review);
    avisar(
      context,
      'Review apagada.',
      desfazer: () => estado.publicarReview(review),
    );
    voltar(context, Rotas.reviews);
  }

  @override
  Widget build(BuildContext context) {
    if (_publicada case final review?) return _Publicada(review);
    final anterior = switch (_jogo) {
      final jogo? => EstadoDoApp.of(context).minhaReviewDe(jogo),
      null => null,
    };
    return TelaComVoltar(
      voltarPara: Rotas.reviews,
      children: [
        Text('Escrever review', style: Textos.titulo),
        const SizedBox(height: 16),
        _JogoEscolhido(_jogo, aoTocar: _abrirEscolha),
        const SizedBox(height: 18),
        Text('Quantas patas ele merece?', style: Textos.secao),
        const SizedBox(height: 8),
        _NotaEmPatas(
          nota: _nota,
          aoMudar: (nota) => setState(() => _nota = nota),
        ),
        const SizedBox(height: 4),
        Semantics(
          liveRegion: true,
          child: Text(
            _rotulos[_nota],
            textAlign: TextAlign.center,
            style: Textos.corpoForte.copyWith(
              color: _nota == 0 ? Cores.textoSuave : Cores.dourado,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text('O que você achou?', style: Textos.secao),
        const SizedBox(height: 8),
        Campo(
          controlador: _texto,
          dica: 'Conte o que vale a pena e o que não vale',
          linhas: 5,
          limite: _letras,
        ),
        const SizedBox(height: 4),
        LinhaDeMarcar(
          titulo: const Text('Tem spoiler'),
          marcada: _spoiler,
          aoMudar: (v) => setState(() => _spoiler = v),
        ),
        if (EstadoDoApp.of(context).perfil.criador) ...[
          const Divisoria(),
          LinhaDeMarcar(
            titulo: const Text.rich(
              TextSpan(
                text: 'Destacar como ',
                children: [
                  TextSpan(
                    text: 'Review do Raccoon',
                    style: TextStyle(
                      color: Cores.dourado,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            marcada: _destaque,
            cor: Cores.dourado,
            aoMudar: (v) => setState(() => _destaque = v),
          ),
        ],
        const SizedBox(height: 10),
        Text(
          EstadoDoApp.of(context).temConta
              ? 'Todo mundo no app vê a review, com seu nome, sua foto, seu '
                    'nível, suas horas e suas conquistas no jogo.'
              : 'Sem a Steam ligada, a review fica só neste celular.',
          style: Textos.pequeno,
        ),
        const SizedBox(height: 12),
        Pilula.larga(aoTocar: _publicar, child: const Text('Publicar review')),
        if (anterior != null) ...[
          const SizedBox(height: 6),
          BotaoDeTexto('Apagar review', aoTocar: () => _apagar(anterior)),
        ],
      ],
    );
  }
}

class _JogoEscolhido extends StatelessWidget {
  const _JogoEscolhido(this.jogo, {required this.aoTocar});

  final Jogo? jogo;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    hint: 'Trocar de jogo',
    child: Cartao(
      aoTocar: aoTocar,
      child: Row(
        spacing: 14,
        children: [
          if (jogo case final jogo?) ...[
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
                      NomeDaPlataforma(jogo.edicaoPrincipal.plataforma),
                      if (jogo.horas case final horas?)
                        Text(tempoDeJogo(horas), style: Textos.pequeno),
                      if (jogo.edicaoPrincipal.progresso case final progresso?)
                        Text(
                          '${progresso.ganhas} de ${progresso.total}',
                          style: Textos.pequeno,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ] else ...[
            Icone(Icones.jogos, tamanho: 28, cor: Cores.textoSuave),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('Escolher o jogo', style: Textos.nomeDoJogo),
              ),
            ),
          ],
          Icone(Icones.avancar, tamanho: 22, cor: Cores.textoSuave),
        ],
      ),
    ),
  );
}

class _EscolhaDoJogo extends StatelessWidget {
  const _EscolhaDoJogo(this.jogos);

  final List<Jogo> jogos;

  @override
  Widget build(BuildContext context) => ListView(
    shrinkWrap: true,
    padding: EdgeInsets.only(
      top: 20,
      bottom: 12 + MediaQuery.viewPaddingOf(context).bottom,
    ),
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(margemDaTela, 0, margemDaTela, 8),
        child: Text('Qual jogo?', style: Textos.secao),
      ),
      for (final jogo in jogos)
        Semantics(
          button: true,
          child: InkWell(
            onTap: () => Navigator.pop(context, jogo),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: margemDaTela,
                vertical: 7,
              ),
              child: Row(
                spacing: 14,
                children: [
                  Capa(jogo.capa, nome: jogo.nome, largura: 42, altura: 56),
                  Expanded(child: Text(jogo.nome, style: Textos.nomeDoJogo)),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

class _NotaEmPatas extends StatelessWidget {
  const _NotaEmPatas({required this.nota, required this.aoMudar});

  final int nota;
  final ValueChanged<int> aoMudar;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 1; i <= 5; i++)
        Expanded(
          child: Semantics(
            button: true,
            selected: i == nota,
            label: '$i de 5 patas',
            child: InkResponse(
              onTap: () => aoMudar(i),
              radius: 34,
              child: SizedBox(
                height: 56,
                child: Center(
                  child: Icone(
                    Icones.pata,
                    tamanho: 42,
                    cor: i <= nota ? Cores.dourado : Cores.linha,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class _Publicada extends StatelessWidget {
  const _Publicada(this.review);

  final Review review;

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    final (titulo, texto) = switch (estado.publicacao) {
      Publicacao.noAr when estado.foraDoAr(review.jogo) => (
        'Review guardada',
        'Só você a vê. Sua review deste jogo saiu do ar depois de uma '
            'denúncia, e quem criou o app decide se ela volta.',
      ),
      Publicacao.noAr => (
        'Review publicada',
        review.destaque
            ? 'Ela já aparece em destaque para todo mundo na aba Reviews.'
            : 'Ela já aparece para todo mundo na aba Reviews.',
      ),
      Publicacao.aCaminho => (
        'Publicando a review',
        'Só falta o servidor confirmar.',
      ),
      Publicacao.falhou => (
        'Review guardada',
        'Não deu para publicar agora. O app tenta de novo na próxima vez que '
            'atualizar.',
      ),
      Publicacao.semConta => (
        'Review guardada',
        'Por enquanto ela está só neste celular. Entre com a Steam para todo '
            'mundo ver.',
      ),
    };
    return _pagina(context, titulo, texto);
  }

  Widget _pagina(BuildContext context, String titulo, String texto) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(margemDaTela),
      child: Column(
        children: [
          Icone(Icones.pata, tamanho: 96, cor: Cores.dourado),
          const SizedBox(height: 20),
          Text(titulo, textAlign: TextAlign.center, style: Textos.titulo),
          const SizedBox(height: 8),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: Textos.corpo.copyWith(color: Cores.textoSuave),
          ),
          const SizedBox(height: 24),
          Pilula.larga(
            aoTocar: () => context.go(Rotas.reviews),
            child: const Text('Ver reviews'),
          ),
        ],
      ),
    ),
  );
}
