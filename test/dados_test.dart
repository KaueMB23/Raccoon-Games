import 'package:flutter_test/flutter_test.dart';
import 'package:raccoon_games/dados/estado.dart';
import 'package:raccoon_games/dados/exemplo.dart';
import 'package:raccoon_games/dados/formatos.dart';
import 'package:raccoon_games/dados/modelos.dart';
import 'package:raccoon_games/dados/nivel.dart';

void main() {
  group('nível', () {
    test('começa no 1 e sobe ao completar 36 x N pontos', () {
      expect(Nivel.dosPontos(0).numero, 1);
      expect(Nivel.dosPontos(35).numero, 1);
      expect(Nivel.dosPontos(36).numero, 2);
      expect(Nivel.dosPontos(36 + 71).numero, 2);
      expect(Nivel.dosPontos(36 + 72).numero, 3);
    });

    test('depois do nível 30 cada nível pede só 2 pontos a mais', () {
      expect(Nivel.custoDoNivel(30), 1080);
      expect(Nivel.custoDoNivel(31), 1082);
      for (final (nivel, total) in [
        (28, 13608),
        (40, 26550),
        (100, 96090),
        (140, 146450),
      ]) {
        expect(Nivel.dosPontos(total).numero, nivel);
        expect(Nivel.dosPontos(total - 1).numero, nivel - 1);
      }
    });

    test('13.270 pontos dão nível 27, faltando 338', () {
      final nivel = Nivel.dosPontos(13270);
      expect(nivel.numero, 27);
      expect(nivel.custo, 972);
      expect(nivel.faltam, 338);
      expect(nivel.progresso, closeTo(.652, .001));
    });
  });

  test('o rank muda a cada 20 níveis e para na Lenda', () {
    for (final (nivel, rank) in [
      (1, Rank.filhote),
      (19, Rank.filhote),
      (20, Rank.farejador),
      (59, Rank.explorador),
      (139, Rank.mestre),
      (140, Rank.lenda),
      (500, Rank.lenda),
    ]) {
      expect(Rank.doNivel(nivel), rank, reason: 'nível $nivel');
    }
    expect(
      [for (final rank in Rank.values) rank.faixa],
      [
        '1 a 19',
        '20 a 39',
        '40 a 59',
        '60 a 79',
        '80 a 99',
        '100 a 119',
        '120 a 139',
        '140 ou mais',
      ],
    );
  });

  test('a mesma conquista em duas plataformas conta uma vez só', () async {
    final jogo = (await RepositorioExemplo().carregar()).jogos.first;
    final [steam, xbox] = jogo.minhasEdicoes.toList();
    Conquista em(Edicao e, String nome) =>
        e.progresso!.conquistas.firstWhere((c) => c.nome == nome);

    expect(jogo.jaContouEm(steam, em(steam, 'Primeira fuga')), isNull);
    expect(jogo.jaContouEm(xbox, em(xbox, 'Primeira fuga')), Plataforma.steam);
    expect(jogo.jaContouEm(xbox, em(xbox, 'Soneca')), isNull);
  });

  test('pontos por plataforma e por raridade somam o mesmo total', () async {
    final perfil = (await RepositorioExemplo().carregar()).perfil;
    final porRaridade = perfil.conquistasPorRaridade.entries.fold(
      0,
      (soma, e) => soma + e.key.pontos * e.value,
    );
    expect(porRaridade - perfil.pontosAcimaDoLimite, perfil.pontos);
  });

  test('junta os nomes das contas em uma frase', () {
    expect(emLista(['Steam']), 'Steam');
    expect(
      emLista(['Steam', 'Xbox', 'PlayStation']),
      'Steam, Xbox e PlayStation',
    );
  });

  test('só contas ligadas dão pontos', () async {
    final biblioteca = await RepositorioExemplo().carregar();
    expect(
      biblioteca.perfil.pontosPorPlataforma.keys,
      everyElement(isIn(Plataforma.comLigacao)),
    );
    for (final jogo in biblioteca.jogos) {
      for (final edicao in jogo.minhasEdicoes) {
        final plataforma = edicao.plataforma;
        expect(
          edicao.aMao ? plataforma.entraAMao : plataforma.temLigacao,
          isTrue,
          reason: jogo.nome,
        );
      }
    }
  });

  group('jogo adicionado à mão', () {
    late EstadoDoApp estado;
    setUp(() async {
      estado = EstadoDoApp(RepositorioExemplo());
      await estado.atualizar();
    });

    test('entra na lista sem mudar o nível', () {
      final nivel = estado.nivel.numero;
      expect(estado.adicionarAMao(' Jogo Novo ', Plataforma.epic), isTrue);
      final jogo = estado.jogos.first;
      expect(jogo.nome, 'Jogo Novo');
      expect(jogo.edicaoPrincipal.aMao, isTrue);
      expect(jogo.exclusivo, isFalse);
      expect(estado.quantosAMao(Plataforma.epic), 2);
      expect(estado.nivel.numero, nivel);
    });

    test('não repete e junta com o jogo que já existe', () {
      final antes = estado.jogos.length;
      expect(
        estado.adicionarAMao('ultima orbita', Plataforma.playstation),
        isFalse,
      );
      expect(
        estado.adicionarAMao('noite no beco', Plataforma.playstation),
        isTrue,
      );
      expect(estado.jogos, hasLength(antes));
      expect(estado.jogos.first.edicoes, hasLength(3));
      expect(estado.jogos.first.estaEm(Plataforma.playstation), isTrue);
    });

    test('ao tirar da lista, só some se não houver outra edição', () {
      final ferrugem = estado.jogo('ferrugem')!;
      estado.removerAMao(ferrugem, Plataforma.playstation);
      expect(estado.jogo('ferrugem')!.estaEm(Plataforma.playstation), isFalse);
      expect(estado.jogo('ferrugem')!.edicoes, hasLength(3));

      final orbita = estado.jogo('ultima-orbita')!;
      estado.removerAMao(orbita, Plataforma.playstation);
      expect(estado.jogo('ultima-orbita'), isNull);
    });
  });

  test('publicar de novo o mesmo jogo troca a review antiga', () async {
    final estado = EstadoDoApp(RepositorioExemplo());
    await estado.atualizar();
    final antes = estado.reviews().length;
    final beco = estado.jogos.first;
    Review nova(Jogo jogo) => Review(
      autor: 'Raccoon',
      nivelDoAutor: 27,
      jogo: jogo.nome,
      capa: jogo.capa,
      plataforma: Plataforma.steam,
      horas: 1,
      nota: 2,
      texto: 'Mudei de ideia.',
      minha: true,
    );

    estado.publicarReview(nova(beco));
    expect(estado.reviews(), hasLength(antes));
    expect(estado.minhaReviewDe(beco)!.nota, 2);

    estado.publicarReview(nova(estado.jogos[1]));
    expect(estado.reviews(), hasLength(antes + 1));
  });

  test('formatos brasileiros', () {
    expect(milhar(950), '950');
    expect(milhar(13270), '13.270');
    expect(milhar(1234567), '1.234.567');
    expect(reais(4495), r'R$ 44,95');
    expect(reais(129905), r'R$ 1.299,05');
    expect(umaCasa(4.2), '4,2');
    expect(tempoDeJogo(0), 'Menos de 1 h');
    expect(tempoDeJogo(1234), '1.234 h');
    expect(horario(DateTime(2026, 1, 1, 2, 5)), '02:05');
    expect(paraBusca(' ÚLTIMA Órbita'), 'ultima orbita');
  });
}
