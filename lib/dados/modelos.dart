import 'package:flutter/foundation.dart';

enum Plataforma {
  steam('Steam', 'na', temLigacao: true),
  playstation('PlayStation', 'no', temLigacao: false),
  xbox('Xbox', 'no', temLigacao: true),
  epic('Epic', 'na', temLigacao: false);

  const Plataforma(this.nome, this._preposicao, {required this.temLigacao});

  final String nome;
  final String _preposicao;

  /// O app lê jogos e conquistas da conta. Nas outras plataformas a pessoa
  /// adiciona os jogos à mão, e eles não dão pontos de nível.
  final bool temLigacao;

  static final comLigacao = values.where((p) => p.temLigacao).toList();
  static final semLigacao = values.where((p) => !p.temLigacao).toList();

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

/// O jogo em uma plataforma.
///
/// Com [progresso], veio de uma conta ligada. Com [aMao], a pessoa mesma
/// adicionou. Sem nenhum dos dois, ela não tem o jogo nesta plataforma.
@immutable
class Edicao {
  const Edicao(this.plataforma, [this.progresso]) : aMao = false;

  const Edicao.aMao(this.plataforma) : progresso = null, aMao = true;

  final Plataforma plataforma;
  final Progresso? progresso;
  final bool aMao;

  bool get minha => aMao || progresso != null;
}

/// O que se sabe do jogo além do nome. Jogos adicionados à mão não têm.
@immutable
class Ficha {
  const Ficha({
    required this.genero,
    required this.ano,
    required this.descricao,
  });

  final String genero;
  final int ano;
  final String descricao;
}

@immutable
class Jogo {
  const Jogo({
    required this.id,
    required this.nome,
    required this.edicoes,
    this.ficha,
    this.horas,
    this.capa,
    this.cena,
    this.nota,
  });

  final String id;
  final String nome;
  final List<Edicao> edicoes;
  final Ficha? ficha;

  /// Nulo quando nenhuma conta ligada informa o tempo de jogo.
  final int? horas;
  final String? capa;

  /// Imagem larga do topo da página do jogo. Sem ela, usa a [capa].
  final String? cena;

  /// Média das reviews, de 1 a 5. Nula enquanto ninguém avaliou.
  final double? nota;

  /// Sem [ficha] não dá para saber se o jogo também saiu em outro lugar.
  bool get exclusivo => ficha != null && edicoes.length == 1;

  Iterable<Edicao> get minhasEdicoes => edicoes.where((e) => e.minha);

  /// A edição em que a pessoa está mais perto de completar o jogo.
  Edicao get edicaoPrincipal => minhasEdicoes.reduce(
    (a, b) => (b.progresso?.fracao ?? -1) > (a.progresso?.fracao ?? -1) ? b : a,
  );

  bool estaEm(Plataforma plataforma) =>
      minhasEdicoes.any((e) => e.plataforma == plataforma);

  /// A mesma conquista em duas plataformas conta pontos uma vez só. Devolve a
  /// plataforma que já pontuou por [conquista] antes de [edicao], se houver.
  Plataforma? jaContouEm(Edicao edicao, Conquista conquista) {
    for (final outra in minhasEdicoes) {
      if (outra.plataforma == edicao.plataforma) return null;
      final repetida =
          outra.progresso?.conquistas.any((c) => c.nome == conquista.nome) ??
          false;
      if (repetida) return outra.plataforma;
    }
    return null;
  }

  Jogo comEdicoes(List<Edicao> novas) => Jogo(
    id: id,
    nome: nome,
    edicoes: novas,
    ficha: ficha,
    horas: horas,
    capa: capa,
    cena: cena,
    nota: nota,
  );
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
    required this.plataforma,
    required this.nota,
    required this.texto,
    this.capa,
    this.horas,
    this.uteis = 0,
    this.minha = false,
    this.spoiler = false,
    this.destaque = false,
  });

  final String autor;
  final int nivelDoAutor;
  final String jogo;
  final String? capa;
  final Plataforma plataforma;
  final int? horas;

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

  /// Só entram plataformas com ligação.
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
