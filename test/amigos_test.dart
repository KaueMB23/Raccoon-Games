import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio.dart';
import 'servidor_falso.dart';

void main() {
  setUpAll(carregarFontes);
  WidgetController.hitTestWarningShouldBeFatal = true;

  Future<void> tocar(WidgetTester tester, Finder onde) async {
    await tester.ensureVisible(onde);
    await tester.pumpAndSettle();
    await tester.tap(onde);
    await tester.pumpAndSettle();
  }

  Map pessoa(ServidorFalso servidor, String id) =>
      servidor.pessoas.firstWhere((p) => p['id'] == id);

  testWidgets('buscar pelo nome e pedir amizade', (tester) async {
    final servidor = ServidorFalso();
    await abrirApp(tester, repositorio: servidor.repositorio);
    await abrirAba(tester, 'Perfil');
    expect(find.text('1 amigo'), findsOneWidget);
    await tocar(tester, find.text('Adicionar amigo'));

    await tester.enterText(find.byType(TextField), 'n');
    await tocar(tester, find.text('Buscar'));
    expect(find.textContaining('pelo menos 2 letras'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ninguém');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Ninguém com "ninguém"'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'nin');
    await tocar(tester, find.text('Buscar'));
    // 100 pontos: 36 levam ao nível 2, e faltam 8 para os 72 do 3.
    expect(find.text('Nível 2, 12 conquistas'), findsOneWidget);
    await tocar(tester, find.text('Adicionar'));
    expect(pessoa(servidor, 'nina')['relacao'], 'enviado');
    expect(find.text('Pedido enviado para Nina.'), findsOneWidget);
    expect(find.text('Adicionar'), findsNothing);
    // No resultado e na lista de quem ainda não respondeu.
    expect(find.text('Pedido enviado'), findsNWidgets(2));
  });

  testWidgets('aceitar e recusar pedidos', (tester) async {
    final servidor = ServidorFalso();
    await abrirApp(tester, repositorio: servidor.repositorio);
    expect(
      tester.widgetList<Badge>(find.byType(Badge)).last.isLabelVisible,
      isTrue,
    );
    await abrirAba(tester, 'Perfil');
    await tocar(tester, find.text('1 pedido de amizade'));
    await tocar(tester, find.text('Aceitar'));
    expect(pessoa(servidor, 'bia')['relacao'], 'amigos');
    expect(find.text('Seus amigos (2)'), findsOneWidget);
    expect(find.text('Pedidos para você'), findsNothing);
    expect(
      tester.widgetList<Badge>(find.byType(Badge)).last.isLabelVisible,
      isFalse,
    );

    pessoa(servidor, 'nina')['relacao'] = 'recebido';
    pessoa(servidor, 'leo')['relacao'] = 'nenhuma';
    await tester.fling(find.text('Amigos'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Seus amigos (1)'), findsOneWidget);
    await tocar(tester, find.text('Recusar'));
    expect(pessoa(servidor, 'nina')['relacao'], 'nenhuma');
    expect(find.text('Nina'), findsNothing);
  });

  testWidgets('adicionar pelo perfil da pessoa, que mostra os jogos a amigos', (
    tester,
  ) async {
    final servidor = ServidorFalso();
    await abrirApp(tester, repositorio: servidor.repositorio);
    await abrirAba(tester, 'Perfil');
    await tocar(tester, find.text('1 amigo'));
    await tester.enterText(find.byType(TextField), 'nina');
    await tocar(tester, find.text('Buscar'));
    await tocar(tester, find.text('Nina'));
    expect(find.text('1 caso encerrado'), findsOneWidget);
    expect(find.text('Só os amigos de Nina veem esta lista.'), findsOneWidget);
    await tocar(tester, find.text('Adicionar amigo'));
    expect(find.text('Cancelar pedido'), findsOneWidget);
    await tocar(tester, find.text('Cancelar pedido'));
    expect(pessoa(servidor, 'nina')['relacao'], 'nenhuma');
    await tocar(tester, find.bySemanticsLabel('Voltar'));

    await tocar(tester, find.text('Leo'));
    expect(find.text('Gato Quântico'), findsOneWidget);
    expect(find.text('2/5'), findsOneWidget);
    expect(find.text('Só na Epic'), findsOneWidget);
    await tocar(tester, find.text('Desfazer amizade'));
    await tocar(tester, find.text('Cancelar'));
    expect(pessoa(servidor, 'leo')['relacao'], 'amigos');
    await tocar(tester, find.text('Desfazer amizade'));
    await tocar(tester, find.text('Desfazer'));
    expect(pessoa(servidor, 'leo')['relacao'], 'nenhuma');
    expect(find.text('Gato Quântico'), findsNothing);
  });

  testWidgets('bloquear pelo perfil da pessoa e desbloquear em Amigos', (
    tester,
  ) async {
    final servidor = ServidorFalso();
    await abrirApp(tester, repositorio: servidor.repositorio);
    await abrirAba(tester, 'Perfil');
    await tocar(tester, find.text('1 amigo'));
    await tocar(tester, find.text('Leo'));
    await tocar(tester, find.text('Bloquear'));
    await tocar(tester, find.text('Cancelar'));
    expect(servidor.bloqueados, isEmpty);

    await tocar(tester, find.text('Bloquear'));
    await tocar(tester, find.text('Bloquear').last);
    expect(servidor.bloqueados, {'leo'});
    expect(find.text('Você bloqueou Leo.'), findsOneWidget);
    expect(find.text('Seus amigos'), findsOneWidget);
    expect(find.text('Quem você bloqueou'), findsOneWidget);

    await tester.pumpAndSettle(const Duration(seconds: 5));
    await tocar(tester, find.text('Desbloquear'));
    expect(servidor.bloqueados, isEmpty);
    expect(find.text('Quem você bloqueou'), findsNothing);
    expect(find.text('Leo'), findsNothing);
  });

  testWidgets('perfil público liga, e volta atrás se não der', (tester) async {
    final servidor = ServidorFalso();
    await abrirApp(tester, repositorio: servidor.repositorio);
    await abrirAba(tester, 'Perfil');
    await tocar(tester, find.text('Perfil público'));
    expect(servidor.perfilPublico, isTrue);
    expect(
      find.text('Todo mundo no app vê sua lista de jogos.'),
      findsOneWidget,
    );

    servidor.semInternet = true;
    await tocar(tester, find.text('Perfil público'));
    expect(find.textContaining('Confira a internet'), findsOneWidget);
    expect(
      find.text('Todo mundo no app vê sua lista de jogos.'),
      findsOneWidget,
    );
  });

  testWidgets('sem os amigos, o resto do app funciona', (tester) async {
    final servidor = ServidorFalso()
      ..erros['/amigos'] = (409, 'sem_perfil')
      ..erros['/guardado'] = (409, 'sem_perfil');
    await abrirApp(tester, repositorio: servidor.repositorio);
    expect(find.text('Sétima vida'), findsOneWidget);
    await abrirAba(tester, 'Perfil');
    expect(find.textContaining('Não deu para carregar'), findsOneWidget);
    expect(find.text('Perfil público'), findsNothing);
  });

  for (final (nome, tela, letra) in [
    ('celular estreito', const Size(320, 640), 1.0),
    ('letra grande do sistema', const Size(360, 740), 1.6),
  ]) {
    testWidgets('as telas de amigos cabem: $nome', (tester) async {
      final servidor = ServidorFalso();
      pessoa(servidor, 'leo')['nome'] = 'Um Nome Bem Comprido de Verdade';
      await abrirApp(
        tester,
        repositorio: servidor.repositorio,
        tela: tela,
        letra: letra,
      );
      await abrirAba(tester, 'Perfil');
      await tocar(tester, find.text('1 amigo'));
      await tester.enterText(find.byType(TextField), 'ni');
      await tocar(tester, find.text('Buscar'));
      for (final quem in ['Nina', 'Bia', 'Um Nome Bem Comprido de Verdade']) {
        await tocar(tester, find.text(quem).last);
        await tocar(tester, find.bySemanticsLabel('Voltar'));
      }
      await tocar(tester, find.text('Um Nome Bem Comprido de Verdade').last);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tocar(tester, find.text('Bloquear'));
      await tocar(tester, find.text('Bloquear').last);
      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tester.fling(find.text('Seus amigos'), const Offset(0, -600), 2000);
      await tester.pumpAndSettle();
      expect(find.text('Desbloquear'), findsOneWidget);
    });
  }
}
