import { assinar, conferir, marcaDe, resumo } from './assinatura.ts';
import { ErroDoApp, loginRecusado, steamForaDoAr } from './erros.ts';

/**
 * Login pela página da própria Steam (OpenID 2.0). A senha nunca passa aqui.
 *
 * 1. O app sorteia um segredo e abre /steam/entrar com o resumo dele, o desafio.
 * 2. A Steam devolve a pessoa para /steam/volta, que abre o app com um código.
 * 3. O app troca o código e o segredo por uma sessão. Outro aplicativo que
 *    capture o código no celular não tem o segredo.
 */
const STEAM = 'https://steamcommunity.com/openid/login';
const OPENID = 'http://specs.openid.net/auth/2.0';
const APP = 'com.raccoongames.app://steam';

const VALIDADE_DO_CODIGO = 2 * 60;

/** Em segundos. */
export const VALIDADE_DA_SESSAO = 180 * 24 * 60 * 60;

/** Quem está pedindo, tirado do cabeçalho que o servidor assinou. */
export interface Sessao {
  /** Número da conta Steam. */
  conta: string;
  /** A conta sem dizer qual é. */
  marca: string;
  /** Identifica esta sessão, sem servir para entrar com ela. */
  chave: string;
  /** Quando a pessoa entrou, em segundos. */
  emitida: number;
}

export const agora = () => Math.floor(Date.now() / 1000);

/** Campos que a Steam precisa ter assinado para a resposta valer. */
const ASSINADOS = ['op_endpoint', 'claimed_id', 'identity', 'return_to', 'response_nonce'];

/** O desafio que o app mandou, se tiver o formato certo. */
export function conferirDesafio(desafio: string | null): string {
  if (desafio && /^[\w-]{43}$/.test(desafio)) return desafio;
  throw new ErroDoApp(400, 'pedido_invalido', 'Falta o desafio do login.');
}

export function enderecoDeEntrada(origem: string, desafio: string): string {
  const url = new URL(STEAM);
  url.search = new URLSearchParams({
    'openid.ns': OPENID,
    'openid.mode': 'checkid_setup',
    'openid.return_to': `${origem}/steam/volta?desafio=${desafio}`,
    'openid.realm': origem,
    'openid.identity': `${OPENID}/identifier_select`,
    'openid.claimed_id': `${OPENID}/identifier_select`,
  }).toString();
  return url.href;
}

/** Endereço que reabre o app, com o código de login ou com o erro. */
export async function voltarParaOApp(volta: URL, segredoDoServidor: string): Promise<string> {
  const desafio = volta.searchParams.get('desafio') ?? '';
  const conta = await contaConfirmada(volta, desafio);
  if (!conta) return `${APP}?erro=login_recusado`;
  const codigo = await assinar(segredoDoServidor, 'codigo', { conta, desafio }, VALIDADE_DO_CODIGO);
  return `${APP}?codigo=${codigo}`;
}

async function contaConfirmada(volta: URL, desafio: string): Promise<string | null> {
  const resposta = volta.searchParams;
  const campo = (nome: string) => resposta.get(`openid.${nome}`) ?? '';
  const conta = /^https?:\/\/steamcommunity\.com\/openid\/id\/(\d{17})$/.exec(campo('claimed_id'))?.[1];
  const assinados = campo('signed').split(',');
  const coerente =
    conta !== undefined &&
    campo('ns') === OPENID &&
    campo('mode') === 'id_res' &&
    campo('op_endpoint') === STEAM &&
    campo('identity') === campo('claimed_id') &&
    campo('return_to') === `${volta.origin}/steam/volta?desafio=${desafio}` &&
    ASSINADOS.every((nome) => assinados.includes(nome));
  if (!coerente) return null;

  // Só a Steam sabe dizer se a assinatura é dela.
  const pergunta = new URLSearchParams();
  for (const [nome, valor] of resposta) if (nome.startsWith('openid.')) pergunta.set(nome, valor);
  pergunta.set('openid.mode', 'check_authentication');
  const conferencia = await fetch(STEAM, { method: 'POST', body: pergunta }).catch(() => null);
  if (!conferencia?.ok) throw steamForaDoAr();
  return (await conferencia.text()).split('\n').includes('is_valid:true') ? conta : null;
}

export async function abrirSessao(
  pedido: { codigo?: unknown; segredo?: unknown } | null,
  segredoDoServidor: string,
): Promise<{ sessao: string }> {
  const { codigo, segredo } = pedido ?? {};
  const dados =
    typeof codigo === 'string' ? await conferir(segredoDoServidor, 'codigo', codigo) : null;
  if (!dados?.conta || typeof segredo !== 'string' || (await resumo(segredo)) !== dados.desafio) {
    throw loginRecusado();
  }
  const sessao = { conta: dados.conta, emitida: `${agora()}` };
  return { sessao: await assinar(segredoDoServidor, 'sessao', sessao, VALIDADE_DA_SESSAO) };
}

/**
 * Nula sem uma sessão assinada e no prazo. Se ela foi encerrada antes disso, quem
 * sabe é `Pessoas.encerrada`.
 */
export async function sessaoDe(pedido: Request, segredoDoServidor: string): Promise<Sessao | null> {
  const texto = /^Bearer (.+)$/.exec(pedido.headers.get('Authorization') ?? '')?.[1];
  const dados = texto ? await conferir(segredoDoServidor, 'sessao', texto) : null;
  if (!texto || !dados?.conta) return null;
  return {
    conta: dados.conta,
    marca: await marcaDe(segredoDoServidor, dados.conta),
    chave: await resumo(texto),
    // As sessões criadas até a versão 0.4.2 não dizem quando começaram.
    emitida: Number(dados.emitida ?? 0),
  };
}
