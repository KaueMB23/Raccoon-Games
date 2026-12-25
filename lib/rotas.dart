import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'dados/estado.dart';
import 'dados/modelos.dart';
import 'telas/adicionar_jogo.dart';
import 'telas/boas_vindas.dart';
import 'telas/desejos.dart';
import 'telas/detalhe_do_jogo.dart';
import 'telas/escrever_review.dart';
import 'telas/inicio.dart';
import 'telas/jogos.dart';
import 'telas/meu_nivel.dart';
import 'telas/moldura_das_abas.dart';
import 'telas/perfil.dart';
import 'telas/reviews.dart';

abstract final class Rotas {
  static const boasVindas = '/boas-vindas';
  static const inicio = '/inicio';
  static const nivel = '/inicio/nivel';
  static const jogos = '/jogos';
  static const desejos = '/desejos';
  static const reviews = '/reviews';
  static const perfil = '/perfil';

  static String jogo(String id) => '/jogos/jogo/$id';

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
        builder: (_, _, abas) => MolduraDasAbas(abas: abas),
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
                      plataforma: Plataforma.semLigacao
                          .where(
                            (p) =>
                                p.name ==
                                rota.uri.queryParameters['plataforma'],
                          )
                          .firstOrNull,
                    ),
                  ),
                  GoRoute(
                    path: 'jogo/:id',
                    redirect: (context, rota) {
                      final id = rota.pathParameters['id'];
                      final existe = _estado(context).jogo(id) != null;
                      return existe ? null : Rotas.jogos;
                    },
                    builder: (_, rota) =>
                        TelaDetalheDoJogo(id: rota.pathParameters['id']!),
                  ),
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
                      jogo: _estado(context)
                          .jogo(rota.uri.queryParameters['jogo']),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Rotas.perfil,
                builder: (context, _) => TelaPerfil(
                  aoSair: () {
                    aoEntrarOuSair(false);
                    context.go(Rotas.boasVindas);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Só consulta, sem redesenhar a rota quando o estado muda.
EstadoDoApp _estado(BuildContext context) =>
    context.getInheritedWidgetOfExactType<EscopoDoEstado>()!.notifier!;
