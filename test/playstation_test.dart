import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raccoon_games/componentes/carimbo.dart';
import 'package:raccoon_games/componentes/cartao_da_review.dart';
import 'package:raccoon_games/dados/estado.dart';
import 'package:raccoon_games/dados/modelos.dart';
import 'package:raccoon_games/dados/novidades.dart';
import 'package:raccoon_games/dados/ordens.dart';

import 'apoio.dart';
import 'servidor_falso.dart';

/// A conta do PlayStation ligada à da Steam.
void main() {
  setUpAll(carregarFontes);
  TestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;

  group('dados', () {
    late ServidorFalso servidor;
    late EstadoDoApp estado;

    setUp(() async {
      servidor = ServidorFalso()
        ..conta['xbox'] = {...ServidorFalso().xbox}
        ..conta['playstation'] = {...ServidorFalso().playstation};
      estado = EstadoDoApp(servidor.repositorio);
      await estado.atualizar();
    });

    Map conta() => servidor.conta['playstation']! as Map;

    test('junta o jogo que está em várias contas e soma os pontos', () {
      expect(estado.perfil.pontosPorPlataforma, {
        Plataforma.steam: 245,
        Plataforma.xbox: 85,
        Plataforma.playstation: 150,
      });
      expect(
        [for (final jogo in estado.jogos) (jogo.id, jogo.nome)],
        [
          ('playstation-NPWR1_00', 'Ilha'),
          ('xbox-900', 'Foguete'),
          ('10', 'Gato Quântico'),
          ('20', 'Só Paisagem'),
          ('30', 'Fila de Espera'),
        ],
      );
      expect(
        [for (final e in estado.jogo('10')!.edicoes) e.plataforma],
        [Plataforma.steam, Plataforma.xbox, Plataforma.playstation],
      );
      expect(
        [for (final e in estado.jogo('xbox-900')!.edicoes) e.id],
        ['900', 'NPWR3_00'],
      );
      expect(estado.recentes.first.conquista.nome, 'Platina');
    });

    test('jogo que já estava na lista à mão dá lugar ao da conta', () async {
      final ligada = servidor.conta.remove('playstation')!;
      await estado.atualizar();
      estado
        ..adicionarAMao('ilha', Plataforma.playstation)
        ..adicionarAMao('Só no disco', Plataforma.playstation);

      servidor.conta['playstation'] = ligada;
      await estado.atualizar();
      final ilhas = estado.jogos.where((j) => j.nome.toLowerCase() == 'ilha');
      expect(ilhas.single.edicaoPrincipal.aMao, isFalse);
      // O que a conta não tem continua lá, e dá para tirar.
      final disco = estado.jogos.firstWhere((j) => j.nome == 'Só no disco');
      expect(disco.edicaoPrincipal.aMao, isTrue);
      estado.removerAMao(disco, Plataforma.playstation);
      expect(estado.jogo(disco.id), isNull);
    });

    test('jogo sem troféu e sem horas não é um jogo nunca jogado', () {
      final ilha = conta()['jogos'][0] as Map;
      ilha
        ..['conquistas'] = <Object>[]
        ..['minutos'] = null;
      return estado.atualizar().then((_) {
        final jogo = estado.jogo('playstation-NPWR1_00')!;
        expect(jogo.horas, isNull);
        expect(SituacaoDoJogo.nuncaJogados.vale(jogo), isFalse);
      });
    });

    test(
      'detalhes trazem os troféus que faltam e a descrição do Xbox',
      () async {
        await estado.detalhar('playstation-NPWR1_00');
        final ilha = estado.jogo('playstation-NPWR1_00')!;
        expect(ilha.edicoes.single.progresso!.faltam.single.nome, 'Secreto');
        expect(ilha.ficha!.resumo, isEmpty);

        await estado.detalhar('xbox-900');
        expect(estado.jogo('xbox-900')!.ficha!.descricao, 'Do Xbox.');
      },
    );

    test(
      'a platina completa o jogo, mesmo faltando os troféus de DLC',
      () async {
        final [ilha as Map, gato as Map, _] = conta()['jogos'] as List;
        ilha['total'] = 3;
        await estado.atualizar();
        expect(estado.casosEncerrados, isEmpty);
        expect(estado.quaseCompleto!.nome, 'Gato Quântico');

        ilha['platina'] = true;
        gato['platina'] = true;
        await estado.atualizar();
        expect(
          [for (final jogo in estado.casosEncerrados) jogo.nome],
          ['Ilha', 'Gato Quântico'],
        );
        final jogo = estado.jogo('playstation-NPWR1_00')!;
        final progresso = jogo.edicoes.single.progresso!;
        expect((progresso.porcento, progresso.faltaSoExtra), (100, true));
        expect(SituacaoDoJogo.encerrados.vale(jogo), isTrue);
        expect(SituacaoDoJogo.emAndamento.vale(jogo), isFalse);
        expect(estado.quaseCompleto?.nome, isNot('Gato Quântico'));
        // Continua valendo depois de o app pedir o que falta.
        await estado.detalhar(jogo.id);
        expect(estado.casosEncerrados, contains(estado.jogo(jogo.id)));
      },
    );

    test('a conta diz o que está acontecendo', () async {
      Future<ContaLigada> com(Map<String, Object> mudancas) async {
        conta().addAll(<String, Object?>{
          'faltaLer': 0,
          'fechada': false,
          'parada': false,
          ...mudancas,
        });
        await estado.atualizar();
        return estado.conta(Plataforma.playstation)!;
      }

      final certa = await com({});
      expect(
        (certa.situacao, certa.vencida, certa.chegando),
        ('Teo_PS', false, false),
      );
      final lendo = await com({'faltaLer': 30});
      expect(lendo.situacao, contains('faltam 30'));
      expect(lendo.chegando, isTrue);
      final fechada = await com({'faltaLer': 30, 'fechada': true});
      expect((fechada.vencida, fechada.chegando), (true, false));
      final parada = await com({'parada': true});
      expect(parada.vencida, isFalse);
      expect(parada.situacao, isNot(contains('CODIGO_DA_PSN')));
      servidor.conta['perfil'] = {
        ...servidor.conta['perfil']! as Map,
        'criador': true,
      };
      expect((await com({'parada': true})).situacao, contains('CODIGO_DA_PSN'));
    });

    test('enquanto os jogos chegam, o nível sobe sem avisar', () async {
      final semPlayStation = ServidorFalso();
      final agora = DateTime(2030);
      final sem = await semPlayStation.repositorio.carregar();
      var (_, visto) = procurarNovidades(sem, null, agora: agora);

      conta()['faltaLer'] = 40;
      servidor.conta['xbox'] = null;
      for (final pontos in [9000, 18000]) {
        conta()['pontos'] = pontos;
        final chegando = await servidor.repositorio.carregar();
        final List<Aviso> avisos;
        (avisos, visto) = procurarNovidades(chegando, visto, agora: agora);
        expect(avisos, isEmpty);
        expect(visto.contas, isNot(contains(Plataforma.playstation)));
      }
      conta()
        ..['faltaLer'] = 0
        ..['pontos'] = 30000;
      final pronta = await servidor.repositorio.carregar();
      final List<Aviso> avisos;
      (avisos, visto) = procurarNovidades(pronta, visto, agora: agora);
      expect(avisos, isEmpty);
      expect(visto.contas, contains(Plataforma.playstation));

      conta()['pontos'] = 60000;
      final depois = await servidor.repositorio.carregar();
      final (novos, _) = procurarNovidades(depois, visto, agora: agora);
      expect([for (final aviso in novos) aviso.tipo], [TipoDeAviso.nivel]);
    });
  });

  for (final (nome, tela, letra) in [
    ('celular comum', const Size(390, 844), 1.0),
    ('letra grande em tela estreita', const Size(320, 640), 1.6),
  ]) {
    testWidgets('o jogo platinado aparece como completo: $nome', (
      tester,
    ) async {
      final servidor = ServidorFalso()
        ..conta['playstation'] = ServidorFalso().playstation;
      final conta = servidor.conta['playstation']! as Map;
      ((conta['jogos'] as List).first as Map)
        ..['total'] = 3
        ..['platina'] = true;
      final estado = await abrirApp(
        tester,
        repositorio: servidor.repositorio,
        tela: tela,
        letra: letra,
      );
      await abrirAba(tester, 'Jogos');
      expect(find.text('Platina'), findsOneWidget);

      await abrirAba(tester, 'Perfil');
      await tester.ensureVisible(find.text('1 caso encerrado'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 caso encerrado'));
      await tester.pumpAndSettle();
      expect(find.text('Platina, 1 de 3 conquistas'), findsOneWidget);
      await tester.tap(find.text('Ilha'));
      await tester.pumpAndSettle();
      final explica = find.textContaining('Com a platina');
      await tester.scrollUntilVisible(
        explica,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('100%'), findsOneWidget);

      // A review leva o carimbo, e só as com platina mudam na cópia da conta.
      Review review(String jogo, {required bool platina}) => Review(
        autor: 'Téo Teste',
        nivelDoAutor: 3,
        jogo: jogo,
        plataforma: Plataforma.playstation,
        ganhas: 1,
        total: 3,
        platina: platina,
        nota: 5,
        texto: 'Boa.',
        minha: true,
      );
      estado
        ..publicarReview(review('Ilha', platina: true))
        ..publicarReview(review('Foguete', platina: false));
      await tester.pumpAndSettle();
      final guardadas = servidor.guardado!['reviews'] as List;
      expect(
        {for (final r in guardadas.cast<Map>()) r['jogo']: r['platina']},
        {'Ilha': true, 'Foguete': null},
      );
      final foguete = guardadas.cast<Map>().firstWhere(
        (r) => r['jogo'] == 'Foguete',
      );
      expect(foguete.containsKey('platina'), isFalse);
      await abrirAba(tester, 'Reviews');
      await tester.scrollUntilVisible(
        find.text('Platina, 1 de 3 conquistas'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      final cartao = find.ancestor(
        of: find.text('Platina, 1 de 3 conquistas'),
        matching: find.byType(CartaoDaReview),
      );
      expect(
        find.descendant(
          of: cartao,
          matching: find.byType(CarimboCasoEncerrado),
        ),
        findsOneWidget,
      );
    });

    testWidgets('ligar e desligar pelo Perfil: $nome', (tester) async {
      String? copiado;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (chamada) async {
          if (chamada.method == 'Clipboard.setData') {
            copiado = (chamada.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      final servidor = ServidorFalso()..conta['xbox'] = ServidorFalso().xbox;
      final estado = await abrirApp(
        tester,
        repositorio: servidor.repositorio,
        tela: tela,
        letra: letra,
      );
      await abrirAba(tester, 'Perfil');

      Future<void> tocar(String texto) async {
        await tester.scrollUntilVisible(
          find.text(texto),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(texto));
        await tester.pumpAndSettle();
      }

      await tocar('Conectar');
      expect(find.text('Ligar o PlayStation'), findsOneWidget);
      await tocar('Continuar');
      expect(find.text('Escreva seu ID online.'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));

      await tester.enterText(find.byType(TextField), 'Teo_PS');
      servidor.erros['/playstation'] = (403, 'historico_fechado');
      await tocar('Continuar');
      expect(find.text('Mensagem de historico_fechado.'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));

      servidor.erros.clear();
      await tocar('Continuar');
      expect(find.text('raccoon482913'), findsOneWidget);
      await tocar('Copiar código');
      expect(copiado, 'raccoon482913');
      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tocar('Já escrevi');
      expect(find.textContaining('ainda não apareceu'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));

      servidor.codigoNoPerfil = true;
      await tocar('Já escrevi');
      expect(find.text('Ligar o PlayStation'), findsNothing);
      expect(find.text('Teo_PS'), findsOneWidget);
      expect(estado.jogo('playstation-NPWR1_00'), isNotNull);
      await tester.pumpAndSettle(const Duration(seconds: 5));

      final desligar = find.text('Desligar');
      await tester.ensureVisible(desligar.first);
      await tester.pumpAndSettle();
      await tester.tap(desligar.first);
      await tester.pumpAndSettle();
      expect(find.text('Desligar o PlayStation?'), findsOneWidget);
      await tester.tap(find.text('Desligar').last);
      await tester.pumpAndSettle();
      expect(estado.jogo('playstation-NPWR1_00'), isNull);
      expect(estado.jogo('xbox-900'), isNotNull);
    });
  }
}
