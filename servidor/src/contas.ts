/** O que as contas do Xbox e do PlayStation têm igual. */
import { ErroDoApp } from './erros.ts';
import { PONTOS, raridadeDe, type Raridade } from './raridade.ts';

/** Quantas conquistas por fazer guardar de cada jogo, para as caçadas. */
const SUGESTOES = 6;

/** A raridade muda com o tempo, então os jogos parados também são relidos. */
export const VALIDADE_DO_JOGO = 30 * 24 * 60 * 60;

/** Uma conquista ou um troféu, como a loja informa. */
export interface ConquistaLida {
  nome: string;
  comoGanhar: string | null;
  secreta: boolean;
  /** Dos jogadores que a ganharam. Nulo se a loja não disser. */
  porcento: number | null;
  /** Em segundos. Zero se a loja não souber quando, e nulo se ainda falta. */
  ganhaEm: number | null;
}

export interface JogoDaConta {
  id: string;
  nome: string;
  capa: string | null;
  /** Nulos se a loja não conta o tempo. */
  minutos: number | null;
  /** Quando a pessoa abriu pela última vez, em segundos. Zero se a loja não souber. */
  aberto: number;
  total: number;
  /**
   * Só no PlayStation. A platina pede tudo do jogo original, e os troféus que faltarem
   * são de conteúdo que veio depois, como uma DLC. Por isso ela já é o jogo completo.
   */
  platina?: boolean;
  conquistas: { nome: string; raridade: Raridade; ganhaEm: number }[];
  /** As que mais compensam tentar, da melhor para a pior. */
  sugestoes: { nome: string; raridade: Raridade; comoGanhar: string }[];
}

/** Separa as ganhas das que vale a pena sugerir. */
export function separar(lidas: ConquistaLida[]): Pick<JogoDaConta, 'conquistas' | 'sugestoes'> {
  const comRaridade = lidas.map((c) => ({ ...c, raridade: raridadeDe(c.porcento ?? 100) }));
  return {
    conquistas: comRaridade.flatMap(({ nome, raridade, ganhaEm }) =>
      ganhaEm === null ? [] : [{ nome, raridade, ganhaEm }],
    ),
    sugestoes: comRaridade
      .filter((c) => c.ganhaEm === null && !c.secreta && c.comoGanhar && c.porcento)
      .sort((a, b) => PONTOS[b.raridade] * b.porcento! - PONTOS[a.raridade] * a.porcento!)
      .slice(0, SUGESTOES)
      .map(({ nome, raridade, comoGanhar }) => ({ nome, raridade, comoGanhar: comoGanhar! })),
  };
}

/** As que a pessoa ainda não ganhou, como a página do jogo mostra. */
export const asQueFaltam = (lidas: ConquistaLida[]) =>
  lidas
    .filter((c) => c.ganhaEm === null)
    .map(({ nome, comoGanhar, secreta, porcento }) => ({
      nome,
      raridade: raridadeDe(porcento ?? 100),
      comoGanhar: secreta ? null : comoGanhar,
    }));

/** Zero se a loja não sabe a data. O Xbox usa anos como 1753 para isso. */
export const segundos = (data: string | undefined) =>
  Math.max(0, Math.floor(Date.parse(data ?? '') / 1000) || 0);

/** Um erro lançado em um Durable Object chega lá fora sem o código dele. Assim ele vai. */
export type Resposta<T> = { certo: T } | { erro: { status: number; codigo: string; mensagem: string } };

export function abrir<T>(resposta: Resposta<T>): T {
  if ('certo' in resposta) return resposta.certo;
  const { status, codigo, mensagem } = resposta.erro;
  throw new ErroDoApp(status, codigo, mensagem);
}

export async function responder<T>(fazer: () => Promise<T>): Promise<Resposta<T>> {
  try {
    return { certo: await fazer() };
  } catch (erro) {
    if (!(erro instanceof ErroDoApp)) throw erro;
    return { erro: { status: erro.status, codigo: erro.codigo, mensagem: erro.message } };
  }
}
