import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/lista_de_reviews.dart';
import '../dados/modelos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';
import 'amizade.dart';
import 'blocos.dart';
import 'carimbo.dart';
import 'fundos.dart';
import 'icone.dart';
import 'imagem.dart';

/// Uma review, da própria pessoa ou de outra. Tocar em quem escreveu abre o
/// perfil. Com [soLeitura], o cartão não abre nem muda nada.
class CartaoDaReview extends StatelessWidget {
  CartaoDaReview(this.review, {this.soLeitura = false})
    : super(key: ValueKey((review.idDoAutor, review.jogo)));

  final Review review;
  final bool soLeitura;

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
                    _Autor(review, corSuave: suave, abre: !soLeitura),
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
                            '${review.platina ? 'Platina, ' : ''}'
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
          if (review.minha && EstadoDoApp.of(context).foraDoAr(review.jogo))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                spacing: 8,
                children: [
                  Icone(Icones.cadeado, tamanho: 18, cor: Cores.dourado),
                  Expanded(
                    child: Text(
                      'Fora do ar depois de uma denúncia. Só você a vê.',
                      style: Textos.pequeno.copyWith(color: Cores.dourado),
                    ),
                  ),
                ],
              ),
            ),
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
              if (soLeitura)
                const SizedBox(height: alturaDeToque)
              else if (review.minha)
                _Editar(review)
              else ...[
                BotaoRedondo(
                  icone: Icones.denunciar,
                  descricao: 'Denunciar a review de ${review.autor}',
                  corDoIcone: suave,
                  tamanhoDoIcone: 18,
                  aoTocar: () => _denunciar(context, review),
                ),
                const SizedBox(width: 6),
                _Util(review),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _denunciar(BuildContext context, Review review) async {
  final motivo = await showModalBottomSheet<MotivoDaDenuncia>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Cores.cartao,
    builder: (_) => _EscolhaDoMotivo(review.autor),
  );
  if (motivo == null || !context.mounted) return;
  final estado = EstadoDoApp.ler(context);
  if (!await tentar(context, () => estado.denunciar(review, motivo))) return;
  if (!context.mounted) return;
  avisar(context, 'Denúncia enviada. Essa review não aparece mais para você.');
}

class _EscolhaDoMotivo extends StatelessWidget {
  const _EscolhaDoMotivo(this.autor);

  final String autor;

  @override
  Widget build(BuildContext context) => ListView(
    shrinkWrap: true,
    padding: EdgeInsets.only(
      top: 20,
      bottom: 12 + MediaQuery.viewPaddingOf(context).bottom,
    ),
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(margemDaTela, 0, margemDaTela, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text('Por que denunciar?', style: Textos.secao),
            Text(
              'A review some para você, e quem criou o app decide se ela sai do '
              'ar para todo mundo. $autor não fica sabendo que foi você.',
              style: Textos.corpo.copyWith(color: Cores.textoSuave),
            ),
          ],
        ),
      ),
      for (final motivo in MotivoDaDenuncia.values)
        Semantics(
          button: true,
          child: InkWell(
            onTap: () => Navigator.pop(context, motivo),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: margemDaTela,
                vertical: 13,
              ),
              child: Text(motivo.nome, style: Textos.nomeDoJogo),
            ),
          ),
        ),
    ],
  );
}

class _Autor extends StatelessWidget {
  const _Autor(this.review, {required this.corSuave, required this.abre});

  final Review review;
  final Color corSuave;

  /// Tocar leva ao perfil.
  final bool abre;

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    final destaque = review.destaque;
    // A própria aparece como os outros a veem: com o nome e o nível de agora.
    final (nome, nivel) = review.minha && estado.temConta
        ? (estado.perfil.nome, estado.nivel.numero)
        : (review.autor, review.nivelDoAutor);
    final conteudo = Row(
      spacing: 10,
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _corDe(nome),
            border: Border.all(
              width: larguraContorno,
              color: destaque ? Cores.dourado : Cores.contorno,
            ),
          ),
          child: review.minha || review.fotoDoAutor != null
              ? ClipOval(
                  child: SizedBox.expand(
                    child: FotoDoPerfil(
                      review.minha ? estado.perfil.foto : review.fotoDoAutor,
                    ),
                  ),
                )
              : ExcludeSemantics(
                  child: Text(
                    nome.characters.firstOrNull ?? '?',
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
                destaque ? 'Review do Raccoon' : nome,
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
    final id = review.idDoAutor;
    if (id == null || !abre) return conteudo;
    return Semantics(
      button: true,
      hint: 'Abrir o perfil',
      child: InkWell(
        onTap: () => context.go(Rotas.autor(context, id)),
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: alturaDeToque),
          child: conteudo,
        ),
      ),
    );
  }

  static const _cores = [
    Color(0xFF2F6F75),
    Color(0xFF8D6CD0),
    Color(0xFF5D4244),
  ];

  /// Cada nome fica sempre com a mesma cor.
  static Color _corDe(String nome) =>
      _cores[nome.runes.fold(0, (a, b) => a + b) % _cores.length];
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
      texto: 'Útil, ${milhar(estado.uteisDe(review))}',
      cor: marcada ? Cores.dourado : Cores.texto,
      ligada: marcada,
      aoTocar: () => tentar(context, () => estado.alternarUtil(review)),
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

/// O fim de uma lista de reviews: o que falta carregar ou por que não veio.
class FimDasReviews extends StatelessWidget {
  const FimDasReviews(this.lista, {super.key});

  final ListaDeReviews lista;

  @override
  Widget build(BuildContext context) {
    final erro = lista.erro;
    if (lista.buscando && (!lista.carregou || erro != null || lista.temMais)) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: CircularProgressIndicator(
            color: Cores.lavanda,
            semanticsLabel: 'Buscando reviews',
          ),
        ),
      );
    }
    if (erro == null && !lista.temMais) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (erro != null)
            Text(
              erro.mensagem,
              textAlign: TextAlign.center,
              style: Textos.corpo.copyWith(color: Cores.textoSuave),
            ),
          Pilula(
            cor: Cores.linha,
            corDoTexto: Cores.texto,
            aoTocar: erro == null ? lista.verMais : lista.tentarDeNovo,
            child: Text(erro == null ? 'Ver mais' : 'Tentar de novo'),
          ),
        ],
      ),
    );
  }
}
