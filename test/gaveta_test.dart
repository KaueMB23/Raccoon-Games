import 'package:flutter_test/flutter_test.dart';
import 'package:raccoon_games/dados/estado.dart';
import 'package:raccoon_games/dados/gaveta.dart';
import 'package:raccoon_games/dados/modelos.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'apoio.dart';
import 'servidor_falso.dart';

const _review = Review(
  autor: 'Téo Teste',
  nivelDoAutor: 4,
  jogo: 'Gato Quântico',
  capa: 'https://capas.test/10.jpg',
  plataforma: Plataforma.steam,
  horas: 2,
  ganhas: 4,
  total: 5,
  nota: 5,
  texto: 'Miau "duplo".\nCom acento.',
  minha: true,
  spoiler: true,
);

void main() {
  setUpAll(carregarFontes);
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  late ServidorFalso servidor;
  setUp(() => servidor = ServidorFalso());

  /// Como abrir o app de novo: outro estado, com o mesmo celular por trás.
  Future<EstadoDoApp> abrir({bool contaLigada = true}) async {
    if (!contaLigada) servidor = ServidorFalso(contaLigada: false);
    final estado = EstadoDoApp(
      servidor.repositorio,
      gaveta: Gaveta(SharedPreferencesAsync()),
    );
    await estado.abrir();
    if (contaLigada) await estado.atualizar();
    return estado;
  }

  /// Outro celular, ou o mesmo depois de desinstalar o app.
  void trocarDeCelular() => SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();

  test('jogos à mão e reviews voltam ao abrir o app de novo', () async {
    final antes = await abrir()
      ..adicionarAMao('Primeiro', Plataforma.epic)
      ..adicionarAMao('Segundo', Plataforma.playstation)
      ..adicionarAMao('Segundo', Plataforma.epic)
      ..adicionarAMao('gato quântico', Plataforma.playstation)
      ..publicarReview(_review);

    final depois = await abrir();
    expect(
      depois.jogos.map((j) => (j.id, j.nome)),
      antes.jogos.map((j) => (j.id, j.nome)),
    );
    expect(depois.jogo(antes.jogos.first.id)!.edicoes, hasLength(2));
    // Junta com o jogo da conta, sem perder as conquistas dele.
    final gato = depois.jogo('10')!;
    expect(gato.estaEm(Plataforma.playstation), isTrue);
    expect(gato.edicaoPrincipal.progresso!.ganhas, 4);

    final review = depois.reviews().single;
    expect(review.minha, isTrue);
    expect(
      (review.texto, review.nota, review.spoiler, review.destaque),
      (_review.texto, 5, true, false),
    );
    expect(
      (review.autor, review.nivelDoAutor, review.jogo, review.capa),
      ('Téo Teste', 4, 'Gato Quântico', _review.capa),
    );
    expect((review.horas, review.ganhas, review.total), (2, 4, 5));
    expect(depois.quantosAMao(Plataforma.epic), 2);
  });

  test('o que foi tirado ou apagado não volta', () async {
    final antes = await abrir()
      ..adicionarAMao('Fica', Plataforma.epic)
      ..adicionarAMao('Sai', Plataforma.epic)
      ..publicarReview(_review);
    antes
      ..removerAMao(antes.jogos.first, Plataforma.epic)
      ..apagarReview(antes.reviews().single);

    final depois = await abrir();
    expect(depois.jogos.first.nome, 'Fica');
    expect(depois.jogos, hasLength(4));
    expect(depois.reviews(), isEmpty);
  });

  test('o que a pessoa fez volta em outro celular', () async {
    (await abrir())
      ..adicionarAMao('Da Epic', Plataforma.epic)
      ..publicarReview(_review);
    await pumpEventQueue();

    trocarDeCelular();
    final novo = await abrir();
    expect(novo.jogos.first.nome, 'Da Epic');
    expect(novo.reviews().single.texto, _review.texto);
    expect(novo.copiaEmDia, isTrue);

    // O que se apaga em um celular some do outro.
    novo
      ..removerAMao(novo.jogos.first, Plataforma.epic)
      ..apagarReview(novo.reviews().single);
    await pumpEventQueue();
    trocarDeCelular();
    final outro = await abrir();
    expect(outro.jogos, hasLength(3));
    expect(outro.reviews(), isEmpty);
  });

  test('sem internet, a mudança fica no celular e vai depois', () async {
    final estado = await abrir();
    servidor.erros['/guardado'] = (502, 'steam_fora_do_ar');
    estado.adicionarAMao('Da Epic', Plataforma.epic);
    await pumpEventQueue();
    expect(estado.copiaEmDia, isFalse);
    expect(servidor.guardado, isNull);

    servidor.erros.clear();
    final depois = await abrir();
    expect(depois.jogos.first.nome, 'Da Epic');
    expect(depois.copiaEmDia, isTrue);
    expect((servidor.guardado!['jogos'] as List).single['nome'], 'Da Epic');
  });

  test(
    'o que foi feito antes de haver conta se junta ao que há nela',
    () async {
      (await abrir()).adicionarAMao('Da conta', Plataforma.epic);
      await pumpEventQueue();
      final daConta = servidor.guardado;

      // Como a versão 0.4.1 deixava: sem dizer se havia cópia.
      trocarDeCelular();
      await SharedPreferencesAsync().setString(
        'feito_no_app',
        '{"jogos":[{"id":"a-mao-1","nome":"Daqui","plataformas":["epic"]}],'
            '"reviews":[]}',
      );
      servidor.guardado = daConta;
      final estado = await abrir();
      expect(estado.jogos.take(2).map((j) => j.nome), ['Daqui', 'Da conta']);
      expect(servidor.guardado!['jogos'], hasLength(2));
    },
  );

  test('sair da conta tira do celular o que está guardado nela', () async {
    final estado = await abrir()
      ..adicionarAMao('Da Epic', Plataforma.epic)
      ..publicarReview(_review);
    await pumpEventQueue();
    final daConta = servidor.guardado;
    await estado.sair();
    expect(estado.jogos, isEmpty);
    expect(estado.reviews(), isEmpty);
    expect((await abrir(contaLigada: false)).jogos, isEmpty);

    servidor = ServidorFalso()..guardado = daConta;
    final deVolta = await abrir();
    expect(deVolta.jogos.first.nome, 'Da Epic');
    expect(deVolta.reviews(), hasLength(1));
  });

  test('sair sem ter conseguido guardar na conta não perde nada', () async {
    servidor.erros['/guardado'] = (502, 'steam_fora_do_ar');
    final estado = await abrir()
      ..adicionarAMao('Da Epic', Plataforma.epic);
    await pumpEventQueue();
    await estado.sair();
    expect(estado.jogos.single.nome, 'Da Epic');

    servidor = ServidorFalso();
    expect((await abrir()).jogos.first.nome, 'Da Epic');
    expect((servidor.guardado!['jogos'] as List).single['nome'], 'Da Epic');
  });

  test('se a loja mudar o nome do jogo, ele não aparece duas vezes', () async {
    (await abrir()).adicionarAMao('Gato Quântico', Plataforma.playstation);
    await pumpEventQueue();

    ((servidor.conta['jogos'] as List).first as Map)['nome'] = 'Gato 2';
    final estado = await abrir();
    expect(estado.jogos, hasLength(3));
    expect(estado.jogo('10')!.nome, 'Gato 2');
    expect(estado.jogo('10')!.estaEm(Plataforma.playstation), isTrue);
  });

  test('gaveta estragada não impede o app de abrir', () async {
    for (final texto in ['isto não é json', '{}', '{"jogos":[1]}']) {
      await SharedPreferencesAsync().setString('feito_no_app', texto);
      final estado = await abrir();
      expect(estado.jogos, hasLength(3), reason: texto);
    }
  });

  testWidgets('apagar a própria review, com volta atrás', (tester) async {
    servidor.reviews.clear();
    final estado = await abrirApp(
      tester,
      repositorio: servidor.repositorio,
      gaveta: Gaveta(SharedPreferencesAsync()),
    );
    estado.publicarReview(_review);
    await abrirAba(tester, 'Reviews');

    Future<void> apagar() async {
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Apagar review'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apagar review'));
      await tester.pumpAndSettle();
      expect(find.text('Gato Quântico'), findsNothing);
    }

    await apagar();
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(find.text('Gato Quântico'), findsOneWidget);

    await apagar();
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(find.text('Desfazer'), findsNothing);
    expect(estado.reviews(), isEmpty);
  });
}
