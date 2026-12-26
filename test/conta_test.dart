import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raccoon_games/dados/modelos.dart';

import 'apoio.dart';
import 'servidor_falso.dart';

/// Telas de quem usa a conta de verdade, do login ao erro.
void main() {
  setUpAll(carregarFontes);
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('ligar a conta nas boas-vindas mostra os dados dela', (
    tester,
  ) async {
    bool? entrou;
    final servidor = ServidorFalso(contaLigada: false)..desistirDoLogin = true;
    await abrirApp(
      tester,
      repositorio: servidor.repositorio,
      jaEntrou: false,
      aoEntrarOuSair: (v) => entrou = v,
    );
    await tester.tap(find.text('Conectar'));
    await tester.pumpAndSettle();
    expect(find.text('Conectar'), findsOneWidget);

    servidor
      ..desistirDoLogin = false
      ..loginRecusado = true;
    await tester.tap(find.text('Conectar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('não confirmou o login'), findsOneWidget);

    servidor.loginRecusado = false;
    await tester.tap(find.text('Conectar'));
    await tester.pumpAndSettle();
    expect(entrou, isTrue);
    expect(find.text('Sétima vida'), findsOneWidget);
    // 245 pontos: 36 + 72 + 108 levam ao nível 4 e sobram 29 de 144.
    expect(find.textContaining('Faltam 115 pontos'), findsOneWidget);

    await abrirAba(tester, 'Perfil');
    expect(find.text('Téo Teste'), findsOneWidget);
    expect(find.text('Conectada'), findsOneWidget);
    // O PlayStation e o Xbox.
    expect(find.text('Ainda não ligada'), findsNWidgets(2));
    // Espera o aviso do login recusado sair da frente do botão.
    await tester.pumpAndSettle(const Duration(seconds: 5));
    await tester.ensureVisible(find.text('Sair da conta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sair da conta'));
    await tester.pumpAndSettle();
    expect(entrou, isFalse);
    expect(find.text('Conectar depois'), findsOneWidget);
  });

  testWidgets('apagar a conta tira tudo do servidor e do celular', (
    tester,
  ) async {
    bool? entrou;
    final servidor = ServidorFalso();
    final estado = await abrirApp(
      tester,
      repositorio: servidor.repositorio,
      aoEntrarOuSair: (v) => entrou = v,
    );
    estado.adicionarAMao('Da Epic', Plataforma.epic);
    await abrirAba(tester, 'Perfil');

    Future<void> tocar(Finder onde) async {
      await tester.ensureVisible(onde);
      await tester.pumpAndSettle();
      await tester.tap(onde);
      await tester.pumpAndSettle();
    }

    await tocar(find.text('Apagar minha conta'));
    await tocar(find.text('Cancelar'));
    expect(servidor.contaApagada, isFalse);

    // Se não der, a pessoa continua com tudo.
    servidor.semInternet = true;
    await tocar(find.text('Apagar minha conta'));
    await tocar(find.text('Apagar'));
    expect(find.textContaining('Confira a internet'), findsOneWidget);
    expect(estado.temConta, isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 5));

    servidor.semInternet = false;
    // Nem o que ainda não tinha ido para a conta pode sobrar.
    servidor.erros['/guardado'] = (502, 'steam_fora_do_ar');
    estado.adicionarAMao('Outro da Epic', Plataforma.epic);
    await tocar(find.text('Apagar minha conta'));
    await tocar(find.text('Apagar'));
    expect(servidor.contaApagada, isTrue);
    expect(entrou, isFalse);
    expect(estado.temConta, isFalse);
    expect(estado.jogos, isEmpty);
    expect(await servidor.repositorio.temConta(), isFalse);
    expect(find.text('Conectar depois'), findsOneWidget);
  });

  testWidgets('sair encerra a sessão, e sem internet sai do mesmo jeito', (
    tester,
  ) async {
    final servidor = ServidorFalso();
    await servidor.repositorio.sair();
    expect(servidor.sessaoEncerrada, isTrue);
    expect(await servidor.repositorio.temConta(), isFalse);

    final semInternet = ServidorFalso()..semInternet = true;
    await semInternet.repositorio.sair();
    expect(await semInternet.repositorio.temConta(), isFalse);
  });

  testWidgets('sem conta, o app convida a ligar e aceita jogos à mão', (
    tester,
  ) async {
    final servidor = ServidorFalso(contaLigada: false);
    await abrirApp(tester, repositorio: servidor.repositorio, jaEntrou: false);
    await tester.tap(find.text('Conectar depois'));
    await tester.pumpAndSettle();
    expect(find.text('Conquistas recentes'), findsNothing);
    for (final aba in ['Início', 'Jogos', 'Desejos']) {
      await abrirAba(tester, aba);
      expect(find.text('Entrar com a Steam'), findsOneWidget, reason: aba);
    }

    await abrirAba(tester, 'Jogos');
    await tester.tap(find.text('Adicionar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Epic').hitTestable());
    await tester.enterText(find.byType(TextField), 'Jogo da Epic');
    await tester.tap(find.text('Adicionar'));
    await tester.pumpAndSettle();
    expect(find.text('Jogo da Epic'), findsOneWidget);

    await abrirAba(tester, 'Desejos');
    await tester.tap(find.text('Entrar com a Steam'));
    await tester.pumpAndSettle();
    expect(find.text('Com Desconto'), findsOneWidget);
    await abrirAba(tester, 'Jogos');
    expect(find.text('Jogo da Epic'), findsOneWidget);
    expect(find.text('Gato Quântico'), findsOneWidget);
  });

  testWidgets('sem resposta do servidor dá para tentar de novo', (
    tester,
  ) async {
    final servidor = ServidorFalso()..semInternet = true;
    await abrirApp(tester, repositorio: servidor.repositorio);
    expect(find.text('Não deu desta vez'), findsOneWidget);
    // A barra de baixo não pode quebrar enquanto não há dados.
    await abrirAba(tester, 'Jogos');

    final espera = Completer<void>();
    servidor
      ..semInternet = false
      ..espera = espera;
    await tester.tap(find.text('Tentar de novo'));
    await tester.pump();
    expect(find.text('Buscando seus jogos'), findsOneWidget);
    espera.complete();
    await tester.pumpAndSettle();
    expect(find.text('Gato Quântico'), findsOneWidget);
  });

  testWidgets('perfil privado e acesso vencido explicam o que fazer', (
    tester,
  ) async {
    final servidor = ServidorFalso()
      ..erros['/biblioteca'] = (403, 'perfil_privado');
    await abrirApp(tester, repositorio: servidor.repositorio);
    expect(find.text('Abrir privacidade da Steam'), findsOneWidget);

    servidor.erros['/biblioteca'] = (401, 'sem_login');
    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();
    expect(find.text('Entre de novo'), findsOneWidget);

    servidor.erros.clear();
    await tester.tap(find.text('Entrar com a Steam'));
    await tester.pumpAndSettle();
    expect(find.text('Sétima vida'), findsOneWidget);
  });

  testWidgets('puxar para baixo atualiza e avisa se não der', (tester) async {
    final servidor = ServidorFalso();
    await abrirApp(tester, repositorio: servidor.repositorio);
    ((servidor.conta['recentes'] as List).first as Map)['nome'] = 'Novinha';
    await tester.fling(find.text('Próxima caçada'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Novinha'), findsOneWidget);

    servidor.semInternet = true;
    await tester.fling(find.text('Próxima caçada'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.textContaining('Confira a internet'), findsOneWidget);
    expect(find.text('Novinha'), findsOneWidget);
  });

  testWidgets('o jogo busca a descrição e o que falta', (tester) async {
    final servidor = ServidorFalso();
    await abrirApp(tester, repositorio: servidor.repositorio);
    await abrirAba(tester, 'Jogos');
    expect(find.text('Sem conquistas'), findsOneWidget);
    expect(find.text('Menos de 1 h'), findsOneWidget);

    await tester.tap(find.text('Gato Quântico'));
    await tester.pump();
    expect(find.text('Buscando a descrição...'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.textContaining('dois lugares'), findsOneWidget);
    expect(find.textContaining('Exclusivo'), findsNothing);
    await tester.tap(find.text('Abrir página do jogo'));
    await tester.pumpAndSettle();
    expect(find.text('Olhe. Rara'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Voltar'));
    await tester.pumpAndSettle();

    // Listas compridas abrem aos poucos.
    await tester.tap(find.text('Fila de Espera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir página do jogo'));
    await tester.pumpAndSettle();
    expect(find.text('Senha 11'), findsNothing);
    await tester.ensureVisible(find.text('Ver mais (50)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver mais (50)'));
    await tester.pumpAndSettle();
    expect(find.text('Senha 50'), findsOneWidget);
    expect(find.text('Ver mais (10)'), findsOneWidget);
  });

  testWidgets('o limite por jogo aparece na conta dos pontos', (tester) async {
    final servidor = ServidorFalso();
    servidor.conta['pontosAcimaDoLimite'] = 2000;
    ((servidor.conta['jogos'] as List).first as Map)['conquistas'] = [
      for (var i = 0; i < 500; i++) {'nome': 'Fácil $i', 'raridade': 'comum'},
    ];
    await abrirApp(tester, repositorio: servidor.repositorio);
    await tester.tap(find.text('Ver meu nível'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Passou do limite por jogo'),
      100,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .hitTestable()
          .first,
    );
    expect(find.text('−2.000'), findsOneWidget);

    await abrirAba(tester, 'Jogos');
    await tester.tap(find.text('Gato Quântico'));
    await tester.pumpAndSettle();
    expect(find.textContaining('já deu o máximo de 3.000'), findsOneWidget);
  });

  testWidgets('o perfil conta os jogos com todas as conquistas', (
    tester,
  ) async {
    final servidor = ServidorFalso();
    final estado = await abrirApp(tester, repositorio: servidor.repositorio);
    await abrirAba(tester, 'Perfil');
    expect(find.text('Nenhum caso encerrado'), findsOneWidget);
    await tester.tap(find.text('Nenhum caso encerrado'));
    await tester.pumpAndSettle();
    expect(find.text('Contas ligadas'), findsOneWidget);

    final [gato, paisagem, fila] = servidor.conta['jogos'] as List;
    (gato as Map)['total'] = 4;
    await estado.atualizar();
    await tester.pumpAndSettle();
    // Jogo sem conquistas não entra na conta.
    expect((paisagem as Map)['total'], 0);
    expect(find.text('1 caso encerrado'), findsOneWidget);

    (fila as Map)
      ..['total'] = 1
      ..['conquistas'] = [
        {'nome': 'Senha 1', 'raridade': 'comum'},
      ];
    await estado.atualizar();
    await tester.pumpAndSettle();
    expect(find.text('2 casos encerrados'), findsOneWidget);

    // Tocar mostra quais são, e o voltar da página do jogo retorna à lista.
    await tester.tap(find.text('2 casos encerrados'));
    await tester.pumpAndSettle();
    expect(find.text('Casos encerrados'), findsOneWidget);
    expect(find.text('4 conquistas'), findsOneWidget);
    expect(find.text('1 conquista'), findsOneWidget);
    expect(find.text('Só Paisagem'), findsNothing);
    await tester.tap(find.text('Gato Quântico'));
    await tester.pumpAndSettle();
    expect(find.text('Suas conquistas na Steam'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Voltar'));
    await tester.pumpAndSettle();
    expect(find.text('Fila de Espera'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('2 casos encerrados'), findsOneWidget);
  });

  testWidgets('sem caçada para sugerir, o bloco some', (tester) async {
    final servidor = ServidorFalso()..conta['cacadas'] = <Object>[];
    await abrirApp(tester, repositorio: servidor.repositorio);
    expect(find.text('Próxima caçada'), findsNothing);
    expect(find.text('Quase completo'), findsOneWidget);
  });

  testWidgets('desejos sem preço, grátis e em promoção', (tester) async {
    await abrirApp(tester, repositorio: ServidorFalso().repositorio);
    await abrirAba(tester, 'Desejos');
    expect(find.text('−75%'), findsOneWidget);
    expect(find.text('menor preço'), findsNothing);
    await tester.scrollUntilVisible(find.text('Em breve'), 200);
    expect(find.text('Grátis'), findsOneWidget);
    expect(find.text('Ver na Steam'), findsNWidgets(2));
  });

  for (final (nome, tela, letra) in [
    ('celular estreito', const Size(320, 640), 1.0),
    ('letra grande do sistema', const Size(360, 740), 1.6),
  ]) {
    testWidgets('as telas sem dados cabem: $nome', (tester) async {
      final servidor = ServidorFalso()
        ..erros['/biblioteca'] = (403, 'perfil_privado');
      final repositorio = servidor.repositorio;
      await abrirApp(
        tester,
        repositorio: repositorio,
        tela: tela,
        letra: letra,
      );
      await tester.ensureVisible(find.text('Sair da conta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sair da conta'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Conectar depois'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Conectar depois'));
      await tester.pumpAndSettle();
      for (final aba in ['Jogos', 'Desejos', 'Reviews', 'Perfil', 'Início']) {
        await abrirAba(tester, aba);
      }
    });
  }
}
