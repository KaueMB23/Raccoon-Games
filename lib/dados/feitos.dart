import 'package:flutter/foundation.dart';

import 'modelos.dart';

/// O que a pessoa fez no app: os jogos adicionados à mão e as reviews dela.
///
/// Vai do mesmo jeito para a gaveta do celular e para a conta dela no servidor.
/// Os nomes dos campos não podem mudar, senão o que já foi guardado se perde.
@immutable
class Feitos {
  const Feitos({this.jogos = const [], this.reviews = const []});

  /// Falha se [json] não tiver o formato certo.
  factory Feitos.deJson(Map json) {
    final {'jogos': List jogos, 'reviews': List reviews} = json;
    return Feitos(
      jogos: [
        for (final jogo in jogos)
          Jogo(
            id: jogo['id'] as String,
            nome: jogo['nome'] as String,
            edicoes: [
              for (final nome in jogo['plataformas'] as List)
                Edicao.aMao(Plataforma.values.byName(nome as String)),
            ],
          ),
      ],
      reviews: [for (final review in reviews) _paraReview(review as Map)],
    );
  }

  final List<Jogo> jogos;
  final List<Review> reviews;

  bool get vazio => jogos.isEmpty && reviews.isEmpty;

  /// Acrescenta o que só existe em [outros]. No mesmo jogo, fica a review daqui.
  Feitos comOsDe(Feitos outros) => Feitos(
    jogos: [...jogos, ...outros.jogos],
    reviews: [
      ...reviews,
      for (final review in outros.reviews)
        if (!reviews.any((r) => r.jogo == review.jogo)) review,
    ],
  );

  Map<String, Object?> paraJson() => {
    'jogos': [
      for (final jogo in jogos)
        {
          'id': jogo.id,
          'nome': jogo.nome,
          'plataformas': [
            for (final edicao in jogo.edicoes)
              if (edicao.aMao) edicao.plataforma.name,
          ],
        },
    ],
    'reviews': [for (final review in reviews) _deReview(review)],
  };

  static Map<String, Object?> _deReview(Review review) => {
    'autor': review.autor,
    'nivelDoAutor': review.nivelDoAutor,
    'jogo': review.jogo,
    'capa': review.capa,
    'plataforma': review.plataforma.name,
    'horas': review.horas,
    'ganhas': review.ganhas,
    'total': review.total,
    // Só quando há. O servidor publica de novo a review que mudar em algo.
    if (review.platina) 'platina': true,
    'nota': review.nota,
    'texto': review.texto,
    'spoiler': review.spoiler,
    'destaque': review.destaque,
    'escrita': review.escrita?.millisecondsSinceEpoch,
  };

  static Review _paraReview(Map review) => Review(
    autor: review['autor'] as String,
    nivelDoAutor: review['nivelDoAutor'] as int,
    jogo: review['jogo'] as String,
    capa: review['capa'] as String?,
    plataforma: Plataforma.values.byName(review['plataforma'] as String),
    horas: review['horas'] as int?,
    ganhas: review['ganhas'] as int?,
    total: review['total'] as int?,
    platina: review['platina'] as bool? ?? false,
    nota: review['nota'] as int,
    texto: review['texto'] as String,
    spoiler: review['spoiler'] as bool,
    destaque: review['destaque'] as bool,
    escrita: switch (review['escrita']) {
      final int escrita => DateTime.fromMillisecondsSinceEpoch(escrita),
      _ => null,
    },
    minha: true,
  );
}
