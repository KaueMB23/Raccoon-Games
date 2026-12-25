import 'package:flutter_test/flutter_test.dart';
import 'package:raccoon_games/dados/estado.dart';
import 'package:raccoon_games/dados/modelos.dart';
import 'package:raccoon_games/dados/repositorio.dart';

import 'servidor_falso.dart';

Matcher _erro(MotivoDoErro motivo) =>
    throwsA(isA<ErroDeDados>().having((e) => e.motivo, 'motivo', motivo));

void main() {
  test('entra com a Steam, guarda a sessão e sai', () async {
    final servidor = ServidorFalso(contaLigada: false);
    final repositorio = servidor.repositorio;
    expect(await repositorio.temConta(), isFalse);
    await expectLater(repositorio.carregar(), _erro(MotivoDoErro.semLogin));

    expect(await repositorio.entrarNaSteam(), isTrue);
    expect(await repositorio.temConta(), isTrue);
    expect((await repositorio.carregar()).perfil.nome, 'Téo Teste');

    await repositorio.sair();
    expect(await repositorio.temConta(), isFalse);
  });

  test('desistir do login não é erro, ser recusado é', () async {
    final servidor = ServidorFalso(contaLigada: false)..desistirDoLogin = true;
    expect(await servidor.repositorio.entrarNaSteam(), isFalse);

    servidor
      ..desistirDoLogin = false
      ..loginRecusado = true;
    await expectLater(
      servidor.repositorio.entrarNaSteam(),
      _erro(MotivoDoErro.falha),
    );
    expect(await servidor.repositorio.temConta(), isFalse);
  });

  test('lê jogos, conquistas e desejos', () async {
    final biblioteca = await ServidorFalso().repositorio.carregar();
    expect(biblioteca.perfil.pontosPorPlataforma, {Plataforma.steam: 245});
    expect(biblioteca.perfil.conquistas, 4);
    expect(biblioteca.recentes.single.jogo, 'Gato Quântico');

    final cacada = biblioteca.cacadas.single;
    expect((cacada.jogo, cacada.pontos), ('10', 60));
    expect(cacada.conquistas.single.comoGanhar, 'Olhe');

    final [gato, paisagem, fila] = biblioteca.jogos;
    expect(gato.horas, 2);
    // Não dá para saber se saiu em outras lojas.
    expect(gato.exclusivo, isFalse);
    final progresso = gato.edicaoPrincipal.progresso!;
    expect((progresso.ganhas, progresso.total), (4, 5));
    expect(progresso.conquistas.map((c) => c.raridade), Raridade.values);
    expect(paisagem.horas, 0);
    expect(paisagem.edicaoPrincipal.progresso!.semConquistas, isTrue);
    expect(fila.horas, isNull);

    final [desconto, cheio, gratis, emBreve] = biblioteca.desejos;
    expect(desconto.melhorOferta.desconto, 75);
    expect(cheio.emPromocao, isFalse);
    expect(gratis.melhorOferta.centavos, 0);
    expect((emBreve.emBreve, emBreve.melhorOferta.centavos), (true, null));
  });

  test('explica por que não deu para ler', () async {
    final servidor = ServidorFalso();
    final repositorio = servidor.repositorio;
    for (final (codigo, status, motivo) in [
      ('sem_login', 401, MotivoDoErro.semLogin),
      ('perfil_privado', 403, MotivoDoErro.perfilPrivado),
      ('steam_fora_do_ar', 502, MotivoDoErro.falha),
      ('muitos_pedidos', 429, MotivoDoErro.falha),
    ]) {
      servidor.erros['/biblioteca'] = (status, codigo);
      await expectLater(
        repositorio.carregar(),
        throwsA(
          isA<ErroDeDados>()
              .having((e) => e.motivo, 'motivo', motivo)
              .having((e) => e.mensagem, 'mensagem', 'Mensagem de $codigo.'),
        ),
      );
    }
    servidor.semInternet = true;
    await expectLater(repositorio.carregar(), _erro(MotivoDoErro.falha));
  });

  group('estado com conta de verdade', () {
    late ServidorFalso servidor;
    late EstadoDoApp estado;
    setUp(() async {
      servidor = ServidorFalso();
      estado = EstadoDoApp(servidor.repositorio);
      await estado.atualizar();
    });

    test('atualizar mantém o que a pessoa fez no app', () async {
      estado
        ..adicionarAMao('Jogo da Epic', Plataforma.epic)
        ..adicionarAMao('gato quântico', Plataforma.playstation)
        ..publicarReview(
          const Review(
            autor: 'Téo Teste',
            nivelDoAutor: 3,
            jogo: 'Gato Quântico',
            plataforma: Plataforma.steam,
            nota: 5,
            texto: 'Miau.',
            minha: true,
          ),
        );
      final id = estado.jogos.first.id;
      await estado.atualizar();

      expect(estado.jogos, hasLength(4));
      expect(estado.jogos.first.id, id);
      expect(estado.jogo('10')!.estaEm(Plataforma.playstation), isTrue);
      expect(estado.reviews().single.texto, 'Miau.');
      // O jogo da Steam continua na lista ao tirar a edição à mão.
      estado.removerAMao(estado.jogo('10')!, Plataforma.playstation);
      expect(estado.jogo('10')!.edicoes, hasLength(1));
    });

    test('se falhar, mantém os dados e avisa', () async {
      servidor.semInternet = true;
      await estado.atualizar();
      expect(estado.erro, isNotNull);
      expect(estado.esperando, isFalse);
      expect(estado.jogos, hasLength(3));
      expect(estado.conta(Plataforma.steam)!.vencida, isFalse);

      servidor
        ..semInternet = false
        ..erros['/desejos'] = (401, 'sem_login');
      await estado.atualizar();
      expect(estado.conta(Plataforma.steam)!.vencida, isTrue);

      servidor.erros.clear();
      await estado.atualizar();
      expect(estado.erro, isNull);
      expect(estado.conta(Plataforma.steam)!.vencida, isFalse);
    });

    test('detalhes vêm uma vez e sobrevivem à atualização', () async {
      List<String> faltam() => [
        for (final c in estado.jogo('10')!.edicaoPrincipal.progresso!.faltam)
          c.nome,
      ];
      await estado.detalhar('10');
      await estado.detalhar('10');
      expect(servidor.pedidos.where((p) => p == '/jogos/10'), hasLength(1));
      expect(estado.jogo('10')!.ficha!.resumo, 'Aventura, 2021');
      expect(faltam(), ['Observador']);

      ((servidor.conta['jogos'] as List).first['conquistas'] as List).add({
        'nome': 'Observador',
        'raridade': 'rara',
      });
      await estado.atualizar();
      expect(estado.jogo('10')!.ficha!.resumo, 'Aventura, 2021');
      expect(faltam(), isEmpty);
    });

    test('sair apaga tudo, até o que ainda estava chegando', () async {
      final leitura = estado.atualizar();
      await estado.sair();
      await leitura;
      expect(estado.temConta, isFalse);
      expect(estado.jogos, isEmpty);
      expect(estado.nivel.numero, 1);
      expect(estado.conta(Plataforma.steam), isNull);
    });
  });
}
