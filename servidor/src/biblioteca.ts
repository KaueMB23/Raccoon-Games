import { ErroDoApp, perfilPrivado } from './erros.ts';
import { LIMITE_POR_JOGO, PONTOS, raridadeDe, somar, type Raridade } from './raridade.ts';
import {
  imagem,
  linkDaLoja,
  type ConquistaDaConta,
  type ItemDaLoja,
  type JogoDaConta,
  type Steam,
} from './steam.ts';

/** Em quantos dos últimos jogos abertos procurar conquistas recentes e caçadas. */
const JOGOS_RECENTES = 5;
const CONQUISTAS_RECENTES = 10;
const CONQUISTAS_POR_CACADA = 3;

export interface Conquista {
  nome: string;
  raridade: Raridade;
}

/** Perfil, jogos, conquistas e pontos: tudo que a conta soma no nível. */
export async function lerBiblioteca(steam: Steam, conta: string) {
  const [perfil, jogos] = await Promise.all([steam.perfil(conta), steam.jogos(conta)]);
  if (!perfil || !jogos) throw perfilPrivado();

  const comConquistas = jogos.filter((j) => j.has_community_visible_stats).map((j) => j.appid);
  const [ganhas, loja, abertos] = await Promise.all([
    steam.conquistasGanhas(conta, comConquistas),
    steam.itensDaLoja(jogos.map((j) => j.appid), { include_assets: true }),
    ultimosAbertos(steam, conta, jogos),
  ]);

  const progresso = new Map(
    ganhas.map((jogo) => [
      jogo.appid,
      {
        total: jogo.total_achievements ?? 0,
        conquistas: (jogo.achievements ?? []).map((c): Conquista => ({
          nome: c.name,
          raridade: raridadeDe(Number(c.player_percent_unlocked)),
        })),
      },
    ]),
  );

  const conquistasPorRaridade = { ultraRara: 0, rara: 0, incomum: 0, comum: 0 };
  let pontos = 0;
  let pontosAcimaDoLimite = 0;
  for (const { conquistas } of progresso.values()) {
    for (const { raridade } of conquistas) conquistasPorRaridade[raridade]++;
    const doJogo = somar(conquistas);
    pontos += Math.min(doJogo, LIMITE_POR_JOGO);
    pontosAcimaDoLimite += Math.max(doJogo - LIMITE_POR_JOGO, 0);
  }

  return {
    perfil: { nome: perfil.personaname, foto: perfil.avatarfull },
    pontos,
    pontosAcimaDoLimite,
    conquistasPorRaridade,
    recentes: ultimasGanhas(abertos),
    cacadas: abertos.flatMap((jogo) => cacadaEm(jogo) ?? []),
    jogos: jogos
      .toSorted((a, b) => (b.rtime_last_played ?? 0) - (a.rtime_last_played ?? 0))
      .map((jogo) => {
        const { total = 0, conquistas = [] } = progresso.get(jogo.appid) ?? {};
        return {
          id: jogo.appid,
          nome: jogo.name,
          minutos: jogo.playtime_forever,
          capa: capaDe(loja.get(jogo.appid)),
          total,
          conquistas,
        };
      }),
  };
}

type JogoAberto = { id: number; nome: string } & Awaited<ReturnType<typeof conquistasDe>>;

async function ultimosAbertos(steam: Steam, conta: string, jogos: JogoDaConta[]): Promise<JogoAberto[]> {
  const abertos = jogos
    .filter((j) => j.has_community_visible_stats && j.rtime_last_played)
    .sort((a, b) => b.rtime_last_played! - a.rtime_last_played!)
    .slice(0, JOGOS_RECENTES);
  return Promise.all(
    abertos.map(async ({ appid, name }) => ({
      id: appid,
      nome: name,
      ...(await conquistasDe(steam, conta, appid)),
    })),
  );
}

const ultimasGanhas = (jogos: JogoAberto[]) =>
  jogos
    .flatMap(({ nome, ganhas }) => ganhas.map((c) => ({ ...c, jogo: nome })))
    .sort((a, b) => b.ganhaEm - a.ganhaEm)
    .slice(0, CONQUISTAS_RECENTES);

/**
 * As conquistas que mais compensam tentar agora em um jogo: valem muitos pontos
 * e bastante gente já conseguiu. Ficam de fora as secretas, que a Steam não
 * explica, e as que ninguém ganhou.
 */
function cacadaEm({ id, ganhas, faltam }: JogoAberto) {
  const conquistas = faltam
    .filter((c) => c.comoGanhar && c.porcento)
    .sort((a, b) => PONTOS[b.raridade] * b.porcento! - PONTOS[a.raridade] * a.porcento!)
    .slice(0, CONQUISTAS_POR_CACADA)
    .map(({ nome, raridade, comoGanhar }) => ({ nome, raridade, comoGanhar }));
  const pontos = Math.min(somar(conquistas), LIMITE_POR_JOGO - somar(ganhas));
  return pontos > 0 ? { id, pontos, conquistas } : null;
}

async function conquistasDe(steam: Steam, conta: string, appid: number) {
  const [todas, raridades] = await Promise.all([
    steam.conquistasDaConta(conta, appid),
    steam.raridades(appid),
  ]);
  const ler = (c: ConquistaDaConta): Conquista => ({
    nome: c.name,
    raridade: raridadeDe(raridades.get(c.apiname) ?? 100),
  });
  return {
    total: todas.length,
    ganhas: todas.filter((c) => c.achieved).map((c) => ({ ...ler(c), ganhaEm: c.unlocktime })),
    // A Steam deixa a descrição vazia nas conquistas secretas.
    faltam: todas
      .filter((c) => !c.achieved)
      .map((c) => ({
        ...ler(c),
        comoGanhar: c.description || null,
        porcento: raridades.get(c.apiname) ?? null,
      })),
  };
}

/** Descrição do jogo e as conquistas dele: as ganhas e as que faltam. */
export async function lerJogo(steam: Steam, conta: string, appid: number) {
  const [loja, conquistas] = await Promise.all([
    steam.itensDaLoja([appid], {
      include_assets: true,
      include_basic_info: true,
      include_release: true,
      include_tag_count: 1,
    }),
    conquistasDe(steam, conta, appid),
  ]);
  const item = loja.get(appid);
  if (!item && conquistas.total === 0) {
    throw new ErroDoApp(404, 'jogo_nao_encontrado', 'A Steam não conhece esse jogo.');
  }
  const categoria = item?.tagids?.[0];
  const { steam_release_date, original_steam_release_date, original_release_date } =
    item?.release ?? {};
  // A Steam manda zero quando não sabe a data original.
  const lancamento = original_release_date || original_steam_release_date || steam_release_date;
  return {
    id: appid,
    nome: item?.name ?? null,
    genero: categoria === undefined ? null : ((await steam.nomeDaCategoria(categoria)) ?? null),
    ano: lancamento ? new Date(lancamento * 1000).getUTCFullYear() : null,
    descricao: item?.basic_info?.short_description ?? null,
    capa: capaDe(item),
    cena: imagem(item, 'library_hero'),
    link: linkDaLoja(appid),
    ...conquistas,
  };
}

/** Lista de desejos com o preço na loja brasileira, do mais novo ao mais antigo. */
export async function lerDesejos(steam: Steam, conta: string) {
  const desejos = await steam.desejos(conta);
  const loja = await steam.itensDaLoja(
    desejos.map((d) => d.appid),
    { include_assets: true, include_all_purchase_options: true },
  );
  return desejos
    .sort((a, b) => (a.priority || Infinity) - (b.priority || Infinity) || b.date_added - a.date_added)
    .flatMap(({ appid }) => {
      const item = loja.get(appid);
      if (!item) return [];
      return {
        id: appid,
        nome: item.name,
        capa: capaDe(item),
        link: linkDaLoja(appid),
        emBreve: item.is_coming_soon ?? false,
        ...precoDe(item),
      };
    });
}

/** Capa em pé. DLCs e jogos antigos só têm a deitada. */
const capaDe = (item: ItemDaLoja | undefined) =>
  imagem(item, 'library_capsule') ?? imagem(item, 'header');

/** Preço do jogo sozinho: pacotes com outros jogos ficam de fora. */
function precoDe(item: ItemDaLoja): { centavos: number | null; centavosAntes: number | null } {
  if (item.is_free) return { centavos: 0, centavosAntes: null };
  const [menor] = (item.purchase_options ?? [])
    .filter((o) => o.packageid && o.final_price_in_cents)
    .map((o) => ({
      centavos: Number(o.final_price_in_cents),
      centavosAntes: o.original_price_in_cents ? Number(o.original_price_in_cents) : null,
    }))
    .sort((a, b) => a.centavos - b.centavos);
  return menor ?? { centavos: null, centavosAntes: null };
}
