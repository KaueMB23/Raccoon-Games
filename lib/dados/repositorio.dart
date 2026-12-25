import 'feitos.dart';
import 'modelos.dart';

/// De onde vêm os dados do app: as contas de verdade (steam.dart) ou o exemplo
/// (exemplo.dart).
///
/// O que falha com um motivo que a pessoa precisa saber lança [ErroDeDados].
abstract interface class Repositorio {
  /// Já existe uma conta ligada neste celular.
  Future<bool> temConta();

  Future<Biblioteca> carregar();

  /// O que a lista não traz sobre [jogo]. Nulo se nenhuma conta informa.
  Future<Detalhes?> detalhar(Jogo jogo);

  /// Abre o login da Steam. Falso se a pessoa desistiu no meio.
  Future<bool> entrarNaSteam();

  /// Esquece a conta ligada e, se der, encerra a sessão dela no servidor.
  Future<void> sair();

  /// Apaga do servidor tudo o que é da pessoa e esquece a conta. Se falhar, nada
  /// muda.
  Future<void> apagarConta();

  /// O que a pessoa fez no app e está guardado na conta dela. Nulo se nunca foi
  /// guardado.
  Future<Feitos?> lerFeitos();
  Future<void> guardarFeitos(Feitos feitos);

  Future<Circulo> amigos();
  Future<List<Pessoa>> buscarPessoas(String nome);
  Future<Pessoa> pessoa(String id);
  Future<List<Jogo>> jogosDe(String id);
  Future<Pessoa> adicionarAmigo(String id);
  Future<Pessoa> desfazerAmizade(String id);
  Future<void> bloquear(String id);
  Future<void> desbloquear(String id);
  Future<void> mudarPerfilPublico(bool publico);
}

enum MotivoDoErro {
  /// O acesso venceu ou foi desfeito. É preciso entrar de novo.
  semLogin,

  /// A pessoa não deixa os jogos visíveis no perfil da Steam.
  perfilPrivado,

  /// Internet, servidor ou loja fora do ar. Tentar de novo pode resolver.
  falha,
}

class ErroDeDados implements Exception {
  const ErroDeDados(this.mensagem, [this.motivo = MotivoDoErro.falha]);

  /// Já em português, pronta para mostrar.
  final String mensagem;
  final MotivoDoErro motivo;

  @override
  String toString() => 'ErroDeDados($motivo): $mensagem';
}
