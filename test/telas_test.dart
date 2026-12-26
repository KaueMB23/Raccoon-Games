import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio.dart';

void main() {
  setUpAll(carregarFontes);
  // Tocar em algo coberto ou fora da tela derruba o teste.
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('primeira vez passa pelas boas-vindas', (tester) async {
    bool? entrou;
    await abrirApp(tester, jaEntrou: false, aoEntrarOuSair: (v) => entrou = v);
    expect(find.text('Todas as suas contas, um nível só'), findsOneWidget);
    // Por enquanto só a Steam tem ligação.
    expect(find.text('Depois, no Perfil'), findsNWidgets(2));
    await tester.tap(find.text('Conectar'));
    await tester.pumpAndSettle();
    expect(entrou, isTrue);
    expect(find.text('Quase completo'), findsOneWidget);
  });

  testWidgets('as cinco abas abrem e o voltar leva ao Início', (tester) async {
    await abrirApp(tester);
    expect(find.text('Conquistas recentes'), findsOneWidget);
    for (final (aba, conteudo) in [
      ('Jogos', 'Kart do Mangue'),
      ('Desejos', 'Baralho Maldito'),
      ('Reviews', 'Review do Raccoon'),
      ('Perfil', 'Contas ligadas'),
    ]) {
      await abrirAba(tester, aba);
      expect(find.text(conteudo), findsOneWidget, reason: aba);
    }

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Conquistas recentes'), findsOneWidget);
  });

  testWidgets('o rank aparece no Início e em Meu nível', (tester) async {
    await abrirApp(tester);
    expect(find.text('Farejador'), findsOneWidget);
    expect(find.bySemanticsLabel('Raccoon Games'), findsOneWidget);
    expect(find.bySemanticsLabel('Nível 27, rank Farejador'), findsOneWidget);
    await tester.tap(find.text('Ver meu nível'));
    await tester.pumpAndSettle();
    expect(find.text('Rank Farejador'), findsOneWidget);
    expect(find.textContaining('No 40 você vira Explorador'), findsOneWidget);
  });

  testWidgets('a próxima caçada diz o que muda no nível', (tester) async {
    await abrirApp(tester);
    expect(find.text('Vale 235 dos 338 pontos até o nível 28'), findsOneWidget);
    await tester.tap(find.text('Ver outra'));
    await tester.pumpAndSettle();
    expect(find.text('Com estas 3 você chega ao nível 28'), findsOneWidget);

    await tester.tap(find.text('Torre Nove').first);
    await tester.pumpAndSettle();
    expect(find.text('Suas conquistas na Steam'), findsOneWidget);
  });

  testWidgets('review mostra as conquistas e carimba quem fez todas', (
    tester,
  ) async {
    await abrirApp(tester);
    await abrirAba(tester, 'Reviews');
    expect(find.text('27 de 30 conquistas'), findsOneWidget);
    expect(find.text('40 de 40 conquistas'), findsOneWidget);
    expect(find.text('Caso encerrado'), findsOneWidget);
  });

  testWidgets('cada aba lembra onde a pessoa parou', (tester) async {
    await abrirApp(tester);
    await tester.tap(find.text('Ver meu nível'));
    await tester.pumpAndSettle();
    expect(find.text('Quanto mais rara, mais vale'), findsOneWidget);

    await abrirAba(tester, 'Jogos');
    await abrirAba(tester, 'Início');
    expect(find.text('Quanto mais rara, mais vale'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Quase completo'), findsOneWidget);
  });

  testWidgets('busca sem acento e filtro por conta', (tester) async {
    await abrirApp(tester);
    await abrirAba(tester, 'Jogos');

    await tester.enterText(find.byType(TextField), 'orbita');
    await tester.pumpAndSettle();
    expect(find.text('Última Órbita'), findsOneWidget);
    expect(find.text('Noite no Beco'), findsNothing);

    await tester.tap(find.text('Steam').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Nenhum jogo com esse nome'), findsOneWidget);
  });

  testWidgets('painel do jogo troca de plataforma e abre a página', (
    tester,
  ) async {
    await abrirApp(tester);
    await abrirAba(tester, 'Jogos');
    await tester.tap(find.text('Noite no Beco'));
    await tester.pumpAndSettle();
    expect(find.text('Suas conquistas na Steam'), findsOneWidget);

    await tester.tap(find.text('6 de 30'));
    await tester.pumpAndSettle();
    expect(find.text('Suas conquistas no Xbox'), findsOneWidget);
    expect(find.text('Comum. Já contou na Steam'), findsOneWidget);

    await tester.tap(find.text('Não tenho'));
    await tester.pumpAndSettle();
    expect(
      find.text('Você ainda não tem este jogo no PlayStation.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Abrir página do jogo'));
    await tester.pumpAndSettle();
    expect(find.text('Ainda faltam'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Voltar'));
    await tester.pumpAndSettle();
    expect(find.text('Kart do Mangue'), findsOneWidget);
  });

  testWidgets('jogo de uma plataforma só mostra o selo de exclusivo', (
    tester,
  ) async {
    await abrirApp(tester);
    await abrirAba(tester, 'Jogos');
    await tester.tap(find.text('Torre Nove'));
    await tester.pumpAndSettle();
    expect(find.text('Exclusivo Steam'), findsOneWidget);
  });

  testWidgets('adicionar um jogo à mão e tirar da lista', (tester) async {
    await abrirApp(tester);
    await abrirAba(tester, 'Perfil');
    await tester.ensureVisible(find.text('Adicionar').last);
    await tester.pumpAndSettle();
    // Só a Epic, porque as outras contas são ligadas.
    expect(find.text('Adicionar'), findsOneWidget);
    await tester.tap(find.text('Adicionar').last);
    await tester.pumpAndSettle();
    expect(find.text('Adicionar jogo da Epic'), findsOneWidget);
    await tester.tap(find.text('Adicionar'));
    await tester.pump();
    expect(find.text('Escreva o nome do jogo.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Jogo da Epic');
    await tester.tap(find.text('Adicionar'));
    await tester.pumpAndSettle();
    expect(find.text('Jogo da Epic'), findsOneWidget);

    await tester.tap(find.text('Jogo da Epic'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Exclusivo'), findsNothing);
    expect(find.textContaining('à mão na Epic'), findsOneWidget);
    await tester.tap(find.text('Abrir página do jogo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tirar da lista'));
    await tester.pumpAndSettle();
    expect(find.text('Jogo da Epic'), findsNothing);
    expect(find.text('Noite no Beco'), findsOneWidget);
  });

  testWidgets('tirar uma edição à mão mantém a página aberta', (tester) async {
    await abrirApp(tester);
    await abrirAba(tester, 'Jogos');
    await tester.tap(find.text('Ferrugem'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir página do jogo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('À mão'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tirar da lista'));
    await tester.pumpAndSettle();
    expect(find.text('Não tenho'), findsOneWidget);
    expect(find.text('Você ainda não tem este jogo na Epic.'), findsOneWidget);
  });

  testWidgets('filtro de promoção', (tester) async {
    await abrirApp(tester);
    await abrirAba(tester, 'Desejos');
    expect(find.text('Órbita Zero'), findsOneWidget);
    expect(find.text('−50%'), findsOneWidget);
    await tester.tap(find.text('Em promoção'));
    await tester.pumpAndSettle();
    expect(find.text('Órbita Zero'), findsNothing);
    expect(find.text('Ferrugem 2'), findsOneWidget);
  });

  testWidgets('desejos vêm do menor preço ao maior e a ordem troca', (
    tester,
  ) async {
    await abrirApp(tester);
    await abrirAba(tester, 'Desejos');
    double altura(String nome) => tester.getTopLeft(find.text(nome)).dy;
    expect(altura('Baralho Maldito'), lessThan(altura('Órbita Zero')));
    expect(altura('Órbita Zero'), lessThan(altura('Ferrugem 2')));

    await tester.tap(find.text('Menor preço'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maior preço'));
    await tester.pumpAndSettle();
    expect(find.text('Menor preço'), findsNothing);
    expect(altura('Ferrugem 2'), lessThan(altura('Órbita Zero')));
  });

  testWidgets('filtro e ordem dos jogos', (tester) async {
    await abrirApp(tester);
    await abrirAba(tester, 'Jogos');
    await tester.tap(find.text('Todos os jogos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Em andamento'));
    await tester.pumpAndSettle();
    expect(find.text('Última Órbita'), findsNothing);

    await tester.tap(find.text('Mais recentes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nome, de A a Z'));
    await tester.pumpAndSettle();
    double altura(String nome) => tester.getTopLeft(find.text(nome)).dy;
    expect(altura('Kart do Mangue'), lessThan(altura('Noite no Beco')));

    await tester.tap(find.text('Em andamento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nunca jogados'));
    await tester.pumpAndSettle();
    expect(find.text('Nenhum jogo aqui com esse filtro.'), findsOneWidget);
  });

  testWidgets('escrever review pede o que falta e publica', (tester) async {
    await abrirApp(tester);
    await abrirAba(tester, 'Reviews');
    await tester.tap(find.text('Escrever'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Publicar review'));
    await tester.pump();
    expect(find.text('Escolha o jogo da review.'), findsOneWidget);

    await tester.tap(find.text('Escolher o jogo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vale de Sal'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('4 de 5 patas'));
    await tester.pump();
    expect(find.text('Muito bom'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Lindo e calmo.');
    await tester.tap(find.text('Tem spoiler'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Publicar review'));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    await tester.tap(find.text('Publicar review'));
    await tester.pumpAndSettle();
    expect(find.text('Review publicada'), findsOneWidget);

    await tester.tap(find.text('Ver reviews'));
    await tester.pumpAndSettle();
    expect(find.text('Vale de Sal'), findsOneWidget);
    expect(find.text('Lindo e calmo.'), findsNothing);
    await tester.tap(find.text('Tem spoiler. Tocar para ler'));
    await tester.pumpAndSettle();
    expect(find.text('Lindo e calmo.'), findsOneWidget);
  });

  testWidgets('editar abre a review que já existe', (tester) async {
    await abrirApp(tester);
    await abrirAba(tester, 'Reviews');
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    expect(find.text('Obra-prima'), findsOneWidget);
    expect(find.textContaining('nunca cansa'), findsOneWidget);

    // Publicar de novo guarda as conquistas do momento.
    await tester.ensureVisible(find.text('Publicar review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publicar review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver reviews'));
    await tester.pumpAndSettle();
    expect(find.text('27 de 30 conquistas'), findsOneWidget);
  });

  // Qualquer texto que não caiba vira erro de overflow e derruba o teste.
  for (final (nome, tela, letra) in [
    ('celular estreito', const Size(320, 640), 1.0),
    ('letra grande do sistema', const Size(360, 740), 1.6),
    ('tablet', const Size(800, 1280), 1.0),
  ]) {
    testWidgets('todas as telas cabem: $nome', (tester) async {
      await abrirApp(tester, jaEntrou: false, tela: tela, letra: letra);
      await _rolarAteOFim(tester);
      await tester.tap(find.text('Conectar depois'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Ver meu nível'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver meu nível'));
      await tester.pumpAndSettle();
      await _rolarAteOFim(tester);

      for (final aba in ['Jogos', 'Desejos', 'Reviews', 'Perfil']) {
        await abrirAba(tester, aba);
        await _rolarAteOFim(tester);
      }

      await abrirAba(tester, 'Jogos');
      await abrirAba(tester, 'Jogos');
      await tester.drag(_rolavel(), const Offset(0, 5000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mais recentes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mais recentes').last);
      await tester.pumpAndSettle();
      for (final jogo in ['Noite no Beco', 'Última Órbita']) {
        await tester.scrollUntilVisible(
          find.text(jogo),
          100,
          scrollable: _rolavel(),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(jogo));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Abrir página do jogo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Abrir página do jogo'));
        await tester.pumpAndSettle();
        await _rolarAteOFim(tester);
        await tester.tap(find.bySemanticsLabel('Voltar'));
        await tester.pumpAndSettle();
      }

      await tester.drag(_rolavel(), const Offset(0, 5000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Adicionar'));
      await tester.pumpAndSettle();
      await _rolarAteOFim(tester);

      await abrirAba(tester, 'Reviews');
      await tester.drag(_rolavel(), const Offset(0, 5000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Escrever'));
      await tester.pumpAndSettle();
      await _rolarAteOFim(tester);
    });
  }
}

/// A lista vertical da tela que está à vista.
Finder _rolavel() => find
    .byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    )
    .hitTestable()
    .first;

Future<void> _rolarAteOFim(WidgetTester tester) async {
  await tester.drag(_rolavel(), const Offset(0, -5000));
  await tester.pumpAndSettle();
}
