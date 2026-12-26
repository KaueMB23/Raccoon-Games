import type { GuardadaDoPlayStation } from './conta_playstation.ts';
import type { Guardada } from './conta_xbox.ts';
import type { JogoDaConta as JogoDeOutraConta } from './contas.ts';
import { ErroDoApp, perfilPrivado } from './erros.ts';
import { paraBusca, type Resumo } from './pessoas.ts';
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

  const [comProgresso, abertos] = await Promise.all([
    lerProgresso(steam, conta, jogos),
    ultimosAbertos(steam, conta, jogos),
  ]);

  const conquistasPorRaridade = { ultraRara: 0, rara: 0, incomum: 0, comum: 0 };
  let pontos = 0;
  let pontosAcimaDoLimite = 0;
  for (const { conquistas } of comProgresso) {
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
    jogos: comProgresso,
  };
}

/**
 * Os jogos de outra pessoa, com quantas conquistas ela tem em cada um. Quando ela
 * jogou não aparece para os outros.
 */
export async function lerJogosDe(steam: Steam, conta: string) {
  const jogos = await steam.jogos(conta);
  if (!jogos) throw perfilPrivado();
  return (await lerProgresso(steam, conta, jogos)).map(({ aberto, conquistas, ...jogo }) => ({
    ...jogo,
    ganhas: conquistas.length,
  }));
}

/** Os jogos da conta com estes nomes, já no formato de [paraBusca]. */
export async function lerJogosChamados(steam: Steam, conta: string, nomes: Set<string>) {
  const jogos = await steam.jogos(conta);
  if (!jogos) throw perfilPrivado();
  return lerProgresso(steam, conta, jogos.filter((jogo) => nomes.has(paraBusca(jogo.name))));
}

/** Junta a capa e as conquistas ganhas, do último jogo aberto ao mais antigo. */
async function lerProgresso(steam: Steam, conta: string, jogos: JogoDaConta[]) {
  const comConquistas = jogos.filter((j) => j.has_community_visible_stats).map((j) => j.appid);
  const [ganhas, loja] = await Promise.all([
    steam.conquistasGanhas(conta, comConquistas),
    steam.itensDaLoja(jogos.map((j) => j.appid), { include_assets: true }),
  ]);
  const progresso = new Map(ganhas.map((jogo) => [jogo.appid, jogo]));
  return jogos
    .toSorted((a, b) => (b.rtime_last_played ?? 0) - (a.rtime_last_played ?? 0))
    .map((jogo) => {
      const { total_achievements = 0, achievements = [] } = progresso.get(jogo.appid) ?? {};
      return {
        id: jogo.appid,
        nome: jogo.name,
        minutos: jogo.playtime_forever,
        capa: capaDe(loja.get(jogo.appid)),
        aberto: jogo.rtime_last_played ?? 0,
        total: total_achievements,
        conquistas: achievements.map((c): Conquista => ({
          nome: c.name,
          raridade: raridadeDe(Number(c.player_percent_unlocked)),
        })),
      };
    });
}

type Biblioteca = Awaited<ReturnType<typeof lerBiblioteca>>;

/** Um jogo que já contou pontos: o número dele no app e o que valeu até aqui. */
interface Conhecido {
  mesmo: MesmoJogo;
  pontos: number;
  conquistas: Set<string>;
}

/** O jogo da conta que veio antes, na Steam ou, se a pessoa não o tem lá, no Xbox. */
interface MesmoJogo {
  steam: number | null;
  xbox?: string;
}

const SO_AQUI: MesmoJogo = { steam: null };

/**
 * O que as contas do Xbox e do PlayStation acrescentam à da Steam, nesta ordem. O
 * mesmo jogo em várias divide um limite de pontos só, e a mesma conquista vale uma
 * vez, na primeira. Nenhuma das lojas diz que dois jogos são o mesmo, então vale o
 * nome.
 */
export function somarContas(
  { jogos: daSteam }: Biblioteca,
  xbox: Guardada | null,
  playstation: GuardadaDoPlayStation | null,
) {
  const conhecidos = new Map<string, Conhecido>();
  // Do fim para o começo: com nomes repetidos, fica o jogo aberto há menos tempo.
  for (const { id, nome, conquistas } of daSteam.toReversed()) {
    conhecidos.set(nomeSolto(nome), {
      mesmo: { steam: id },
      pontos: Math.min(somar(conquistas), LIMITE_POR_JOGO),
      conquistas: new Set(conquistas.map((c) => c.nome)),
    });
  }
  return {
    xbox: xbox && { ...xbox, ...somarConta(conhecidos, xbox.jogos, (id) => ({ steam: null, xbox: id })) },
    playstation: playstation && { ...playstation, ...somarConta(conhecidos, playstation.jogos) },
  };
}

function somarConta(
  conhecidos: Map<string, Conhecido>,
  jogos: JogoDeOutraConta[],
  /** Como as próximas contas vão achar um jogo que só apareceu nesta. */
  novo: (id: string) => MesmoJogo = () => SO_AQUI,
) {
  const conquistasPorRaridade = { ultraRara: 0, rara: 0, incomum: 0, comum: 0 };
  let pontos = 0;
  let pontosAcimaDoLimite = 0;
  const jaVistos = new Set<string>();
  const juntos = jogos.map((jogo) => {
    const nome = nomeSolto(jogo.nome);
    const antes = conhecidos.get(nome) ?? {
      mesmo: novo(jogo.id),
      pontos: 0,
      conquistas: new Set<string>(),
    };
    // O app mostra um jogo por plataforma: outra edição na mesma fica separada.
    const mesmo = conhecidos.has(nome) && !jaVistos.has(nome) ? antes.mesmo : SO_AQUI;
    jaVistos.add(nome);
    const novas = jogo.conquistas.filter((c) => !antes.conquistas.has(c.nome));
    const contam = Math.min(somar(novas), LIMITE_POR_JOGO - antes.pontos);
    pontos += contam;
    pontosAcimaDoLimite += somar(novas) - contam;
    for (const { nome, raridade } of novas) {
      conquistasPorRaridade[raridade]++;
      antes.conquistas.add(nome);
    }
    conhecidos.set(nome, { ...antes, pontos: antes.pontos + contam });
    const sobra = LIMITE_POR_JOGO - antes.pontos - contam;
    return { jogo, novas, mesmo, sobra, jaTem: antes.conquistas };
  });

  return {
    pontos,
    pontosAcimaDoLimite,
    conquistasPorRaridade,
    recentes: juntos
      .flatMap(({ jogo, novas }) => novas.map((c) => ({ ...c, jogo: jogo.nome })))
      .filter((c) => c.ganhaEm > 0)
      .sort((a, b) => b.ganhaEm - a.ganhaEm)
      .slice(0, CONQUISTAS_RECENTES),
    cacadas: juntos
      .filter(({ jogo }) => jogo.aberto > 0)
      .slice(0, JOGOS_RECENTES)
      .flatMap(({ jogo, sobra, jaTem }) => {
        const conquistas = jogo.sugestoes
          .filter((c) => !jaTem.has(c.nome))
          .slice(0, CONQUISTAS_POR_CACADA);
        const pontos = Math.min(somar(conquistas), sobra);
        return pontos > 0 ? [{ id: jogo.id, pontos, conquistas }] : [];
      }),
    jogos: juntos.map(({ jogo: { sugestoes, conquistas, ...jogo }, mesmo }) => ({
      ...jogo,
      ...mesmo,
      conquistas: conquistas.map(({ nome, raridade }): Conquista => ({ nome, raridade })),
    })),
  };
}

/** Os jogos do Xbox e do PlayStation de outra pessoa, como `lerJogosDe` da Steam. */
export function jogosDasContasDe(
  daSteam: { id: number; nome: string }[],
  xbox: Guardada | null,
  playstation: GuardadaDoPlayStation | null,
) {
  const conhecidos = new Map<string, MesmoJogo>(
    daSteam.toReversed().map((j) => [nomeSolto(j.nome), { steam: j.id }]),
  );
  const juntar = (jogos: JogoDeOutraConta[], novo: (id: string) => MesmoJogo) => {
    const daqui = new Map<string, MesmoJogo>();
    const juntos = jogos.map(({ aberto, sugestoes, conquistas, ...jogo }) => {
      const nome = nomeSolto(jogo.nome);
      const mesmo = daqui.has(nome) ? SO_AQUI : (conhecidos.get(nome) ?? SO_AQUI);
      if (!daqui.has(nome)) daqui.set(nome, conhecidos.get(nome) ?? novo(jogo.id));
      return { ...jogo, ...mesmo, ganhas: conquistas.length };
    });
    for (const [nome, mesmo] of daqui) conhecidos.set(nome, mesmo);
    return juntos;
  };
  return {
    xbox: juntar(xbox?.jogos ?? [], (id) => ({ steam: null, xbox: id })),
    playstation: juntar(playstation?.jogos ?? [], () => SO_AQUI),
  };
}

/** Só letras e números: uma loja escreve "Jogo®: Parte 2" e a outra, "Jogo - Parte 2". */
export const nomeSolto = (nome: string) => paraBusca(nome).replace(/[^\p{L}\p{N}]+/gu, '') || nome;

const completo = (jogo: { total: number; platina?: boolean; conquistas: unknown[] }) =>
  jogo.platina || (jogo.total > 0 && jogo.conquistas.length >= jogo.total);

/** A parte da biblioteca que todo mundo vê, com as contas que a pessoa ligou. */
export function resumoDe(
  { perfil, pontos, conquistasPorRaridade, jogos }: Biblioteca,
  { xbox, playstation }: ReturnType<typeof somarContas>,
): Resumo {
  const contas = [xbox, playstation].filter((conta) => conta !== null);
  // Um jogo completo em duas contas é um caso só.
  const casos = new Set([
    ...jogos.filter(completo).map((j) => `steam ${j.id}`),
    ...(xbox?.jogos ?? []).filter(completo).map((j) => casoDe(j) ?? `xbox ${j.id}`),
    ...(playstation?.jogos ?? []).filter(completo).map((j) => casoDe(j) ?? `playstation ${j.id}`),
  ]);
  return {
    ...perfil,
    pontos: contas.reduce((soma, conta) => soma + conta.pontos, pontos),
    conquistas: contas.reduce(
      (soma, conta) => soma + quantas(conta.conquistasPorRaridade),
      quantas(conquistasPorRaridade),
    ),
    casos: casos.size,
  };
}

const casoDe = ({ steam, xbox }: MesmoJogo) =>
  steam !== null ? `steam ${steam}` : xbox !== undefined ? `xbox ${xbox}` : null;

const quantas = (porRaridade: Record<Raridade, number>) =>
  Object.values(porRaridade).reduce((soma, n) => soma + n, 0);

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
