import assert from 'node:assert/strict';
import { afterEach, beforeEach, mock, test } from 'node:test';
import { jogosDasContasDe, resumoDe, somarContas } from '../src/biblioteca.ts';
import { ContaDaSony } from '../src/index.ts';
import {
  ambiente,
  chamar,
  comSessao,
  CONTA,
  contaDaSony,
  contasPlayStation,
  esquecerPessoas,
  fingirSteam,
} from './apoio.ts';

const AGORA = Date.parse('2026-12-26T12:00:00Z');
const MINUTO = 60_000;

beforeEach(() => {
  esquecerPessoas();
  mock.timers.enable({ apis: ['Date'], now: AGORA });
});
afterEach(() => {
  mock.timers.reset();
  mock.restoreAll();
});

type Dados = Record<string, any>;

const ler = async (caminho: string, opcoes?: RequestInit, conta?: string) => {
  const r = await comSessao(caminho, opcoes, conta);
  return { status: r.status, dados: (await r.json()) as Dados };
};

const ligar = (nome = 'Guaxinim_PS', conta?: string) =>
  ler('/playstation', { method: 'PUT', body: JSON.stringify({ nome }) }, conta);

const tipos = (bronze: number, platinum = 0) => ({ bronze, silver: 0, gold: 0, platinum });

const titulo = (id: string, nome: string, dia: number, ganhos: number, total: number) => ({
  npServiceName: 'trophy2',
  npCommunicationId: id,
  trophyTitleName: nome,
  trophyTitleIconUrl: `http://image.api.playstation.com/${id}.png`,
  definedTrophies: tipos(total),
  earnedTrophies: tipos(ganhos),
  lastUpdatedDateTime: `2026-12-${String(dia).padStart(2, '0')}T10:00:00Z`,
});

/** Nome, porcento e se a pessoa ganhou. */
type Trofeu = [nome: string, porcento: number, ganho: boolean, resto?: Dados];

const trofeus = (...lista: Trofeu[]) => ({
  nomes: {
    trophies: lista.map(([trophyName], trophyId) => ({
      trophyId,
      trophyName,
      trophyDetail: `Faça ${trophyName}.`,
    })),
  },
  daPessoa: {
    trophies: lista.map(([, porcento, earned, resto], trophyId) => ({
      trophyId,
      trophyHidden: false,
      earned,
      trophyEarnedRate: `${porcento}`,
      ...(earned && { earnedDateTime: '2026-12-20T22:00:00Z' }),
      ...resto,
    })),
  },
});

const jogos: Record<string, ReturnType<typeof trofeus>> = {
  NPWR1_00: trofeus(
    ['Repetida', 40, true],
    ['Nova', 10, true],
    ['Difícil', 15, false],
    ['Secreta', 15, false, { trophyHidden: true }],
  ),
  NPWR2_00: trofeus(['Platina', 1, true]),
};

/** Uma conta com um jogo que também está na Steam, um só daqui e um sem troféu ganho. */
const psn = (): Dados => {
  const doJogo = (campo: 'nomes' | 'daPessoa') => (url: URL) =>
    jogos[/NPWR\d+_00/.exec(url.pathname)![0]]?.[campo] ?? 500;
  return {
    '/oauth/authorize': new Response(null, {
      status: 302,
      headers: { Location: 'com.scee.psxandroid.scecompcall://redirect/?code=v3.abc&cid=1' },
    }),
    '/oauth/token': {
      access_token: 'acesso-1',
      expires_in: 3600,
      refresh_token: 'renovacao-1',
      refresh_token_expires_in: 9 * 86_400,
    },
    '/userProfile/': { profile: { accountId: '987654321', onlineId: 'Guaxinim_PS', aboutMe: 'Oi!' } },
    '/users/987654321/trophyTitles': {
      trophyTitles: [
        titulo('NPWR1_00', 'Floresta®: Parte 2', 20, 2, 4),
        titulo('NPWR2_00', 'Só no\nPlayStation', 21, 1, 1),
        titulo('NPWR3_00', 'Só aberto', 1, 0, 12),
      ],
    },
    '/users/987654321/titles': {
      titles: [
        { name: 'Floresta: Parte 2', playDuration: 'PT2H5M33S', lastPlayedDateTime: '2026-12-22T10:00:00Z' },
        { name: 'FLORESTA - PARTE 2', playDuration: 'P1DT10M', lastPlayedDateTime: '2020-01-01T10:00:00Z' },
      ],
    },
    '/users/987654321/npCommunicationIds/': doJogo('daPessoa'),
    '/npCommunicationIds/': doJogo('nomes'),
  };
};

const steam = (naSteam: Dados[] = []): Dados => ({
  GetPlayerSummaries: { response: { players: [{ personaname: 'Guaxinim', avatarfull: '' }] } },
  GetOwnedGames: { response: { game_count: naSteam.length, games: naSteam.map((j) => j.jogo) } },
  GetTopAchievementsForGames: { response: { games: naSteam.map((j) => j.conquistas) } },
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

/** Finge a Sony e põe o código no perfil da pessoa, como ela faria. */
async function ligada(mudancas: Dados = {}, conta?: string) {
  const sony = { ...psn(), ...steam(), ...mudancas };
  const pedidos = fingirSteam(sony);
  const { codigo } = (await ligar(undefined, conta)).dados;
  const { profile } = sony['/userProfile/'];
  sony['/userProfile/'] = { profile: { ...profile, aboutMe: `Oi! ${String(codigo).toUpperCase()}` } };
  assert.equal((await ligar(undefined, conta)).dados.ligada, true);
  pedidos.length = 0;
  return { sony, pedidos };
}

const naSony = (pedidos: { url: URL }[]) => pedidos.filter((p) => p.url.host.endsWith('playstation.com'));

test('só liga a conta de quem consegue pôr o código no perfil dela', async () => {
  const sony = psn();
  fingirSteam(sony);
  const { status, dados } = await ligar();
  assert.equal(status, 200);
  assert.deepEqual([dados.ligada, dados.nome], [false, 'Guaxinim_PS']);
  assert.match(dados.codigo, /^raccoon\d{6}$/);
  assert.deepEqual((await ligar()).dados, dados);
  assert.equal((await contasPlayStation.getByName(CONTA).guardada()), null);

  // O código de uma pessoa não serve para outra.
  sony['/userProfile/'].profile.aboutMe = `Jogo de tudo. Raccoon ${dados.codigo.slice(7)}!`;
  const outra = (await ligar(undefined, '2')).dados;
  assert.notEqual(outra.codigo, dados.codigo);
  assert.equal(outra.ligada, false);
  assert.equal((await ligar()).dados.ligada, true);

  // Já ligada, ela pode apagar o código do perfil.
  sony['/userProfile/'].profile.aboutMe = '';
  assert.equal((await ligar()).dados.ligada, true);
});

test('explica por que não deu para ligar', async (t) => {
  t.mock.method(console, 'error', () => {});
  const pedidos = fingirSteam({});
  assert.equal((await ligar('../me')).dados.erro, 'pedido_invalido');
  assert.equal((await chamar('/playstation', { method: 'PUT' })).status, 401);
  assert.equal(pedidos.length, 0);

  fingirSteam({ ...psn(), '/userProfile/': { error: { code: 2105356, message: 'User not found' } } });
  assert.equal((await ligar()).dados.erro, 'psn_nao_encontrada');
  const fechado = { error: { code: 2240526, message: 'Not permitted by access control' } };
  fingirSteam({ ...psn(), '/trophyTitles': fechado, '/users/987654321/trophyTitles': fechado });
  assert.equal((await ligar()).dados.erro, 'historico_fechado');
  fingirSteam({ ...psn(), '/userProfile/': 'página de erro' });
  assert.equal((await ligar()).dados.erro, 'playstation_fora_do_ar');
});

test('a biblioteca soma o PlayStation sem repetir conquista da Steam', async () => {
  await ligada(steam([naSteam]));
  const { dados } = await ler('/biblioteca?perfil=1');
  assert.equal(dados.pontos, 25); // A da Steam continua separada, para as versões antigas do app.
  const { jogos, cacadas, recentes, ...conta } = dados.playstation;
  assert.deepEqual(conta, {
    nome: 'Guaxinim_PS',
    fechada: false,
    parada: false,
    faltaLer: 0,
    pontos: 210, // Nova (60) e Platina (150). A Repetida já valeu.
    pontosAcimaDoLimite: 0,
    conquistasPorRaridade: { ultraRara: 1, rara: 1, incomum: 0, comum: 0 },
  });
  assert.deepEqual(
    jogos.map((j: Dados) => [j.id, j.nome, j.steam, j.minutos, j.total, j.conquistas.length]),
    [
      // As duas versões do jogo somadas, que a lista de tempo traz separadas.
      ['NPWR1_00', 'Floresta®: Parte 2', 10, 125 + 1450, 4, 2],
      ['NPWR2_00', 'Só no PlayStation', null, null, 1, 1],
      ['NPWR3_00', 'Só aberto', null, null, 12, 0],
    ],
  );
  assert.equal(jogos[0].capa, 'https://image.api.playstation.com/NPWR1_00.png');
  assert.ok(!('servico' in jogos[0]) && !('versao' in jogos[0]));
  assert.deepEqual(recentes.map((r: Dados) => r.nome), ['Nova', 'Platina']);
  assert.deepEqual(cacadas, [
    {
      id: 'NPWR1_00',
      pontos: 60,
      conquistas: [{ nome: 'Difícil', raridade: 'rara', comoGanhar: 'Faça Difícil.' }],
    },
  ]);
  mock.restoreAll();

  fingirSteam(steam());
  await ler('/biblioteca?perfil=1', {}, '2');
  const [pessoa] = (await ler('/pessoas?nome=guaxinim', {}, '2')).dados as Dados[];
  // Completos: Floresta na Steam e Só no PlayStation.
  assert.deepEqual([pessoa!.pontos, pessoa!.conquistas, pessoa!.casos], [235, 3, 2]);
});

test('o jogo que está no Xbox e no PlayStation conta uma vez só', () => {
  const jogo = (id: string, nome: string, conquistas: string[]) => ({
    ...{ id, nome, capa: null, minutos: null, aberto: 0, total: 1, sugestoes: [] },
    conquistas: conquistas.map((nome) => ({ nome, raridade: 'rara' as const, ganhaEm: 0 })),
  });
  const semSteam = { perfil: { nome: '', foto: '' }, pontos: 0, jogos: [] } as never;
  const xbox = { jogos: [jogo('1', 'Ilha', ['Mapa'])] } as never;
  const playstation = {
    jogos: [jogo('NPWR1_00', 'ILHA™', ['Mapa']), jogo('NPWR2_00', 'Ilha', ['Mapa', 'Platina'])],
  } as never;
  const contas = somarContas(semSteam, xbox, playstation);
  assert.deepEqual([contas.xbox?.pontos, contas.playstation?.pontos], [60, 60]);
  assert.deepEqual(
    contas.playstation?.jogos.map((j) => [j.id, j.steam, j.xbox]),
    // O app mostra uma edição por plataforma, então a segunda fica separada.
    [['NPWR1_00', null, '1'], ['NPWR2_00', null, undefined]],
  );
  assert.deepEqual(
    jogosDasContasDe([], xbox, playstation).playstation.map((j) => j.xbox),
    ['1', undefined],
  );
  const semPontos = { ultraRara: 0, rara: 0, incomum: 0, comum: 0 };
  assert.equal(resumoDe({ ...(semSteam as object), conquistasPorRaridade: semPontos } as never, contas).casos, 2);
});

test('só relê os jogos que mudaram, e a lista só depois de uns minutos', async () => {
  const { sony, pedidos } = await ligada();
  await ler('/biblioteca');
  pedidos.length = 0;
  await ler('/biblioteca');
  assert.equal(naSony(pedidos).length, 0);

  mock.timers.tick(6 * MINUTO);
  sony['/users/987654321/trophyTitles'].trophyTitles[1].earnedTrophies = tipos(2);
  sony['/users/987654321/trophyTitles'].trophyTitles.pop();
  const { jogos } = (await ler('/biblioteca')).dados.playstation;
  assert.deepEqual(
    naSony(pedidos).map((p) => /NPWR\d/.exec(p.url.pathname)?.[0] ?? p.url.pathname.split('/').at(-1)),
    ['trophyTitles', 'titles', 'NPWR2', 'NPWR2'],
  );
  assert.deepEqual(jogos.map((j: Dados) => j.id), ['NPWR1_00', 'NPWR2_00']);
});

test('a platina completa o jogo, mesmo faltando os troféus de uma DLC', async () => {
  const { sony, pedidos } = await ligada();
  const casos = async () => {
    await ler('/biblioteca?perfil=1');
    await ler('/biblioteca?perfil=1', {}, '2');
    return (await ler('/pessoas?nome=guaxinim', {}, '2')).dados[0].casos;
  };
  assert.equal(await casos(), 1);

  // Como em um jogo guardado antes de o servidor olhar a platina: o resto é igual.
  const [jogo] = sony['/users/987654321/trophyTitles'].trophyTitles;
  Object.assign(jogo, { definedTrophies: tipos(3, 1), earnedTrophies: tipos(1, 1) });
  mock.timers.tick(6 * MINUTO);
  pedidos.length = 0;
  const [platinado, ...outros] = (await ler('/biblioteca')).dados.playstation.jogos;
  assert.deepEqual([platinado.platina, platinado.conquistas.length, platinado.total], [true, 2, 4]);
  assert.deepEqual(outros.map((j: Dados) => j.platina), [false, false]);
  // Basta a lista. Reler os troféus de todos os jogos levaria meia hora.
  assert.deepEqual(naSony(pedidos).map((p) => p.url.pathname.split('/').at(-1)), ['trophyTitles', 'titles']);
  assert.equal(await casos(), 2);
});

test('uma conta grande é lida aos poucos, dentro do limite da Sony', async () => {
  const quantos = 150;
  const { pedidos } = await ligada({
    '/users/987654321/trophyTitles': {
      trophyTitles: Array.from({ length: quantos }, (_, i) => titulo(`NPWR${i}_00`, `Jogo ${i}`, 20, 1, 1)),
    },
    '/users/987654321/npCommunicationIds/': trofeus(['Um', 60, true]).daPessoa,
    '/npCommunicationIds/': trofeus(['Um', 60, true]).nomes,
  });
  const lidos = async () => {
    const { jogos, faltaLer } = (await contasPlayStation.getByName(CONTA).guardada())!;
    assert.equal(jogos.length + faltaLer, quantos);
    return jogos.length;
  };
  const tocarTudo = async () => {
    while (await contasPlayStation.tocar(CONTA)) contasPlayStation.adormecer();
  };

  const primeira = (await ler('/biblioteca')).dados.playstation;
  assert.deepEqual([primeira.jogos.length, primeira.faltaLer], [20, 130]);
  assert.ok(naSony(pedidos).length <= 50);

  await tocarTudo();
  assert.equal(await lidos(), 100);
  // Sobram consultas para quem está com o app aberto.
  assert.equal((await ler('/playstation/NPWR1_00')).status, 200);
  mock.timers.tick(14 * MINUTO);
  await tocarTudo();
  assert.equal(await lidos(), 100);

  mock.timers.tick(2 * MINUTO);
  await tocarTudo();
  assert.equal(await lidos(), quantos);
  assert.equal(contasPlayStation.alarmes.size, 0);
});

test('um jogo com defeito não esconde os outros, e a Sony fora do ar não tira nada', async (t) => {
  const erros = t.mock.method(console, 'error', () => {});
  const { sony } = await ligada();
  const certo = sony['/npCommunicationIds/'];
  sony['/npCommunicationIds/'] = (url: URL) => (url.pathname.includes('NPWR2') ? {} : certo(url));
  const parcial = (await ler('/biblioteca')).dados.playstation;
  assert.deepEqual(parcial.jogos.map((j: Dados) => j.id), ['NPWR1_00', 'NPWR3_00']);
  assert.equal(parcial.faltaLer, 0);

  mock.timers.tick(6 * MINUTO);
  sony['/npCommunicationIds/'] = 503;
  const falhou = (await ler('/biblioteca')).dados.playstation;
  assert.deepEqual([falhou.jogos.length, falhou.faltaLer], [2, 1]);
  assert.equal(contasPlayStation.alarmes.size, 0);

  sony['/npCommunicationIds/'] = certo;
  assert.equal((await ler('/biblioteca')).dados.playstation.jogos.length, 3);

  mock.timers.tick(6 * MINUTO);
  sony['/users/987654321/trophyTitles'] = { error: { message: 'Resource not found (accountId=987654321)' } };
  assert.equal((await ler('/biblioteca')).dados.playstation.jogos.length, 3);
  assert.ok(!JSON.stringify(erros.mock.calls.map((c) => c.arguments)).includes('987654321'));
});

test('quem fecha o histórico continua com os jogos já lidos', async () => {
  const { sony } = await ligada();
  await ler('/biblioteca');
  mock.timers.tick(6 * MINUTO);
  const aberto = sony['/users/987654321/trophyTitles'];
  sony['/users/987654321/trophyTitles'] = { error: { message: 'Not permitted by access control' } };
  const { fechada, jogos } = (await ler('/biblioteca')).dados.playstation;
  assert.deepEqual([fechada, jogos.length], [true, 3]);
  sony['/users/987654321/trophyTitles'] = aberto;
  assert.equal((await ler('/biblioteca')).dados.playstation.fechada, false);
});

test('a conta do app usa o código uma vez por dia e, no resto do tempo, renova', async (t) => {
  t.mock.method(console, 'error', () => {});
  const sony = psn();
  let vez = 1;
  sony['/oauth/token'] = () => ({ ...psn()['/oauth/token'], refresh_token: `renovacao-${vez++}` });
  const pedidos = fingirSteam(sony);
  const conta = () => contaDaSony.getByName('todas');
  const trocas = () =>
    pedidos
      .filter((p) => p.url.pathname.endsWith('/token'))
      .map((p) => new URLSearchParams(String(p.opcoes!.body)))
      .map((corpo) => corpo.get('refresh_token') ?? corpo.get('code'));

  assert.deepEqual(await conta().reservar(1), { acesso: 'acesso-1' });
  contaDaSony.adormecer();
  await conta().reservar(1);
  assert.deepEqual(trocas(), ['v3.abc']);
  const guardado = JSON.stringify([...contaDaSony.guardado.get('todas')!]);
  assert.ok(!guardado.includes('acesso-1') && !guardado.includes('renovacao-1'));

  mock.timers.tick(2 * 60 * MINUTO);
  await conta().reservar(1);
  assert.deepEqual(trocas().slice(1), ['renovacao-1']);

  // Um dia sem ninguém abrir o app.
  mock.timers.tick(24 * 60 * MINUTO);
  assert.equal(await contaDaSony.tocar('todas'), true);
  assert.deepEqual(trocas().slice(2), ['v3.abc']);
  assert.ok(contaDaSony.alarmes.get('todas')! > Date.now());
  const { entrou, codigo } = await conta().situacao();
  assert.deepEqual(entrou, { em: '2026-12-27T14:00:00.000Z', com: 'codigo' });
  assert.deepEqual(codigo, { em: '2026-12-27T14:00:00.000Z', vale: true });

  // O código venceu. A renovação ainda serve, e o aviso não some na próxima.
  const certo = sony['/oauth/token'];
  sony['/oauth/token'] = () => (trocas().at(-1) === 'v3.abc' ? { error: 'invalid_grant' } : certo());
  for (const horas of [24, 2]) {
    mock.timers.tick(horas * 60 * MINUTO);
    const { funcionando, codigo } = await conta().situacao();
    assert.deepEqual([funcionando, codigo?.vale], [true, false]);
  }
  assert.deepEqual(trocas().slice(3), ['v3.abc', 'renovacao-3', 'renovacao-4']);

  // A Sony recusa a renovação, e o código ainda vale.
  sony['/oauth/token'] = () => (trocas().at(-1) === 'v3.abc' ? certo() : { error: 'invalid_grant' });
  mock.timers.tick(2 * 60 * MINUTO);
  assert.deepEqual(await conta().reservar(1), { acesso: 'acesso-1' });
  assert.deepEqual(trocas().slice(6), ['renovacao-5', 'v3.abc']);

  // Nem o código vale mais. Não insiste a cada pessoa que abre o app.
  sony['/oauth/token'] = { error: 'invalid_grant' };
  mock.timers.tick(2 * 60 * MINUTO);
  assert.equal(await conta().reservar(1), 'parada');
  const quantas = pedidos.length;
  assert.equal(await conta().reservar(1), 'parada');
  assert.equal(pedidos.length, quantas);
  assert.equal((await ligar()).dados.erro, 'playstation_parado');
  const { funcionando, problema } = await conta().situacao();
  assert.equal(funcionando, false);
  assert.match(problema!, /renovacao: .*codigo: /);
});

test('com a conta do app parada, os jogos já lidos continuam', async (t) => {
  t.mock.method(console, 'error', () => {});
  const { sony } = await ligada();
  await ler('/biblioteca');
  sony['/oauth/token'] = {};
  mock.timers.tick(2 * 60 * MINUTO);
  const { parada, jogos } = (await ler('/biblioteca')).dados.playstation;
  assert.deepEqual([parada, jogos.length], [true, 3]);
  sony['/oauth/token'] = psn()['/oauth/token'];
  mock.timers.tick(11 * MINUTO);
  assert.equal((await ler('/biblioteca')).dados.playstation.parada, false);
});

test('sem o código da conta, o PlayStation avisa que está parado', async (t) => {
  t.mock.method(console, 'error', () => {});
  const semCodigo = new ContaDaSony(
    { storage: { kv: { get: () => undefined, put: () => {} }, setAlarm: async () => {} } } as never,
    { ...ambiente, CODIGO_DA_PSN: undefined } as never,
  );
  assert.equal(await semCodigo.reservar(1), 'parada');
});

test('a situação da conta do app só aparece para quem tem a chave', async () => {
  const pedidos = fingirSteam({});
  assert.equal((await chamar('/playstation/situacao')).status, 404);
  const errada = { headers: { Authorization: 'Bearer errada' } };
  assert.equal((await chamar('/playstation/situacao', errada)).status, 404);
  assert.equal(pedidos.length, 0);
});

test('detalhes trazem os troféus que faltam', async () => {
  fingirSteam({ ...psn(), ...steam() });
  assert.equal((await ler('/playstation/NPWR1_00')).dados.erro, 'sem_playstation');
  await ligada();
  await ler('/biblioteca');
  assert.deepEqual((await ler('/playstation/NPWR1_00')).dados, {
    nome: 'Floresta®: Parte 2',
    genero: null,
    ano: null,
    descricao: null,
    cena: null,
    faltam: [
      { nome: 'Difícil', raridade: 'rara', comoGanhar: 'Faça Difícil.' },
      { nome: 'Secreta', raridade: 'rara', comoGanhar: null },
    ],
  });
  assert.equal((await ler('/playstation/NPWR9_00')).status, 404);
});

test('os amigos veem os jogos, e a review sai com os troféus de lá', async () => {
  const { sony } = await ligada(steam([naSteam]));
  const [jogo] = sony['/users/987654321/trophyTitles'].trophyTitles;
  Object.assign(jogo, { definedTrophies: tipos(3, 1), earnedTrophies: tipos(1, 1) });
  await ler('/biblioteca?perfil=1');
  await ler('/biblioteca?perfil=1', {}, '2');
  await ler('/perfil', { method: 'PUT', body: '{"publico":true}' });
  const [pessoa] = (await ler('/pessoas?nome=guaxinim', {}, '2')).dados as Dados[];
  const { dados } = await ler(`/pessoas/${pessoa!.id}/jogos`, {}, '2');
  assert.deepEqual(
    dados.playstation.map((j: Dados) => [j.id, j.steam, j.ganhas, j.total, j.platina]),
    [['NPWR1_00', 10, 2, 4, true], ['NPWR2_00', null, 1, 1, false], ['NPWR3_00', null, 0, 12, false]],
  );
  assert.ok(!/987654321|Guaxinim_PS/.test(JSON.stringify(dados)));

  const reviews = [{ jogo: 'Floresta - Parte 2', plataforma: 'playstation', nota: 5, texto: 'Boa.', escrita: 1 }];
  const guardar = { method: 'PUT', body: JSON.stringify({ jogos: [], reviews }) };
  assert.equal((await ler('/guardado?reviews=1', guardar)).dados.publicado, true);
  const [review] = (await ler('/reviews', {}, '2')).dados.reviews;
  assert.deepEqual([review.ganhas, review.total, review.platina, review.minutos], [2, 4, true, 1575]);
});

test('desligar o PlayStation ou apagar a conta apaga o que veio dele', async () => {
  for (const caminho of ['/playstation', '/perfil']) {
    esquecerPessoas();
    await ligada();
    await ler('/biblioteca');
    assert.ok(contasPlayStation.guardado.get(CONTA)!.size > 0);
    assert.equal((await ler(caminho, { method: 'DELETE' })).status, 200);
    assert.equal(contasPlayStation.guardado.get(CONTA)!.size, 0, caminho);
    assert.equal(contasPlayStation.alarmes.size, 0);
    assert.equal(await contasPlayStation.getByName(CONTA).guardada(), null);
  }
});
