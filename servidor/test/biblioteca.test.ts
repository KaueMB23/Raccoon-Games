import assert from 'node:assert/strict';
import { afterEach, mock, test } from 'node:test';
import { raridadeDe } from '../src/raridade.ts';
import { bloquearPedidos, chamar, comSessao, fingirSteam } from './apoio.ts';

afterEach(() => mock.restoreAll());

const perfil = { response: { players: [{ personaname: 'Guaxinim', avatarfull: 'foto.jpg' }] } };

const item = (appid: number, resto: object = {}) => ({
  appid,
  success: 1,
  name: `Jogo ${appid}`,
  assets: { asset_url_format: `steam/apps/${appid}/\${FILENAME}?t=1`, library_capsule: 'capa.jpg' },
  ...resto,
});

test('faixas de raridade seguem a regra do app', () => {
  const casos = { 5: 'ultraRara', 5.1: 'rara', 20: 'rara', 20.1: 'incomum', 50: 'incomum', 50.1: 'comum' };
  for (const [porcento, esperada] of Object.entries(casos)) {
    assert.equal(raridadeDe(Number(porcento)), esperada, `${porcento}%`);
  }
});

test('biblioteca soma os pontos de todos os jogos', async () => {
  const pedidos = fingirSteam({
    GetPlayerSummaries: perfil,
    GetOwnedGames: {
      response: {
        game_count: 2,
        games: [
          { appid: 10, name: 'Antigo', playtime_forever: 0 },
          { appid: 20, name: 'Novo', playtime_forever: 90, has_community_visible_stats: true, rtime_last_played: 9 },
        ],
      },
    },
    GetTopAchievementsForGames: {
      response: {
        games: [
          {
            appid: 20,
            total_achievements: 4,
            achievements: [
              { name: 'Difícil', player_percent_unlocked: '2.5' },
              { name: 'Fácil', player_percent_unlocked: '80.0' },
            ],
          },
        ],
      },
    },
    GetItems: { response: { store_items: [item(20), { appid: 0, success: 15, name: '' }] } },
    GetPlayerAchievements: {
      playerstats: {
        achievements: [
          { apiname: 'a', achieved: 1, unlocktime: 100, name: 'Fácil', description: '' },
          { apiname: 'b', achieved: 1, unlocktime: 200, name: 'Difícil', description: '' },
          { apiname: 'c', achieved: 0, unlocktime: 0, name: 'Secreta', description: '' },
          { apiname: 'd', achieved: 0, unlocktime: 0, name: 'Impossível', description: 'Não dá.' },
          { apiname: 'e', achieved: 0, unlocktime: 0, name: 'Sofrida', description: 'Sofra.' },
          { apiname: 'f', achieved: 0, unlocktime: 0, name: 'Boa', description: 'Vá lá.' },
          { apiname: 'g', achieved: 0, unlocktime: 0, name: 'Trivial', description: 'Abra.' },
          { apiname: 'h', achieved: 0, unlocktime: 0, name: 'Quase boa', description: 'Volte lá.' },
        ],
      },
    },
    GetGlobalAchievementPercentagesForApp: {
      achievementpercentages: {
        achievements: Object.entries({ a: 80, b: 2.5, c: 19, d: 0, e: 1, f: 19, g: 60, h: 45 }).map(
          ([name, percent]) => ({ name, percent: `${percent}` }),
        ),
      },
    },
  });

  const r = await comSessao('/biblioteca');
  assert.equal(r.status, 200);
  assert.equal(r.headers.get('Cache-Control'), 'no-store');
  assert.deepEqual(await r.json(), {
    perfil: { nome: 'Guaxinim', foto: 'foto.jpg', criador: false },
    pontos: 160,
    pontosAcimaDoLimite: 0,
    conquistasPorRaridade: { ultraRara: 1, rara: 0, incomum: 0, comum: 1 },
    recentes: [
      { nome: 'Difícil', raridade: 'ultraRara', ganhaEm: 200, jogo: 'Novo' },
      { nome: 'Fácil', raridade: 'comum', ganhaEm: 100, jogo: 'Novo' },
    ],
    // Sem a secreta e a impossível, as três que mais compensam.
    cacadas: [
      {
        id: 20,
        pontos: 95,
        conquistas: [
          { nome: 'Boa', raridade: 'rara', comoGanhar: 'Vá lá.' },
          { nome: 'Quase boa', raridade: 'incomum', comoGanhar: 'Volte lá.' },
          { nome: 'Trivial', raridade: 'comum', comoGanhar: 'Abra.' },
        ],
      },
    ],
    jogos: [
      {
        id: 20,
        nome: 'Novo',
        minutos: 90,
        capa: 'https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/20/capa.jpg?t=1',
        aberto: 9,
        total: 4,
        conquistas: [
          { nome: 'Difícil', raridade: 'ultraRara' },
          { nome: 'Fácil', raridade: 'comum' },
        ],
      },
      { id: 10, nome: 'Antigo', minutos: 0, capa: null, aberto: 0, total: 0, conquistas: [] },
    ],
    xbox: null,
    playstation: null,
  });
  for (const { url, opcoes } of pedidos) {
    assert.equal((opcoes?.headers as Record<string, string>)['x-webapi-key'], 'chave-de-teste');
    assert.ok(!url.href.includes('chave-de-teste'), 'a chave não pode ir no endereço');
  }
});

test('um jogo só não passa do limite de pontos', async () => {
  // 1.000 conquistas fáceis em um jogo, e 298 mais uma por ganhar em outro.
  const faceis = (quantas: number) =>
    Array.from({ length: quantas }, (_, i) => ({ name: `${i}`, player_percent_unlocked: '90' }));
  const jogo = (appid: number, rtime_last_played = 0) => ({
    appid,
    name: `Jogo ${appid}`,
    playtime_forever: 60,
    has_community_visible_stats: true,
    rtime_last_played,
  });
  fingirSteam({
    GetPlayerSummaries: perfil,
    GetOwnedGames: { response: { game_count: 2, games: [jogo(1, 9), jogo(2, 8)] } },
    GetTopAchievementsForGames: {
      response: {
        games: [
          { appid: 1, total_achievements: 1001, achievements: faceis(1000) },
          { appid: 2, total_achievements: 299, achievements: faceis(298) },
        ],
      },
    },
    GetItems: { response: {} },
    GetPlayerAchievements: (url) => ({
      playerstats: {
        achievements: [
          ...faceis(url.searchParams.get('appid') === '1' ? 1000 : 298).map(({ name }) => ({
            apiname: name,
            achieved: 1,
            unlocktime: 1,
            name,
            description: '',
          })),
          { apiname: 'x', achieved: 0, unlocktime: 0, name: 'Rara', description: 'Tente.' },
        ],
      },
    }),
    GetGlobalAchievementPercentagesForApp: {
      achievementpercentages: { achievements: [{ name: 'x', percent: '10' }] },
    },
  });
  const conta = (await (await comSessao('/biblioteca')).json()) as {
    pontos: number;
    pontosAcimaDoLimite: number;
    conquistasPorRaridade: object;
    cacadas: { id: number; pontos: number }[];
  };
  assert.equal(conta.pontos, 3000 + 2980);
  assert.equal(conta.pontosAcimaDoLimite, 7000);
  assert.deepEqual(conta.conquistasPorRaridade, { ultraRara: 0, rara: 0, incomum: 0, comum: 1298 });
  // O jogo 1 já deu tudo o que podia, e no 2 só cabem mais 20 pontos.
  assert.deepEqual(
    conta.cacadas.map((c) => [c.id, c.pontos]),
    [[2, 20]],
  );
});

test('conta com muitos jogos é lida em partes', async () => {
  const games = Array.from({ length: 450 }, (_, i) => ({
    appid: i + 1,
    name: `Jogo ${i + 1}`,
    playtime_forever: 0,
    has_community_visible_stats: true,
  }));
  const pedidosDe = (url: URL) => JSON.parse(url.searchParams.get('input_json')!);
  fingirSteam({
    GetPlayerSummaries: perfil,
    GetOwnedGames: { response: { game_count: 450, games } },
    GetTopAchievementsForGames: (url) => ({
      response: {
        games: pedidosDe(url).appids.map((appid: number) => ({
          appid,
          total_achievements: 1,
          achievements: [{ name: 'Única', player_percent_unlocked: '60' }],
        })),
      },
    }),
    GetItems: (url) => ({
      response: { store_items: pedidosDe(url).ids.map((i: { appid: number }) => item(i.appid)) },
    }),
  });
  const { pontos, jogos } = (await (await comSessao('/biblioteca')).json()) as {
    pontos: number;
    jogos: { capa: string | null }[];
  };
  assert.equal(pontos, 4500);
  assert.equal(jogos.filter((j) => j.capa).length, 450);
});

test('perfil com jogos escondidos pede para deixar público', async () => {
  fingirSteam({ GetPlayerSummaries: perfil, GetOwnedGames: { response: {} } });
  const r = await comSessao('/biblioteca');
  assert.equal(r.status, 403);
  assert.equal(((await r.json()) as { erro: string }).erro, 'perfil_privado');
});

test('desejos trazem o preço do jogo sozinho, com o mais novo primeiro', async () => {
  fingirSteam({
    GetWishlist: {
      response: {
        items: [
          { appid: 1, priority: 0, date_added: 10 },
          { appid: 2, priority: 0, date_added: 20 },
          { appid: 3, priority: 0, date_added: 5 },
          { appid: 4, priority: 1, date_added: 1 },
          { appid: 5, priority: 0, date_added: 99 },
        ],
      },
    },
    GetItems: {
      response: {
        store_items: [
          item(1, {
            purchase_options: [
              { bundleid: 7, final_price_in_cents: '500' },
              { packageid: 8, final_price_in_cents: '1849', original_price_in_cents: '7399' },
              { packageid: 9, final_price_in_cents: '9990' },
            ],
          }),
          item(2, { is_coming_soon: true }),
          item(3, { is_free: true }),
          item(4, { purchase_options: [{ packageid: 8, final_price_in_cents: '4999' }] }),
          { appid: 5, success: 15, name: '' },
        ],
      },
    },
  });
  const desejos = (await (await comSessao('/desejos')).json()) as Record<string, unknown>[];
  assert.deepEqual(
    desejos.map((d) => [d.id, d.centavos, d.centavosAntes, d.emBreve]),
    [
      [4, 4999, null, false],
      [2, null, null, true],
      [1, 1849, 7399, false],
      [3, 0, null, false],
    ],
  );
  assert.equal(desejos[0]!.link, 'https://store.steampowered.com/app/4/');
});

test('lista de desejos vazia não consulta a loja', async () => {
  const pedidos = fingirSteam({ GetWishlist: { response: {} } });
  assert.deepEqual(await (await comSessao('/desejos')).json(), []);
  assert.equal(pedidos.length, 1);
});

test('jogo mostra descrição, conquistas ganhas e as que faltam', async () => {
  fingirSteam({
    GetItems: {
      response: {
        store_items: [
          item(20, {
            tagids: [7],
            basic_info: { short_description: 'Um jogo.' },
            release: { steam_release_date: 1607558400, original_release_date: 0 },
          }),
        ],
      },
    },
    GetTagList: { response: { tags: [{ tagid: 7, name: 'Aventura' }] } },
    GetPlayerAchievements: {
      playerstats: {
        achievements: [
          { apiname: 'a', achieved: 1, unlocktime: 100, name: 'Feita', description: 'Faça.' },
          { apiname: 'b', achieved: 0, unlocktime: 0, name: 'Secreta', description: '' },
        ],
      },
    },
    GetGlobalAchievementPercentagesForApp: {
      achievementpercentages: { achievements: [{ name: 'a', percent: '30' }, { name: 'b', percent: '10' }] },
    },
  });
  const jogo = (await (await comSessao('/jogos/20')).json()) as Record<string, unknown>;
  assert.equal(jogo.genero, 'Aventura');
  assert.equal(jogo.ano, 2020);
  assert.deepEqual(jogo.ganhas, [{ nome: 'Feita', raridade: 'incomum', ganhaEm: 100 }]);
  assert.deepEqual(jogo.faltam, [{ nome: 'Secreta', raridade: 'rara', comoGanhar: null, porcento: 10 }]);
});

test('jogo sem conquistas funciona, e jogo que não existe dá 404', async () => {
  const semConquistas = { GetPlayerAchievements: 400, GetGlobalAchievementPercentagesForApp: 403 };
  fingirSteam({ ...semConquistas, GetItems: { response: { store_items: [item(20)] } } });
  const r = await comSessao('/jogos/20');
  assert.equal(r.status, 200);
  assert.equal(((await r.json()) as { total: number }).total, 0);

  mock.restoreAll();
  fingirSteam({ ...semConquistas, GetItems: { response: {} } });
  assert.equal((await comSessao('/jogos/21')).status, 404);
});

test('erros têm código para o app explicar', async () => {
  mock.method(console, 'error', () => {});
  const erro = async (r: Response) => [r.status, ((await r.json()) as { erro: string }).erro];

  assert.deepEqual(await erro(await chamar('/biblioteca')), [401, 'sem_login']);
  assert.deepEqual(await erro(await comSessao('/outra')), [404, 'nao_encontrado']);

  fingirSteam({ GetWishlist: 503 });
  assert.deepEqual(await erro(await comSessao('/desejos')), [502, 'steam_fora_do_ar']);

  bloquearPedidos(true);
  assert.deepEqual(await erro(await comSessao('/desejos')), [429, 'muitos_pedidos']);
  bloquearPedidos(false);
});
