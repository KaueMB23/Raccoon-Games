/** Erro que o app sabe explicar para a pessoa, pelo [codigo]. */
export class ErroDoApp extends Error {
  readonly status: number;
  readonly codigo: string;

  constructor(status: number, codigo: string, mensagem: string) {
    super(mensagem);
    this.status = status;
    this.codigo = codigo;
  }
}

export const semLogin = () =>
  new ErroDoApp(401, 'sem_login', 'Entre com a Steam de novo.');

export const perfilPrivado = () =>
  new ErroDoApp(
    403,
    'perfil_privado',
    'Deixe públicos o perfil e os detalhes dos jogos nas configurações de privacidade da Steam.',
  );

export const steamForaDoAr = () =>
  new ErroDoApp(502, 'steam_fora_do_ar', 'A Steam não respondeu. Tente daqui a pouco.');

export const loginRecusado = () =>
  new ErroDoApp(401, 'login_recusado', 'O login não valeu. Tente entrar de novo.');

export const xboxForaDoAr = () =>
  new ErroDoApp(502, 'xbox_fora_do_ar', 'O Xbox não respondeu. Tente daqui a pouco.');

/** O servidor ainda não tem o cadastro da Microsoft. */
export const xboxDesligado = () =>
  new ErroDoApp(503, 'xbox_desligado', 'A ligação com o Xbox ainda não está pronta.');

export const semXbox = () =>
  new ErroDoApp(409, 'sem_xbox', 'Ligue sua conta do Xbox de novo no Perfil.');

export const playstationForaDoAr = () =>
  new ErroDoApp(502, 'playstation_fora_do_ar', 'O PlayStation não respondeu. Tente daqui a pouco.');

/** O limite de consultas da Sony é um para todo mundo que usa o app. */
export const playstationOcupado = () =>
  new ErroDoApp(
    503,
    'playstation_ocupado',
    'Muita gente está lendo o PlayStation agora. Tente de novo em uns minutos.',
  );

/** A conta da PSN que é do app não consegue entrar, ou quem publica não a criou. */
export const playstationParado = () =>
  new ErroDoApp(
    503,
    'playstation_parado',
    'A ligação com o PlayStation está parada. Tente outro dia.',
  );

export const psnNaoEncontrada = () =>
  new ErroDoApp(404, 'psn_nao_encontrada', 'Ninguém usa esse ID online na PSN. Confira as letras.');

export const historicoFechado = () =>
  new ErroDoApp(
    403,
    'historico_fechado',
    'Seu histórico de jogos está fechado. Deixe-o visível para qualquer pessoa e tente de novo.',
  );

export const semPlayStation = () =>
  new ErroDoApp(409, 'sem_playstation', 'Ligue sua conta do PlayStation de novo no Perfil.');

export const pedidoInvalido = (mensagem: string) => new ErroDoApp(400, 'pedido_invalido', mensagem);

export const naoEncontrado = () =>
  new ErroDoApp(404, 'nao_encontrado', 'Esse endereço não existe.');

export const pessoaNaoEncontrada = () =>
  new ErroDoApp(404, 'pessoa_nao_encontrada', 'Essa pessoa não está mais no app.');

export const reviewNaoEncontrada = () =>
  new ErroDoApp(404, 'review_nao_encontrada', 'Essa review não está mais no app.');

export const jogosEscondidos = () =>
  new ErroDoApp(403, 'jogos_escondidos', 'Essa pessoa não está mostrando os jogos dela.');

export const pedidosDemais = () =>
  new ErroDoApp(
    409,
    'pedidos_demais',
    'Você já tem muitos pedidos esperando resposta. Cancele algum para pedir outro.',
  );

/** O perfil é criado quando o app lê a biblioteca. */
export const semPerfil = () =>
  new ErroDoApp(409, 'sem_perfil', 'Seu perfil ainda não foi criado. Atualize seus jogos.');
