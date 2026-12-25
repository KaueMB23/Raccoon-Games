import { DatabaseSync } from 'node:sqlite';
import { mock } from 'node:test';
import servidor, { ContaXbox, Pessoas, type Ambiente } from '../src/index.ts';
import { assinar } from '../src/assinatura.ts';

export const CONTA = '76561190000000001';
export const SEGREDO = 'segredo-de-teste-com-mais-de-32-letras';

let permitido = true;
export const bloquearPedidos = (bloquear: boolean) => (permitido = !bloquear);

/** O objeto da Cloudflare, com um SQLite na memória no lugar do dela. */
function pessoasNaMemoria(): Pessoas {
  const banco = new DatabaseSync(':memory:');
  const exec = (comando: string, ...valores: (string | number | null)[]) => {
    const linhas = banco.prepare(comando).all(...valores);
    return { toArray: () => linhas };
  };
  return new Pessoas({ storage: { sql: { exec } } } as never, {} as never);
}

/** O que cada conta do Xbox guarda, pelo número da Steam. */
export const guardadoDoXbox = new Map<string, Map<string, unknown>>();
const contasXbox = new Map<string, ContaXbox>();

/** Como a Cloudflare faz de tempos em tempos: só sobra o que está guardado. */
export const adormecerXbox = () => contasXbox.clear();

function contaXbox(nome: string): ContaXbox {
  const guardado = guardadoDoXbox.get(nome) ?? new Map<string, unknown>();
  guardadoDoXbox.set(nome, guardado);
  const kv = {
    get: (chave: string) => structuredClone(guardado.get(chave)),
    put: (chave: string, valor: unknown) => void guardado.set(chave, structuredClone(valor)),
    delete: (chave: string) => guardado.delete(chave),
    list: ({ prefix }: { prefix: string }) =>
      [...guardado].filter(([chave]) => chave.startsWith(prefix)).map((par) => structuredClone(par)),
  };
  const contexto = { storage: { kv, deleteAll: async () => guardado.clear() } };
  const conta = contasXbox.get(nome) ?? new ContaXbox(contexto as never, ambiente);
  contasXbox.set(nome, conta);
  return conta;
}

let pessoas = pessoasNaMemoria();
export const esquecerPessoas = () => {
  pessoas = pessoasNaMemoria();
  contasXbox.clear();
  guardadoDoXbox.clear();
};

/** Chamar o objeto de verdade é sempre assíncrono, e o que passa é copiado. */
const comoNaCloudflare = <T extends object>(objeto: T) =>
  new Proxy(objeto, {
    get: (alvo, nome) => async (...valores: unknown[]) =>
      structuredClone(await (alvo[nome as keyof T] as (...v: unknown[]) => unknown).apply(alvo, valores)),
  });

const ambiente = {
  CHAVE_STEAM: 'chave-de-teste',
  SEGREDO_DA_SESSAO: SEGREDO,
  APP_DO_XBOX: 'app-de-teste',
  SEGREDO_DO_XBOX: 'segredo-do-app',
  LIMITE: { limit: async () => ({ success: permitido }) },
  PESSOAS: { getByName: () => comoNaCloudflare(pessoas) },
  XBOX: { getByName: (nome: string) => comoNaCloudflare(contaXbox(nome)) },
} as unknown as Ambiente;

export const chamar = (caminho: string, opcoes?: RequestInit, mudancas?: { [N in keyof Ambiente]?: unknown }) =>
  servidor.fetch(new Request(`https://servidor.teste${caminho}`, opcoes) as never, {
    ...ambiente,
    ...mudancas,
  } as Ambiente);

export const comSessao = async (caminho: string, opcoes?: RequestInit, conta = CONTA) =>
  chamar(caminho, {
    ...opcoes,
    headers: { Authorization: `Bearer ${await assinar(SEGREDO, 'sessao', { conta }, 60)}` },
  });

type Resposta = object | string | number;

/** Finge a Steam: cada método responde com um JSON, um texto, um status ou uma resposta pronta. */
export function fingirSteam(respostas: Record<string, Resposta | ((url: URL) => Resposta)>) {
  const pedidos: { url: URL; opcoes?: RequestInit }[] = [];
  mock.method(globalThis, 'fetch', async (endereco: string, opcoes?: RequestInit) => {
    const url = new URL(endereco);
    pedidos.push({ url, opcoes });
    const nome = Object.keys(respostas).find((n) => url.pathname.includes(n));
    if (!nome) throw new Error(`Consulta inesperada: ${url.pathname}`);
    const resposta = respostas[nome]!;
    const corpo = typeof resposta === 'function' ? resposta(url) : resposta;
    if (corpo instanceof Response) return corpo;
    if (typeof corpo === 'number') return new Response('erro', { status: corpo });
    return typeof corpo === 'string' ? new Response(corpo) : Response.json(corpo);
  });
  return pedidos;
}
