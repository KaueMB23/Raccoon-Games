import 'dart:async';

import 'package:flutter/foundation.dart';

import 'modelos.dart';
import 'repositorio.dart';

/// As reviews dos outros, lidas do servidor aos poucos: todas ou as de um jogo.
class ListaDeReviews extends ChangeNotifier {
  ListaDeReviews(this._repositorio, {this.jogo = ''});

  final Repositorio _repositorio;

  /// O nome do jogo. Vazio quando a lista é de todos.
  final String jogo;

  List<Review> _reviews = const [];
  bool _temMais = false;
  double? _media;
  int _quantas = 0;

  bool _velha = true;
  bool _carregou = false;
  bool _buscando = false;
  ErroDeDados? _erro;

  /// Muda a cada leitura, para ignorar a resposta de uma que ficou para trás.
  int _leitura = 0;

  List<Review> get reviews => _reviews;
  bool get temMais => _temMais;

  /// Média das notas do [jogo], de 1 a 5. Nula se ninguém avaliou.
  double? get media => _media;

  /// Quantas pessoas avaliaram o [jogo].
  int get quantas => _quantas;
  bool get carregou => _carregou;
  bool get buscando => _buscando;

  /// Por que a última leitura não deu certo.
  ErroDeDados? get erro => _erro;

  /// Alguma coisa pode ter mudado: a próxima tela que mostrar a lista a lê de
  /// novo.
  void envelhecer() => _velha = true;

  /// Tira uma review daqui, sem precisar ler tudo de novo.
  void tirar(String id) => _reviews = [
    for (final review in _reviews)
      if (review.id != id) review,
  ];

  /// Lê a lista se ela envelheceu. Quem escuta só é avisado depois, então dá
  /// para chamar ao desenhar uma tela.
  void conferir() {
    if (!_velha) return;
    _velha = false;
    unawaited(_ler(0));
  }

  Future<void> verMais() async {
    if (_buscando) return;
    final leitura = _ler(_reviews.length);
    notifyListeners();
    await leitura;
  }

  /// Tenta de novo depois de um erro.
  Future<void> tentarDeNovo() async {
    if (_buscando) return;
    final leitura = _ler(0);
    notifyListeners();
    await leitura;
  }

  /// Não avisa mais ninguém, mesmo que uma resposta ainda esteja a caminho.
  void largar() => _leitura++;

  Future<void> _ler(int pular) async {
    final leitura = ++_leitura;
    _buscando = true;
    try {
      final pagina = await _repositorio.reviews(jogo: jogo, pular: pular);
      if (leitura != _leitura) return;
      final antes = pular == 0 ? const <Review>[] : _reviews;
      // Com uma review nova no começo, a página seguinte repete a última.
      final ids = {for (final review in antes) review.id};
      _reviews = [
        ...antes,
        for (final review in pagina.reviews)
          if (!ids.contains(review.id)) review,
      ];
      _temMais = pagina.temMais;
      _media = pagina.media;
      _quantas = pagina.quantas;
      _carregou = true;
      _erro = null;
    } on ErroDeDados catch (erro) {
      if (leitura != _leitura) return;
      _erro = erro;
    }
    _buscando = false;
    notifyListeners();
  }
}
