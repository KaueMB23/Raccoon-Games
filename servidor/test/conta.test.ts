import assert from 'node:assert/strict';
import { afterEach, beforeEach, mock, test } from 'node:test';
import { assinar, conferir, resumo } from '../src/assinatura.ts';
import type { Pessoa } from '../src/pessoas.ts';
import { chamar, esquecerPessoas, fingirSteam, SEGREDO } from './apoio.ts';

beforeEach(() => void esquecerPessoas());
afterEach(() => mock.restoreAll());

const agora = () => Math.floor(Date.now() / 1000);

/** Uma sessão como a do login, começada há `segundos`. */
const entrar = (conta: string, segundos = 0) =>
  assinar(SEGREDO, 'sessao', { conta, emitida: `${agora() - segundos}` }, 60);

const pedir = async <T>(sessao: string, method: string, caminho: string, corpo?: unknown) => {
  const r = await chamar(caminho, {
    method,
    headers: { Authorization: `Bearer ${sessao}` },
    body: corpo ? JSON.stringify(corpo) : null,
  });
  return { status: r.status, dados: (await r.json()) as T };
};

const fingirConta = (nome: string) =>
  fingirSteam({
    GetPlayerSummaries: { response: { players: [{ personaname: nome, avatarfull: '' }] } },
    GetOwnedGames: { response: { game_count: 0 } },
  });

const abrirBiblioteca = async (sessao: string, nome: string) => {
  fingirConta(nome);
  const { status } = await pedir(sessao, 'GET', '/biblioteca?perfil=1');
  mock.restoreAll();
  return status;
};

async function chegar(conta: string, nome: string) {
  const sessao = await entrar(conta, 10);
  assert.equal(await abrirBiblioteca(sessao, nome), 200);
  return sessao;
}

const achar = async (sessao: string, nome: string) =>
  (await pedir<Pessoa[]>(sessao, 'GET', `/pessoas?nome=${nome}`)).dados[0];

const amigos = async (sessao: string) => {
  const { dados } = await pedir<{ pessoas: Pessoa[]; bloqueados: Pessoa[] }>(sessao, 'GET', '/amigos');
  return { pessoas: dados.pessoas.map((p) => p.nome), bloqueados: dados.bloqueados.map((p) => p.nome) };
};

test('o login diz quando a sessão começou', async () => {
  const codigo = await assinar(SEGREDO, 'codigo', { conta: '1', desafio: await resumo('s') }, 60);
  const r = await chamar('/steam/sessao', {
    method: 'POST',
    body: JSON.stringify({ codigo, segredo: 's' }),
  });
  const { sessao } = (await r.json()) as { sessao: string };
  const emitida = Number((await conferir(SEGREDO, 'sessao', sessao))!.emitida);
  assert.ok(Math.abs(emitida - agora()) <= 2);
});

test('sair encerra só esta sessão', async () => {
  const celular = await chegar('1', 'Bia');
  const tablet = await entrar('1', 5);
  assert.equal((await pedir(celular, 'DELETE', '/sessao')).status, 200);
  const { status, dados } = await pedir<{ erro: string }>(celular, 'GET', '/amigos');
  assert.deepEqual([status, dados.erro], [401, 'sem_login']);
  assert.equal((await pedir(tablet, 'GET', '/amigos')).status, 200);
});

test('sessões de antes da versão nova também dá para encerrar', async () => {
  await chegar('1', 'Bia');
  const antiga = await assinar(SEGREDO, 'sessao', { conta: '1' }, 60);
  assert.equal((await pedir(antiga, 'GET', '/amigos')).status, 200);
  assert.equal((await pedir(antiga, 'DELETE', '/sessao')).status, 200);
  assert.equal((await pedir(antiga, 'GET', '/amigos')).status, 401);
});

test('apagar a conta tira tudo e desconecta todos os celulares', async () => {
  const bia = await chegar('1', 'Bia');
  const teo = await chegar('2', 'Téo');
  await pedir(bia, 'PUT', `/amigos/${(await achar(bia, 'teo'))!.id}`);
  await pedir(teo, 'PUT', `/amigos/${(await achar(teo, 'bia'))!.id}`);
  await pedir(teo, 'PUT', '/guardado', { jogos: [], reviews: [] });
  const outroCelular = await entrar('2', 5);
  const antiga = await assinar(SEGREDO, 'sessao', { conta: '2' }, 60);

  assert.equal((await pedir(teo, 'DELETE', '/perfil')).status, 200);
  assert.deepEqual((await amigos(bia)).pessoas, []);
  assert.equal(await achar(bia, 'teo'), undefined);
  for (const sessao of [teo, outroCelular, antiga]) {
    assert.equal(await abrirBiblioteca(sessao, 'Téo'), 401);
  }

  // Se voltar, começa do zero.
  const deVolta = await entrar('2', -1);
  assert.equal(await abrirBiblioteca(deVolta, 'Téo'), 200);
  assert.deepEqual((await pedir(deVolta, 'GET', '/guardado')).dados, { dados: null, publicado: true, foraDoAr: [] });
  assert.deepEqual((await amigos(deVolta)).pessoas, []);
});

test('uma leitura demorada não recria a conta apagada', async () => {
  const bia = await chegar('1', 'Bia');
  const teo = await chegar('2', 'Téo');
  let apagou: Promise<unknown> | undefined;
  mock.method(globalThis, 'fetch', async (endereco: string) => {
    apagou ??= pedir(teo, 'DELETE', '/perfil');
    await apagou;
    return Response.json(
      endereco.includes('GetPlayerSummaries')
        ? { response: { players: [{ personaname: 'Téo', avatarfull: '' }] } }
        : { response: { game_count: 0 } },
    );
  });
  await pedir(teo, 'GET', '/biblioteca?perfil=1');
  mock.restoreAll();
  assert.equal(await achar(bia, 'teo'), undefined);
});

test('bloquear desfaz a amizade, e um não acha mais o outro', async () => {
  const bia = await chegar('1', 'Bia');
  const teo = await chegar('2', 'Téo');
  const idDoTeo = (await achar(bia, 'teo'))!.id;
  const idDaBia = (await achar(teo, 'bia'))!.id;
  await pedir(bia, 'PUT', `/amigos/${idDoTeo}`);
  await pedir(teo, 'PUT', `/amigos/${idDaBia}`);
  await pedir(bia, 'PUT', '/perfil', { publico: true });

  assert.equal((await pedir(bia, 'PUT', `/bloqueados/${idDoTeo}`)).status, 200);
  assert.deepEqual(await amigos(bia), { pessoas: [], bloqueados: ['Téo'] });
  // Quem foi bloqueado não fica sabendo.
  assert.deepEqual(await amigos(teo), { pessoas: [], bloqueados: [] });
  assert.equal(await achar(teo, 'bia'), undefined);
  assert.equal(await achar(bia, 'teo'), undefined);
  assert.equal((await pedir(teo, 'GET', `/pessoas/${idDaBia}`)).status, 404);
  assert.equal((await pedir(teo, 'GET', `/pessoas/${idDaBia}/jogos`)).status, 403);
  assert.equal((await pedir(teo, 'PUT', `/amigos/${idDaBia}`)).status, 404);

  // Só quem bloqueou desbloqueia.
  await pedir(teo, 'DELETE', `/bloqueados/${idDaBia}`);
  assert.equal(await achar(teo, 'bia'), undefined);
  await pedir(bia, 'DELETE', `/bloqueados/${idDoTeo}`);
  assert.equal((await achar(teo, 'bia'))!.relacao, 'nenhuma');

  assert.equal((await pedir(bia, 'PUT', `/bloqueados/${idDaBia}`)).status, 404);
  assert.equal((await pedir(bia, 'PUT', '/bloqueados/inventado')).status, 404);
});

test('quem apagou a conta não acha ninguém antes de ter perfil de novo', async () => {
  const bia = await chegar('1', 'Bia');
  const teo = await chegar('2', 'Téo');
  const idDaBia = (await achar(teo, 'bia'))!.id;
  await pedir(bia, 'PUT', `/bloqueados/${(await achar(bia, 'teo'))!.id}`);
  await pedir(teo, 'DELETE', '/perfil');

  // Entrou de novo, com o perfil da Steam fechado: o app não consegue salvá-lo.
  const deVolta = await entrar('2', -5);
  assert.equal((await pedir(deVolta, 'GET', '/pessoas?nome=bia')).status, 409);
  assert.equal((await pedir(deVolta, 'GET', `/pessoas/${idDaBia}`)).status, 404);
  assert.equal((await pedir(deVolta, 'GET', '/reviews')).status, 409);
});

test('apagar a conta e voltar não escapa do bloqueio', async () => {
  const bia = await chegar('1', 'Bia');
  const teo = await chegar('2', 'Téo');
  await pedir(bia, 'PUT', `/bloqueados/${(await achar(bia, 'teo'))!.id}`);
  await pedir(teo, 'DELETE', '/perfil');
  assert.deepEqual((await amigos(bia)).bloqueados, []);

  const deVolta = await entrar('2', -1);
  await abrirBiblioteca(deVolta, 'Téo');
  assert.equal(await achar(deVolta, 'bia'), undefined);
  assert.deepEqual((await amigos(bia)).bloqueados, ['Téo']);
});

test('há um limite de pedidos de amizade sem resposta', async () => {
  const bia = await chegar('1', 'Bia');
  for (let i = 0; i <= 50; i++) await chegar(`${100 + i}`, `Gente ${i}x`);
  for (let i = 0; i < 50; i++) {
    const { id } = (await achar(bia, `gente%20${i}x`))!;
    assert.equal((await pedir(bia, 'PUT', `/amigos/${id}`)).status, 200);
  }
  const { id } = (await achar(bia, 'gente%2050x'))!;
  const demais = await pedir<{ erro: string }>(bia, 'PUT', `/amigos/${id}`);
  assert.deepEqual([demais.status, demais.dados.erro], [409, 'pedidos_demais']);

  await pedir(bia, 'DELETE', `/amigos/${(await achar(bia, 'gente%200x'))!.id}`);
  assert.equal((await pedir(bia, 'PUT', `/amigos/${id}`)).status, 200);
});
