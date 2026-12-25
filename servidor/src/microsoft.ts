import { ErroDoApp, loginRecusado, xboxForaDoAr } from './erros.ts';

/**
 * Login do Xbox pela página da Microsoft (OAuth 2.0 com PKCE). A senha nunca
 * passa aqui. O caminho é o que ela documenta para sites:
 * https://learn.microsoft.com/gaming/gdk/docs/services/fundamentals/s2s-auth-calls/service-authentication/live-website-authentication
 *
 * O segredo sorteado pelo app é o mesmo do PKCE. Sem ele, a Microsoft não aceita o
 * código que passou pelo celular.
 */
const MICROSOFT = 'https://login.microsoftonline.com/consumers/oauth2/v2.0';
const PERMISSOES = 'XboxLive.signin XboxLive.offline_access';
const APP = 'com.raccoongames.app://xbox';

/** O cadastro do Raccoon Games na Microsoft. */
export interface Cadastro {
  id: string;
  segredo: string;
}

/** O que a Microsoft entrega para o servidor ler a conta de uma pessoa. */
export interface Acesso {
  xuid: string;
  gamertag: string;
  /** Vai em cada pedido ao Xbox. Vale por algumas horas. */
  autorizacao: string;
  /** Em milissegundos. */
  vence: number;
}

/** Tem que ser igual ao que está no cadastro da Microsoft. */
const enderecoDeVolta = (origem: string) => `${origem}/xbox/volta`;

export function paginaDoXbox(origem: string, desafio: string, { id }: Cadastro): string {
  const url = new URL(`${MICROSOFT}/authorize`);
  url.search = new URLSearchParams({
    client_id: id,
    response_type: 'code',
    redirect_uri: enderecoDeVolta(origem),
    scope: PERMISSOES,
    code_challenge: desafio,
    code_challenge_method: 'S256',
    // Quem tem mais de uma conta escolhe a do Xbox, em vez de entrar com a última.
    prompt: 'select_account',
  }).toString();
  return url.href;
}

/** Endereço que reabre o app, com o código da Microsoft ou com o erro. */
export function voltarDoXbox(volta: URL): string {
  const codigo = volta.searchParams.get('code');
  if (codigo) return `${APP}?codigo=${encodeURIComponent(codigo)}`;
  // A pessoa desistiu, ou o cadastro do app está errado.
  const motivo = volta.searchParams.get('error') ?? 'sem_codigo';
  // Qualquer um pode abrir este endereço, então nem todo texto vai para os registros.
  if (motivo !== 'access_denied') {
    console.error('login do xbox', /^[a-z_]{1,40}$/.test(motivo) ? motivo : 'motivo estranho');
  }
  return `${APP}?erro=login_recusado`;
}

/** Devolve o acesso e a renovação, que serve para entrar de novo sem a pessoa. */
export async function trocarCodigo(
  cadastro: Cadastro,
  { codigo, segredo, origem }: { codigo: string; segredo: string; origem: string },
  prazo: AbortSignal,
) {
  const entrada = await pedirEntrada(
    cadastro,
    {
      grant_type: 'authorization_code',
      code: codigo,
      code_verifier: segredo,
      redirect_uri: enderecoDeVolta(origem),
    },
    prazo,
  );
  return entrada ?? falhar(loginRecusado());
}

/** Nulo se a pessoa tirou a permissão ou ficou tempo demais sem abrir o app. */
export const renovar = (cadastro: Cadastro, renovacao: string, prazo: AbortSignal) =>
  pedirEntrada(cadastro, { grant_type: 'refresh_token', refresh_token: renovacao }, prazo);

async function pedirEntrada(
  { id, segredo }: Cadastro,
  pedido: Record<string, string>,
  prazo: AbortSignal,
): Promise<{ entrada: string; renovacao: string } | null> {
  const resposta = await fetch(`${MICROSOFT}/token`, {
    method: 'POST',
    body: new URLSearchParams({ client_id: id, client_secret: segredo, scope: PERMISSOES, ...pedido }),
    signal: prazo,
  }).catch(() => null);
  const dados = await resposta
    ?.json<{ access_token?: string; refresh_token?: string; error?: string }>()
    .catch(() => null);
  if (resposta?.ok && dados?.access_token && dados.refresh_token) {
    return { entrada: dados.access_token, renovacao: dados.refresh_token };
  }
  if (dados?.error === 'invalid_grant') return null;
  console.error('microsoft', resposta?.status ?? 'sem resposta', dados?.error ?? '');
  // O segredo do cadastro vence em no máximo dois anos.
  if (dados?.error === 'invalid_client' || dados?.error === 'unauthorized_client') {
    throw new ErroDoApp(
      500,
      'servidor_mal_configurado',
      `A Microsoft recusou o cadastro do app (${dados.error}).`,
    );
  }
  throw xboxForaDoAr();
}

/** Troca a entrada da conta Microsoft por um acesso ao Xbox. */
export async function entrarNoXbox(entrada: string, prazo: AbortSignal): Promise<Acesso> {
  const pessoa = await pedirFicha('https://user.auth.xboxlive.com/user/authenticate', prazo, {
    RelyingParty: 'http://auth.xboxlive.com',
    TokenType: 'JWT',
    Properties: {
      AuthMethod: 'RPS',
      SiteName: 'user.auth.xboxlive.com',
      RpsTicket: `d=${entrada}`,
    },
  });
  const ficha = await pedirFicha('https://xsts.auth.xboxlive.com/xsts/authorize', prazo, {
    RelyingParty: 'http://xboxlive.com',
    TokenType: 'JWT',
    Properties: { SandboxId: 'RETAIL', UserTokens: [pessoa.Token] },
  });
  const [quem] = ficha.DisplayClaims.xui;
  if (!quem?.xid) throw semConta();
  return {
    xuid: quem.xid,
    gamertag: quem.gtg ?? 'Xbox',
    autorizacao: `XBL3.0 x=${quem.uhs};${ficha.Token}`,
    vence: Date.parse(ficha.NotAfter),
  };
}

interface Ficha {
  Token: string;
  NotAfter: string;
  DisplayClaims: { xui: { uhs: string; xid?: string; gtg?: string }[] };
}

const semConta = () =>
  new ErroDoApp(
    403,
    'sem_conta_xbox',
    'Essa conta Microsoft não tem perfil no Xbox. Entre com a que você usa no console ou no app Xbox.',
  );

/** Por que o Xbox recusa uma conta. A Microsoft não publica a lista destes números. */
const RECUSAS: Record<number, () => ErroDoApp> = {
  2148916233: semConta,
  2148916235: () => new ErroDoApp(403, 'xbox_recusou', 'O Xbox não funciona no país dessa conta.'),
  2148916238: () =>
    new ErroDoApp(
      403,
      'xbox_recusou',
      'O Xbox não deixa ligar a conta de um menor de idade fora de uma família da Microsoft.',
    ),
};

async function pedirFicha(endereco: string, prazo: AbortSignal, corpo: object): Promise<Ficha> {
  const resposta = await fetch(endereco, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'x-xbl-contract-version': '1' },
    body: JSON.stringify(corpo),
    signal: prazo,
  }).catch(() => null);
  const dados = await resposta?.json<Ficha & { XErr?: number }>().catch(() => null);
  if (resposta?.ok && dados) return dados;
  const XErr = dados?.XErr;
  console.error('entrada no xbox', new URL(endereco).host, resposta?.status ?? 'sem resposta', XErr ?? '');
  throw RECUSAS[XErr ?? 0]?.() ?? xboxForaDoAr();
}

function falhar(erro: ErroDoApp): never {
  throw erro;
}
