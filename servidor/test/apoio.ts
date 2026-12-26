import { DatabaseSync } from 'node:sqlite';
import { mock } from 'node:test';
import servidor, {
  ContaDaSony,
  ContaPlayStation,
  ContaXbox,
  Pessoas,
  type Ambiente,
} from '../src/index.ts';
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

/** Os objetos de uma das classes, cada um com o que guarda e a hora do alarme. */
class Objetos<T extends object> {
  readonly guardado = new Map<string, Map<string, unknown>>();
  readonly alarmes = new Map<string, number>();
  readonly #vivos = new Map<string, T>();
  readonly #criar: (contexto: never) => T;

  constructor(criar: (contexto: never) => T) {
    this.#criar = criar;
  }

  /** Como a Cloudflare faz de tempos em tempos: só sobra o que está guardado. */
  adormecer = () => this.#vivos.clear();

  esquecer() {
    this.adormecer();
    this.guardado.clear();
    this.alarmes.clear();
  }

  getByName = (nome: string) => comoNaCloudflare(this.#objeto(nome));

  /** Toca o alarme de `nome`, se ele estiver marcado para agora. Falso se não. */
  async tocar(nome: string): Promise<boolean> {
    if (!(this.alarmes.get(nome)! <= Date.now())) return false;
    this.alarmes.delete(nome);
    await (this.#objeto(nome) as { alarm: () => Promise<void> }).alarm();
    return true;
  }

  #objeto(nome: string): T {
    const guardado = this.guardado.get(nome) ?? new Map<string, unknown>();
    this.guardado.set(nome, guardado);
    const kv = {
      get: (chave: string) => structuredClone(guardado.get(chave)),
      put: (chave: string, valor: unknown) => void guardado.set(chave, structuredClone(valor)),
      delete: (chave: string) => guardado.delete(chave),
      list: ({ prefix }: { prefix: string }) =>
        [...guardado].filter(([chave]) => chave.startsWith(prefix)).map((par) => structuredClone(par)),
    };
    const storage = {
      kv,
      deleteAll: async () => guardado.clear(),
      setAlarm: async (quando: number) => void this.alarmes.set(nome, quando),
      deleteAlarm: async () => void this.alarmes.delete(nome),
    };
    const objeto = this.#vivos.get(nome) ?? this.#criar({ storage } as never);
    this.#vivos.set(nome, objeto);
    return objeto;
  }
}

export const contasXbox = new Objetos((contexto) => new ContaXbox(contexto, ambiente));
export const contasPlayStation = new Objetos((contexto) => new ContaPlayStation(contexto, ambiente));
export const contaDaSony = new Objetos((contexto) => new ContaDaSony(contexto, ambiente));

let pessoas = pessoasNaMemoria();
export const esquecerPessoas = () => {
  pessoas = pessoasNaMemoria();
  for (const objetos of [contasXbox, contasPlayStation, contaDaSony]) objetos.esquecer();
};

/** Chamar o objeto de verdade é sempre assíncrono, e o que passa é copiado. */
function comoNaCloudflare<T extends object>(objeto: T): T {
  return new Proxy(objeto, {
    get: (alvo, nome) => async (...valores: unknown[]) =>
      structuredClone(await (alvo[nome as keyof T] as (...v: unknown[]) => unknown).apply(alvo, valores)),
  });
}

export const ambiente = {
  CHAVE_STEAM: 'chave-de-teste',
  SEGREDO_DA_SESSAO: SEGREDO,
  APP_DO_XBOX: 'app-de-teste',
  SEGREDO_DO_XBOX: 'segredo-do-app',
  LIMITE: { limit: async () => ({ success: permitido }) },
  PESSOAS: { getByName: () => comoNaCloudflare(pessoas) },
  CODIGO_DA_PSN: 'codigo-da-conta',
  XBOX: contasXbox,
  PLAYSTATION: contasPlayStation,
  SONY: contaDaSony,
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
