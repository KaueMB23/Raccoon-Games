import 'package:flutter/foundation.dart';

import 'formatos.dart';
import 'modelos.dart';
import 'repositorio.dart';

/// As outras pessoas do app: amigos, pedidos e quem apareceu nas buscas.
class Amizades extends ChangeNotifier {
  Amizades(this._repositorio);

  final Repositorio _repositorio;

  /// Todo mundo que já apareceu, para a mudança em uma tela valer em todas.
  final _pessoas = <String, Pessoa>{};
  List<Pessoa> _bloqueadas = const [];
  bool _carregou = false;
  bool _perfilPublico = false;
  ErroDeDados? _erro;

  /// Muda ao sair, para ignorar respostas que eram da conta anterior.
  int _conta = 0;

  bool get carregou => _carregou;

  /// Por que a última leitura não deu certo.
  ErroDeDados? get erro => _erro;

  /// Todo mundo vê os jogos desta pessoa, e não só os amigos.
  bool get perfilPublico => _perfilPublico;

  List<Pessoa> get amigos => _com(Relacao.amigos);
  List<Pessoa> get pedidosRecebidos => _com(Relacao.recebido);
  List<Pessoa> get pedidosEnviados => _com(Relacao.enviado);

  /// Quem esta pessoa bloqueou.
  List<Pessoa> get bloqueadas => List.unmodifiable(_bloqueadas);

  List<Pessoa> _com(Relacao relacao) =>
      _pessoas.values.where((p) => p.relacao == relacao).toList()
        ..sort((a, b) => paraBusca(a.nome).compareTo(paraBusca(b.nome)));

  Pessoa? pessoa(String id) => _pessoas[id];

  /// Lê amigos e pedidos. Se falhar, mantém o que já havia e guarda o motivo em
  /// [erro].
  Future<void> atualizar() async {
    final conta = _conta;
    try {
      final circulo = await _repositorio.amigos();
      if (conta != _conta) return;
      _perfilPublico = circulo.perfilPublico;
      // Quem não veio na resposta desfez a amizade ou recusou o pedido.
      _pessoas.updateAll((_, pessoa) => pessoa.semRelacao());
      _guardar(circulo.pessoas);
      _bloqueadas = circulo.bloqueadas;
      _carregou = true;
      _erro = null;
    } on ErroDeDados catch (erro) {
      if (conta != _conta) return;
      _erro = erro;
    }
    notifyListeners();
  }

  /// Os ids de quem tem [nome] no nome, com os mais parecidos primeiro.
  Future<List<String>> buscar(String nome) async {
    final achadas = await _receber(_repositorio.buscarPessoas(nome));
    return [for (final pessoa in achadas) pessoa.id];
  }

  /// Traz a versão mais nova do perfil de alguém.
  Future<void> abrir(String id) => _receberUma(_repositorio.pessoa(id));

  /// Pede amizade ou aceita o pedido que [pessoa] tinha feito.
  Future<void> adicionar(Pessoa pessoa) =>
      _receberUma(_repositorio.adicionarAmigo(pessoa.id));

  /// Desfaz a amizade, recusa o pedido ou cancela o que foi enviado.
  Future<void> desfazer(Pessoa pessoa) =>
      _receberUma(_repositorio.desfazerAmizade(pessoa.id));

  /// Desfaz a amizade, se houver. Os dois deixam de se achar no app.
  Future<void> bloquear(Pessoa pessoa) async {
    final conta = _conta;
    await _repositorio.bloquear(pessoa.id);
    if (conta != _conta) return;
    _pessoas.remove(pessoa.id);
    _bloqueadas = [..._bloqueadas, pessoa.semRelacao()];
    notifyListeners();
  }

  /// Os dois voltam a se achar, mas a amizade não volta.
  Future<void> desbloquear(Pessoa pessoa) async {
    final conta = _conta;
    await _repositorio.desbloquear(pessoa.id);
    if (conta != _conta) return;
    _bloqueadas = [
      for (final outra in _bloqueadas)
        if (outra.id != pessoa.id) outra,
    ];
    notifyListeners();
  }

  Future<List<Jogo>> jogosDe(String id) => _repositorio.jogosDe(id);

  /// Muda na hora e volta atrás se o servidor não aceitar.
  Future<void> mudarPerfilPublico(bool publico) async {
    final conta = _conta;
    _perfilPublico = publico;
    notifyListeners();
    try {
      await _repositorio.mudarPerfilPublico(publico);
    } on ErroDeDados {
      if (conta == _conta) {
        _perfilPublico = !publico;
        notifyListeners();
      }
      rethrow;
    }
  }

  /// A pessoa saiu da conta.
  void esquecer() {
    _conta++;
    _pessoas.clear();
    _bloqueadas = const [];
    _carregou = false;
    _perfilPublico = false;
    _erro = null;
    notifyListeners();
  }

  Future<void> _receberUma(Future<Pessoa> pedido) =>
      _receber(pedido.then((pessoa) => [pessoa]));

  Future<List<Pessoa>> _receber(Future<List<Pessoa>> pedido) async {
    final conta = _conta;
    final pessoas = await pedido;
    if (conta != _conta) return const [];
    _guardar(pessoas);
    notifyListeners();
    return pessoas;
  }

  void _guardar(List<Pessoa> pessoas) {
    for (final pessoa in pessoas) {
      _pessoas[pessoa.id] = pessoa;
    }
  }
}
