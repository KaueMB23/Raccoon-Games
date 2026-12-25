import { perfilPrivado, steamForaDoAr } from './erros.ts';

const API = 'https://api.steampowered.com';
const IMAGENS = 'https://shared.akamai.steamstatic.com/store_item_assets/';

/** Jogos por consulta, para o endereço não ficar grande demais. */
const JOGOS_POR_CONSULTA = 200;

export interface JogoDaConta {
  appid: number;
  name: string;
  playtime_forever: number;
  has_community_visible_stats?: boolean;
  rtime_last_played?: number;
}

export interface ConquistasDoJogo {
  appid: number;
  total_achievements?: number;
  achievements?: { name: string; player_percent_unlocked: string }[];
}

export interface ConquistaDaConta {
  apiname: string;
  achieved: 0 | 1;
  unlocktime: number;
  name: string;
  description: string;
}

interface OpcaoDeCompra {
  packageid?: number;
  final_price_in_cents?: string;
  original_price_in_cents?: string;
}

export interface ItemDaLoja {
  appid: number;
  success: number;
  name: string;
  is_free?: boolean;
  is_coming_soon?: boolean;
  tagids?: number[];
  basic_info?: { short_description?: string };
  release?: { steam_release_date?: number; original_release_date?: number; original_steam_release_date?: number };
  assets?: { asset_url_format: string; library_capsule?: string; header?: string; library_hero?: string };
  purchase_options?: OpcaoDeCompra[];
}

/** Leitura da Steam. A chave só viaja no cabeçalho, nunca no endereço. */
export class Steam {
  readonly #chave: string;

  constructor(chave: string) {
    this.#chave = chave;
  }

  async perfil(conta: string): Promise<{ personaname: string; avatarfull: string } | undefined> {
    const { players } = await this.#ler<{
      players: { personaname: string; avatarfull: string }[];
    }>('ISteamUser/GetPlayerSummaries/v2', { steamids: conta });
    return players[0];
  }

  /** Nulo quando a pessoa não deixa públicos os detalhes dos jogos. */
  async jogos(conta: string): Promise<JogoDaConta[] | null> {
    const { game_count, games } = await this.#ler<{ game_count?: number; games?: JogoDaConta[] }>(
      'IPlayerService/GetOwnedGames/v1',
      { steamid: conta, include_appinfo: 'true', include_played_free_games: 'true' },
    );
    return game_count === undefined ? null : (games ?? []);
  }

  /**
   * Conquistas ganhas em muitos jogos de uma vez, já com a raridade.
   *
   * A Steam não documenta esta consulta. Se ela sumir, a alternativa
   * documentada é [conquistasDaConta] mais [raridades], jogo por jogo.
   */
  async conquistasGanhas(conta: string, appids: number[]): Promise<ConquistasDoJogo[]> {
    const partes = await emPartes(appids, (parte) =>
      this.#ler<{ games?: ConquistasDoJogo[] }>('IPlayerService/GetTopAchievementsForGames/v1', {
        input_json: JSON.stringify({
          steamid: conta,
          language: 'brazilian',
          max_achievements: 10000,
          appids: parte,
        }),
      }),
    );
    return partes.flatMap((p) => p.games ?? []);
  }

  /** Todas as conquistas de um jogo. Vazia se o jogo não tiver nenhuma. */
  async conquistasDaConta(conta: string, appid: number): Promise<ConquistaDaConta[]> {
    // Sem conquistas, ou sem o jogo na conta, a Steam responde com erro 400.
    const { achievements } = await this.#ler<{ achievements?: ConquistaDaConta[] }>(
      'ISteamUserStats/GetPlayerAchievements/v1',
      { steamid: conta, appid: `${appid}`, l: 'brazilian' },
      { vazioEm: [400] },
    );
    return achievements ?? [];
  }

  /** Porcentagem dos jogadores que ganhou cada conquista, pelo nome interno. */
  async raridades(appid: number): Promise<Map<string, number>> {
    const { achievements } = await this.#ler<{
      achievements?: { name: string; percent: string }[];
    }>('ISteamUserStats/GetGlobalAchievementPercentagesForApp/v2', { gameid: `${appid}` }, {
      vazioEm: [403],
    });
    return new Map(achievements?.map((c) => [c.name, Number(c.percent)]));
  }

  /** Lista de desejos. Vem vazia também quando o perfil é privado. */
  async desejos(conta: string): Promise<{ appid: number; priority: number; date_added: number }[]> {
    const { items } = await this.#ler<{
      items?: { appid: number; priority: number; date_added: number }[];
    }>('IWishlistService/GetWishlist/v1', { steamid: conta });
    return items ?? [];
  }

  /** O que a loja brasileira mostra de cada jogo. Jogos fora da loja não vêm. */
  async itensDaLoja(
    appids: number[],
    pedir: Record<string, boolean | number>,
  ): Promise<Map<number, ItemDaLoja>> {
    const partes = await emPartes(appids, (parte) =>
      this.#ler<{ store_items?: ItemDaLoja[] }>('IStoreBrowseService/GetItems/v1', {
        input_json: JSON.stringify({
          ids: parte.map((appid) => ({ appid })),
          context: { language: 'brazilian', country_code: 'BR' },
          data_request: pedir,
        }),
      }),
    );
    const itens = partes.flatMap((p) => p.store_items ?? []);
    return new Map(itens.filter((i) => i.success === 1).map((i) => [i.appid, i]));
  }

  async nomeDaCategoria(tagid: number): Promise<string | undefined> {
    const { tags } = await this.#ler<{ tags: { tagid: number; name: string }[] }>(
      'IStoreService/GetTagList/v1',
      { language: 'brazilian' },
    );
    return tags.find((t) => t.tagid === tagid)?.name;
  }

  async #ler<T>(
    metodo: string,
    parametros: Record<string, string>,
    { vazioEm = [] as number[] } = {},
  ): Promise<T> {
    const resposta = await fetch(`${API}/${metodo}/?${new URLSearchParams(parametros)}`, {
      headers: { 'x-webapi-key': this.#chave },
      signal: AbortSignal.timeout(15_000),
    }).catch(() => null);
    if (resposta && vazioEm.includes(resposta.status)) return {} as T;
    if (!resposta?.ok) {
      if ((await resposta?.text())?.includes('Profile is not public')) throw perfilPrivado();
      console.error('steam', metodo, resposta?.status ?? 'sem resposta');
      throw steamForaDoAr();
    }
    // Cada grupo de consultas embrulha a resposta com um nome diferente.
    const [conteudo] = Object.values(await resposta.json<Record<string, T>>());
    return conteudo as T;
  }
}

export const imagem = (item: ItemDaLoja | undefined, qual: 'library_capsule' | 'header' | 'library_hero') => {
  const arquivo = item?.assets?.[qual];
  return arquivo ? IMAGENS + item.assets!.asset_url_format.replace('${FILENAME}', arquivo) : null;
};

export const linkDaLoja = (appid: number) => `https://store.steampowered.com/app/${appid}/`;

function emPartes<T>(appids: number[], ler: (parte: number[]) => Promise<T>): Promise<T[]> {
  const partes = [];
  for (let i = 0; i < appids.length; i += JOGOS_POR_CONSULTA) {
    partes.push(ler(appids.slice(i, i + JOGOS_POR_CONSULTA)));
  }
  return Promise.all(partes);
}
