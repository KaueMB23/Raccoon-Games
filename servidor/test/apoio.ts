import { DatabaseSync } from 'node:sqlite';
import { mock } from 'node:test';
import servidor, { Pessoas, type Ambiente } from '../src/index.ts';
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

let pessoas = pessoasNaMemoria();
export const esquecerPessoas = () => (pessoas = pessoasNaMemoria());

/** Chamar o objeto de verdade é sempre assíncrono. */
const comoNaCloudflare = () =>
  new Proxy(pessoas, {
    get: (alvo, nome) => async (...valores: unknown[]) =>
      (alvo[nome as keyof Pessoas] as (...v: unknown[]) => unknown).apply(alvo, valores),
  });

const ambiente = {
  CHAVE_STEAM: 'chave-de-teste',
  SEGREDO_DA_SESSAO: SEGREDO,
  LIMITE: { limit: async () => ({ success: permitido }) },
  PESSOAS: { getByName: comoNaCloudflare },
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
