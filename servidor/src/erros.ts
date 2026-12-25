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
