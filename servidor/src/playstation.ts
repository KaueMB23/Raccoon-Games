/**
 * Leitura do PlayStation com uma conta da PSN que é só do app.
 *
 * A Sony não oferece leitura oficial. A psn-api usa os mesmos endereços do
 * aplicativo dela, e só dá para ver quem deixa o histórico de jogos aberto. O
 * código npsso de um usuário nunca deve passar por aqui, porque vale como a senha
 * dele.
 */
import {
  getProfileFromUserName,
  getTitleTrophies,
  getUserPlayedGames,
  getUserTitles,
  getUserTrophiesEarnedForTitle,
  type TrophyTitle,
} from 'psn-api';
import { nomeSolto } from './biblioteca.ts';
import { segundos, type ConquistaLida } from './contas.ts';
import { historicoFechado, playstationForaDoAr, psnNaoEncontrada } from './erros.ts';

/** O máximo que a Sony manda por vez em cada lista. */
const TITULOS_POR_PAGINA = 800;
const JOGADOS_POR_PAGINA = 200;

/** Quantas consultas cada leitura gasta. Quem lê precisa reservá-las antes. */
export const CONSULTAS = { pessoa: 1, titulos: 2, jogados: 3, trofeus: 2 } as const;

const EM_PORTUGUES = { headerOverrides: { 'Accept-Language': 'pt-BR' } };

/** Um jogo da lista de troféus de uma pessoa. */
export interface TituloDaPsn {
  id: string;
  /** Muda entre o PS5 e os consoles anteriores, e as consultas do jogo o pedem. */
  servico: 'trophy' | 'trophy2';
  nome: string;
  capa: string | null;
  /** Quando ela ganhou o último troféu, em segundos. */
  aberto: number;
  ganhos: number;
  total: number;
  platina: boolean;
}

export type Jogados = Map<string, { minutos: number; aberto: number }>;

export class PlayStation {
  readonly #entrada: { accessToken: string };
  readonly #prazo: AbortSignal;

  constructor(acesso: string, prazo: AbortSignal) {
    this.#entrada = { accessToken: acesso };
    this.#prazo = prazo;
  }

  /** Quem usa o ID online `nome`, com o texto que ela escreveu no perfil. */
  async pessoa(nome: string): Promise<{ id: string; nome: string; sobreMim: string }> {
    const { profile } = await this.#ler('pessoa', getProfileFromUserName(this.#entrada, nome));
    return { id: profile.accountId, nome: profile.onlineId, sobreMim: profile.aboutMe ?? '' };
  }

  /** Os jogos que ela já abriu, do troféu mais novo ao mais antigo. */
  async titulos(conta: string): Promise<TituloDaPsn[]> {
    const titulos = await this.#paginas(CONSULTAS.titulos, TITULOS_POR_PAGINA, async (pagina) => {
      const resposta = getUserTitles(this.#entrada, conta, { ...pagina, ...EM_PORTUGUES });
      return (await this.#ler('jogos', resposta, 'trophyTitles')).trophyTitles;
    });
    return titulos.map(paraTitulo);
  }

  /**
   * Quanto tempo ela jogou e quando abriu cada jogo, pelo [nomeSolto] dele: esta
   * lista usa outros números. Só tem os jogos do PS4 em diante.
   */
  async jogados(conta: string): Promise<Jogados> {
    const lidos = await this.#paginas(CONSULTAS.jogados, JOGADOS_POR_PAGINA, async (pagina) => {
      const resposta = getUserPlayedGames(this.#entrada, conta, pagina);
      return (await this.#ler('tempo de jogo', resposta, 'titles')).titles;
    });
    const jogados: Jogados = new Map();
    // As versões do PS4 e do PS5 vêm separadas, com o mesmo nome.
    for (const { name, playDuration, lastPlayedDateTime } of lidos) {
      const { minutos = 0, aberto = 0 } = jogados.get(nomeSolto(name)) ?? {};
      jogados.set(nomeSolto(name), {
        minutos: minutos + minutosDe(playDuration),
        aberto: Math.max(aberto, segundos(lastPlayedDateTime)),
      });
    }
    return jogados;
  }

  /** Todos os troféus de um jogo, os que ela ganhou e os que faltam. */
  async trofeus(conta: string, { id, servico }: Pick<TituloDaPsn, 'id' | 'servico'>): Promise<ConquistaLida[]> {
    const opcoes = { npServiceName: servico, ...EM_PORTUGUES };
    // Uma lista tem os nomes, e a outra, o que a pessoa ganhou e a raridade.
    const [lista, daPessoa] = await Promise.all([
      this.#ler('troféus', getTitleTrophies(this.#entrada, id, 'all', opcoes), 'trophies'),
      this.#ler(
        'troféus da pessoa',
        getUserTrophiesEarnedForTitle(this.#entrada, conta, id, 'all', opcoes),
        'trophies',
      ),
    ]);
    const nomes = new Map(lista.trophies.map((trofeu) => [trofeu.trophyId, trofeu]));
    return daPessoa.trophies.flatMap((trofeu) => {
      const { trophyName, trophyDetail } = nomes.get(trofeu.trophyId) ?? {};
      if (!trophyName) return [];
      return {
        nome: trophyName.trim(),
        comoGanhar: trophyDetail?.trim() || null,
        secreta: trofeu.trophyHidden,
        porcento: trofeu.trophyEarnedRate ? Number(trofeu.trophyEarnedRate) : null,
        ganhaEm: trofeu.earned ? segundos(trofeu.earnedDateTime) : null,
      };
    });
  }

  async #paginas<T>(
    maximo: number,
    limit: number,
    ler: (pagina: { limit: number; offset: number }) => Promise<T[]>,
  ): Promise<T[]> {
    const tudo: T[] = [];
    for (let i = 0; i < maximo; i++) {
      const pagina = await ler({ limit, offset: i * limit });
      tudo.push(...pagina);
      if (pagina.length < limit) break;
    }
    return tudo;
  }

  /** A psn-api devolve alguns erros da Sony como se fossem a resposta, sem `campo`. */
  async #ler<T extends object>(oQue: string, resposta: Promise<T>, campo?: keyof T): Promise<T> {
    try {
      const dados = await comPrazo(resposta, this.#prazo);
      if (campo && !dados[campo]) throw new Error(JSON.stringify(dados));
      return dados;
    } catch (erro) {
      const motivo = erro instanceof Error ? erro.message : '';
      if (/not permitted by access control/i.test(motivo)) throw historicoFechado();
      if (oQue === 'pessoa' && /not found/i.test(motivo)) throw psnNaoEncontrada();
      console.error('playstation', oQue, semContas(motivo));
      throw playstationForaDoAr();
    }
  }
}

/** Os textos de erro da Sony podem levar o número da conta da pessoa. */
export const semContas = (motivo: string) => motivo.replace(/\d{5,}/g, '#').trim().slice(0, 200);

/** A psn-api não deixa cancelar uma consulta, só parar de esperar por ela. */
export function comPrazo<T>(resposta: Promise<T>, prazo: AbortSignal): Promise<T> {
  return Promise.race([
    resposta,
    new Promise<never>((_, recusar) => {
      if (prazo.aborted) recusar(prazo.reason);
      prazo.addEventListener('abort', () => recusar(prazo.reason), { once: true });
    }),
  ]);
}

const paraTitulo = (titulo: TrophyTitle): TituloDaPsn => ({
  id: titulo.npCommunicationId,
  servico: titulo.npServiceName,
  nome: titulo.trophyTitleName.replace(/\s+/g, ' ').trim(),
  capa: titulo.trophyTitleIconUrl?.replace(/^http:/, 'https:') || null,
  aberto: segundos(titulo.lastUpdatedDateTime),
  ganhos: somarTipos(titulo.earnedTrophies),
  total: somarTipos(titulo.definedTrophies),
  platina: titulo.earnedTrophies.platinum > 0,
});

const somarTipos = ({ bronze, silver, gold, platinum }: TrophyTitle['definedTrophies']) =>
  bronze + silver + gold + platinum;

/** De "PT228H56M33S" para minutos. */
function minutosDe(duracao: string): number {
  const [, dias = 0, horas = 0, minutos = 0] =
    /^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?.*)?$/.exec(duracao) ?? [];
  return Number(dias) * 1440 + Number(horas) * 60 + Number(minutos);
}

/** Se um texto pode ser um ID online, sem perguntar à Sony. */
export const idOnlineValido = (nome: unknown): nome is string =>
  typeof nome === 'string' && /^[A-Za-z][\w-]{2,15}$/.test(nome);
