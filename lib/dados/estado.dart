import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'amizades.dart';
import 'avisos.dart';
import 'feitos.dart';
import 'formatos.dart';
import 'gaveta.dart';
import 'jogos_a_mao.dart';
import 'lista_de_reviews.dart';
import 'modelos.dart';
import 'nivel.dart';
import 'repositorio.dart';

/// Quem vê as reviews que a pessoa escreveu.
enum Publicacao {
  /// Sem conta, elas ficam só neste celular.
  semConta,
  aCaminho,

  /// Continuam guardadas aqui, e a próxima atualização tenta de novo.
  falhou,
  noAr,
}

/// Dados carregados mais o que a pessoa muda usando o app.
class EstadoDoApp extends ChangeNotifier {
  EstadoDoApp(this._repositorio, {this._gaveta, this.avisos}) {
    amizades.addListener(notifyListeners);
    avisos?.addListener(notifyListeners);
  }

  final Repositorio _repositorio;

  /// Sem ela, o que a pessoa faz no app some ao fechar.
  final Gaveta? _gaveta;

  /// Nulo com os dados de exemplo, que não mudam nunca.
  final Avisos? avisos;

  /// As outras pessoas. Quando elas mudam, as telas também se redesenham.
  late final amizades = Amizades(_repositorio);

  Biblioteca _biblioteca = Biblioteca.vazia;
  Nivel _nivel = Nivel.dosPontos(0);
  final _jogos = <Jogo>[];

  /// As da própria pessoa. As dos outros estão em [_listas].
  final _reviews = <Review>[];

  /// As reviews dos outros, pelo nome do jogo. A de todos não tem nome.
  final _listas = <String, ListaDeReviews>{};

  /// O que a pessoa marcou ou desmarcou depois que as listas foram lidas, pelo
  /// id da review.
  final _uteis = <String, bool>{};

  final _detalhes = <String, List<Detalhes>>{};

  /// Jogos já detalhados desde a última atualização.
  final _detalhados = <String>{};

  bool _temConta = false;
  bool _carregou = false;
  ErroDeDados? _erro;

  /// Muda a cada leitura, para ignorar a resposta de uma que ficou para trás.
  int _leitura = 0;

  Copia _copia = Copia.nunca;
  bool _copiando = false;

  Situacao _situacao = _semSituacao;
  static const Situacao _semSituacao = (publicado: false, foraDoAr: {});

  List<Denuncia> _denuncias = const [];

  /// Muda a cada coisa que a pessoa faz no app.
  int _mudancas = 0;

  /// Muda ao sair da conta.
  int _saidas = 0;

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

  Publicacao get publicacao {
    if (!_temConta) return Publicacao.semConta;
    if (_copia == Copia.emDia && _situacao.publicado) return Publicacao.noAr;
    return _copiando ? Publicacao.aCaminho : Publicacao.falhou;
  }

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
      if (avisos?.receber(biblioteca) case final avisando?) unawaited(avisando);
    } on ErroDeDados catch (erro) {
      if (leitura != _leitura) return;
      _erro = erro;
    }
    for (final lista in _listas.values) {
      lista.envelhecer();
    }
    notifyListeners();
    // O servidor só conhece a pessoa depois que a biblioteca dela é lida.
    if (_erro != null) return;
    await (amizades.atualizar(), _copiar(), _lerDenuncias()).wait;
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
      ..addAll(minhas);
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
    return antes.fold(jogo, (jogo, d) => jogo.comDetalhes(d.sem(ganhas)));
  }

  /// Abre o login da Steam e começa a ler a conta. Falso se a pessoa desistiu.
  Future<bool> entrarNaSteam() async {
    if (!await _repositorio.entrarNaSteam()) return false;
    unawaited(atualizar());
    return true;
  }

  /// Abre o login do Xbox e soma os jogos dele. Falso se a pessoa desistiu.
  Future<bool> ligarXbox() async {
    if (!await _repositorio.ligarXbox()) return false;
    unawaited(atualizar());
    return true;
  }

  /// Liga o PlayStation de quem usa o ID online [nome] e soma os jogos dele, ou
  /// devolve o código que falta pôr no perfil da PSN.
  Future<LigacaoDoPlayStation> ligarPlayStation(String nome) async {
    final ligacao = await _repositorio.ligarPlayStation(nome);
    if (ligacao.ligada) unawaited(atualizar());
    return ligacao;
  }

  /// Tira os jogos e os pontos que vieram de [plataforma].
  Future<void> desligar(Plataforma plataforma) async {
    await _repositorio.desligar(plataforma);
    await atualizar();
  }

  /// O que a pessoa fez no app, do jeito que está agora.
  Feitos get _feitos => Feitos(
    jogos: [
      for (final jogo in _jogos)
        if (jogo.edicoes.any((e) => e.aMao)) jogo,
    ],
    reviews: [..._reviews],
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
    var publicar = false;
    try {
      if (_copia != Copia.pendente) {
        final daConta = await _repositorio.lerFeitos();
        if (saidas != _saidas) return;
        _juntar(daConta.feitos);
        _situacao = daConta.situacao;
        // Está na conta, mas não para os outros: a Steam não respondeu na hora
        // de conferir, ou uma versão antiga do app guardou.
        publicar = !_situacao.publicado;
      }
      while (publicar || _copia == Copia.pendente) {
        publicar = false;
        final mudancas = _mudancas;
        final situacao = await _repositorio.guardarFeitos(_feitos);
        if (saidas != _saidas) return;
        _situacao = situacao;
        // A média do jogo conta a review da pessoa.
        _envelhecerOsJogos();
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
    _situacao = _semSituacao;
    _denuncias = const [];
    _uteis.clear();
    for (final lista in _listas.values) {
      lista.largar();
    }
    _listas.clear();
    _detalhes.clear();
    _receber(
      Biblioteca.vazia,
      _copia == Copia.emDia ? const Feitos() : _feitos,
    );
    _copia = Copia.nunca;
    _porNaGaveta();
    amizades.esquecer();
    if (avisos?.esquecer() case final esquecendo?) unawaited(esquecendo);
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
    if (detalhes.isEmpty) return;
    _detalhes[id] = detalhes;
    _jogos[i] = detalhes.fold(_jogos[i], (jogo, d) => jogo.comDetalhes(d));
    notifyListeners();
  }

  List<Jogo> get jogos => List.unmodifiable(_jogos);

  Jogo? jogo(String? id) {
    for (final jogo in _jogos) {
      if (jogo.id == id) return jogo;
    }
    return null;
  }

  /// Jogos em que a pessoa fez todas as conquistas ou ganhou a platina. O mesmo
  /// jogo em duas plataformas aparece uma vez só.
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

  /// A lista das reviews dos outros, de todos os jogos ou só de [jogo]. Se ainda
  /// não foi lida, começa a ler.
  ListaDeReviews reviewsDosOutros([String jogo = '']) {
    final lista = _listas.putIfAbsent(
      paraBusca(jogo),
      () =>
          ListaDeReviews(_repositorio, jogo: jogo)
            ..addListener(notifyListeners),
    );
    if (_carregou) lista.conferir();
    return lista;
  }

  /// As da pessoa e o que já foi lido das dos outros, de todos os jogos ou só de
  /// [jogo]. A "Review do Raccoon" vem primeiro, e depois as mais novas.
  List<Review> reviews([String jogo = '']) {
    final nome = paraBusca(jogo);
    final bloqueadas = {for (final p in amizades.bloqueadas) p.id};
    return [
      for (final review in _reviews)
        if (nome.isEmpty || paraBusca(review.jogo) == nome) review,
      for (final review in reviewsDosOutros(jogo).reviews)
        if (!bloqueadas.contains(review.idDoAutor)) review,
    ]..sort(_ordem);
  }

  static int _ordem(Review a, Review b) {
    if (a.destaque != b.destaque) return a.destaque ? -1 : 1;
    final (nova, velha) = (b.escrita, a.escrita);
    if (nova == null || velha == null) {
      if (nova != velha) return velha == null ? 1 : -1;
      return a.jogo.compareTo(b.jogo);
    }
    final ordem = nova.compareTo(velha);
    return ordem == 0 ? a.jogo.compareTo(b.jogo) : ordem;
  }

  Review? minhaReviewDe(Jogo jogo) {
    for (final review in _reviews) {
      if (review.jogo == jogo.nome) return review;
    }
    return null;
  }

  /// Publica a review, no lugar da anterior se a pessoa já avaliou o jogo.
  void publicarReview(Review review) {
    final i = _reviews.indexWhere((r) => r.jogo == review.jogo);
    final escrita =
        review.escrita ??
        (i < 0 ? null : _reviews[i].escrita) ??
        DateTime.now();
    final nova = review.comEscrita(escrita);
    if (i < 0) {
      _reviews.insert(0, nova);
    } else {
      _reviews[i] = nova;
    }
    _guardar();
    notifyListeners();
  }

  /// Quantas reviews são de quando o app dizia que ninguém mais as via. Elas só
  /// aparecem para os outros se a pessoa quiser.
  int get reviewsSoMinhas => _reviews.where((r) => r.escrita == null).length;

  void publicarAsSoMinhas() {
    final agora = DateTime.now();
    for (final (i, review) in _reviews.indexed) {
      if (review.escrita == null) _reviews[i] = review.comEscrita(agora);
    }
    _guardar();
    notifyListeners();
  }

  void apagarReview(Review review) {
    _reviews.remove(review);
    _guardar();
    notifyListeners();
  }

  bool achouUtil(Review review) => _uteis[review.id] ?? review.acheiUtil;

  /// Quantas pessoas acharam útil, contando quem usa este celular.
  int uteisDe(Review review) =>
      review.uteis + (achouUtil(review) ? 1 : 0) - (review.acheiUtil ? 1 : 0);

  /// Muda na hora e volta atrás se o servidor não aceitar.
  Future<void> alternarUtil(Review review) async {
    final id = review.id;
    if (id == null) return;
    final util = !achouUtil(review);
    _uteis[id] = util;
    notifyListeners();
    try {
      await _repositorio.acharUtil(id, util: util);
    } on ErroDeDados {
      _uteis[id] = !util;
      notifyListeners();
      rethrow;
    }
  }

  /// As listas de um jogo só, que trazem a média dele.
  void _envelhecerOsJogos() => _listas.forEach((jogo, lista) {
    if (jogo.isNotEmpty) lista.envelhecer();
  });

  /// A própria pessoa escreveu a review sobre [jogo], ela foi denunciada e quem
  /// criou o app a tirou do ar.
  bool foraDoAr(String jogo) =>
      _situacao.foraDoAr.any((nome) => paraBusca(nome) == paraBusca(jogo));

  /// Conta para quem criou o app o que há de errado com a review, que deixa de
  /// aparecer neste celular.
  Future<void> denunciar(Review review, MotivoDaDenuncia motivo) async {
    final id = review.id;
    if (id == null) return;
    await _repositorio.denunciar(id, motivo);
    for (final lista in _listas.values) {
      lista.tirar(id);
    }
    _envelhecerOsJogos();
    notifyListeners();
  }

  /// O que quem criou o app precisa olhar e depois o que já tirou do ar. Vazia
  /// para os outros.
  List<Denuncia> get denuncias => _denuncias;

  Future<void> _lerDenuncias() async {
    if (!perfil.criador) return;
    final saidas = _saidas;
    try {
      final denuncias = await _repositorio.denuncias();
      if (saidas != _saidas) return;
      _denuncias = denuncias;
      notifyListeners();
    } on ErroDeDados {
      // A próxima atualização tenta de novo.
    }
  }

  /// Tira a review do ar, ou a deixa ou põe de volta.
  Future<void> julgar(Denuncia denuncia, {required bool tirar}) async {
    final review = denuncia.review;
    await _repositorio.julgar(review.id!, tirar: tirar);
    _denuncias = [
      for (final outra in _denuncias)
        if (outra.review.id != review.id) outra,
      if (tirar) Denuncia(review, motivos: denuncia.motivos, tirada: true),
    ];
    for (final lista in _listas.values) {
      lista.envelhecer();
    }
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
}

/// Entrega o [EstadoDoApp] para as telas e as redesenha quando ele muda.
class EscopoDoEstado extends InheritedNotifier<EstadoDoApp> {
  const EscopoDoEstado({
    super.key,
    required EstadoDoApp estado,
    required super.child,
  }) : super(notifier: estado);
}
