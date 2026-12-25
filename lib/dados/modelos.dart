import 'package:flutter/foundation.dart';

enum Plataforma {
  steam('Steam', 'na'),
  playstation('PlayStation', 'no'),
  xbox('Xbox', 'no'),
  epic('Epic', 'na');

  const Plataforma(this.nome, this._preposicao);

  final String nome;
  final String _preposicao;

  /// "na Steam", "no Xbox".
  String get onde => '$_preposicao $nome';

  /// Para botões de compra, em que PlayStation é a loja: "na PlayStation".
  String get naLoja => this == xbox ? 'no $nome' : 'na $nome';

  String get logo => 'assets/plataformas/$name.svg';
}

/// Faixas de raridade e quanto cada conquista vale no nível.
enum Raridade {
  ultraRara('Ultra rara', 'até 5% dos jogadores', 150),
  rara('Rara', 'de 5% a 20%', 60),
  incomum('Incomum', 'de 20% a 50%', 25),
  comum('Comum', 'mais de 50%', 10);

  const Raridade(this.nome, this.faixa, this.pontos);

  final String nome;
  final String faixa;
  final int pontos;
}

@immutable
class Conquista {
  const Conquista(this.nome, this.raridade, {this.comoGanhar});

  final String nome;
  final Raridade raridade;
  final String? comoGanhar;
}

/// O que a pessoa já fez em um jogo dentro de uma plataforma.
@immutable
class Progresso {
  const Progresso({
    required this.ganhas,
    required this.total,
    this.conquistas = const [],
    this.faltam = const [],
  });

  final int ganhas;
  final int total;
  final List<Conquista> conquistas;
  final List<Conquista> faltam;

  double get fracao => total == 0 ? 0 : ganhas / total;
  int get porcento => (fracao * 100).round();
}

/// O jogo em uma plataforma. Sem [progresso], a pessoa não tem o jogo nela.
@immutable
class Edicao {
  const Edicao(this.plataforma, [this.progresso]);

  final Plataforma plataforma;
  final Progresso? progresso;
}

@immutable
class Jogo {
  const Jogo({
    required this.id,
    required this.nome,
    required this.genero,
    required this.ano,
    required this.descricao,
    required this.horas,
    required this.edicoes,
    required this.capa,
    this.cena,
    this.nota,
  });

  final String id;
  final String nome;
  final String genero;
  final int ano;
  final String descricao;
  final int horas;
  final List<Edicao> edicoes;
  final String capa;

  /// Imagem larga do topo da página do jogo. Sem ela, usa a [capa].
  final String? cena;

  /// Média das reviews, de 1 a 5. Nula enquanto ninguém avaliou.
  final double? nota;

  bool get exclusivo => edicoes.length == 1;

  Iterable<Edicao> get minhasEdicoes =>
      edicoes.where((e) => e.progresso != null);

  /// A edição em que a pessoa está mais perto de completar o jogo.
  Edicao get edicaoPrincipal => minhasEdicoes.reduce(
    (a, b) => b.progresso!.fracao > a.progresso!.fracao ? b : a,
  );

  bool estaEm(Plataforma plataforma) =>
      minhasEdicoes.any((e) => e.plataforma == plataforma);

  /// A mesma conquista em duas plataformas conta pontos uma vez só. Devolve a
  /// plataforma que já pontuou por [conquista] antes de [edicao], se houver.
  Plataforma? jaContouEm(Edicao edicao, Conquista conquista) {
    for (final outra in minhasEdicoes) {
      if (outra.plataforma == edicao.plataforma) return null;
      final repetida = outra.progresso!.conquistas.any(
        (c) => c.nome == conquista.nome,
      );
      if (repetida) return outra.plataforma;
    }
    return null;
  }
}

@immutable
class ConquistaRecente {
  const ConquistaRecente(this.conquista, this.jogo, this.plataforma);

  final Conquista conquista;
  final String jogo;
  final Plataforma plataforma;
}

@immutable
class Oferta {
  const Oferta(this.plataforma, this.centavos, this.link, {this.centavosAntes});

  final Plataforma plataforma;
  final int centavos;
  final Uri link;

  /// Preço cheio, quando a loja está em promoção.
  final int? centavosAntes;

  int? get desconto => centavosAntes == null
      ? null
      : (100 - centavos * 100 / centavosAntes!).round();
}

@immutable
class Desejo {
  const Desejo({
    required this.nome,
    required this.capa,
    required this.melhorOferta,
    this.outrasOfertas = const [],
  });

  final String nome;
  final String capa;
  final Oferta melhorOferta;
  final List<Oferta> outrasOfertas;

  bool get emPromocao => melhorOferta.desconto != null;
}

@immutable
class Review {
  const Review({
    required this.autor,
    required this.nivelDoAutor,
    required this.jogo,
    required this.capa,
    required this.plataforma,
    required this.horas,
    required this.nota,
    required this.texto,
    this.uteis = 0,
    this.minha = false,
    this.spoiler = false,
    this.destaque = false,
  });

  final String autor;
  final int nivelDoAutor;
  final String jogo;
  final String capa;
  final Plataforma plataforma;
  final int horas;

  /// De 1 a 5 patas.
  final int nota;
  final String texto;
  final int uteis;
  final bool minha;
  final bool spoiler;

  /// "Review do Raccoon": fica fixa no topo. Só o criador do app pode marcar,
  /// e quem confere isso, quando existir servidor, tem que ser o servidor.
  final bool destaque;
}

@immutable
class ContaLigada {
  const ContaLigada(this.plataforma, this.situacao, {this.vencida = false});

  final Plataforma plataforma;
  final String situacao;

  /// O acesso venceu: os pontos ficam salvos, mas é preciso reconectar.
  final bool vencida;
}

@immutable
class Perfil {
  const Perfil({
    required this.nome,
    required this.criador,
    required this.pontosPorPlataforma,
    required this.conquistasPorRaridade,
  });

  final String nome;

  /// Dono do app, o único que pode destacar a própria review.
  final bool criador;
  final Map<Plataforma, int> pontosPorPlataforma;
  final Map<Raridade, int> conquistasPorRaridade;

  int get pontos => pontosPorPlataforma.values.fold(0, (a, b) => a + b);
  int get conquistas => conquistasPorRaridade.values.fold(0, (a, b) => a + b);
}

/// Tudo o que as telas precisam mostrar.
@immutable
class Biblioteca {
  const Biblioteca({
    required this.perfil,
    required this.jogos,
    required this.recentes,
    required this.desejos,
    required this.reviews,
    required this.contas,
  });

  final Perfil perfil;
  final List<Jogo> jogos;
  final List<ConquistaRecente> recentes;
  final List<Desejo> desejos;
  final List<Review> reviews;
  final List<ContaLigada> contas;
}
