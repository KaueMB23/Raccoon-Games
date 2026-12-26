import 'package:flutter/foundation.dart';

import 'nivel.dart';

enum Plataforma {
  steam('Steam', 'na', temLigacao: true),
  playstation('PlayStation', 'no', temLigacao: true),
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
    this.platina = false,
    this.conquistas = const [],
    this.faltam = const [],
  });

  final int ganhas;
  final int total;

  /// Só no PlayStation. Ela pede tudo do jogo original, e a Sony soma no [total]
  /// os troféus de DLC e de outros conteúdos que chegaram depois.
  final bool platina;
  final List<Conquista> conquistas;
  final List<Conquista> faltam;

  /// Nem todo jogo tem conquistas.
  bool get semConquistas => total == 0;

  /// Ganhou todas as conquistas do jogo, ou a platina dele.
  bool get completo => platina || !semConquistas && ganhas >= total;

  /// O jogo está completo, mas ainda há troféus de conteúdo extra por ganhar.
  bool get faltaSoExtra => platina && ganhas < total;

  /// Quanto as conquistas valem juntas, sem contar o limite por jogo.
  int get pontos => conquistas.fold(0, (soma, c) => soma + c.raridade.pontos);

  double get fracao => completo
      ? 1
      : semConquistas
      ? 0
      : ganhas / total;
  int get porcento => (fracao * 100).round();

  Progresso comFaltam(List<Conquista> faltam) => Progresso(
    ganhas: ganhas,
    total: total,
    platina: platina,
    conquistas: conquistas,
    faltam: faltam,
  );
}

/// O jogo em uma plataforma.
///
/// Com [progresso], veio de uma conta ligada. Com [aMao], a pessoa mesma
/// adicionou. Sem nenhum dos dois, ela não tem o jogo nesta plataforma.
@immutable
class Edicao {
  const Edicao(this.plataforma, [this.progresso]) : aMao = false, id = null;

  /// Com o número do jogo nesta plataforma, para pedir os detalhes dele.
  const Edicao.daConta(this.plataforma, Progresso this.progresso, {this.id})
    : aMao = false;

  const Edicao.aMao(this.plataforma) : progresso = null, aMao = true, id = null;

  final Plataforma plataforma;

  /// Na Steam não vem, porque é o id do próprio [Jogo].
  final String? id;
  final Progresso? progresso;
  final bool aMao;

  bool get minha => aMao || progresso != null;
}

/// O que se sabe do jogo além do nome. Jogos adicionados à mão não têm.
@immutable
class Ficha {
  const Ficha({this.genero, this.ano, this.descricao});

  final String? genero;
  final int? ano;
  final String? descricao;

  /// "Aventura furtiva, 2024".
  String get resumo => [?genero, ?ano?.toString()].join(', ');
}

/// O que só é lido quando a pessoa abre o jogo.
@immutable
class Detalhes {
  const Detalhes({
    required this.plataforma,
    required this.ficha,
    this.cena,
    this.faltam = const [],
  });

  final Plataforma plataforma;
  final Ficha ficha;
  final String? cena;
  final List<Conquista> faltam;

  /// Tira de [faltam] as conquistas que a pessoa ganhou depois da leitura.
  Detalhes sem(Set<String> ganhas) => Detalhes(
    plataforma: plataforma,
    ficha: ficha,
    cena: cena,
    faltam: [
      for (final conquista in faltam)
        if (!ganhas.contains(conquista.nome)) conquista,
    ],
  );
}

@immutable
class Jogo {
  const Jogo({
    required this.id,
    required this.nome,
    required this.edicoes,
    this.edicoesCompletas = false,
    this.ficha,
    this.horas,
    this.capa,
    this.cena,
  });

  final String id;
  final String nome;
  final List<Edicao> edicoes;

  /// [edicoes] traz todas as plataformas em que o jogo saiu, e não só aquelas
  /// em que a pessoa o tem. A Steam não informa as outras lojas.
  final bool edicoesCompletas;
  final Ficha? ficha;

  /// Nulo quando a pessoa nunca jogou ou nenhuma conta informa. Zero é menos
  /// de uma hora.
  final int? horas;

  /// Desenho do app ou endereço na internet.
  final String? capa;

  /// Imagem larga do topo da página do jogo. Sem ela, usa a [capa].
  final String? cena;

  bool get exclusivo => edicoesCompletas && edicoes.length == 1;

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

  Jogo comEdicoes(List<Edicao> novas) => _copia(edicoes: novas);

  Jogo comDetalhes(Detalhes detalhes) => _copia(
    ficha: detalhes.ficha,
    cena: detalhes.cena,
    edicoes: [
      for (final e in edicoes)
        if (e.progresso case final progresso?
            when e.plataforma == detalhes.plataforma)
          Edicao.daConta(
            e.plataforma,
            progresso.comFaltam(detalhes.faltam),
            id: e.id,
          )
        else
          e,
    ],
  );

  Jogo _copia({List<Edicao>? edicoes, Ficha? ficha, String? cena}) => Jogo(
    id: id,
    nome: nome,
    edicoes: edicoes ?? this.edicoes,
    edicoesCompletas: edicoesCompletas,
    ficha: ficha ?? this.ficha,
    horas: horas,
    capa: capa,
    cena: cena ?? this.cena,
  );
}

@immutable
class ConquistaRecente {
  const ConquistaRecente(
    this.conquista,
    this.jogo,
    this.plataforma, {
    this.ganhaEm,
  });

  final Conquista conquista;
  final String jogo;
  final Plataforma plataforma;

  /// Sem ela, a conquista nunca vira aviso.
  final DateTime? ganhaEm;
}

/// Sugestão de conquistas que compensa tentar agora em um jogo.
@immutable
class Cacada {
  const Cacada({
    required this.jogo,
    required this.pontos,
    required this.conquistas,
  });

  /// O id do jogo.
  final String jogo;

  /// O que elas somam no nível. Perto do limite por jogo, é menos que a soma
  /// dos pontos de cada uma.
  final int pontos;
  final List<Conquista> conquistas;
}

@immutable
class Oferta {
  const Oferta(this.plataforma, this.centavos, this.link, {this.centavosAntes});

  final Plataforma plataforma;

  /// Zero é grátis. Nulo quando a loja ainda não mostra preço.
  final int? centavos;
  final Uri link;

  /// Preço cheio, quando a loja está em promoção.
  final int? centavosAntes;

  int? get desconto => switch ((centavos, centavosAntes)) {
    (final agora?, final antes?) => (100 - agora * 100 / antes).round(),
    _ => null,
  };
}

@immutable
class Desejo {
  const Desejo({
    required this.nome,
    required this.melhorOferta,
    this.capa,
    this.outrasOfertas = const [],
    this.emBreve = false,
  });

  final String nome;
  final String? capa;
  final Oferta melhorOferta;
  final List<Oferta> outrasOfertas;

  /// Ainda não foi lançado.
  final bool emBreve;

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
    this.id,
    this.idDoAutor,
    this.fotoDoAutor,
    this.capa,
    this.horas,
    this.ganhas,
    this.total,
    this.platina = false,
    this.uteis = 0,
    this.acheiUtil = false,
    this.minha = false,
    this.spoiler = false,
    this.destaque = false,
    this.escrita,
  });

  /// Só as dos outros têm. A da própria pessoa se acha pelo [jogo].
  final String? id;
  final String? idDoAutor;
  final String? fotoDoAutor;
  final String autor;
  final int nivelDoAutor;
  final String jogo;
  final String? capa;
  final Plataforma plataforma;
  final int? horas;

  /// Conquistas do autor no jogo quando ele escreveu, para dar peso à opinião.
  /// Nas dos outros, quem preenche é o servidor, com o que a loja informa.
  final int? ganhas;
  final int? total;
  final bool platina;

  /// O autor tinha todas as conquistas do jogo, ou a platina dele.
  bool get casoEncerrado => platina || ganhas != null && ganhas == total;

  /// De 1 a 5 patas.
  final int nota;
  final String texto;

  /// Quantas pessoas acharam útil.
  final int uteis;

  /// Quem usa este celular já tinha achado útil quando a lista foi lida.
  final bool acheiUtil;
  final bool minha;
  final bool spoiler;

  /// "Review do Raccoon": fica fixa no topo. Só o criador do app pode marcar, e
  /// é o servidor quem confere isso.
  final bool destaque;

  /// Quando foi publicada. Nula nas de antes da versão 0.5.0, que só a própria
  /// pessoa via e o servidor não mostra aos outros.
  final DateTime? escrita;

  Review comEscrita(DateTime escrita) => Review(
    id: id,
    idDoAutor: idDoAutor,
    fotoDoAutor: fotoDoAutor,
    autor: autor,
    nivelDoAutor: nivelDoAutor,
    jogo: jogo,
    capa: capa,
    plataforma: plataforma,
    horas: horas,
    ganhas: ganhas,
    total: total,
    platina: platina,
    nota: nota,
    texto: texto,
    uteis: uteis,
    acheiUtil: acheiUtil,
    minha: minha,
    spoiler: spoiler,
    destaque: destaque,
    escrita: escrita,
  );
}

/// Um pedaço da lista de reviews dos outros.
@immutable
class PaginaDeReviews {
  const PaginaDeReviews({
    required this.reviews,
    this.temMais = false,
    this.media,
    this.quantas = 0,
  });

  final List<Review> reviews;
  final bool temMais;

  /// Média de 1 a 5 e quantas pessoas avaliaram, contando a da própria pessoa.
  /// Só vêm quando se pede um jogo, e a média é nula se ninguém avaliou.
  final double? media;
  final int quantas;
}

/// Por que alguém denunciou uma review. São os mesmos do servidor, em
/// servidor/src/pessoas.ts.
enum MotivoDaDenuncia {
  ofensa('Ofensa ou ataque'),
  propaganda('Propaganda ou golpe'),
  spoiler('Spoiler sem aviso'),
  outro('Outro motivo');

  const MotivoDaDenuncia(this.nome);

  final String nome;
}

/// Uma review denunciada, como quem criou o app a vê.
@immutable
class Denuncia {
  const Denuncia(this.review, {required this.motivos, this.tirada = false});

  final Review review;

  /// Quantas pessoas deram cada motivo. O servidor não diz quem elas são.
  final Map<MotivoDaDenuncia, int> motivos;

  /// Já saiu do ar.
  final bool tirada;
}

@immutable
class ContaLigada {
  const ContaLigada(
    this.plataforma,
    this.situacao, {
    this.vencida = false,
    this.chegando = false,
  });

  final Plataforma plataforma;
  final String situacao;

  /// O acesso venceu: os pontos ficam salvos, mas é preciso reconectar.
  final bool vencida;

  /// O servidor ainda está lendo os jogos dela pela primeira vez.
  final bool chegando;
}

@immutable
class Perfil {
  const Perfil({
    required this.nome,
    this.foto,
    this.criador = false,
    this.pontosPorPlataforma = const {},
    this.pontosAcimaDoLimite = 0,
    this.conquistasPorRaridade = const {},
  });

  final String nome;

  /// Endereço da foto da conta. Sem ela, aparece o guaxinim.
  final String? foto;

  /// Dono do app, o único que pode destacar a própria review.
  final bool criador;

  /// Só entram plataformas com ligação.
  final Map<Plataforma, int> pontosPorPlataforma;

  /// O que ficou de fora de [pontos] por passar do limite por jogo.
  final int pontosAcimaDoLimite;
  final Map<Raridade, int> conquistasPorRaridade;

  int get pontos => pontosPorPlataforma.values.fold(0, (a, b) => a + b);
  int get conquistas => conquistasPorRaridade.values.fold(0, (a, b) => a + b);
}

/// Como a amizade com outra pessoa está. Os nomes são os que o servidor manda.
enum Relacao {
  nenhuma,

  /// Esta pessoa pediu, e a outra ainda não respondeu.
  enviado,

  /// A outra pediu e espera uma resposta.
  recebido,
  amigos,
}

/// Outra pessoa que usa o app.
@immutable
class Pessoa {
  const Pessoa({
    required this.id,
    required this.nome,
    this.foto,
    required this.pontos,
    required this.conquistas,
    required this.casos,
    this.relacao = Relacao.nenhuma,
    this.mostraJogos = false,
  });

  final String id;
  final String nome;
  final String? foto;
  final int pontos;
  final int conquistas;

  /// Jogos com todas as conquistas ou com a platina.
  final int casos;
  final Relacao relacao;

  /// São amigos ou o perfil dela é público.
  final bool mostraJogos;

  int get nivel => Nivel.dosPontos(pontos).numero;

  Pessoa semRelacao() => com(Relacao.nenhuma, mostraJogos: false);

  Pessoa com(Relacao relacao, {required bool mostraJogos}) => Pessoa(
    id: id,
    nome: nome,
    foto: foto,
    pontos: pontos,
    conquistas: conquistas,
    casos: casos,
    relacao: relacao,
    mostraJogos: mostraJogos,
  );
}

/// Amigos e pedidos de quem usa este celular.
@immutable
class Circulo {
  const Circulo({
    required this.pessoas,
    this.bloqueadas = const [],
    required this.perfilPublico,
  });

  final List<Pessoa> pessoas;

  /// Quem esta pessoa bloqueou. Um não acha mais o outro no app.
  final List<Pessoa> bloqueadas;
  final bool perfilPublico;
}

/// Tudo o que as telas precisam mostrar.
@immutable
class Biblioteca {
  const Biblioteca({
    required this.perfil,
    this.jogos = const [],
    this.recentes = const [],
    this.cacadas = const [],
    this.desejos = const [],
    this.contas = const [],
  });

  /// O app de quem ainda não ligou nenhuma conta.
  static const vazia = Biblioteca(perfil: Perfil(nome: 'Visitante'));

  final Perfil perfil;
  final List<Jogo> jogos;
  final List<ConquistaRecente> recentes;

  /// Do jogo aberto há menos tempo para o mais antigo.
  final List<Cacada> cacadas;
  final List<Desejo> desejos;
  final List<ContaLigada> contas;
}
