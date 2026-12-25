import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/carimbo.dart';
import '../componentes/fundos.dart';
import '../componentes/icone.dart';
import '../componentes/imagem.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

enum _Quais {
  todas('Todas'),
  meusJogos('Meus jogos'),
  minhas('Minhas');

  const _Quais(this.nome);

  final String nome;
}

class TelaReviews extends StatefulWidget {
  const TelaReviews({super.key});

  @override
  State<TelaReviews> createState() => _TelaReviewsState();
}

class _TelaReviewsState extends State<TelaReviews> {
  _Quais _quais = _Quais.todas;

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    final meusJogos = {for (final jogo in estado.jogos) jogo.nome};
    final reviews = [
      for (final review in estado.reviews)
        if (switch (_quais) {
          _Quais.todas => true,
          _Quais.meusJogos => meusJogos.contains(review.jogo),
          _Quais.minhas => review.minha,
        })
          review,
    ];
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(margemDaTela, 16, margemDaTela, 6),
        children: [
          Row(
            children: [
              Expanded(child: Text('Reviews', style: Textos.titulo)),
              Pilula(
                cor: Cores.texto,
                aoTocar: () => context.go(Rotas.escrever()),
                child: const Text('Escrever'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final quais in _Quais.values)
                Filtro(
                  texto: quais.nome,
                  escolhido: quais == _quais,
                  aoTocar: () => setState(() => _quais = quais),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (reviews.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Text(
                'Nenhuma review por aqui ainda. Que tal escrever a primeira?',
                textAlign: TextAlign.center,
                style: Textos.corpo.copyWith(color: Cores.textoSuave),
              ),
            ),
          for (final review in reviews)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _CartaoDaReview(
                review,
                key: ValueKey((review.autor, review.jogo)),
              ),
            ),
        ],
      ),
    );
  }
}

class _CartaoDaReview extends StatelessWidget {
  const _CartaoDaReview(this.review, {super.key});

  final Review review;

  @override
  Widget build(BuildContext context) {
    final destaque = review.destaque;
    final suave = destaque ? Cores.textoSobreXadrez : Cores.textoSuave;
    return Cartao(
      raio: 18,
      cor: destaque ? Cores.xadrezEscuro : Cores.cartao,
      borda: destaque ? Cores.dourado : Cores.contorno,
      fundo: destaque ? const Xadrez() : null,
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Autor(review, corSuave: suave),
                    const SizedBox(height: 9),
                    Text(review.jogo, style: Textos.nomeDoJogo),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 10,
                      children: [
                        NomeDaPlataforma(review.plataforma, cor: suave),
                        if (review.horas case final horas?)
                          Text(
                            tempoDeJogo(horas),
                            style: Textos.pequeno.copyWith(color: suave),
                          ),
                        if ((review.ganhas, review.total) case (
                          final ganhas?,
                          final total?,
                        ))
                          Text(
                            '$ganhas de $total conquistas',
                            style: Textos.pequeno.copyWith(
                              color: review.casoEncerrado
                                  ? Cores.dourado
                                  : suave,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Stack(
                alignment: Alignment.topRight,
                children: [
                  Capa(review.capa, nome: review.jogo, largura: 60, altura: 80),
                  if (review.casoEncerrado)
                    const Padding(
                      padding: EdgeInsets.only(top: 60),
                      child: CarimboCasoEncerrado(),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          _TextoDaReview(review),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Patas(
                    review.nota,
                    vazia: destaque ? Cores.caudaVazia : Cores.linha,
                  ),
                ),
              ),
              if (review.minha) _Editar(review) else _Util(review),
            ],
          ),
        ],
      ),
    );
  }
}

class _Autor extends StatelessWidget {
  const _Autor(this.review, {required this.corSuave});

  final Review review;
  final Color corSuave;

  static const _cores = [
    Color(0xFF2F6F75),
    Color(0xFF8D6CD0),
    Color(0xFF5D4244),
  ];

  /// Cada nome fica sempre com a mesma cor.
  Color get _cor =>
      _cores[review.autor.runes.reduce((a, b) => a + b) % _cores.length];

  @override
  Widget build(BuildContext context) {
    final destaque = review.destaque;
    final nivel = review.nivelDoAutor;
    return Row(
      spacing: 10,
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _cor,
            border: Border.all(
              width: larguraContorno,
              color: destaque ? Cores.dourado : Cores.contorno,
            ),
          ),
          child: review.minha
              ? ClipOval(
                  child: SizedBox.expand(
                    child: FotoDoPerfil(EstadoDoApp.of(context).perfil.foto),
                  ),
                )
              : ExcludeSemantics(
                  child: Text(
                    review.autor.characters.first,
                    textScaler: TextScaler.noScaling,
                    style: Textos.corpo.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                destaque ? 'Review do Raccoon' : review.autor,
                style: destaque
                    ? Textos.nomeDoJogo.copyWith(
                        color: Cores.dourado,
                        fontWeight: FontWeight.w800,
                      )
                    : Textos.corpo.copyWith(
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                      ),
              ),
              Text(
                destaque ? 'Criador do app, nível $nivel' : 'Nível $nivel',
                style: Textos.pequeno.copyWith(color: corSuave),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Reviews com spoiler só abrem depois de um toque.
class _TextoDaReview extends StatefulWidget {
  const _TextoDaReview(this.review);

  final Review review;

  @override
  State<_TextoDaReview> createState() => _TextoDaReviewState();
}

class _TextoDaReviewState extends State<_TextoDaReview> {
  bool _aberta = false;

  @override
  Widget build(BuildContext context) {
    if (widget.review.spoiler && !_aberta) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Pilula(
          cor: Cores.linha,
          corDoTexto: Cores.texto,
          tamanhoDoTexto: 14,
          peso: FontWeight.w600,
          aoTocar: () => setState(() => _aberta = true),
          child: const Text('Tem spoiler. Tocar para ler'),
        ),
      );
    }
    return Text(
      widget.review.texto,
      style: Textos.corpo.copyWith(fontSize: 15),
    );
  }
}

class _Editar extends StatelessWidget {
  const _Editar(this.review);

  final Review review;

  @override
  Widget build(BuildContext context) {
    final jogo = EstadoDoApp.of(context).jogos
        .where((j) => j.nome == review.jogo)
        .firstOrNull;
    // O jogo pode ter saído da lista depois da review.
    if (jogo == null) return const SizedBox(height: alturaDeToque);
    return _AcaoDaReview(
      texto: 'Editar',
      sublinhado: true,
      aoTocar: () => context.go(Rotas.escrever(jogo.id)),
    );
  }
}

class _Util extends StatelessWidget {
  const _Util(this.review);

  final Review review;

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    final marcada = estado.achouUtil(review);
    return _AcaoDaReview(
      texto: 'Útil, ${review.uteis + (marcada ? 1 : 0)}',
      cor: marcada ? Cores.dourado : Cores.texto,
      ligada: marcada,
      aoTocar: () => estado.alternarUtil(review),
    );
  }
}

class _AcaoDaReview extends StatelessWidget {
  const _AcaoDaReview({
    required this.texto,
    required this.aoTocar,
    this.cor = Cores.texto,
    this.sublinhado = false,
    this.ligada,
  });

  final String texto;
  final VoidCallback aoTocar;
  final Color cor;
  final bool sublinhado;
  final bool? ligada;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: ligada,
    child: InkWell(
      onTap: aoTocar,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        constraints: const BoxConstraints(
          minHeight: alturaDeToque,
          minWidth: alturaDeToque,
        ),
        alignment: Alignment.centerRight,
        child: Text(
          texto,
          style: Textos.pequeno.copyWith(
            color: cor,
            fontWeight: FontWeight.w600,
            decoration: sublinhado ? TextDecoration.underline : null,
          ),
        ),
      ),
    ),
  );
}
