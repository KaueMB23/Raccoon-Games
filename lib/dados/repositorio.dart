import 'feitos.dart';
import 'modelos.dart';

/// Como as reviews da pessoa estão para os outros: se as que estão guardadas na
/// conta já aparecem iguais para todo mundo, e os jogos das que foram tiradas do
/// ar depois de uma denúncia.
typedef Situacao = ({bool publicado, Set<String> foraDoAr});

/// Sem [ligada], a pessoa ainda precisa provar que a conta é dela: escrever
/// [codigo] no perfil da PSN e pedir de novo.
typedef LigacaoDoPlayStation = ({bool ligada, String nome, String codigo});

/// De onde vêm os dados do app: as contas de verdade (steam.dart) ou o exemplo
/// (exemplo.dart).
///
/// O que falha com um motivo que a pessoa precisa saber lança [ErroDeDados].
abstract interface class Repositorio {
  /// Já existe uma conta ligada neste celular.
  Future<bool> temConta();

  Future<Biblioteca> carregar();

  /// O que a lista não traz sobre [jogo], de cada conta em que ele está. A
  /// descrição que vale é a da última.
  Future<List<Detalhes>> detalhar(Jogo jogo);

  /// Abre o login da Steam. Falso se a pessoa desistiu no meio.
  Future<bool> entrarNaSteam();

  /// Abre o login da Microsoft e liga o Xbox à conta que já entrou com a Steam.
  /// Falso se a pessoa desistiu no meio.
  Future<bool> ligarXbox();

  /// Liga o PlayStation de quem usa o ID online [nome], se for mesmo da pessoa.
  Future<LigacaoDoPlayStation> ligarPlayStation(String nome);

  /// Apaga do servidor os jogos e o acesso que vieram de [plataforma].
  Future<void> desligar(Plataforma plataforma);

  /// Esquece a conta ligada e, se der, encerra a sessão dela no servidor.
  Future<void> sair();

  /// Apaga do servidor tudo o que é da pessoa e esquece a conta. Se falhar, nada
  /// muda.
  Future<void> apagarConta();

  /// O que a pessoa fez no app e está guardado na conta dela, nulo se nunca foi
  /// guardado.
  Future<({Feitos? feitos, Situacao situacao})> lerFeitos();

  /// Guarda na conta e publica as reviews. Pode guardar sem conseguir publicar.
  Future<Situacao> guardarFeitos(Feitos feitos);

  /// As reviews dos outros, depois das [pular] primeiras. Com [jogo], só as dele.
  Future<PaginaDeReviews> reviews({String jogo = '', int pular = 0});
  Future<void> acharUtil(String review, {required bool util});

  /// O servidor deixa de mostrar a review a quem a denunciou.
  Future<void> denunciar(String review, MotivoDaDenuncia motivo);

  /// Só para quem criou o app: as reviews que falta olhar e depois as que já
  /// saíram do ar.
  Future<List<Denuncia>> denuncias();

  /// Só para quem criou o app: tira a review do ar, ou a deixa ou põe de volta.
  Future<void> julgar(String review, {required bool tirar});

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
