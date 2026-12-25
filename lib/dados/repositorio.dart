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

  /// O que a pessoa fez no app e está guardado na conta dela, nulo se nunca foi
  /// guardado, e se as reviews de lá já aparecem iguais para todo mundo.
  Future<({Feitos? feitos, bool publicado})> lerFeitos();

  /// Guarda na conta e publica as reviews. Falso se guardou, mas ainda não deu
  /// para publicar.
  Future<bool> guardarFeitos(Feitos feitos);

  /// As reviews dos outros, depois das [pular] primeiras. Com [jogo], só as dele.
  Future<PaginaDeReviews> reviews({String jogo = '', int pular = 0});
  Future<void> acharUtil(String review, {required bool util});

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
