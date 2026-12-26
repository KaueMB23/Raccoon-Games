import assert from 'node:assert/strict';
import { afterEach, beforeEach, mock, test } from 'node:test';
import { assinar } from '../src/assinatura.ts';
import type { Denuncia, Pessoa, Review, Situacao } from '../src/pessoas.ts';
import { chamar, esquecerPessoas, fingirSteam, SEGREDO } from './apoio.ts';

beforeEach(() => void esquecerPessoas());
afterEach(() => mock.restoreAll());

const CRIADOR = '9';

const pedir = async <T>(conta: string, method: string, caminho: string, corpo?: unknown) => {
  const r = await chamar(
    caminho,
    {
      method,
      headers: { Authorization: `Bearer ${await assinar(SEGREDO, 'sessao', { conta }, 60)}` },
      body: corpo ? JSON.stringify(corpo) : null,
    },
    { CONTA_DO_CRIADOR: `${CRIADOR}\n` },
  );
  return { status: r.status, dados: (await r.json()) as T };
};

/** A Steam diz que a pessoa tem 3 de 4 conquistas de Hades e 90 minutos nele. */
const fingirHades = (nome = 'Alguém', ganhas = 3) =>
  fingirSteam({
    GetPlayerSummaries: { response: { players: [{ personaname: nome, avatarfull: 'foto.jpg' }] } },
    GetOwnedGames: {
      response: {
        game_count: 2,
        games: [
          { appid: 1, name: 'Hades ', playtime_forever: 90, has_community_visible_stats: true },
          { appid: 2, name: 'Sem conquistas', playtime_forever: 0 },
        ],
      },
    },
    GetTopAchievementsForGames: {
      response: {
        games: [
          {
            appid: 1,
            total_achievements: 4,
            achievements: Array(ganhas).fill({ name: 'Fácil', player_percent_unlocked: '90' }),
          },
        ],
      },
    },
    GetItems: {
      response: {
        store_items: [
          { appid: 1, success: 1, name: 'Hades', assets: { asset_url_format: '1/${FILENAME}', header: 'h.jpg' } },
        ],
      },
    },
  });

async function chegar(conta: string, nome: string) {
  fingirHades(nome);
  const { dados } = await pedir<{ perfil: { criador: boolean } }>(conta, 'GET', '/biblioteca?perfil=1');
  mock.restoreAll();
  return dados.perfil;
}

const hades = {
  jogo: 'Hades',
  plataforma: 'steam',
  nota: 5,
  texto: 'Fuja do inferno.',
  spoiler: false,
  destaque: false,
  escrita: 1,
};

/** Manda a cópia como o app novo, com a Steam respondendo. */
async function escrever(conta: string, ...reviews: unknown[]) {
  fingirHades();
  const { status, dados } = await pedir<{ publicado: boolean }>(conta, 'PUT', '/guardado?reviews=1', { reviews });
  mock.restoreAll();
  assert.equal(status, 200);
  return dados.publicado;
}

const ler = async (conta: string, busca = '') =>
  (await pedir<{ reviews: Review[]; temMais: boolean; media: number | null; quantas: number | null }>(
    conta,
    'GET',
    `/reviews${busca}`,
  )).dados;

const textos = async (conta: string, busca = '') => (await ler(conta, busca)).reviews.map((r) => r.texto);

const publicado = async (conta: string) =>
  (await pedir<{ publicado: boolean }>(conta, 'GET', '/guardado')).dados.publicado;

test('a review aparece para os outros com o que a Steam confirma', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  // O que o celular diz sobre autor, conquistas, horas e capa não vale.
  const mentira = {
    ...hades,
    autor: 'Gabe',
    nivelDoAutor: 999,
    ganhas: 4,
    total: 4,
    horas: 5000,
    capa: 'https://espiao.test/x.png',
  };
  assert.equal(await escrever('1', mentira), true);

  const { reviews, ...resto } = await ler('2');
  assert.deepEqual(resto, { temMais: false, media: null, quantas: null });
  const [{ id, autor, ...review }] = reviews as [Review];
  // A data é a do servidor, para ninguém ficar sempre no topo.
  assert.ok(Math.abs(Date.now() - review.escrita) < 5000);
  assert.deepEqual(review, {
    ...hades,
    escrita: review.escrita,
    capa: 'https://shared.akamai.steamstatic.com/store_item_assets/1/h.jpg',
    minutos: 90,
    ganhas: 3,
    total: 4,
    platina: false,
    uteis: 0,
    acheiUtil: false,
  });
  assert.match(id, /^[\w-]{36}$/);
  assert.match(autor.id, /^[\w-]{36}$/);
  assert.deepEqual({ ...autor, id: '' }, { id: '', nome: 'Bia', foto: 'foto.jpg', pontos: 30 });
  // A própria já está no celular de quem escreveu.
  assert.deepEqual(await textos('1'), []);
  assert.equal((await chamar('/reviews')).status, 401);
});

test('editar troca o texto e guarda os úteis, e apagar tira do ar', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  await escrever('1', hades, { ...hades, jogo: 'Bloodborne', plataforma: 'playstation', texto: 'Difícil.' });
  const antes = (await ler('2')).reviews.find((r) => r.jogo === 'Hades')!;
  assert.equal((await pedir('2', 'PUT', `/reviews/${antes.id}/util`)).status, 200);

  await escrever('1', { ...hades, texto: 'Mudei de ideia.', nota: 2, spoiler: true });
  const depois = (await ler('2')).reviews;
  assert.deepEqual(
    depois.map((r) => [r.id, r.texto, r.nota, r.spoiler, r.uteis, r.acheiUtil]),
    [[antes.id, 'Mudei de ideia.', 2, true, 1, true]],
  );
  await escrever('1');
  assert.deepEqual(await textos('2'), []);
});

test('versões antigas guardam a cópia sem publicar', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  assert.deepEqual((await pedir('1', 'PUT', '/guardado', { reviews: [hades] })).dados, {});
  assert.deepEqual(await textos('2'), []);
  // O app novo vê que falta publicar e manda de novo.
  assert.equal(await publicado('1'), false);
  await escrever('1', hades);
  assert.equal(await publicado('1'), true);

  // Se a antiga apagar a review, a nova também fica sabendo.
  await pedir('1', 'PUT', '/guardado', { reviews: [] });
  assert.equal(await publicado('1'), false);
});

test('sem a Steam a cópia fica guardada para publicar depois', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  fingirSteam({ GetOwnedGames: 503 });
  const { status, dados } = await pedir('1', 'PUT', '/guardado?reviews=1', { reviews: [hades] });
  assert.deepEqual([status, dados], [200, { publicado: false, foraDoAr: [] }]);
  assert.equal(await publicado('1'), false);
  assert.deepEqual(await textos('2'), []);
  mock.restoreAll();
  assert.equal(await escrever('1', hades), true);
  assert.deepEqual(await textos('2'), ['Fuja do inferno.']);
});

test('sem a Steam confirmar, a review sai sem conquistas', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  fingirSteam({ GetOwnedGames: { response: {} } });
  await pedir('1', 'PUT', '/guardado?reviews=1', { reviews: [{ ...hades, ganhas: 4, total: 4 }] });
  mock.restoreAll();
  const [fechado] = (await ler('2')).reviews;
  assert.deepEqual([fechado!.ganhas, fechado!.total, fechado!.minutos, fechado!.capa], [null, null, null, null]);

  // Nem em jogo de outra plataforma, nem em jogo sem conquistas.
  await escrever('1', { ...hades, plataforma: 'epic' }, { ...hades, jogo: 'Sem conquistas' });
  for (const review of (await ler('2')).reviews) {
    assert.deepEqual([review.ganhas, review.total], [null, null], review.jogo);
  }
});

test('só sai o que tem o formato certo', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  const { jogo: _, ...semJogo } = hades;
  const publicou = await escrever(
    '1',
    null,
    'texto',
    semJogo,
    { ...hades, nota: 6 },
    { ...hades, nota: '5' },
    { ...hades, texto: '   ' },
    { ...hades, plataforma: 'fliperama' },
    // De antes de as reviews aparecerem para os outros.
    { ...hades, escrita: null },
    { ...hades, texto: `${'a'.repeat(3999)}😀` },
    { ...hades, jogo: 'HADES', texto: 'O mesmo jogo de novo.' },
  );
  assert.equal(publicou, true);
  const [review, ...outras] = await textos('2');
  assert.equal(outras.length, 0);
  assert.equal(review!.length, 4000);
  assert.ok(review!.isWellFormed());
  assert.equal(await publicado('1'), true);
});

test('o destaque é só de quem criou o app', async () => {
  assert.equal((await chegar('1', 'Bia')).criador, false);
  assert.equal((await chegar(CRIADOR, 'Raccoon')).criador, true);
  await chegar('2', 'Téo');
  await escrever(CRIADOR, { ...hades, destaque: true, texto: 'A do Raccoon.' });
  await escrever('1', { ...hades, destaque: true });
  const { reviews } = await ler('2');
  assert.deepEqual(
    reviews.map((r) => [r.texto, r.destaque]),
    [['A do Raccoon.', true], ['Fuja do inferno.', false]],
  );
});

test('as reviews de um jogo vêm com a média de todas', async () => {
  for (const [conta, nome] of [['1', 'Bia'], ['2', 'Téo'], ['3', 'Nina']] as const) await chegar(conta, nome);
  await escrever('1', hades);
  await escrever('2', { ...hades, plataforma: 'epic', nota: 2, texto: 'Na Epic.' });
  await escrever('3', { ...hades, jogo: 'Órbita', plataforma: 'epic' });
  const { reviews, media, quantas } = await ler('1', '?jogo=hades');
  assert.deepEqual([reviews.map((r) => r.texto), media, quantas], [['Na Epic.'], 3.5, 2]);
  assert.equal((await ler('1', `?jogo=${encodeURIComponent('orbita')}`)).quantas, 1);
  const nenhuma = await ler('1', '?jogo=Celeste');
  assert.deepEqual([nenhuma.media, nenhuma.quantas], [null, 0]);
});

test('a lista vem em páginas', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  await escrever('1', ...Array.from({ length: 35 }, (_, i) => ({ ...hades, plataforma: 'epic', jogo: `Jogo ${i}` })));
  const primeira = await ler('2');
  const segunda = await ler('2', '?pular=30');
  assert.deepEqual([primeira.reviews.length, primeira.temMais], [30, true]);
  assert.equal(primeira.reviews[0]!.jogo, 'Jogo 0');
  assert.deepEqual([segunda.reviews.length, segunda.temMais], [5, false]);
  assert.equal(new Set([...primeira.reviews, ...segunda.reviews].map((r) => r.id)).size, 35);
  for (const pular of ['-1', 'x', '1.5']) {
    assert.equal((await pedir('2', 'GET', `/reviews?pular=${pular}`)).status, 400);
  }
});

test('útil conta uma vez por pessoa, e não na própria review', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  await chegar('3', 'Nina');
  await escrever('1', hades);
  const { id } = (await ler('2')).reviews[0]!;
  await pedir('2', 'PUT', `/reviews/${id}/util`);
  await pedir('2', 'PUT', `/reviews/${id}/util`);
  await pedir('3', 'PUT', `/reviews/${id}/util`);
  assert.equal((await ler('2')).reviews[0]!.uteis, 2);
  await pedir('3', 'DELETE', `/reviews/${id}/util`);
  const [review] = (await ler('3')).reviews;
  assert.deepEqual([review!.uteis, review!.acheiUtil], [1, false]);
  assert.equal((await pedir('1', 'PUT', `/reviews/${id}/util`)).status, 404);
  assert.equal((await pedir('2', 'PUT', '/reviews/inventada/util')).status, 404);
});

test('quem bloqueia não vê a review, nem é visto', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  await escrever('1', hades);
  await escrever('2', { ...hades, texto: 'Do Téo.', nota: 1 });
  const [{ id }] = (await ler('2')).reviews as [Review];
  await pedir('1', 'PUT', `/bloqueados/${(await pedir<Pessoa[]>('1', 'GET', '/pessoas?nome=teo')).dados[0]!.id}`);
  assert.deepEqual(await textos('1'), []);
  assert.deepEqual(await textos('2'), []);
  assert.equal((await ler('2', '?jogo=Hades')).media, 1);
  assert.equal((await pedir('2', 'PUT', `/reviews/${id}/util`)).status, 404);
});

test('apagar a conta tira as reviews e os úteis dela', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  await chegar('3', 'Nina');
  await escrever('1', hades);
  await escrever('2', { ...hades, texto: 'Do Téo.' });
  for (const conta of ['1', '3']) {
    for (const { id } of (await ler(conta)).reviews) await pedir(conta, 'PUT', `/reviews/${id}/util`);
  }
  assert.equal((await pedir('1', 'DELETE', '/perfil')).status, 200);
  const { reviews } = await ler('3');
  assert.deepEqual(reviews.map((r) => [r.texto, r.uteis]), [['Do Téo.', 1]]);
});

test('uma conferência atrasada não desfaz o que a pessoa mudou depois', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  let mudou: Promise<unknown> | undefined;
  mock.method(globalThis, 'fetch', async () => {
    mudou ??= pedir('1', 'PUT', '/guardado?reviews=1', { reviews: [] });
    await mudou;
    return Response.json({ response: { game_count: 0 } });
  });
  await pedir('1', 'PUT', '/guardado?reviews=1', { reviews: [hades] });
  mock.restoreAll();
  assert.deepEqual(await textos('2'), []);
});

test('muitas linhas vazias viram uma só', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  await escrever('1', { ...hades, texto: `Um.\n\nDois.${'\n \r'.repeat(500)}\nTrês.` });
  assert.deepEqual(await textos('2'), ['Um.\n\nDois.\n\nTrês.']);
});

const denunciar = async (conta: string, id: string, motivo: unknown = 'ofensa') =>
  (await pedir(conta, 'PUT', `/reviews/${id}/denuncia`, { motivo })).status;

const denuncias = async () =>
  (await pedir<Denuncia[]>(CRIADOR, 'GET', '/denuncias')).dados.map((d) => [
    d.review.texto,
    d.motivos,
    d.tirada,
  ]);

const julgar = async (id: string, tirar: boolean, conta = CRIADOR) =>
  (await pedir(conta, 'PUT', `/denuncias/${id}`, { tirar })).status;

const foraDoAr = async (conta: string) =>
  (await pedir<Situacao>(conta, 'GET', '/guardado')).dados.foraDoAr;

/** Bia escreve sobre Hades, e os outros três a leem. */
async function comUmaReview() {
  for (const [conta, nome] of [['1', 'Bia'], ['2', 'Téo'], ['3', 'Nina'], [CRIADOR, 'Raccoon']] as const) {
    await chegar(conta, nome);
  }
  await escrever('1', hades);
  return (await ler('2')).reviews[0]!.id;
}

test('denunciar esconde a review de quem denunciou e avisa quem criou o app', async () => {
  const id = await comUmaReview();
  assert.equal(await denunciar('2', id, 'inventado'), 400);
  assert.equal(await denunciar('1', id), 404, 'a própria');
  assert.equal(await denunciar('2', 'inventada'), 404);
  assert.equal(await denunciar('2', id), 200);
  assert.equal(await denunciar('2', id, 'outro'), 200, 'repetir não conta de novo');
  assert.equal(await denunciar('3', id, 'outro'), 200);

  assert.deepEqual(await textos('2'), []);
  assert.equal((await ler('2', '?jogo=Hades')).quantas, 0);
  assert.deepEqual(await textos(CRIADOR), ['Fuja do inferno.'], 'continua no ar para os outros');
  assert.deepEqual(await denuncias(), [['Fuja do inferno.', { ofensa: 1, outro: 1 }, false]]);

  // Os outros nem ficam sabendo que esses endereços existem.
  for (const conta of ['1', '2']) {
    const lista = await pedir<{ erro: string }>(conta, 'GET', '/denuncias');
    assert.deepEqual([lista.status, lista.dados.erro], [404, 'nao_encontrado']);
    assert.equal(await julgar(id, true, conta), 404);
  }
});

test('manter a review tira da lista, e uma denúncia nova a traz de volta', async () => {
  const id = await comUmaReview();
  await denunciar('2', id);
  assert.equal(await julgar(id, false), 200);
  assert.deepEqual(await denuncias(), []);
  assert.deepEqual(await textos('2'), [], 'quem denunciou continua sem ver');
  assert.deepEqual(await textos('3'), ['Fuja do inferno.']);
  await denunciar('3', id);
  assert.deepEqual(await denuncias(), [['Fuja do inferno.', { ofensa: 2 }, false]]);
});

test('a review tirada do ar some para todos, e quem escreveu fica sabendo', async () => {
  const id = await comUmaReview();
  await denunciar('2', id);
  assert.equal(await julgar(id, true), 200);
  assert.deepEqual(await textos('3'), []);
  assert.deepEqual([(await ler('3', '?jogo=Hades')).media, await foraDoAr('1')], [null, ['Hades']]);
  assert.equal((await pedir('3', 'PUT', `/reviews/${id}/util`)).status, 404);

  // Nem editando, nem apagando e escrevendo de novo ela volta sozinha.
  await escrever('1', { ...hades, texto: 'Editei.' });
  assert.deepEqual(await denuncias(), [['Editei.', { ofensa: 1 }, true]]);
  await escrever('1');
  assert.deepEqual([await denuncias(), await foraDoAr('1'), await publicado('1')], [[], [], true]);
  await escrever('1', { ...hades, texto: 'De novo.' });
  assert.deepEqual([await textos('3'), await foraDoAr('1')], [[], ['Hades']]);

  assert.equal(await julgar(id, false), 200);
  assert.deepEqual([await textos('3'), await foraDoAr('1')], [['De novo.'], []]);
});

test('a review que o autor apagou não volta ao ar por uma lista velha', async () => {
  const id = await comUmaReview();
  await denunciar('2', id);
  await julgar(id, true);
  await escrever('1');
  assert.equal(await julgar(id, false), 404);
  assert.deepEqual([await textos('3'), (await ler('3', '?jogo=Hades')).media], [[], null]);
});

test('bloquear quem criou o app não esconde a review das denúncias', async () => {
  const id = await comUmaReview();
  const raccoon = (await pedir<Pessoa[]>('1', 'GET', '/pessoas?nome=raccoon')).dados[0]!.id;
  await pedir('1', 'PUT', `/bloqueados/${raccoon}`);
  await denunciar('2', id);
  assert.equal((await denuncias()).length, 1);
});

test('apagar a conta leva as denúncias junto', async () => {
  const id = await comUmaReview();
  await escrever('2', { ...hades, texto: 'Do Téo.' });
  const doTeo = (await ler('3')).reviews.find((r) => r.texto === 'Do Téo.')!.id;
  await denunciar('2', id);
  await denunciar('3', doTeo);
  await julgar(doTeo, true);
  assert.equal((await pedir('2', 'DELETE', '/perfil')).status, 200);
  assert.deepEqual(await denuncias(), []);
});
