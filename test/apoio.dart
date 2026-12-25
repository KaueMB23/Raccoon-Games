import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raccoon_games/app.dart';
import 'package:raccoon_games/dados/atualizacao.dart';
import 'package:raccoon_games/dados/avisos.dart';
import 'package:raccoon_games/dados/estado.dart';
import 'package:raccoon_games/dados/exemplo.dart';
import 'package:raccoon_games/dados/gaveta.dart';
import 'package:raccoon_games/dados/novidades.dart';
import 'package:raccoon_games/dados/repositorio.dart';

import 'github_falso.dart';

Future<void> carregarFontes() async {
  final fonte = FontLoader('Gabarito');
  for (final peso in [400, 500, 600, 700, 800]) {
    fonte.addFont(rootBundle.load('assets/fontes/Gabarito-$peso.ttf'));
  }
  await fonte.load();
}

/// Abre o app em uma tela do tamanho pedido, com os dados de exemplo ou com os
/// de outro [repositorio].
Future<EstadoDoApp> abrirApp(
  WidgetTester tester, {
  Repositorio? repositorio,
  Atualizador? atualizador,
  Gaveta? gaveta,
  Avisos? avisos,
  TipoDeAviso? avisoTocado,
  bool jaEntrou = true,
  Size tela = const Size(390, 844),
  double letra = 1,
  ValueChanged<bool>? aoEntrarOuSair,
}) async {
  tester.view
    ..physicalSize = tela
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = letra;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final estado = EstadoDoApp(
    repositorio ?? RepositorioExemplo(),
    gaveta: gaveta,
    avisos: avisos,
  );
  await estado.abrir();
  await tester.pumpWidget(
    RaccoonGames(
      estado: estado,
      atualizador: atualizador ?? GitHubFalso().atualizador(),
      jaEntrou: jaEntrou,
      aoEntrarOuSair: aoEntrarOuSair ?? (_) {},
      avisoTocado: avisoTocado,
    ),
  );
  await tester.pumpAndSettle();
  return estado;
}

/// Toca em uma aba da barra de baixo.
Future<void> abrirAba(WidgetTester tester, String nome) async {
  await tester.tap(find.text(nome).last);
  await tester.pumpAndSettle();
}
