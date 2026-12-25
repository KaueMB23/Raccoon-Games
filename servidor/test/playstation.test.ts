import assert from 'node:assert/strict';
import { afterEach, mock, test } from 'node:test';
import { resumo } from '../src/assinatura.ts';
import { testarPlayStation } from '../src/playstation.ts';
import { chamar, fingirSteam } from './apoio.ts';

afterEach(() => mock.restoreAll());

const CHAVE = 'chave-do-teste';
const RESUMO = await resumo(CHAVE);

const entrada = () => ({
  '/oauth/authorize': new Response(null, {
    status: 302,
    headers: { Location: 'com.scee.psxandroid.scecompcall://redirect/?code=v3.abc&cid=1' },
  }),
  '/oauth/token': { access_token: 'acesso', refresh_token_expires_in: 5_184_000 },
});
const perfil = { profile: { accountId: '123', aboutMe: '' } };
const jogo = {
  npServiceName: 'trophy2',
  npCommunicationId: 'NPWR1_00',
  trophyTitleName: 'Astro Bot',
  trophyTitlePlatform: 'PS5',
};

const testar = (nome = 'Fulano_1', codigo: string | undefined = 'codigo-da-conta') =>
  testarPlayStation(
    new Request('https://servidor.teste/', { headers: { Authorization: `Bearer ${CHAVE}` } }),
    nome,
    codigo,
    RESUMO,
  );

test('lê os troféus com os pontos do app', async () => {
  const pedidos = fingirSteam({
    ...entrada(),
    '/userProfile/': perfil,
    '/users/123/trophyTitles': { trophyTitles: [jogo], totalItemCount: 42 },
    '/users/123/npCommunicationIds/NPWR1_00/': {
      trophies: [
        { trophyId: 0, earned: true, trophyEarnedRate: '3.1' },
        { trophyId: 1, earned: true, trophyEarnedRate: '60.0' },
        { trophyId: 2, earned: false, trophyEarnedRate: '1.0' },
      ],
    },
    '/npCommunicationIds/NPWR1_00/': {
      trophies: [{ trophyName: 'Primeiro passo' }, { trophyName: 'Outro' }, {}],
    },
  });
  const { milissegundos, ...resposta } = await testar();
  assert.equal(typeof milissegundos, 'number');
  assert.deepEqual(resposta, {
    acessoVenceEmDias: 60,
    veSobreMim: true,
    totalDeJogos: 42,
    jogos: [
      {
        nome: 'Astro Bot',
        plataforma: 'PS5',
        trofeus: 3,
        ganhos: 2,
        comRaridade: 2,
        pontos: 160,
        exemplo: 'Primeiro passo',
      },
    ],
  });
  const troca = pedidos.find(({ url }) => url.pathname.endsWith('/token'));
  assert.match(String(troca?.opcoes?.body), /code=v3\.abc/);
});

test('diz em que etapa parou, sem mostrar o código da conta', async () => {
  fingirSteam({ '/oauth/authorize': new Response(null, { status: 403 }) });
  await assert.rejects(testar(), (erro: Error) => {
    assert.match(erro.message, /Parou em "entrar com a conta do app"/);
    assert.doesNotMatch(erro.message, /codigo-da-conta/);
    return true;
  });

  mock.restoreAll();
  fingirSteam({
    ...entrada(),
    '/userProfile/': perfil,
    '/trophyTitles': { error: { message: 'Not permitted by access control' } },
  });
  await assert.rejects(testar(), /Parou em "ler os jogos": .*Not permitted/);
});

test('sem a chave certa, o endereço não existe', async () => {
  const pedidos = fingirSteam({});
  assert.equal((await chamar('/playstation/teste?nome=Fulano_1')).status, 404);
  const errada = { headers: { Authorization: 'Bearer errada' } };
  assert.equal((await chamar('/playstation/teste?nome=Fulano_1', errada)).status, 404);
  assert.equal(pedidos.length, 0);
});

test('nome inválido e código que falta não chegam à Sony', async () => {
  const pedidos = fingirSteam({});
  await assert.rejects(testar('../me'), { codigo: 'pedido_invalido' });
  await assert.rejects(testar('Fulano_1', ''), /CODIGO_DA_PSN não chegou/);
  assert.equal(pedidos.length, 0);
});
