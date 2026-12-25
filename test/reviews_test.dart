import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raccoon_games/dados/estado.dart';
import 'package:raccoon_games/dados/gaveta.dart';
import 'package:raccoon_games/dados/modelos.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'apoio.dart';
import 'servidor_falso.dart';

const _minha = Review(
  autor: 'Téo Teste',
  nivelDoAutor: 1,
  jogo: 'Gato Quântico',
  plataforma: Plataforma.steam,
  nota: 5,
  texto: 'A minha.',
  minha: true,
);

/// Como as versões até a 0.4.4 guardavam: sem a data.
const _antiga =
    '{"jogos":[],"copia":"pendente","reviews":[{"autor":"Téo Teste",'
    '"nivelDoAutor":1,"jogo":"Gato Quântico","capa":null,'
    '"plataforma":"steam","horas":2,"ganhas":4,"total":5,"nota":5,'
    '"texto":"A antiga.","spoiler":false,"destaque":false}]}';

void main() {
  setUpAll(carregarFontes);
  WidgetController.hitTestWarningShouldBeFatal = true;

  late ServidorFalso servidor;
  setUp(() {
    servidor = ServidorFalso();
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<void> tocar(WidgetTester tester, Finder onde) async {
    await tester.ensureVisible(onde);
    await tester.pumpAndSettle();
    await tester.tap(onde);
    await tester.pumpAndSettle();
  }

  Future<EstadoDoApp> abrirReviews(WidgetTester tester) async {
    final estado = await abrirApp(tester, repositorio: servidor.repositorio);
    await abrirAba(tester, 'Reviews');
    return estado;
  }

  testWidgets('as reviews dos outros aparecem, e tocar abre o perfil', (
    tester,
  ) async {
    await abrirReviews(tester);
    expect(find.text('Review de Bia.'), findsOneWidget);
    expect(find.text('Review de Nina.'), findsOneWidget);
    expect(find.text('5 de 5 conquistas'), findsOneWidget);
    // 100 pontos: 36 levam ao nível 2, e faltam 8 para os 72 do 3.
    expect(find.text('Nível 2'), findsNWidgets(2));

    await tester.tap(find.text('Meus jogos'));
    await tester.pumpAndSettle();
    expect(find.text('Review de Nina.'), findsNothing);

    await tester.tap(find.text('Bia'));
    await tester.pumpAndSettle();
    expect(find.text('Bloquear'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Voltar'));
    await tester.pumpAndSettle();
    expect(find.text('Review de Bia.'), findsOneWidget);
  });

  testWidgets('bloquear quem escreveu tira a review da lista', (tester) async {
    await abrirReviews(tester);
    await tocar(tester, find.text('Nina'));
    await tocar(tester, find.text('Bloquear'));
    await tocar(tester, find.text('Bloquear').last);
    expect(servidor.bloqueados, {'nina'});
    expect(find.text('Review de Bia.'), findsOneWidget);
    expect(find.text('Review de Nina.'), findsNothing);
  });

  testWidgets('útil vai para o servidor e volta atrás se não der', (
    tester,
  ) async {
    await abrirReviews(tester);
    await tester.tap(find.text('Útil, 2').first);
    await tester.pumpAndSettle();
    expect(find.text('Útil, 3'), findsOneWidget);
    expect(servidor.reviews.first['uteis'], 3);
    // Ler de novo não conta duas vezes.
    await tester.fling(find.text('Todas'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Útil, 3'), findsOneWidget);

    servidor.semInternet = true;
    await tester.tap(find.text('Útil, 3'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Confira a internet'), findsOneWidget);
    expect(find.text('Útil, 3'), findsOneWidget);
  });

  testWidgets('denunciar esconde a review e manda o motivo', (tester) async {
    await abrirReviews(tester);
    final bandeira = find.bySemanticsLabel('Denunciar a review de Bia');
    await tester.tap(bandeira);
    await tester.pumpAndSettle();
    expect(find.textContaining('Bia não fica sabendo'), findsOneWidget);

    servidor.semInternet = true;
    await tester.tap(find.text('Spoiler sem aviso'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Confira a internet'), findsOneWidget);
    expect(find.text('Review de Bia.'), findsOneWidget);

    servidor.semInternet = false;
    await tester.tap(bandeira);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spoiler sem aviso'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Denúncia enviada'), findsOneWidget);
    expect(servidor.denunciadas, {'r-bia': 'spoiler'});
    expect(find.text('Review de Bia.'), findsNothing);
    expect(find.text('Review de Nina.'), findsOneWidget);
    // Só quem criou o app tem o que olhar.
    expect(servidor.pedidos, isNot(contains('/denuncias')));
  });

  testWidgets('quem criou o app tira do ar, põe de volta ou mantém', (
    tester,
  ) async {
    servidor.criador = true;
    final [bia, nina] = servidor.reviews;
    servidor.denuncias.addAll([
      {
        'review': bia,
        'motivos': {'ofensa': 2, 'outro': 1},
        'tirada': false,
      },
      {
        'review': nina,
        'motivos': {'propaganda': 1},
        'tirada': false,
      },
    ]);
    await abrirReviews(tester);
    await tester.tap(find.text('2 reviews denunciadas para olhar'));
    await tester.pumpAndSettle();
    expect(find.text('Ofensa ou ataque (2), Outro motivo'), findsOneWidget);

    await tester.tap(find.text('Tirar do ar').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('saiu do ar'), findsOneWidget);
    expect(find.text('Fora do ar'), findsOneWidget);
    await tocar(tester, find.text('Manter'));
    expect(servidor.julgadas, {'r-bia': true, 'r-nina': false});
    expect(find.text('Nenhuma review para olhar agora.'), findsOneWidget);
    expect(find.text('Review de Nina.'), findsNothing);

    await tocar(tester, find.text('Pôr de volta'));
    expect(servidor.julgadas['r-bia'], isFalse);
    expect(find.text('Fora do ar'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Voltar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('denunciada'), findsNothing);
    expect(find.text('Review de Bia.'), findsOneWidget);
  });

  testWidgets('quem escreveu sabe que a review saiu do ar', (tester) async {
    servidor.foraDoAr.add('gato quântico');
    final estado = await abrirReviews(tester);
    expect(find.textContaining('Fora do ar'), findsNothing);
    estado.publicarReview(_minha);
    await tester.pumpAndSettle();
    expect(find.textContaining('Só você a vê'), findsOneWidget);
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    await tocar(tester, find.text('Publicar review'));
    expect(find.text('Review guardada'), findsOneWidget);
    expect(find.textContaining('decide se ela volta'), findsOneWidget);
  });

  testWidgets('listas compridas vêm aos poucos', (tester) async {
    for (final n in [1, 2, 3]) {
      servidor.reviews.add({
        ...servidor.reviews.last,
        'id': 'r-$n',
        'jogo': 'Outro $n',
        'autor': {...servidor.reviews.last['autor']! as Map, 'id': 'p-$n'},
      });
    }
    await abrirReviews(tester);
    await tocar(tester, find.text('Ver mais'));
    await tester.scrollUntilVisible(
      find.text('Outro 3'),
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    expect(find.text('Ver mais'), findsNothing);
  });

  testWidgets('sem resposta, explica e deixa tentar de novo', (tester) async {
    servidor.erros['/reviews'] = (502, 'steam_fora_do_ar');
    await abrirReviews(tester);
    expect(find.text('Mensagem de steam_fora_do_ar.'), findsOneWidget);
    expect(find.textContaining('Que tal escrever'), findsNothing);
    servidor.erros.clear();
    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();
    expect(find.text('Review de Bia.'), findsOneWidget);
  });

  testWidgets('a página do jogo mostra a média e leva às reviews dele', (
    tester,
  ) async {
    final estado = await abrirApp(tester, repositorio: servidor.repositorio);
    await abrirAba(tester, 'Jogos');
    await tester.tap(find.text('Gato Quântico'));
    await tester.pumpAndSettle();
    await tocar(tester, find.text('Abrir página do jogo'));
    expect(find.text('4,0'), findsOneWidget);
    await tocar(tester, find.text('Ler 1 review'));
    expect(find.text('Review de Bia.'), findsOneWidget);
    expect(find.text('Review de Nina.'), findsNothing);

    // A da própria pessoa entra na média assim que é publicada.
    estado.publicarReview(_minha);
    await tester.pumpAndSettle();
    expect(find.text('4,5'), findsOneWidget);
    expect(find.text('2 reviews'), findsOneWidget);
    expect(find.text('A minha.'), findsOneWidget);
    expect(find.text('Escrever a minha'), findsNothing);

    await tocar(tester, find.text('Bia'));
    expect(find.text('Bloquear'), findsOneWidget);
    for (final volta in ['Review de Bia.', 'Ler 2 reviews']) {
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text(volta), findsOneWidget);
    }
  });

  testWidgets('jogo sem review convida a escrever a primeira', (tester) async {
    await abrirApp(tester, repositorio: servidor.repositorio);
    await abrirAba(tester, 'Jogos');
    await tester.tap(find.text('Só Paisagem'));
    await tester.pumpAndSettle();
    await tocar(tester, find.text('Abrir página do jogo'));
    await tocar(tester, find.text('Escrever a primeira review'));
    expect(find.textContaining('Todo mundo no app vê'), findsOneWidget);
  });

  testWidgets('sem conta, a review fica no celular e o app explica', (
    tester,
  ) async {
    servidor = ServidorFalso(contaLigada: false);
    final estado = await abrirReviews(tester);
    expect(find.textContaining('Leia as reviews de todo mundo'), findsOne);
    estado.adicionarAMao('Gato Quântico', Plataforma.epic);
    await tester.tap(find.text('Escrever'));
    await tester.pumpAndSettle();
    expect(find.textContaining('fica só neste celular'), findsOneWidget);
    await tester.tap(find.text('Escolher o jogo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gato Quântico').last);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('5 de 5 patas'));
    await tester.enterText(find.byType(TextField), 'Miau.');
    await tocar(tester, find.text('Publicar review'));
    expect(find.text('Review guardada'), findsOneWidget);
    expect(servidor.pedidos, isEmpty);
  });

  testWidgets('se a review não puder sair agora, o app avisa e tenta depois', (
    tester,
  ) async {
    servidor.podePublicar = false;
    final estado = await abrirReviews(tester);
    estado.publicarReview(_minha);
    await tester.pumpAndSettle();
    expect(estado.copiaEmDia, isTrue);
    expect(estado.publicacao, Publicacao.falhou);
    expect(find.textContaining('ainda não chegaram'), findsOneWidget);

    servidor.podePublicar = true;
    await tester.fling(find.text('Todas'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(estado.publicacao, Publicacao.noAr);
    expect(find.textContaining('ainda não chegaram'), findsNothing);
  });

  testWidgets('as reviews de antes só saem se a pessoa quiser', (tester) async {
    await SharedPreferencesAsync().setString('feito_no_app', _antiga);
    final estado = await abrirApp(
      tester,
      repositorio: servidor.repositorio,
      gaveta: Gaveta(SharedPreferencesAsync()),
    );
    Map enviada() => (servidor.guardado!['reviews'] as List).single as Map;
    expect(enviada()['escrita'], isNull);

    await abrirAba(tester, 'Reviews');
    expect(find.text('A antiga.'), findsOneWidget);
    await tester.tap(find.text('Publicar a minha'));
    await tester.pumpAndSettle();
    expect(find.text('Agora todo mundo vê as reviews'), findsNothing);
    expect(enviada()['escrita'], isA<int>());
    expect(estado.reviewsSoMinhas, 0);
  });

  test('editar não muda a data, e as mais novas vêm primeiro', () async {
    final estado = EstadoDoApp(servidor.repositorio);
    await estado.atualizar();
    estado
      ..publicarReview(_minha.comEscrita(DateTime(2026, 11)))
      ..publicarReview(_minha);
    expect(
      estado.minhaReviewDe(estado.jogo('10')!)!.escrita,
      DateTime(2026, 11),
    );
    estado.reviews();
    await pumpEventQueue();
    // As dos outros são de dezembro.
    expect(estado.reviews().map((r) => r.minha), [false, false, true]);
  });

  test('só quem o servidor diz que criou o app pode destacar', () async {
    expect((await servidor.repositorio.carregar()).perfil.criador, isFalse);
    servidor.criador = true;
    expect((await servidor.repositorio.carregar()).perfil.criador, isTrue);
  });

  for (final (nome, tela, letra) in [
    ('celular estreito', const Size(320, 640), 1.0),
    ('letra grande do sistema', const Size(360, 740), 1.6),
  ]) {
    testWidgets('as telas de reviews cabem: $nome', (tester) async {
      await SharedPreferencesAsync().setString('feito_no_app', _antiga);
      servidor
        ..criador = true
        ..foraDoAr.add('Gato Quântico')
        ..denuncias.add({
          'review': servidor.reviews.last,
          'motivos': {
            for (final motivo in MotivoDaDenuncia.values) motivo.name: 12,
          },
          'tirada': false,
        });
      await abrirApp(
        tester,
        repositorio: servidor.repositorio,
        gaveta: Gaveta(SharedPreferencesAsync()),
        tela: tela,
        letra: letra,
      );
      await abrirAba(tester, 'Reviews');
      await tocar(tester, find.text('1 review denunciada para olhar'));
      expect(find.text('Tirar do ar'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      await abrirAba(tester, 'Jogos');
      await tester.tap(find.text('Gato Quântico'));
      await tester.pumpAndSettle();
      await tocar(tester, find.text('Abrir página do jogo'));
      await tocar(tester, find.textContaining('Ler '));
      expect(find.text('Review de Bia.'), findsOneWidget);
      await tocar(tester, find.bySemanticsLabel('Denunciar a review de Bia'));
      await tocar(tester, find.text('Outro motivo'));
      expect(find.text('Review de Bia.'), findsNothing);
    });
  }
}
