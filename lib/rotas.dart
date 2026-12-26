import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'dados/estado.dart';
import 'dados/modelos.dart';
import 'dados/novidades.dart';
import 'telas/adicionar_jogo.dart';
import 'telas/amigos.dart';
import 'telas/boas_vindas.dart';
import 'telas/casos_encerrados.dart';
import 'telas/denuncias.dart';
import 'telas/desejos.dart';
import 'telas/detalhe_do_jogo.dart';
import 'telas/escrever_review.dart';
import 'telas/inicio.dart';
import 'telas/jogos.dart';
import 'telas/ligar_playstation.dart';
import 'telas/meu_nivel.dart';
import 'telas/moldura_das_abas.dart';
import 'telas/perfil.dart';
import 'telas/pessoa.dart';
import 'telas/reviews.dart';
import 'telas/reviews_do_jogo.dart';

abstract final class Rotas {
  static const boasVindas = '/boas-vindas';
  static const inicio = '/inicio';
  static const nivel = '/inicio/nivel';
  static const jogos = '/jogos';
  static const desejos = '/desejos';
  static const reviews = '/reviews';
  static const denuncias = '/reviews/denuncias';
  static const perfil = '/perfil';
  static const casos = '/perfil/casos';
  static const amigos = '/perfil/amigos';
  static const ligarPlayStation = '/perfil/playstation';

  /// A tela dos amigos com o teclado já aberto para buscar.
  static const adicionarAmigo = '$amigos?buscar=1';

  /// Onde a pessoa vê do que fala um aviso. São telas que abrem antes de os dados
  /// chegarem, porque o toque pode ter acabado de abrir o app.
  static String doAviso(TipoDeAviso tipo) => switch (tipo) {
    TipoDeAviso.conquista => inicio,
    TipoDeAviso.nivel => nivel,
    TipoDeAviso.promocao => desejos,
  };

  static String pessoa(String id) => '$amigos/$id';

  static String jogo(String id) => '/jogos/jogo/$id';

  /// A página do jogo aberta pelos casos encerrados, para o voltar levar à
  /// lista deles.
  static String caso(String id) => '$casos/jogo/$id';

  /// As reviews do jogo aberto em [pagina]. Ficam por cima dela, para o voltar
  /// retornar ao jogo.
  static String reviewsDoJogo(BuildContext pagina) =>
      '${GoRouterState.of(pagina).matchedLocation}/reviews';

  /// O perfil de quem escreveu uma das reviews de [pagina], por cima dela.
  static String autor(BuildContext pagina, String id) =>
      '${GoRouterState.of(pagina).matchedLocation}/pessoa/$id';

  /// Sem [plataforma], a pessoa escolhe na própria tela.
  static String adicionar([Plataforma? plataforma]) => Uri(
    path: '/jogos/adicionar',
    queryParameters: plataforma == null
        ? null
        : {'plataforma': plataforma.name},
  ).toString();

  /// Sem [jogo], a pessoa escolhe na própria tela.
  static String escrever([String? jogo]) => Uri(
    path: '/reviews/escrever',
    queryParameters: jogo == null ? null : {'jogo': jogo},
  ).toString();
}

GoRouter criarRotas({
  required String inicial,
  required ValueChanged<bool> aoEntrarOuSair,
}) {
  final raiz = GlobalKey<NavigatorState>();
  void voltarAoComeco(BuildContext context) {
    aoEntrarOuSair(false);
    context.go(Rotas.boasVindas);
  }

  void sair(BuildContext context) {
    unawaited(EstadoDoApp.ler(context).sair());
    voltarAoComeco(context);
  }

  Future<void> apagarConta(BuildContext context) async {
    await EstadoDoApp.ler(context).apagarConta();
    if (context.mounted) voltarAoComeco(context);
  }

  return GoRouter(
    navigatorKey: raiz,
    initialLocation: inicial,
    routes: [
      GoRoute(
        path: Rotas.boasVindas,
        builder: (context, _) => TelaBoasVindas(
          aoContinuar: () {
            aoEntrarOuSair(true);
            context.go(Rotas.inicio);
          },
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, _, abas) =>
            MolduraDasAbas(abas: abas, aoSair: () => sair(context)),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Rotas.inicio,
                builder: (_, _) => const TelaInicio(),
                routes: [
                  GoRoute(
                    path: 'nivel',
                    builder: (_, _) => const TelaMeuNivel(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Rotas.jogos,
                builder: (_, _) => const TelaJogos(),
                routes: [
                  GoRoute(
                    path: 'adicionar',
                    builder: (_, rota) => TelaAdicionarJogo(
                      plataforma: Plataforma.aMao
                          .where(
                            (p) =>
                                p.name ==
                                rota.uri.queryParameters['plataforma'],
                          )
                          .firstOrNull,
                    ),
                  ),
                  _rotaDoJogo(seNaoExistir: Rotas.jogos),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Rotas.desejos,
                builder: (_, _) => const TelaDesejos(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Rotas.reviews,
                builder: (_, _) => const TelaReviews(),
                routes: [
                  GoRoute(
                    path: 'escrever',
                    builder: (context, rota) => TelaEscreverReview(
                      jogo: EstadoDoApp.ler(context)
                          .jogo(rota.uri.queryParameters['jogo']),
                    ),
                  ),
                  GoRoute(
                    path: 'denuncias',
                    builder: (_, _) => const TelaDenuncias(),
                  ),
                  _rotaDoAutor(),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Rotas.perfil,
                builder: (context, _) => TelaPerfil(
                  aoSair: () => sair(context),
                  aoApagarConta: () => apagarConta(context),
                ),
                routes: [
                  GoRoute(
                    path: 'casos',
                    builder: (_, _) => const TelaCasosEncerrados(),
                    routes: [_rotaDoJogo(seNaoExistir: Rotas.casos)],
                  ),
                  GoRoute(
                    path: 'playstation',
                    builder: (_, _) => const TelaLigarPlayStation(),
                  ),
                  GoRoute(
                    path: 'amigos',
                    builder: (_, rota) => TelaAmigos(
                      buscarJa: rota.uri.queryParameters.containsKey('buscar'),
                    ),
                    routes: [
                      GoRoute(
                        path: ':id',
                        builder: (_, rota) =>
                            TelaPessoa(id: rota.pathParameters['id']!),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

GoRoute _rotaDoJogo({required String seNaoExistir}) => GoRoute(
  path: 'jogo/:id',
  redirect: (context, rota) {
    final id = rota.pathParameters['id'];
    return EstadoDoApp.ler(context).jogo(id) == null ? seNaoExistir : null;
  },
  builder: (_, rota) => TelaDetalheDoJogo(id: rota.pathParameters['id']!),
  routes: [
    GoRoute(
      path: 'reviews',
      builder: (_, rota) => TelaReviewsDoJogo(id: rota.pathParameters['id']!),
      routes: [_rotaDoAutor()],
    ),
  ],
);

GoRoute _rotaDoAutor() => GoRoute(
  path: 'pessoa/:pessoa',
  builder: (_, rota) => TelaPessoa(id: rota.pathParameters['pessoa']!),
);
