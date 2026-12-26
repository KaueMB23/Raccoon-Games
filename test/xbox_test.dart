import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raccoon_games/dados/estado.dart';
import 'package:raccoon_games/dados/modelos.dart';
import 'package:raccoon_games/dados/ordens.dart';
import 'package:raccoon_games/dados/repositorio.dart';

import 'apoio.dart';
import 'servidor_falso.dart';

/// A conta do Xbox ligada à da Steam.
void main() {
  setUpAll(carregarFontes);
  TestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;

  group('dados', () {
    late ServidorFalso servidor;
    late EstadoDoApp estado;

    setUp(() async {
      servidor = ServidorFalso()..conta['xbox'] = {...ServidorFalso().xbox};
      estado = EstadoDoApp(servidor.repositorio);
      await estado.atualizar();
    });

    Map xbox() => servidor.conta['xbox']! as Map;

    test('junta o jogo que está nas duas contas e soma os pontos', () {
      expect(estado.perfil.pontosPorPlataforma, {
        Plataforma.steam: 245,
        Plataforma.xbox: 85,
      });
      expect(estado.perfil.conquistasPorRaridade[Raridade.rara], 2);
      expect(
        [for (final jogo in estado.jogos) jogo.nome],
        ['Foguete', 'Gato Quântico', 'Só Paisagem', 'Fila de Espera'],
      );
      final gato = estado.jogo('10')!;
      final noXbox = gato.edicoes.last;
      expect(noXbox.plataforma, Plataforma.xbox);
      // 150 minutos na Steam e 90 no Xbox.
      expect(gato.horas, 4);
      final [soAqui, miau] = noXbox.progresso!.conquistas;
      expect(gato.jaContouEm(noXbox, miau), Plataforma.steam);
      expect(gato.jaContouEm(noXbox, soAqui), isNull);
    });

    test('recentes vêm por data, e cada jogo tem uma caçada só', () {
      expect(
        [for (final recente in estado.recentes) recente.conquista.nome],
        ['Decolagem', 'Sétima vida'],
      );
      expect(
        [for (final cacada in estado.cacadas) (cacada.jogo, cacada.pontos)],
        [('xbox-900', 60), ('10', 60)],
      );
    });

    test('jogo do Xbox sem horas não é um jogo nunca jogado', () {
      final foguete = estado.jogo('xbox-900')!;
      expect(foguete.horas, isNull);
      ((xbox()['jogos'] as List).first as Map)['conquistas'] = <Object>[];
      expect(SituacaoDoJogo.nuncaJogados.vale(foguete), isFalse);
    });

    test('detalhes vêm das duas lojas, com a descrição da Steam', () async {
      await estado.detalhar('10');
      final gato = estado.jogo('10')!;
      expect(gato.ficha!.resumo, 'Aventura, 2021');
      expect(
        [for (final e in gato.edicoes) e.progresso!.faltam.single.nome],
        ['Observador', 'Pouso'],
      );

      await estado.atualizar();
      servidor.erros['/xbox/901'] = (409, 'sem_xbox');
      await estado.detalhar('10');
      expect(estado.jogo('10')!.ficha!.resumo, 'Aventura, 2021');

      servidor.erros['/xbox/900'] = (502, 'xbox_fora_do_ar');
      await expectLater(
        estado.detalhar('xbox-900'),
        throwsA(isA<ErroDeDados>()),
      );
      servidor.erros.clear();
      await estado.detalhar('xbox-900');
      expect(estado.jogo('xbox-900')!.ficha!.descricao, 'Do Xbox.');
    });

    test('a conta diz o que falta ler e quando venceu', () async {
      ContaLigada conta() => estado.conta(Plataforma.xbox)!;
      expect((conta().situacao, conta().vencida), ('Téo no Xbox', false));

      xbox()['faltaLer'] = 3;
      await estado.atualizar();
      expect(conta().situacao, contains('Faltam ler 3 jogos'));

      xbox()['vencida'] = true;
      await estado.atualizar();
      expect((conta().situacao, conta().vencida), ('O acesso venceu', true));
      expect(estado.jogo('xbox-900'), isNotNull);
    });
  });

  for (final (nome, tela, letra) in [
    ('celular comum', const Size(390, 844), 1.0),
    ('letra grande em tela estreita', const Size(320, 640), 1.6),
  ]) {
    testWidgets('ligar e desligar o Xbox pelo Perfil: $nome', (tester) async {
      final servidor = ServidorFalso()..loginRecusado = true;
      final estado = await abrirApp(
        tester,
        repositorio: servidor.repositorio,
        tela: tela,
        letra: letra,
      );
      await abrirAba(tester, 'Perfil');

      Future<void> tocar(String texto) async {
        await tester.ensureVisible(find.text(texto).last);
        await tester.pumpAndSettle();
        await tester.tap(find.text(texto).last);
        await tester.pumpAndSettle();
      }

      await tocar('Conectar');
      expect(
        find.text('A Microsoft não confirmou o login. Tente de novo.'),
        findsOneWidget,
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));

      servidor.loginRecusado = false;
      await tocar('Conectar');
      expect(find.text('Téo no Xbox'), findsOneWidget);
      expect(estado.jogo('xbox-900'), isNotNull);

      await tocar('Desligar');
      await tocar('Cancelar');
      expect(estado.jogo('xbox-900'), isNotNull);
      await tocar('Desligar');
      await tocar('Desligar');
      expect(estado.jogo('xbox-900'), isNull);
      expect(find.text('Ainda não ligada'), findsNWidgets(2));
    });
  }

  testWidgets('sem a Steam, o Xbox espera por ela', (tester) async {
    await abrirApp(
      tester,
      repositorio: ServidorFalso(contaLigada: false).repositorio,
    );
    await abrirAba(tester, 'Perfil');
    expect(find.text('Conecte a Steam antes'), findsNWidgets(2));
    expect(find.text('Conectar'), findsOneWidget);
  });
}
