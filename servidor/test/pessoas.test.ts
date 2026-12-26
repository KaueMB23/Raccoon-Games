import assert from 'node:assert/strict';
import { afterEach, beforeEach, mock, test } from 'node:test';
import type { Pessoa } from '../src/pessoas.ts';
import { comSessao, esquecerPessoas, fingirSteam } from './apoio.ts';

beforeEach(() => void esquecerPessoas());
afterEach(() => mock.restoreAll());

/** Entra no app como outra conta e abre a biblioteca, que cria o perfil. */
async function chegar(conta: string, nome: string, { ganhas = 1, total = 2 } = {}) {
  fingirConta(nome, { ganhas, total });
  assert.equal((await comSessao('/biblioteca?perfil=1', {}, conta)).status, 200);
  mock.restoreAll();
}

const fingirConta = (nome: string, { ganhas = 1, total = 2 } = {}) =>
  fingirSteam({
    GetPlayerSummaries: { response: { players: [{ personaname: nome, avatarfull: 'foto.jpg' }] } },
    GetOwnedGames: {
      response: {
        game_count: 1,
        games: [{ appid: 1, name: 'Jogo', playtime_forever: 1, has_community_visible_stats: true }],
      },
    },
    GetTopAchievementsForGames: {
      response: {
        games: [
          {
            appid: 1,
            total_achievements: total,
            achievements: Array(ganhas).fill({ name: 'Fácil', player_percent_unlocked: '90' }),
          },
        ],
      },
    },
    GetItems: { response: {} },
  });

const ler = async <T>(conta: string, caminho: string, method = 'GET', corpo?: unknown) => {
  const r = await comSessao(caminho, { method, body: corpo ? JSON.stringify(corpo) : null }, conta);
  return { status: r.status, dados: (await r.json()) as T };
};

const buscar = async (conta: string, nome: string) =>
  (await ler<Pessoa[]>(conta, `/pessoas?nome=${encodeURIComponent(nome)}`)).dados;

const amigos = async (conta: string) =>
  (await ler<{ publico: boolean; pessoas: Pessoa[] }>(conta, '/amigos')).dados;

const relacoes = async (conta: string) =>
  (await amigos(conta)).pessoas.map((p) => [p.nome, p.relacao]);

test('a busca acha pelo pedaço do nome, sem acento, e não mostra a conta Steam', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo', { ganhas: 2 });
  await chegar('3', 'Mateo', { ganhas: 2, total: 9 });
  await chegar('4', 'TEODORO');

  const achados = await buscar('1', ' teo ');
  assert.deepEqual(achados.map((p) => p.nome), ['Téo', 'TEODORO', 'Mateo']);
  const { id, ...teo } = achados[0]!;
  assert.match(id, /^[\w-]{36}$/);
  assert.deepEqual(teo, {
    nome: 'Téo',
    foto: 'foto.jpg',
    pontos: 20,
    conquistas: 2,
    casos: 1,
    relacao: 'nenhuma',
    mostraJogos: false,
  });
  // Ninguém se acha na própria busca, e % não é curinga.
  assert.deepEqual(await buscar('1', 'bia'), []);
  assert.deepEqual(await buscar('1', '%%'), []);
  assert.equal((await ler('1', '/pessoas?nome=%20b')).status, 400);
});

test('atualizar a biblioteca muda o resumo sem trocar a pessoa', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  const [antes] = await buscar('1', 'téo');
  await chegar('2', 'Teobaldo', { ganhas: 2 });
  const [depois] = await buscar('1', 'téo');
  assert.deepEqual(depois, { ...antes, nome: 'Teobaldo', pontos: 20, conquistas: 2, casos: 1 });
});

test('pedir, aceitar e desfazer a amizade', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  const teo = (await buscar('1', 'téo'))[0]!.id;
  const bia = (await buscar('2', 'bia'))[0]!.id;

  assert.equal((await ler<Pessoa>('1', `/amigos/${teo}`, 'PUT')).dados.relacao, 'enviado');
  // Pedir de novo não aceita sozinho.
  assert.equal((await ler<Pessoa>('1', `/amigos/${teo}`, 'PUT')).dados.relacao, 'enviado');
  assert.deepEqual(await relacoes('2'), [['Bia', 'recebido']]);

  assert.equal((await ler<Pessoa>('2', `/amigos/${bia}`, 'PUT')).dados.relacao, 'amigos');
  assert.deepEqual(await relacoes('1'), [['Téo', 'amigos']]);
  assert.equal((await buscar('1', 'téo'))[0]!.relacao, 'amigos');

  assert.equal((await ler<Pessoa>('2', `/amigos/${bia}`, 'DELETE')).dados.relacao, 'nenhuma');
  assert.deepEqual(await relacoes('1'), []);
  assert.deepEqual(await relacoes('2'), []);
});

test('ninguém pede amizade a si mesmo nem a quem não existe', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  const bia = (await buscar('2', 'bia'))[0]!.id;
  assert.equal((await ler('1', `/amigos/${bia}`, 'PUT')).status, 404);
  assert.equal((await ler('1', '/amigos/inventado', 'PUT')).status, 404);
  assert.equal((await ler('1', '/pessoas/inventado')).status, 404);
});

test('os jogos aparecem para amigos e, no perfil público, para todos', async () => {
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  const teo = (await buscar('1', 'téo'))[0]!.id;
  const bia = (await buscar('2', 'bia'))[0]!.id;
  const jogos = () => ler<Record<string, unknown>>('1', `/pessoas/${teo}/jogos`);
  // Veio do celular do Téo: só passa o que o app de quem visita sabe mostrar.
  await ler('2', '/guardado', 'PUT', {
    jogos: [
      { nome: 'Órbita', plataformas: ['epic', 'fliperama'] },
      { nome: 'Sem lugar', plataformas: [] },
      { nome: 7, plataformas: ['epic'] },
      null,
    ],
    reviews: [{ texto: 'segredo' }],
  });

  assert.deepEqual([(await jogos()).status, (await jogos()).dados.erro], [403, 'jogos_escondidos']);
  await ler('1', `/amigos/${teo}`, 'PUT');
  assert.equal((await jogos()).status, 403, 'pedido ainda não é amizade');

  await ler('2', `/amigos/${bia}`, 'PUT');
  const pedidos = fingirConta('Téo');
  assert.deepEqual((await jogos()).dados, {
    jogos: [{ id: 1, nome: 'Jogo', minutos: 1, capa: null, total: 2, ganhas: 1 }],
    xbox: [],
    playstation: [],
    aMao: [{ nome: 'Órbita', plataformas: ['epic'] }],
  });
  assert.equal(pedidos[0]!.url.searchParams.get('steamid'), '2');

  await ler('2', `/amigos/${bia}`, 'DELETE');
  assert.equal((await jogos()).status, 403);

  assert.equal((await ler('2', '/perfil', 'PUT', { publico: 'sim' })).status, 400);
  assert.equal((await ler('2', '/perfil', 'PUT', { publico: true })).status, 200);
  assert.equal((await amigos('2')).publico, true);
  assert.equal((await buscar('1', 'téo'))[0]!.mostraJogos, true);
  assert.equal((await jogos()).status, 200);

  // Quem fecha o perfil na Steam também deixa de aparecer aqui.
  mock.restoreAll();
  fingirSteam({ GetOwnedGames: { response: {} } });
  assert.equal((await jogos()).dados.erro, 'jogos_escondidos');

  // Atualizar a biblioteca não muda a escolha.
  mock.restoreAll();
  await chegar('2', 'Téo');
  assert.equal((await amigos('2')).publico, true);
});

test('o que a pessoa fez no app volta igual, e só para ela', async () => {
  const feitos = { jogos: [{ nome: 'Órbita' }], reviews: [] };
  assert.equal((await ler<{ erro: string }>('1', '/guardado', 'PUT', feitos)).dados.erro, 'sem_perfil');
  await chegar('1', 'Bia');
  await chegar('2', 'Téo');
  assert.deepEqual((await ler('1', '/guardado')).dados, { dados: null, publicado: true, foraDoAr: [] });
  assert.equal((await ler('1', '/guardado', 'PUT', feitos)).status, 200);
  assert.deepEqual((await ler('1', '/guardado')).dados, { dados: feitos, publicado: true, foraDoAr: [] });
  assert.deepEqual((await ler('2', '/guardado')).dados, { dados: null, publicado: true, foraDoAr: [] });
  assert.equal((await ler('1', '/guardado', 'PUT', { x: 'a'.repeat(1_000_000) })).status, 413);
  assert.equal((await ler('1', '/guardado', 'PUT')).status, 400);
});

test('versões antigas do app, que não avisam, não criam perfil', async () => {
  await chegar('1', 'Bia');
  fingirSteam({
    GetPlayerSummaries: { response: { players: [{ personaname: 'Antiga', avatarfull: '' }] } },
    GetOwnedGames: { response: { game_count: 0 } },
  });
  assert.equal((await comSessao('/biblioteca', {}, '2')).status, 200);
  assert.deepEqual(await buscar('1', 'antiga'), []);
  assert.equal((await ler<{ erro: string }>('2', '/amigos')).dados.erro, 'sem_perfil');
});
