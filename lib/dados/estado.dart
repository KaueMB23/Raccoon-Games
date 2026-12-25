import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'formatos.dart';
import 'gaveta.dart';
import 'modelos.dart';
import 'nivel.dart';
import 'repositorio.dart';

/// Dados carregados mais o que a pessoa muda usando o app.
class EstadoDoApp extends ChangeNotifier {
  EstadoDoApp(this._repositorio, {this._gaveta});

  final Repositorio _repositorio;

  /// Sem ela, o que a pessoa faz no app some ao fechar.
  final Gaveta? _gaveta;

  Biblioteca _biblioteca = Biblioteca.vazia;
  Nivel _nivel = Nivel.dosPontos(0);
  final _jogos = <Jogo>[];
  final _reviews = <Review>[];
  final _uteis = <Review>{};

  final _detalhes = <String, Detalhes>{};

  /// Jogos já detalhados desde a última atualização.
  final _detalhados = <String>{};

  bool _temConta = false;
  bool _carregou = false;
  ErroDeDados? _erro;

  /// Muda a cada leitura, para ignorar a resposta de uma que ficou para trás.
  int _leitura = 0;

  bool _avisarPromocao = true;
  bool _avisarNivel = true;

  static EstadoDoApp of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EscopoDoEstado>()!.notifier!;

  /// Só consulta, sem redesenhar a tela quando o estado muda.
  static EstadoDoApp ler(BuildContext context) =>
      context.getInheritedWidgetOfExactType<EscopoDoEstado>()!.notifier!;

  Perfil get perfil => _biblioteca.perfil;
  Nivel get nivel => _nivel;
  List<ConquistaRecente> get recentes => _biblioteca.recentes;
  List<Cacada> get cacadas => _biblioteca.cacadas;
  List<Desejo> get desejos => _biblioteca.desejos;

  /// Existe uma conta ligada, mesmo que os dados dela ainda não tenham chegado.
  bool get temConta => _temConta;

  /// Há uma conta ligada e nada dela para mostrar ainda.
  bool get esperando => _temConta && !_carregou;

  /// Por que a última leitura não deu certo.
  ErroDeDados? get erro => _erro;

  /// Traz de volta o que a pessoa fez no app. Depois vê se há uma conta ligada
  /// e, se houver, começa a ler os dados sem esperar que eles cheguem.
  Future<void> abrir() async {
    if (_gaveta case final gaveta?) {
      final (jogos, reviews) = await gaveta.abrir();
      _jogos.addAll(jogos);
      _reviews.addAll(reviews);
    }
    if (await _repositorio.temConta()) unawaited(atualizar());
  }

  /// Lê tudo de novo. Se falhar, mantém o que já estava na tela e guarda o
  /// motivo em [erro].
  Future<void> atualizar() async {
    final leitura = ++_leitura;
    _temConta = true;
    if (!_carregou) _erro = null;
    notifyListeners();
    try {
      final biblioteca = await _repositorio.carregar();
      if (leitura != _leitura) return;
      _receber(biblioteca);
      _carregou = true;
      _erro = null;
    } on ErroDeDados catch (erro) {
      if (leitura != _leitura) return;
      _erro = erro;
    }
    notifyListeners();
  }

  /// Troca os dados das contas sem perder o que a pessoa fez neste app.
  void _receber(Biblioteca biblioteca) {
    final antigos = [..._jogos];
    final minhas = _reviews.where((r) => r.minha).toList();
    _biblioteca = biblioteca;
    _nivel = Nivel.dosPontos(biblioteca.perfil.pontos);
    _detalhados.clear();
    _jogos
      ..clear()
      ..addAll(biblioteca.jogos.map(_comOQueJaSeSabe));
    for (final antigo in antigos.reversed) {
      for (final edicao in antigo.edicoes.where((e) => e.aMao)) {
        _porAMao(antigo.nome, edicao.plataforma, id: antigo.id);
      }
    }
    _reviews
      ..clear()
      ..addAll(minhas)
      ..addAll(
        biblioteca.reviews.where(
          (r) => !r.minha || !minhas.any((m) => m.jogo == r.jogo),
        ),
      );
  }

  /// Mantém a descrição de um jogo aberto até os detalhes novos chegarem.
  Jogo _comOQueJaSeSabe(Jogo jogo) {
    final antes = _detalhes[jogo.id];
    if (antes == null) return jogo;
    final ganhas = {
      for (final edicao in jogo.minhasEdicoes)
        for (final c in edicao.progresso?.conquistas ?? const <Conquista>[])
          c.nome,
    };
    return jogo.comDetalhes(antes.sem(ganhas));
  }

  /// Abre o login da Steam e começa a ler a conta. Falso se a pessoa desistiu.
  Future<bool> entrarNaSteam() async {
    if (!await _repositorio.entrarNaSteam()) return false;
    unawaited(atualizar());
    return true;
  }

  /// Põe na gaveta os jogos adicionados à mão e as reviews da pessoa.
  void _guardar() {
    final guardando = _gaveta?.guardar(
      [
        for (final jogo in _jogos)
          if (jogo.edicoes.any((e) => e.aMao)) jogo,
      ],
      [
        for (final review in _reviews)
          if (review.minha) review,
      ],
    );
    if (guardando != null) unawaited(guardando);
  }

  /// Desliga a conta e apaga do app tudo o que veio dela. O que a pessoa fez no
  /// app não é da conta, então continua.
  Future<void> sair() async {
    _leitura++;
    _temConta = false;
    _carregou = false;
    _erro = null;
    _uteis.clear();
    _detalhes.clear();
    _receber(Biblioteca.vazia);
    notifyListeners();
    await _repositorio.sair();
  }

  /// Busca a descrição e as conquistas que faltam de um jogo, uma vez só a cada
  /// atualização.
  Future<void> detalhar(String id) async {
    final jogo = this.jogo(id);
    if (jogo == null || _detalhados.contains(id)) return;
    final detalhes = await _repositorio.detalhar(jogo);
    // A pessoa pode ter saído da conta enquanto a resposta vinha.
    final i = _jogos.indexWhere((j) => j.id == id);
    if (i < 0) return;
    _detalhados.add(id);
    if (detalhes == null) return;
    _detalhes[id] = detalhes;
    _jogos[i] = _jogos[i].comDetalhes(detalhes);
    notifyListeners();
  }

  List<Jogo> get jogos => List.unmodifiable(_jogos);

  Jogo? jogo(String? id) {
    for (final jogo in _jogos) {
      if (jogo.id == id) return jogo;
    }
    return null;
  }

  /// Jogos em que a pessoa fez todas as conquistas. O mesmo jogo em duas
  /// plataformas aparece uma vez só.
  List<Jogo> get casosEncerrados => [
    for (final jogo in _jogos)
      if (jogo.edicoes.any((e) => e.progresso?.completo ?? false)) jogo,
  ];

  /// O jogo incompleto mais perto do fim.
  Jogo? get quaseCompleto {
    Jogo? melhor;
    for (final jogo in jogos) {
      final fracao = jogo.edicaoPrincipal.progresso?.fracao ?? 0;
      if (fracao == 0 || fracao >= 1) continue;
      if (melhor == null || fracao > melhor.edicaoPrincipal.progresso!.fracao) {
        melhor = jogo;
      }
    }
    return melhor;
  }

  /// Põe um jogo na lista sem ligar conta. Devolve falso se a pessoa já tem
  /// esse jogo na mesma plataforma.
  bool adicionarAMao(String nome, Plataforma plataforma) {
    final adicionou = _porAMao(
      nome.trim(),
      plataforma,
      id: 'a-mao-${DateTime.now().microsecondsSinceEpoch}',
    );
    if (adicionou) {
      _guardar();
      notifyListeners();
    }
    return adicionou;
  }

  /// Junta com o mesmo jogo, se ele já estiver na lista. Procura também pelo
  /// nome, porque em cada loja o [id] é outro.
  bool _porAMao(String nome, Plataforma plataforma, {required String id}) {
    final edicao = Edicao.aMao(plataforma);
    final i = _jogos.indexWhere(
      (j) => j.id == id || paraBusca(j.nome) == paraBusca(nome),
    );
    if (i < 0) {
      _jogos.insert(0, Jogo(id: id, nome: nome, edicoes: [edicao]));
      return true;
    }
    final jogo = _jogos[i];
    if (jogo.estaEm(plataforma)) return false;
    _jogos[i] = jogo.comEdicoes([
      for (final e in jogo.edicoes)
        if (e.plataforma != plataforma) e,
      edicao,
    ]);
    return true;
  }

  /// Desfaz [adicionarAMao]. O jogo sai da lista se não sobrar outra edição.
  void removerAMao(Jogo jogo, Plataforma plataforma) {
    final i = _jogos.indexWhere((j) => j.id == jogo.id);
    if (i < 0) return;
    final restante = _jogos[i].comEdicoes([
      for (final e in _jogos[i].edicoes)
        if (e.plataforma != plataforma)
          e
        else if (_jogos[i].edicoesCompletas)
          Edicao(plataforma),
    ]);
    if (restante.minhasEdicoes.isEmpty) {
      _jogos.removeAt(i);
    } else {
      _jogos[i] = restante;
    }
    _guardar();
    notifyListeners();
  }

  int quantosAMao(Plataforma plataforma) => _jogos
      .where((j) => j.edicoes.any((e) => e.aMao && e.plataforma == plataforma))
      .length;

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
    _guardar();
    notifyListeners();
  }

  void apagarReview(Review review) {
    _reviews.remove(review);
    _guardar();
    notifyListeners();
  }

  bool achouUtil(Review review) => _uteis.contains(review);

  void alternarUtil(Review review) {
    if (!_uteis.remove(review)) _uteis.add(review);
    notifyListeners();
  }

  /// Como está a ligação com [plataforma]. Nula se a conta não foi ligada.
  ContaLigada? conta(Plataforma plataforma) {
    for (final conta in _biblioteca.contas) {
      if (conta.plataforma != plataforma) continue;
      return plataforma == Plataforma.steam &&
              _erro?.motivo == MotivoDoErro.semLogin
          ? ContaLigada(plataforma, 'O acesso venceu', vencida: true)
          : conta;
    }
    return null;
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
