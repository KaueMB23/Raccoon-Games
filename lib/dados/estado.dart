import 'package:material_ui/material_ui.dart';

import 'modelos.dart';
import 'nivel.dart';

/// Dados carregados mais o que a pessoa muda usando o app.
class EstadoDoApp extends ChangeNotifier {
  EstadoDoApp(Biblioteca biblioteca)
    : perfil = biblioteca.perfil,
      nivel = Nivel.dosPontos(biblioteca.perfil.pontos),
      jogos = biblioteca.jogos,
      recentes = biblioteca.recentes,
      desejos = biblioteca.desejos,
      _reviews = [...biblioteca.reviews],
      _contas = [...biblioteca.contas];

  final Perfil perfil;
  final Nivel nivel;
  final List<Jogo> jogos;
  final List<ConquistaRecente> recentes;
  final List<Desejo> desejos;
  final List<Review> _reviews;
  final List<ContaLigada> _contas;
  final _uteis = <Review>{};

  bool _avisarPromocao = true;
  bool _avisarNivel = true;

  static EstadoDoApp of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EscopoDoEstado>()!.notifier!;

  Jogo? jogo(String? id) {
    for (final jogo in jogos) {
      if (jogo.id == id) return jogo;
    }
    return null;
  }

  /// O jogo incompleto mais perto do fim.
  Jogo? get quaseCompleto {
    Jogo? melhor;
    for (final jogo in jogos) {
      final fracao = jogo.edicaoPrincipal.progresso!.fracao;
      if (fracao >= 1) continue;
      if (melhor == null || fracao > melhor.edicaoPrincipal.progresso!.fracao) {
        melhor = jogo;
      }
    }
    return melhor;
  }

  /// A "Review do Raccoon" sempre vem primeiro.
  List<Review> get reviews => [
    ..._reviews.where((r) => r.destaque),
    ..._reviews.where((r) => !r.destaque),
  ];

  Review? minhaReviewDe(Jogo jogo) {
    for (final review in _reviews) {
      if (review.minha && review.jogo == jogo.nome) return review;
    }
    return null;
  }

  /// Publica a review, no lugar da anterior se a pessoa já avaliou o jogo.
  void publicarReview(Review review) {
    final antiga = _reviews.indexWhere((r) => r.minha && r.jogo == review.jogo);
    if (antiga < 0) {
      _reviews.insert(0, review);
    } else {
      _reviews[antiga] = review;
    }
    notifyListeners();
  }

  bool achouUtil(Review review) => _uteis.contains(review);

  void alternarUtil(Review review) {
    if (!_uteis.remove(review)) _uteis.add(review);
    notifyListeners();
  }

  List<ContaLigada> get contas => List.unmodifiable(_contas);

  void reconectar(Plataforma plataforma) {
    final i = _contas.indexWhere((c) => c.plataforma == plataforma);
    _contas[i] = ContaLigada(plataforma, 'Atualizada agora');
    notifyListeners();
  }

  bool get avisarPromocao => _avisarPromocao;
  set avisarPromocao(bool valor) {
    _avisarPromocao = valor;
    notifyListeners();
  }

  bool get avisarNivel => _avisarNivel;
  set avisarNivel(bool valor) {
    _avisarNivel = valor;
    notifyListeners();
  }
}

/// Entrega o [EstadoDoApp] para as telas e as redesenha quando ele muda.
class EscopoDoEstado extends InheritedNotifier<EstadoDoApp> {
  const EscopoDoEstado({
    super.key,
    required EstadoDoApp estado,
    required super.child,
  }) : super(notifier: estado);
}
