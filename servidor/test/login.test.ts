import assert from 'node:assert/strict';
import { afterEach, mock, test } from 'node:test';
import { assinar, conferir, resumo } from '../src/assinatura.ts';
import { chamar, CONTA, fingirSteam, SEGREDO } from './apoio.ts';

afterEach(() => mock.restoreAll());

const segredoDoApp = 'segredo-sorteado-pelo-app';
const desafio = await resumo(segredoDoApp);
const OPENID = 'http://specs.openid.net/auth/2.0';

const volta = (mudancas: Record<string, string> = {}) => {
  const id = `https://steamcommunity.com/openid/id/${CONTA}`;
  const campos = {
    desafio,
    'openid.ns': OPENID,
    'openid.mode': 'id_res',
    'openid.op_endpoint': 'https://steamcommunity.com/openid/login',
    'openid.claimed_id': id,
    'openid.identity': id,
    'openid.return_to': `https://servidor.teste/steam/volta?desafio=${desafio}`,
    'openid.response_nonce': '2026-12-25T00:00:00Zabc',
    'openid.assoc_handle': '1234567890',
    'openid.signed': 'signed,op_endpoint,claimed_id,identity,return_to,response_nonce,assoc_handle',
    'openid.sig': 'assinatura',
    ...mudancas,
  };
  return chamar(`/steam/volta?${new URLSearchParams(campos)}`);
};

const abrir = (corpo: unknown) =>
  chamar('/steam/sessao', { method: 'POST', body: JSON.stringify(corpo) });

const destino = (r: Response) => new URL(r.headers.get('Location')!);

test('entrar leva para a página da Steam', async () => {
  const r = await chamar(`/steam/entrar?desafio=${desafio}`);
  assert.equal(r.status, 302);
  const url = destino(r);
  assert.equal(url.origin + url.pathname, 'https://steamcommunity.com/openid/login');
  assert.equal(
    url.searchParams.get('openid.return_to'),
    `https://servidor.teste/steam/volta?desafio=${desafio}`,
  );
});

test('entrar sem desafio válido é recusado', async () => {
  assert.equal((await chamar('/steam/entrar')).status, 400);
  assert.equal((await chamar('/steam/entrar?desafio=a%26b')).status, 400);
});

test('login completo: a Steam confirma e o app troca o código pela sessão', async () => {
  const pedidos = fingirSteam({ '/openid/login': `ns:${OPENID}\nis_valid:true\n` });
  const url = destino(await volta());
  assert.equal(url.protocol, 'com.raccoongames.app:');
  assert.match(String(pedidos[0]!.opcoes?.body), /openid\.mode=check_authentication/);

  const codigo = url.searchParams.get('codigo')!;
  const r = await abrir({ codigo, segredo: segredoDoApp });
  assert.equal(r.status, 200);
  const { sessao } = (await r.json()) as { sessao: string };
  assert.equal((await conferir(SEGREDO, 'sessao', sessao))?.conta, CONTA);
});

test('sem a confirmação da Steam não há código', async () => {
  fingirSteam({ '/openid/login': `ns:${OPENID}\nis_valid:false\n` });
  assert.equal(destino(await volta()).searchParams.get('erro'), 'login_recusado');
});

test('resposta adulterada nem chega a ser perguntada à Steam', async () => {
  const pedidos = fingirSteam({});
  const adulteradas: Record<string, string>[] = [
    { 'openid.claimed_id': `https://outro.site/openid/id/${CONTA}` },
    { 'openid.identity': 'https://steamcommunity.com/openid/id/76561190000000002' },
    { 'openid.op_endpoint': 'https://outro.site/openid/login' },
    { 'openid.return_to': `https://outro.site/steam/volta?desafio=${desafio}` },
    { 'openid.signed': 'signed,op_endpoint,return_to,response_nonce,assoc_handle' },
    { 'openid.mode': 'cancel' },
    { desafio: await resumo('segredo de outro app') },
  ];
  for (const mudanca of adulteradas) {
    assert.equal(destino(await volta(mudanca)).searchParams.get('erro'), 'login_recusado');
  }
  assert.equal(pedidos.length, 0);
});

test('código não vale sem o segredo do app, vencido, adulterado ou no lugar da sessão', async () => {
  const dados = { conta: CONTA, desafio };
  const codigo = await assinar(SEGREDO, 'codigo', dados, 60);
  assert.equal((await abrir({ codigo, segredo: 'outro' })).status, 401);
  assert.equal((await abrir({ codigo })).status, 401);
  assert.equal((await abrir(null)).status, 401);
  assert.equal((await abrir('texto')).status, 401);

  const vencido = await assinar(SEGREDO, 'codigo', dados, -1);
  assert.equal((await abrir({ codigo: vencido, segredo: segredoDoApp })).status, 401);
  const falso = await assinar('outro segredo', 'codigo', dados, 60);
  assert.equal((await abrir({ codigo: falso, segredo: segredoDoApp })).status, 401);

  const r = await chamar('/biblioteca', { headers: { Authorization: `Bearer ${codigo}` } });
  assert.equal(r.status, 401);
});

test('pedido grande demais é recusado sem ler tudo', async () => {
  let lidos = 0;
  const infinito = new ReadableStream({
    pull(controle) {
      lidos++;
      controle.enqueue(new Uint8Array(1000).fill(32));
    },
  });
  const r = await chamar('/steam/sessao', { method: 'POST', body: infinito, duplex: 'half' } as RequestInit);
  assert.equal(r.status, 413);
  assert.ok(lidos < 100);
});

test('sem os segredos, o servidor não atende ninguém e diz qual falta', async () => {
  const entrar = (mudancas: Record<string, unknown>) =>
    chamar(`/steam/entrar?desafio=${desafio}`, {}, mudancas);
  const casos: [Record<string, unknown>, RegExp][] = [
    [{ SEGREDO_DA_SESSAO: '' }, /SEGREDO_DA_SESSAO não chegou/],
    [{ SEGREDO_DA_SESSAO: undefined }, /SEGREDO_DA_SESSAO não chegou/],
    [{ SEGREDO_DA_SESSAO: 'curto' }, /menos de 32/],
    [{ CHAVE_STEAM: undefined }, /CHAVE_STEAM não chegou/],
  ];
  for (const [mudancas, esperada] of casos) {
    const r = await entrar(mudancas);
    assert.equal(r.status, 500);
    const { mensagem } = (await r.json()) as { mensagem: string };
    assert.match(mensagem, esperada);
    assert.ok(!mensagem.includes('curto'), 'o valor do segredo não pode aparecer');
  }
});

test('falha no contador de pedidos não derruba o servidor', async () => {
  mock.method(console, 'error', () => {});
  const caminho = `/steam/entrar?desafio=${desafio}`;
  assert.equal((await chamar(caminho, {}, { LIMITE: undefined })).status, 302);
});
