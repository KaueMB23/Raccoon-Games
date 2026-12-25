import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'amizades.dart';
import 'feitos.dart';
import 'gaveta.dart';
import 'jogos_a_mao.dart';
import 'modelos.dart';
import 'nivel.dart';
import 'repositorio.dart';

/// Dados carregados mais o que a pessoa muda usando o app.
class EstadoDoApp extends ChangeNotifier {
  EstadoDoApp(this._repositorio, {this._gaveta}) {
    amizades.addListener(notifyListeners);
  }

  final Repositorio _repositorio;

  /// Sem ela, o que a pessoa faz no app some ao fechar.
  final Gaveta? _gaveta;

  /// As outras pessoas. Quando elas mudam, as telas também se redesenham.
  late final amizades = Amizades(_repositorio);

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

  Copia _copia = Copia.nunca;
  bool _copiando = false;

  /// Muda a cada coisa que a pessoa faz no app.
  int _mudancas = 0;

  /// Muda ao sair da conta.
  int _saidas = 0;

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

  /// O que a pessoa fez no app já está todo guardado na conta dela.
  bool get copiaEmDia => _copia == Copia.emDia;

  /// Traz de volta o que a pessoa fez no app. Depois vê se há uma conta ligada
  /// e, se houver, começa a ler os dados sem esperar que eles cheguem.
  Future<void> abrir() async {
    if (_gaveta case final gaveta?) {
      final (feitos, copia) = await gaveta.abrir();
      _jogos.addAll(feitos.jogos);
      _reviews.addAll(feitos.reviews);
      _copia = copia;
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
    // O servidor só conhece a pessoa depois que a biblioteca dela é lida.
    if (_erro == null) await (amizades.atualizar(), _copiar()).wait;
  }

  /// Troca os dados das contas. O que a pessoa fez no app continua, ou dá lugar
  /// a [feitos].
  void _receber(Biblioteca biblioteca, [Feitos? feitos]) {
    final Feitos(:jogos, reviews: minhas) = feitos ?? _feitos;
    _biblioteca = biblioteca;
    _nivel = Nivel.dosPontos(biblioteca.perfil.pontos);
    _detalhados.clear();
    _jogos
      ..clear()
      ..addAll(biblioteca.jogos.map(_comOQueJaSeSabe));
    for (final jogo in jogos.reversed) {
      for (final edicao in jogo.edicoes.where((e) => e.aMao)) {
        juntarAMao(_jogos, jogo.nome, edicao.plataforma, id: jogo.id);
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

  /// O que a pessoa fez no app, do jeito que está agora.
  Feitos get _feitos => Feitos(
    jogos: [
      for (final jogo in _jogos)
        if (jogo.edicoes.any((e) => e.aMao)) jogo,
    ],
    reviews: [
      for (final review in _reviews)
        if (review.minha) review,
    ],
  );

  /// Guarda uma mudança da pessoa no celular e depois na conta dela.
  void _guardar() {
    _mudancas++;
    if (_copia == Copia.emDia) _copia = Copia.pendente;
    _porNaGaveta();
    unawaited(_copiar());
  }

  void _porNaGaveta() {
    final guardando = _gaveta?.guardar(_feitos, _copia);
    if (guardando != null) unawaited(guardando);
  }

  /// Deixa iguais este celular e a cópia da conta. Vale o que está aqui se
  /// houver mudança por enviar. Senão, vale o que está na conta, que pode ter
  /// vindo de outro celular.
  Future<void> _copiar() async {
    if (!_carregou || _copiando) return;
    _copiando = true;
    final saidas = _saidas;
    try {
      if (_copia != Copia.pendente) {
        final daConta = await _repositorio.lerFeitos();
        if (saidas != _saidas) return;
        _juntar(daConta);
      }
      while (_copia == Copia.pendente) {
        final mudancas = _mudancas;
        await _repositorio.guardarFeitos(_feitos);
        if (saidas != _saidas) return;
        // A pessoa pode ter mudado mais alguma coisa enquanto isto ia.
        if (mudancas == _mudancas) _copia = Copia.emDia;
      }
      _porNaGaveta();
    } on ErroDeDados {
      // Continua guardado aqui, e a próxima atualização tenta de novo.
    } finally {
      _copiando = false;
      if (saidas == _saidas) {
        notifyListeners();
      } else {
        // A pessoa trocou de conta no meio: começa de novo com a nova.
        unawaited(_copiar());
      }
    }
  }

  /// Recebe a cópia da conta, nula se nunca houve uma.
  void _juntar(Feitos? daConta) {
    final daqui = _feitos;
    // A pessoa mudou algo enquanto a resposta vinha: vale o que está aqui.
    if (_copia == Copia.pendente) return;
    if (daConta == null) {
      _copia = daqui.vazio ? Copia.emDia : Copia.pendente;
    } else if (_copia == Copia.emDia || daqui.vazio) {
      _receber(_biblioteca, daConta);
      _copia = Copia.emDia;
    } else {
      _receber(_biblioteca, daqui.comOsDe(daConta));
      _copia = Copia.pendente;
    }
  }

  /// Desliga a conta e apaga do app tudo o que é dela. Só fica o que a pessoa
  /// fez e ainda não chegou à cópia da conta.
  Future<void> sair() async {
    _leitura++;
    _saidas++;
    _temConta = false;
    _carregou = false;
    _erro = null;
    _uteis.clear();
    _detalhes.clear();
    _receber(
      Biblioteca.vazia,
      _copia == Copia.emDia ? const Feitos() : _feitos,
    );
    _copia = Copia.nunca;
    _porNaGaveta();
    amizades.esquecer();
    await _repositorio.sair();
  }

  /// Apaga do servidor e deste celular tudo o que é da pessoa. Se falhar, nada
  /// muda.
  Future<void> apagarConta() async {
    await _repositorio.apagarConta();
    // Para não sobrar aqui nem o que ainda não tinha ido para a conta.
    _copia = Copia.emDia;
    await sair();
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
    final adicionou = juntarAMao(
      _jogos,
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
