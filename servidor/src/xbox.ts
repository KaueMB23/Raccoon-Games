import { xboxForaDoAr } from './erros.ts';
import type { Acesso } from './microsoft.ts';

/** Pedidos por leitura. A Cloudflare grátis corta em 50, e entrar na conta gasta 3. */
const PEDIDOS = 45;

/** Quantos jogos vão em cada pedido de conquistas. */
const JOGOS_POR_PEDIDO = 20;

const CONQUISTAS_POR_PAGINA = 1000;

/** Um jogo que a pessoa abriu, como o Xbox lista. */
export interface Titulo {
  titleId: string;
  name: string;
  type: string;
  displayImage?: string | null;
  achievement?: {
    currentAchievements: number;
    /** Vem zerado nos jogos do Xbox One em diante. */
    totalAchievements: number;
    currentGamerscore: number;
    totalGamerscore: number;
    /** 1 nos jogos do Xbox 360, que têm outro formato de conquista. */
    sourceVersion: number;
  } | null;
  titleHistory?: { lastTimePlayed: string; visible: boolean } | null;
  images?: { url: string; type: string }[] | null;
  detail?: {
    description?: string | null;
    shortDescription?: string | null;
    genres?: string[] | null;
    releaseDate?: string | null;
  } | null;
}

export interface ConquistaDoXbox {
  nome: string;
  comoGanhar: string | null;
  secreta: boolean;
  /** Dos jogadores que a ganharam. Nulo se o Xbox não disser. */
  porcento: number | null;
  /** Em segundos. Zero se foi ganha sem internet, e nulo se ainda falta. */
  ganhaEm: number | null;
}

/** O que os dois formatos de conquista têm igual. */
interface Conquista {
  name: string;
  description: string;
  lockedDescription: string;
  isSecret: boolean;
  isRevoked: boolean;
  rarity?: { currentPercentage: number } | null;
}

interface ConquistaNova extends Conquista {
  progressState: string;
  progression?: { timeUnlocked: string } | null;
  titleAssociations: { id: number }[];
}

interface ConquistaDo360 extends Conquista {
  id: number;
  titleId: number;
  timeUnlocked: string;
}

type Conquistas = Map<string, ConquistaDoXbox[]>;

export const doXbox360 = (titulo: Titulo) => titulo.achievement?.sourceVersion === 1;

/**
 * Leitura da conta do Xbox de uma pessoa, com o acesso que ela deu.
 *
 * Só a parte das conquistas dos jogos novos é documentada. O resto é o que o
 * próprio app do Xbox usa, descrito em https://github.com/tr4nt0r/python-xbox.
 */
export class Xbox {
  readonly #acesso: Acesso;
  readonly #prazo: AbortSignal;
  #restam = PEDIDOS;

  constructor(acesso: Acesso, prazo: AbortSignal) {
    this.#acesso = acesso;
    this.#prazo = prazo;
  }

  /** Tudo o que a pessoa já abriu e não escondeu, do mais novo ao mais antigo. */
  async titulos(): Promise<Titulo[]> {
    const { titles } = await this.#ler<{ titles: Titulo[] }>(
      `${this.#titlehub}/titles/titlehistory/decoration/achievement,image?maxItems=10000`,
      2,
    );
    return titles.filter((t) => t.type === 'Game' && t.titleHistory?.visible !== false);
  }

  /** Um jogo só, com a descrição. */
  async titulo(id: string): Promise<Titulo | undefined> {
    const { titles } = await this.#ler<{ titles: Titulo[] }>(
      `${this.#titlehub}/titles/titleid(${id})/decoration/achievement,image,detail`,
      2,
    );
    return titles[0];
  }

  /** Quanto tempo a pessoa jogou. Fica de fora o jogo que não conta o tempo. */
  async minutos(ids: string[]): Promise<Map<string, number>> {
    if (ids.length === 0) return new Map();
    const { statlistscollection } = await this.#ler<{
      statlistscollection: { stats: { titleid?: string; value?: string }[] }[];
    }>('https://userstats.xboxlive.com/batch', 2, {
      arrangebyfield: 'xuid',
      xuids: [this.#acesso.xuid],
      stats: ids.map((titleId) => ({ name: 'MinutesPlayed', titleId })),
    });
    return new Map(
      statlistscollection
        .flatMap((lista) => lista.stats)
        .flatMap(({ titleid, value }) =>
          titleid && value ? [[titleid, Math.round(Number(value))] as const] : [],
        ),
    );
  }

  /**
   * Todas as conquistas de cada jogo, as ganhas e as que faltam. Não vêm os jogos
   * que não deu para ler inteiros, por falha ou pelo limite de pedidos.
   */
  async conquistas(ids: string[]): Promise<Conquistas> {
    const lotes = [];
    for (let i = 0; i < ids.length; i += JOGOS_POR_PEDIDO) {
      lotes.push(this.#lerLote(ids.slice(i, i + JOGOS_POR_PEDIDO)).catch((): Conquistas => new Map()));
    }
    return new Map((await Promise.all(lotes)).flatMap((lote) => [...lote]));
  }

  async #lerLote(ids: string[]): Promise<Conquistas> {
    const lidas = await this.#paginas<ConquistaNova>(`achievements?titleId=${ids.join(',')}`, 4);
    if (lidas === 'recusado') {
      // Um jogo estranho no meio não pode esconder os outros. Ele fica sem nenhuma.
      if (ids.length === 1) return new Map([[ids[0]!, []]]);
      const meio = Math.ceil(ids.length / 2);
      const metades = await Promise.all([
        this.#lerLote(ids.slice(0, meio)),
        this.#lerLote(ids.slice(meio)),
      ]);
      return new Map(metades.flatMap((metade) => [...metade]));
    }
    if (lidas === 'sem pedidos') return new Map();
    const porJogo: Conquistas = new Map(ids.map((id) => [id, []]));
    for (const conquista of lidas) {
      const ganha = conquista.progressState === 'Achieved';
      const pronta = ler(conquista, ganha ? segundos(conquista.progression?.timeUnlocked) : null);
      for (const { id } of conquista.titleAssociations) porJogo.get(`${id}`)?.push(pronta);
    }
    return porJogo;
  }

  /** As que a pessoa ganhou em todos os jogos de Xbox 360. Nulo se não deu para ler. */
  async ganhasNo360(): Promise<Conquistas | null> {
    const lidas = await this.#paginas<ConquistaDo360>(
      'achievements?unlockedOnly=true&orderBy=UnlockTime',
      3,
    ).catch(() => 'falhou');
    if (typeof lidas === 'string') return null;
    return Map.groupBy(
      lidas.map((c) => ({ jogo: `${c.titleId}`, ...ler(c, segundos(c.timeUnlocked)) })),
      ({ jogo }) => jogo,
    );
  }

  /** As que faltam em um jogo de Xbox 360, sabendo os nomes das ganhas. */
  async faltamNo360(id: string, ganhas: Set<string>): Promise<ConquistaDoXbox[]> {
    // Este pedido lista todas, mas não diz quais a pessoa já tem.
    const todas = await this.#paginas<ConquistaDo360>(`titleachievements?titleId=${id}`, 3);
    if (typeof todas === 'string') throw xboxForaDoAr();
    return todas.map((c) => ler(c, null)).filter((c) => !ganhas.has(c.nome));
  }

  async #paginas<T extends Conquista>(
    pedido: string,
    versao: number,
  ): Promise<T[] | 'recusado' | 'sem pedidos'> {
    const lidas: T[] = [];
    let continua = '';
    do {
      if (this.#restam <= 0) return 'sem pedidos';
      const pagina = await this.#ler<{
        achievements: T[];
        pagingInfo?: { continuationToken?: string | null } | null;
      } | null>(
        `https://achievements.xboxlive.com/users/xuid(${this.#acesso.xuid})/${pedido}` +
          `&maxItems=${CONQUISTAS_POR_PAGINA}${continua}`,
        versao,
        undefined,
        { nuloEm: [400, 404] },
      );
      if (!pagina) return 'recusado';
      lidas.push(...pagina.achievements);
      const proxima = pagina.pagingInfo?.continuationToken;
      continua = proxima ? `&continuationToken=${encodeURIComponent(proxima)}` : '';
    } while (continua);
    return lidas.filter((c) => !c.isRevoked);
  }

  get #titlehub() {
    return `https://titlehub.xboxlive.com/users/xuid(${this.#acesso.xuid})`;
  }

  async #ler<T>(
    endereco: string,
    versao: number,
    corpo?: object,
    { nuloEm = [] as number[] } = {},
  ): Promise<T> {
    this.#restam--;
    const resposta = await fetch(endereco, {
      method: corpo ? 'POST' : 'GET',
      headers: {
        Authorization: this.#acesso.autorizacao,
        'x-xbl-contract-version': `${versao}`,
        // Os nomes em português são os que batem com os da Steam.
        'Accept-Language': 'pt-BR, en-US',
        'Content-Type': 'application/json',
      },
      body: corpo ? JSON.stringify(corpo) : null,
      signal: this.#prazo,
    }).catch(() => null);
    const dados = resposta?.ok ? await resposta.json<T>().catch(() => null) : null;
    if (dados) return dados;
    // Sem o caminho, que leva o número da conta da pessoa.
    console.error('xbox', new URL(endereco).host, versao, resposta?.status ?? 'sem resposta');
    if (resposta && nuloEm.includes(resposta.status)) return null as T;
    throw xboxForaDoAr();
  }
}

const ler = (c: Conquista, ganhaEm: number | null): ConquistaDoXbox => ({
  nome: c.name,
  comoGanhar: c.lockedDescription || c.description || null,
  secreta: c.isSecret,
  porcento: c.rarity?.currentPercentage ?? null,
  ganhaEm,
});

/** O Xbox usa anos como 1753 quando não sabe a data. */
export const segundos = (data: string | undefined) =>
  Math.max(0, Math.floor(Date.parse(data ?? '') / 1000) || 0);

/** A capa em pé, se houver. O app só abre endereços com https. */
export function capaDoXbox({ images, displayImage }: Titulo): string | null {
  const poster = imagemDoXbox(images, ['Poster']);
  // Sem pedir o tamanho, vem a imagem original, de mais de um megabyte.
  if (poster) return poster.includes('?') ? poster : `${poster}?q=90&w=400&h=600`;
  return imagemDoXbox(images, ['BoxArt', 'BrandedKeyArt']) ?? (displayImage ? comHttps(displayImage) : null);
}

export function imagemDoXbox(images: Titulo['images'], tipos: string[]): string | null {
  for (const tipo of tipos) {
    const url = images?.find((i) => i.type === tipo)?.url;
    if (url) return comHttps(url);
  }
  return null;
}

const comHttps = (url: string) =>
  url.replace(/^http:/, 'https:').replace('//images-eds.xboxlive.com/', '//images-eds-ssl.xboxlive.com/');
