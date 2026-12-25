import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/cartao_da_review.dart';
import '../componentes/icone.dart';
import '../componentes/ligar_steam.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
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
    final outras = estado.reviewsDosOutros();
    final meusJogos = {for (final jogo in estado.jogos) paraBusca(jogo.nome)};
    final reviews = [
      for (final review in estado.reviews())
        if (switch (_quais) {
          _Quais.todas => true,
          _Quais.meusJogos => meusJogos.contains(paraBusca(review.jogo)),
          _Quais.minhas => review.minha,
        })
          review,
    ];
    final soMinhas = _quais == _Quais.minhas;
    final faltaLer =
        estado.temConta && !soMinhas && (!outras.carregou || outras.temMais);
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
          if (!estado.temConta && !soMinhas) ...[
            const ConviteDaSteam(
              'Leia as reviews de todo mundo e mostre as suas.',
            ),
            const SizedBox(height: 12),
          ],
          if (estado.denuncias.isNotEmpty) const _AvisoDasDenuncias(),
          if (estado.temConta) const _AvisoDasMinhas(),
          if (reviews.isEmpty && !faltaLer && (soMinhas || estado.temConta))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Text(
                soMinhas
                    ? 'Você ainda não escreveu nenhuma review.'
                    : 'Nenhuma review por aqui ainda. Que tal escrever a '
                          'primeira?',
                textAlign: TextAlign.center,
                style: Textos.corpo.copyWith(color: Cores.textoSuave),
              ),
            ),
          for (final review in reviews)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CartaoDaReview(review),
            ),
          if (estado.temConta && !soMinhas) FimDasReviews(outras),
        ],
      ),
    );
  }
}

/// Só para quem criou o app, quando há alguma review denunciada.
class _AvisoDasDenuncias extends StatelessWidget {
  const _AvisoDasDenuncias();

  @override
  Widget build(BuildContext context) {
    final paraVer = EstadoDoApp.of(context).denuncias
        .where((d) => !d.tirada)
        .length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        child: Cartao(
          raio: 18,
          aoTocar: () => context.go(Rotas.denuncias),
          child: Row(
            spacing: 12,
            children: [
              Icone(
                Icones.denunciar,
                cor: paraVer > 0 ? Cores.dourado : Cores.textoSuave,
              ),
              Expanded(
                child: Text(switch (paraVer) {
                  0 => 'Reviews que saíram do ar',
                  1 => '1 review denunciada para olhar',
                  _ => '$paraVer reviews denunciadas para olhar',
                }, style: Textos.corpoForte),
              ),
              Icone(Icones.avancar, tamanho: 22, cor: Cores.textoSuave),
            ],
          ),
        ),
      ),
    );
  }
}

/// Aparece quando alguma review da pessoa ainda não está à vista dos outros.
class _AvisoDasMinhas extends StatelessWidget {
  const _AvisoDasMinhas();

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    final soMinhas = estado.reviewsSoMinhas;
    if (soMinhas > 0) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Cartao(
          raio: 18,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Agora todo mundo vê as reviews', style: Textos.secao),
              const SizedBox(height: 6),
              Text(
                soMinhas == 1
                    ? 'A que você escreveu antes desta versão continua só com '
                          'você, até você publicar.'
                    : 'As $soMinhas que você escreveu antes desta versão '
                          'continuam só com você, até você publicar.',
                style: Textos.corpo.copyWith(color: Cores.textoSuave),
              ),
              const SizedBox(height: 6),
              Text(
                'Vão junto seu nome, sua foto, seu nível, suas horas e suas '
                'conquistas no jogo.',
                style: Textos.pequeno,
              ),
              const SizedBox(height: 14),
              Pilula.larga(
                aoTocar: estado.publicarAsSoMinhas,
                child: Text(
                  soMinhas == 1 ? 'Publicar a minha' : 'Publicar as minhas',
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (estado.publicacao != Publicacao.falhou ||
        !estado.reviews().any((r) => r.minha)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        'Suas últimas mudanças ainda não chegaram aos outros. Puxe a tela para '
        'baixo para tentar de novo.',
        style: Textos.pequeno,
      ),
    );
  }
}
