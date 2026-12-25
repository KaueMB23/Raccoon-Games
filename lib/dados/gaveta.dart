import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'modelos.dart';

/// Guarda neste celular o que a pessoa fez no app: os jogos adicionados à mão e
/// as reviews dela. Nada disso vai para o servidor.
class Gaveta {
  Gaveta(this._preferencias);

  static const _chave = 'feito_no_app';

  final SharedPreferencesAsync _preferencias;

  Future<void> guardar(List<Jogo> jogos, List<Review> reviews) =>
      _preferencias.setString(
        _chave,
        jsonEncode({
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
        }),
      );

  /// Se o que foi guardado não puder ser lido, o app abre sem ele em vez de
  /// travar.
  Future<(List<Jogo>, List<Review>)> abrir() async {
    final texto = await _preferencias.getString(_chave);
    if (texto == null) return (const <Jogo>[], const <Review>[]);
    try {
      final {'jogos': List jogos, 'reviews': List reviews} =
          jsonDecode(texto) as Map;
      return (
        [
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
        [for (final review in reviews) _paraReview(review as Map)],
      );
    } on Object {
      return (const <Jogo>[], const <Review>[]);
    }
  }

  static Map<String, Object?> _deReview(Review review) => {
    'autor': review.autor,
    'nivelDoAutor': review.nivelDoAutor,
    'jogo': review.jogo,
    'capa': review.capa,
    'plataforma': review.plataforma.name,
    'horas': review.horas,
    'ganhas': review.ganhas,
    'total': review.total,
    'nota': review.nota,
    'texto': review.texto,
    'spoiler': review.spoiler,
    'destaque': review.destaque,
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
    nota: review['nota'] as int,
    texto: review['texto'] as String,
    spoiler: review['spoiler'] as bool,
    destaque: review['destaque'] as bool,
    minha: true,
  );
}
