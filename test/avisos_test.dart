import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raccoon_games/dados/avisos.dart';
import 'package:raccoon_games/dados/estado.dart';
import 'package:raccoon_games/dados/modelos.dart';
import 'package:raccoon_games/dados/novidades.dart';
import 'package:raccoon_games/telas/desejos.dart';
import 'package:raccoon_games/telas/meu_nivel.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'apoio.dart';
import 'notificador_falso.dart';
import 'servidor_falso.dart';

final _agora = DateTime(2026, 12, 25);

Desejo _desejo(String nome, int? centavos, [int? antes]) => Desejo(
  nome: nome,
  melhorOferta: Oferta(
    Plataforma.steam,
    centavos,
    Uri.https('loja.test', nome),
    centavosAntes: antes,
  ),
);

ConquistaRecente _ganha(
  String nome,
  DateTime quando, {
  String jogo = 'Gato Quântico',
  Raridade raridade = Raridade.rara,
  Plataforma plataforma = Plataforma.steam,
}) => ConquistaRecente(
  Conquista(nome, raridade),
  jogo,
  plataforma,
  ganhaEm: quando,
);

Biblioteca _conta({
  int pontos = 0,
  int? noXbox,
  List<Desejo> desejos = const [],
  List<ConquistaRecente> recentes = const [],
}) => Biblioteca(
  perfil: Perfil(
    nome: 'Téo',
    pontosPorPlataforma: {Plataforma.steam: pontos, Plataforma.xbox: ?noXbox},
  ),
  desejos: desejos,
  recentes: recentes,
);

/// Lê a conta várias vezes seguidas e devolve os avisos de cada leitura.
List<List<Aviso>> _leituras(List<Biblioteca> contas) {
  JaVisto? visto;
  final avisos = <List<Aviso>>[];
  for (final conta in contas) {
    final (novos, depois) = procurarNovidades(conta, visto, agora: _agora);
    avisos.add(novos);
    // Passa pelo que fica guardado no celular.
    visto = JaVisto.deJson(depois.paraJson());
  }
  return avisos;
}

void main() {
  group('novidades', () {
    test('ligar o Xbox não avisa do que a pessoa já tinha lá', () {
      ConquistaRecente noXbox(String nome, int hora) => _ganha(
        nome,
        _agora.add(Duration(hours: hora)),
        plataforma: Plataforma.xbox,
      );
      final daSteam = _ganha('Antiga', _agora);
      final [_, semLer, ligou, depois] = _leituras([
        _conta(pontos: 100, recentes: [daSteam]),
        // Ligada, mas o Xbox ainda não respondeu.
        _conta(pontos: 100, noXbox: 0, recentes: [daSteam]),
        _conta(
          pontos: 100,
          noXbox: 9000,
          recentes: [noXbox('Velha', 1), daSteam],
        ),
        _conta(
          pontos: 100,
          noXbox: 9060,
          recentes: [noXbox('Nova', 2), noXbox('Velha', 1), daSteam],
        ),
      ]);
      expect(semLer, isEmpty);
      expect(ligou, isEmpty);
      expect(depois.first.titulo, 'Conquista nova: Nova');
    });

    test('na primeira leitura, só as promoções são novidade', () {
      final [primeira, segunda] = _leituras([
        for (var i = 0; i < 2; i++)
          _conta(
            pontos: 5000,
            recentes: [_ganha('Antiga', _agora)],
            desejos: [_desejo('A', 2500, 10000)],
          ),
      ]);
      expect(primeira.single.tipo, TipoDeAviso.promocao);
      expect(primeira.single.titulo, 'A está em promoção');
      expect(
        primeira.single.texto,
        'De R\$ 100,00 por R\$ 25,00 na Steam (−75%).',
      );
      expect(segunda, isEmpty);
    });

    test('promoção avisa quando começa, baixa mais ou volta', () {
      final avisos = _leituras([
        for (final (preco, cheio) in [
          (10000, null),
          (5000, 10000),
          (6000, 10000),
          (2500, 10000),
          (10000, null),
          (2500, 10000),
        ])
          _conta(desejos: [_desejo('A', preco, cheio)]),
      ]);
      expect(avisos.map((a) => a.length), [0, 1, 0, 1, 0, 1]);
    });

    test('a loja falhar uma vez não repete a promoção', () {
      final emPromocao = _conta(desejos: [_desejo('A', 2500, 10000)]);
      final avisos = _leituras([emPromocao, _conta(), emPromocao]);
      expect(avisos.map((a) => a.length), [1, 0, 0]);
    });

    test('muitas promoções viram um aviso só, das maiores às menores', () {
      final [[aviso]] = _leituras([
        _conta(
          desejos: [
            for (var i = 1; i <= 7; i++)
              _desejo('J$i', 10000 - i * 1000, 10000),
            _desejo('Presente', 0, 5000),
            _desejo('Cheio', 10000),
          ],
        ),
      ]);
      expect(aviso.titulo, '8 jogos da sua lista estão em promoção');
      expect(aviso.texto.split('\n'), [
        'Presente: de graça (−100%)',
        'J7: R\$ 30,00 (−70%)',
        'J6: R\$ 40,00 (−60%)',
        'J5: R\$ 50,00 (−50%)',
        'J4: R\$ 60,00 (−40%)',
        'E mais 3.',
      ]);
    });

    test('conquistas avisam uma vez, juntas se vierem juntas', () {
      final antiga = _ganha('Antiga', _agora);
      final miau = _ganha('Miau', _agora.add(const Duration(hours: 1)));
      final rato = _ganha(
        'Rato',
        _agora.add(const Duration(hours: 2)),
        raridade: Raridade.comum,
      );
      final volta = _ganha(
        'Volta',
        _agora.add(const Duration(hours: 2)),
        jogo: 'Kart',
      );
      final [_, uma, nenhuma, duas] = _leituras([
        _conta(recentes: [antiga]),
        _conta(recentes: [miau, antiga]),
        _conta(recentes: [miau, antiga]),
        _conta(recentes: [rato, volta, miau, antiga]),
      ]);
      expect(uma.single.titulo, 'Conquista nova: Miau');
      expect(uma.single.texto, 'Gato Quântico · Rara · +60 pontos');
      expect(nenhuma, isEmpty);
      expect(duas.single.titulo, '2 conquistas novas · +70 pontos');
      expect(duas.single.texto, 'Gato Quântico: Rato\nKart: Volta');
    });

    test('abrir um jogo antigo não traz conquistas velhas como novas', () {
      final [_, depois] = _leituras([
        _conta(),
        _conta(recentes: [_ganha('De 2019', DateTime(2019))]),
      ]);
      expect(depois, isEmpty);
    });

    test('nível avisa ao subir, e não de novo se os pontos oscilarem', () {
      final avisos = _leituras([
        for (final pontos in [100, 108, 100, 108, 216]) _conta(pontos: pontos),
      ]);
      expect(avisos.map((a) => a.length), [0, 1, 0, 0, 1]);
      expect(avisos[1].single.titulo, 'Você chegou ao nível 3!');
      expect(avisos[1].single.texto, 'Faltam 108 pontos para o próximo.');
    });
  });

  group('no app', () {
    setUpAll(carregarFontes);

    late ServidorFalso servidor;
    late NotificadorFalso notificador;
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      servidor = ServidorFalso();
      notificador = NotificadorFalso();
    });

    /// Como o Android faz: começa do zero, só com o que está no celular.
    Future<Avisos> abrirAvisos() async {
      final avisos = Avisos(SharedPreferencesAsync(), notificador);
      await avisos.abrir();
      return avisos;
    }

    Future<void> ronda() async =>
        (await abrirAvisos()).ronda(servidor.repositorio);

    void ganharConquista() => (servidor.conta['recentes']! as List).insert(0, {
      'nome': 'Observador',
      'raridade': 'rara',
      'ganhaEm': 1700000100,
      'jogo': 'Gato Quântico',
    });

    test('a ronda avisa do que mudou desde que o app foi aberto', () async {
      final estado = EstadoDoApp(
        servidor.repositorio,
        avisos: await abrirAvisos(),
      );
      await estado.atualizar();
      await pumpEventQueue();
      expect(notificador.perguntas, 1);
      expect(notificador.titulos, ['Com Desconto está em promoção']);

      await ronda();
      expect(notificador.naTela, hasLength(1));

      ganharConquista();
      await ronda();
      await ronda();
      expect(notificador.titulos.skip(1), ['Conquista nova: Observador']);

      await estado.atualizar();
      await pumpEventQueue();
      expect(notificador.naTela, hasLength(2));
      expect(notificador.perguntas, 1);

      await estado.sair();
      await pumpEventQueue();
      expect(notificador.naTela, isEmpty);
    });

    test('sem internet, a ronda deixa para a próxima', () async {
      await ronda();
      ganharConquista();
      servidor.semInternet = true;
      await ronda();
      expect(notificador.naTela, hasLength(1));
      servidor.semInternet = false;
      await ronda();
      expect(notificador.naTela, hasLength(2));
    });

    test('a ronda não lê a conta à toa', () async {
      notificador.deixa = false;
      await ronda();
      notificador.deixa = true;
      final avisos = await abrirAvisos();
      for (final tipo in TipoDeAviso.values) {
        avisos.ligar(tipo, false);
      }
      await pumpEventQueue();
      await ronda();
      expect(servidor.pedidos, isEmpty);
    });

    test('sair da conta no meio da ronda não avisa nada', () async {
      final espera = servidor.espera = Completer();
      final repositorio = servidor.repositorio;
      final rondando = (await abrirAvisos()).ronda(repositorio);
      await pumpEventQueue();
      final saindo = repositorio.sair();
      await pumpEventQueue();
      espera.complete();
      await (rondando, saindo).wait;
      expect(notificador.naTela, isEmpty);
    });

    test('um aviso desligado continua desligado e não sai depois', () async {
      (await abrirAvisos()).ligar(TipoDeAviso.conquista, false);
      await ronda();
      ganharConquista();
      await ronda();
      (await abrirAvisos()).ligar(TipoDeAviso.conquista, true);
      await ronda();
      expect(notificador.titulos, ['Com Desconto está em promoção']);
    });

    testWidgets('tocar no aviso abre a tela dele, com os dados novos', (
      tester,
    ) async {
      final avisos = await abrirAvisos();
      await abrirApp(tester, repositorio: servidor.repositorio, avisos: avisos);
      servidor.pedidos.clear();
      notificador.tocar(TipoDeAviso.promocao);
      await tester.pumpAndSettle();
      expect(find.byType(TelaDesejos), findsOneWidget);
      expect(servidor.pedidos, contains('/desejos'));
    });

    testWidgets('o aviso que abriu o app leva direto à tela dele', (
      tester,
    ) async {
      notificador.abriuOApp = TipoDeAviso.nivel;
      final avisos = Avisos(SharedPreferencesAsync(), notificador);
      final tocado = await avisos.abrir();
      await abrirApp(
        tester,
        repositorio: servidor.repositorio,
        avisos: avisos,
        avisoTocado: tocado,
      );
      expect(find.byType(TelaMeuNivel), findsOneWidget);
    });

    testWidgets('o Perfil liga, desliga e leva aos ajustes', (tester) async {
      Future<void> tocar(String texto) async {
        await tester.ensureVisible(find.text(texto));
        await tester.pumpAndSettle();
        await tester.tap(find.text(texto));
        await tester.pumpAndSettle();
      }

      notificador
        ..deixa = false
        ..resposta = false;
      final avisos = await abrirAvisos();
      await abrirApp(tester, repositorio: servidor.repositorio, avisos: avisos);
      await abrirAba(tester, 'Perfil');
      expect(find.text('Conquista nova'), findsNothing);
      await tocar('Permitir avisos');
      expect(notificador.idasAosAjustes, 1);

      notificador.deixa = true;
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Permitir avisos'), findsNothing);
      await tocar('Conquista nova');
      expect(avisos.ligado(TipoDeAviso.conquista), isFalse);
      expect((await abrirAvisos()).ligado(TipoDeAviso.conquista), isFalse);
      expect((await abrirAvisos()).ligado(TipoDeAviso.promocao), isTrue);
    });
  });
}
