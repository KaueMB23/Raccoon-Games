import assert from 'node:assert/strict';
import { afterEach, beforeEach, mock, test } from 'node:test';
import { resumo } from '../src/assinatura.ts';
import {
  chamar,
  comSessao,
  CONTA,
  contasXbox,
  esquecerPessoas,
  fingirSteam,
} from './apoio.ts';

beforeEach(() => void esquecerPessoas());
afterEach(() => mock.restoreAll());

type Dados = Record<string, any>;

const ler = async (caminho: string, opcoes?: RequestInit, conta?: string) => {
  const r = await comSessao(caminho, opcoes, conta);
  return { status: r.status, dados: (await r.json()) as Dados };
};

const titulo = (titleId: string, name: string, resto: Dados = {}) => ({
  titleId,
  name,
  type: 'Game',
  displayImage: 'http://store-images.s-microsoft.com/image/quadrada',
  images: [{ type: 'Poster', url: 'http://store-images.s-microsoft.com/image/em-pe' }],
  titleHistory: { lastTimePlayed: '2026-12-20T10:00:00.1234567Z', visible: true },
  ...resto,
  achievement: {
    currentAchievements: 1,
    totalAchievements: 0,
    currentGamerscore: 10,
    totalGamerscore: 1000,
    sourceVersion: 2,
    ...resto.achievement,
  },
});

const conquista = (jogo: number, name: string, porcento: number, ganha?: string, resto: Dados = {}) => ({
  name,
  description: `Fez ${name}.`,
  lockedDescription: `Faça ${name}.`,
  isSecret: false,
  isRevoked: false,
  progressState: ganha ? 'Achieved' : 'NotStarted',
  progression: { timeUnlocked: ganha ?? '0001-01-01T00:00:00Z' },
  titleAssociations: [{ id: jogo }],
  rarity: { currentCategory: 'Rare', currentPercentage: porcento },
  ...resto,
});

const NOITE = '2026-12-20T22:00:00.0000000Z';

/** Uma conta com um jogo novo, um que também está na Steam e um do Xbox 360. */
const xbox = (): Dados => ({
  '/token': { access_token: 'entrada', refresh_token: 'renovacao-1' },
  'user/authenticate': { Token: 'pessoa', NotAfter: '2999-01-01T00:00:00Z', DisplayClaims: { xui: [{ uhs: 'h' }] } },
  'xsts/authorize': {
    Token: 'ficha',
    NotAfter: '2999-01-01T00:00:00Z',
    DisplayClaims: { xui: [{ uhs: 'h', xid: '2533', gtg: 'Guaxinim X' }] },
  },
  titlehistory: {
    titles: [
      titulo('100', 'Floresta®: Parte 2'),
      titulo('200', 'Antigo', {
        titleHistory: { lastTimePlayed: '2010-01-01T00:00:00Z', visible: true },
        achievement: { sourceVersion: 1, totalAchievements: 2 },
      }),
      titulo('300', 'Só no Xbox', { titleHistory: { lastTimePlayed: '2026-12-21T00:00:00Z', visible: true } }),
      titulo('400', 'Netflix', { type: 'Application' }),
      titulo('500', 'Escondido', { titleHistory: { lastTimePlayed: NOITE, visible: false } }),
    ],
  },
  batch: { statlistscollection: [{ stats: [{ titleid: '100', value: '125' }, { titleid: '300' }] }] },
  'xuid(2533)/achievements': (url: URL) => {
    if (url.searchParams.has('unlockedOnly')) {
      return {
        achievements: [
          { id: 1, titleId: 200, ...conquista(200, 'Velha', 0.5), timeUnlocked: '1753-01-01T00:00:00Z' },
          { id: 2, titleId: 200, ...conquista(200, 'Relíquia', 30), timeUnlocked: '2010-01-01T00:00:00Z' },
        ],
      };
    }
    // Em duas páginas.
    return url.searchParams.has('continuationToken')
      ? { achievements: [conquista(300, 'Fim', 3, NOITE), conquista(300, 'Tirada', 1, NOITE, { isRevoked: true })] }
      : {
          achievements: [
            conquista(100, 'Repetida', 40, NOITE),
            conquista(100, 'Nova', 10, '2026-12-20T21:00:00Z'),
            conquista(100, 'Difícil', 15),
            conquista(300, 'Secreta', 15, undefined, { isSecret: true }),
          ],
          pagingInfo: { continuationToken: 'pagina 2' },
        };
  },
});

const steam = (jogos: Dados[] = []): Dados => ({
  GetPlayerSummaries: { response: { players: [{ personaname: 'Guaxinim', avatarfull: '' }] } },
  GetOwnedGames: { response: { game_count: jogos.length, games: jogos.map((j) => j.jogo) } },
  GetTopAchievementsForGames: { response: { games: jogos.map((j) => j.conquistas) } },
  GetItems: { response: {} },
  GetPlayerAchievements: 400,
  GetGlobalAchievementPercentagesForApp: 403,
});

const naSteam = {
  jogo: { appid: 10, name: 'Floresta - Parte 2', playtime_forever: 60, has_community_visible_stats: true },
  conquistas: {
    appid: 10,
    total_achievements: 1,
    achievements: [{ name: 'Repetida', player_percent_unlocked: '40' }],
  },
};

const ligar = (conta?: string) =>
  ler('/xbox', { method: 'PUT', body: JSON.stringify({ codigo: 'c', segredo: 's' }) }, conta);

test('o login abre a página da Microsoft com o desafio do app', async () => {
  const desafio = await resumo('segredo');
  const r = await chamar(`/xbox/entrar?desafio=${desafio}`);
  assert.equal(r.status, 302);
  const url = new URL(r.headers.get('Location')!);
  assert.equal(url.origin + url.pathname, 'https://login.microsoftonline.com/consumers/oauth2/v2.0/authorize');
  assert.equal(url.searchParams.get('code_challenge'), desafio);
  assert.equal(url.searchParams.get('redirect_uri'), 'https://servidor.teste/xbox/volta');
  assert.equal((await chamar('/xbox/entrar')).status, 400);
});

test('sem o cadastro da Microsoft, o login volta ao app com o motivo', async () => {
  const r = await chamar(`/xbox/entrar?desafio=${await resumo('s')}`, {}, { SEGREDO_DO_XBOX: '' });
  assert.equal(r.headers.get('Location'), 'com.raccoongames.app://xbox?erro=xbox_desligado');
});

test('a volta entrega ao app o código da Microsoft ou o erro', async () => {
  const volta = async (busca: string) => (await chamar(`/xbox/volta?${busca}`)).headers.get('Location');
  assert.equal(await volta('code=M.C1_x!%26y'), 'com.raccoongames.app://xbox?codigo=M.C1_x!%26y');
  assert.equal(await volta('error=access_denied'), 'com.raccoongames.app://xbox?erro=login_recusado');
});

test('ligar troca o código com o segredo do app e tranca a renovação', async () => {
  const pedidos = fingirSteam(xbox());
  assert.deepEqual(await ligar(), { status: 200, dados: { gamertag: 'Guaxinim X' } });
  const troca = pedidos.find((p) => p.url.pathname.endsWith('/token'))!.opcoes!.body as URLSearchParams;
  assert.equal(troca.get('code_verifier'), 's');
  assert.equal(troca.get('redirect_uri'), 'https://servidor.teste/xbox/volta');
  const guardado = JSON.stringify(contasXbox.guardado.get(CONTA)!.get('conta'));
  assert.ok(!guardado.includes('renovacao-1') && !guardado.includes('entrada'));
});

test('ligar explica por que o Xbox recusou', async (t) => {
  t.mock.method(console, 'error', () => {});
  const semXbox = Response.json({ XErr: 2148916233 }, { status: 401 });
  fingirSteam({ ...xbox(), 'xsts/authorize': 401 });
  const antigo = globalThis.fetch;
  t.mock.method(globalThis, 'fetch', async (endereco: string, opcoes?: RequestInit) =>
    endereco.includes('xsts') ? semXbox : antigo(endereco, opcoes),
  );
  assert.equal((await ligar()).dados.erro, 'sem_conta_xbox');
  assert.equal((await chamar('/xbox', { method: 'PUT' })).status, 401);
});

test('sem o Xbox ligado, a biblioteca vem com ele nulo e nada é guardado', async () => {
  fingirSteam(steam());
  assert.equal((await ler('/biblioteca')).dados.xbox, null);
  assert.equal(contasXbox.guardado.get(CONTA)!.size, 0);
});

test('a biblioteca soma o Xbox sem repetir conquista da Steam', async () => {
  fingirSteam({ ...xbox(), ...steam([naSteam]) });
  await ligar();
  const { dados } = await ler('/biblioteca?perfil=1');
  assert.equal(dados.pontos, 25); // A da Steam continua separada, para as versões antigas do app.
  const { jogos, cacadas, recentes, ...conta } = dados.xbox;
  assert.deepEqual(conta, {
    gamertag: 'Guaxinim X',
    vencida: false,
    faltaLer: 0,
    // Nova (60), Velha (150), Relíquia (25) e Fim (150). A Repetida já valeu.
    pontos: 385,
    pontosAcimaDoLimite: 0,
    conquistasPorRaridade: { ultraRara: 2, rara: 1, incomum: 1, comum: 0 },
  });
  assert.deepEqual(
    jogos.map((j: Dados) => [j.id, j.steam, j.minutos, j.total, j.conquistas.length]),
    [
      ['300', null, null, 2, 1],
      ['100', 10, 125, 3, 2],
      ['200', null, null, 2, 2],
    ],
  );
  assert.equal(jogos[1].capa, 'https://store-images.s-microsoft.com/image/em-pe?q=90&w=400&h=600');
  assert.deepEqual(recentes.map((r: Dados) => r.nome), ['Fim', 'Nova', 'Relíquia']);
  assert.deepEqual(cacadas, [
    { id: '100', pontos: 60, conquistas: [{ nome: 'Difícil', raridade: 'rara', comoGanhar: 'Faça Difícil.' }] },
  ]);
  mock.restoreAll();

  fingirSteam(steam());
  await ler('/biblioteca?perfil=1', {}, '2');
  const [pessoa] = (await ler('/pessoas?nome=guaxinim', {}, '2')).dados as Dados[];
  assert.deepEqual([pessoa!.pontos, pessoa!.conquistas, pessoa!.casos], [410, 5, 2]);
});

test('só relê os jogos que mudaram', async () => {
  const conta = xbox();
  const pedidos = fingirSteam({ ...conta, ...steam() });
  await ligar();
  await ler('/biblioteca');
  pedidos.length = 0;
  await ler('/biblioteca');
  const doXbox = () => pedidos.filter((p) => /xboxlive|microsoftonline/.test(p.url.host));
  assert.deepEqual(doXbox().map((p) => p.url.host), ['titlehub.xboxlive.com']);

  pedidos.length = 0;
  conta.titlehistory.titles[2].achievement.currentGamerscore = 20;
  await ler('/biblioteca');
  const [lidas] = pedidos.filter((p) => p.url.host.startsWith('achievements'));
  assert.equal(lidas!.url.searchParams.get('titleId'), '300');
});

test('um jogo que o Xbox recusa ou não consegue ler não esconde os outros', async (t) => {
  t.mock.method(console, 'error', () => {});
  const conta = xbox();
  const responder = conta['xuid(2533)/achievements'];
  let status = 400;
  conta['xuid(2533)/achievements'] = (url: URL) =>
    url.searchParams.get('titleId')?.includes('300') ? status : responder(url);
  fingirSteam({ ...conta, ...steam() });
  await ligar();
  const recusado = (await ler('/biblioteca')).dados.xbox;
  assert.deepEqual(recusado.jogos.map((j: Dados) => [j.id, j.total]), [['300', 0], ['100', 3], ['200', 2]]);
  assert.equal(recusado.faltaLer, 0);

  status = 429;
  await ler('/xbox', { method: 'DELETE' });
  await ligar();
  const lida = (await ler('/biblioteca')).dados.xbox;
  assert.deepEqual(lida.jogos.map((j: Dados) => j.id), ['200']);
  assert.equal(lida.faltaLer, 2);
});

test('com o Xbox fora do ar, os jogos e os pontos continuam', async (t) => {
  t.mock.method(console, 'error', () => {});
  fingirSteam({ ...xbox(), ...steam() });
  await ligar();
  const antes = (await ler('/biblioteca')).dados.xbox;
  fingirSteam({ ...steam(), titlehistory: 503 });
  assert.deepEqual((await ler('/biblioteca')).dados.xbox, antes);
});

test('entra de novo com a renovação e avisa quando ela não vale mais', async () => {
  let vez = 0;
  const conta = xbox();
  conta['/token'] = () => ({ access_token: 'entrada', refresh_token: `renovacao-${++vez}` });
  const pedidos = fingirSteam({ ...conta, ...steam() });
  await ligar();
  contasXbox.adormecer();
  await ler('/biblioteca');
  contasXbox.adormecer();
  await ler('/biblioteca');
  const renovacoes = pedidos
    .filter((p) => p.url.pathname.endsWith('/token'))
    .map((p) => (p.opcoes!.body as URLSearchParams).get('refresh_token'));
  assert.deepEqual(renovacoes, [null, 'renovacao-1', 'renovacao-2']);

  contasXbox.adormecer();
  const antigo = globalThis.fetch;
  mock.method(globalThis, 'fetch', async (endereco: string, opcoes?: RequestInit) =>
    endereco.includes('/token')
      ? Response.json({ error: 'invalid_grant' }, { status: 400 })
      : antigo(endereco, opcoes),
  );
  const { xbox: vencida } = (await ler('/biblioteca')).dados;
  assert.equal(vencida.vencida, true);
  assert.equal(vencida.jogos.length, 3);
});

test('detalhes trazem a descrição e o que falta', async () => {
  const conta = xbox();
  fingirSteam({
    ...conta,
    ...steam(),
    'titleid(100)': {
      titles: [
        {
          ...conta.titlehistory.titles[0],
          detail: {
            description: 'Longa.',
            shortDescription: ' Curta. ',
            genres: ['Aventura'],
            releaseDate: '2018-03-20T04:00:00Z',
          },
        },
      ],
    },
    'titleid(200)': { titles: [conta.titlehistory.titles[1]] },
    titleachievements: { achievements: [conquista(200, 'Velha', 1), conquista(200, 'Perdida', 80)] },
  });
  assert.equal((await ler('/xbox/100')).dados.erro, 'sem_xbox');
  await ligar();
  await ler('/biblioteca');
  assert.deepEqual((await ler('/xbox/100')).dados, {
    nome: 'Floresta®: Parte 2',
    genero: 'Aventura',
    ano: 2018,
    descricao: 'Curta.',
    cena: null,
    faltam: [{ nome: 'Difícil', raridade: 'rara', comoGanhar: 'Faça Difícil.' }],
  });
  const antigo = (await ler('/xbox/200')).dados;
  assert.deepEqual([antigo.ano, antigo.faltam.map((c: Dados) => c.nome)], [null, ['Perdida']]);
  assert.equal((await ler('/xbox/abc')).status, 404);
});

test('os amigos veem os jogos do Xbox, e a review sai com as conquistas de lá', async () => {
  fingirSteam({ ...xbox(), ...steam([naSteam]) });
  await ligar();
  await ler('/biblioteca?perfil=1');
  await ler('/biblioteca?perfil=1', {}, '2');
  await ler('/perfil', { method: 'PUT', body: '{"publico":true}' });
  const [pessoa] = (await ler('/pessoas?nome=guaxinim', {}, '2')).dados as Dados[];
  const { dados } = await ler(`/pessoas/${pessoa!.id}/jogos`, {}, '2');
  assert.deepEqual(
    dados.xbox.map((j: Dados) => [j.id, j.steam, j.ganhas, j.total]),
    [['300', null, 1, 2], ['100', 10, 2, 3], ['200', null, 2, 2]],
  );
  assert.ok(!JSON.stringify(dados).includes('2533'));

  const reviews = [{ jogo: 'Floresta - Parte 2', plataforma: 'xbox', nota: 5, texto: 'Boa.', escrita: 1 }];
  const guardar = { method: 'PUT', body: JSON.stringify({ jogos: [], reviews }) };
  assert.equal((await ler('/guardado?reviews=1', guardar)).dados.publicado, true);
  const [review] = (await ler('/reviews', {}, '2')).dados.reviews;
  assert.deepEqual([review.ganhas, review.total, review.minutos], [2, 3, 125]);
});

test('desligar o Xbox ou apagar a conta apaga o que veio dele', async () => {
  fingirSteam({ ...xbox(), ...steam() });
  for (const caminho of ['/xbox', '/perfil']) {
    esquecerPessoas();
    await ligar();
    await ler('/biblioteca');
    assert.ok(contasXbox.guardado.get(CONTA)!.size > 0);
    assert.equal((await ler(caminho, { method: 'DELETE' })).status, 200);
    assert.equal(contasXbox.guardado.get(CONTA)!.size, 0, caminho);
  }
});
