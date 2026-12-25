import { lerBiblioteca, lerDesejos, lerJogo, lerJogosDe, resumoDe } from './biblioteca.ts';
import {
  ErroDoApp,
  jogosEscondidos,
  naoEncontrado,
  pedidoInvalido,
  pessoaNaoEncontrada,
  semLogin,
  semPerfil,
} from './erros.ts';
import { jogosAMao } from './guardado.ts';
import { abrirSessao, contaDaSessao, enderecoDeEntrada, voltarParaOApp } from './login.ts';
import { paraBusca, type Pessoas } from './pessoas.ts';
import { Steam } from './steam.ts';

export { Pessoas } from './pessoas.ts';

/** O maior corpo que um pedido pode ter. Dá para guardar milhares de reviews. */
const LETRAS_DO_CORPO = 1_000_000;

const LETRAS_DA_BUSCA = 2;

export interface Ambiente {
  CHAVE_STEAM: string;
  SEGREDO_DA_SESSAO: string;
  LIMITE: RateLimit;
  PESSOAS: DurableObjectNamespace<Pessoas>;
}

export default {
  async fetch(pedido, ambiente): Promise<Response> {
    try {
      return await responder(pedido, ambiente);
    } catch (erro) {
      if (erro instanceof ErroDoApp) {
        return json({ erro: erro.codigo, mensagem: erro.message }, erro.status);
      }
      console.error(erro);
      return json({ erro: 'erro_interno', mensagem: 'Algo deu errado no servidor.' }, 500);
    }
  },
} satisfies ExportedHandler<Ambiente>;

async function responder(pedido: Request, ambiente: Ambiente): Promise<Response> {
  conferirSegredos(ambiente);
  const url = new URL(pedido.url);
  const rota = `${pedido.method} ${url.pathname}`;
  const conta = await contaDaSessao(pedido, ambiente.SEGREDO_DA_SESSAO);
  await limitar(ambiente, conta ?? pedido.headers.get('CF-Connecting-IP') ?? 'sem endereço');

  switch (rota) {
    case 'GET /steam/entrar':
      return ir(enderecoDeEntrada(url.origin, url.searchParams.get('desafio')));
    case 'GET /steam/volta':
      return ir(await voltarParaOApp(url, ambiente.SEGREDO_DA_SESSAO));
    case 'POST /steam/sessao':
      return json(
        await abrirSessao(await pedido.json<object>().catch(() => null), ambiente.SEGREDO_DA_SESSAO),
      );
  }

  const [, area = '', id = '', dentro = ''] =
    /^(\/[a-z]+)(?:\/([\w-]{1,40})(\/[a-z]+)?)?$/.exec(url.pathname) ?? [];
  const responderA = ROTAS[`${pedido.method} ${area}${id && '/{id}'}${dentro}`];
  if (!responderA) throw naoEncontrado();
  if (!conta) throw semLogin();
  return json(
    await responderA({
      conta,
      id,
      busca: url.searchParams,
      corpo: () => lerCorpo(pedido),
      steam: new Steam(ambiente.CHAVE_STEAM),
      pessoas: ambiente.PESSOAS.getByName('todas'),
    }),
  );
}

interface PedidoDaConta {
  conta: string;
  /** O jogo ou a pessoa do endereço. Vazio nos que não têm. */
  id: string;
  busca: URLSearchParams;
  corpo: () => Promise<Record<string, unknown>>;
  steam: Steam;
  pessoas: DurableObjectStub<Pessoas>;
}

/** Os endereços que só atendem quem entrou, cada um com os dados da conta dele. */
const ROTAS: Record<string, (pedido: PedidoDaConta) => Promise<unknown>> = {
  'GET /biblioteca': async ({ conta, busca, steam, pessoas }) => {
    const biblioteca = await lerBiblioteca(steam, conta);
    // Versões até a 0.4.1 não avisam que o perfil aparece para os outros, então
    // só é salvo o de quem pede.
    if (busca.has('perfil')) {
      // Sem isto a pessoa fica sem amigos, mas continua vendo os jogos.
      await pessoas
        .salvar(conta, resumoDe(biblioteca))
        .catch((erro: unknown) => console.error('salvar perfil', erro));
    }
    return biblioteca;
  },
  'GET /desejos': ({ conta, steam }) => lerDesejos(steam, conta),
  'GET /jogos/{id}': ({ conta, id, steam }) => {
    if (!/^\d{1,10}$/.test(id)) throw naoEncontrado();
    return lerJogo(steam, conta, Number(id));
  },

  'GET /amigos': async ({ conta, pessoas }) => (await pessoas.amigos(conta)) ?? falhar(semPerfil),
  'PUT /amigos/{id}': async ({ conta, id, pessoas }) =>
    (await pessoas.adicionar(conta, id)) ?? falhar(pessoaNaoEncontrada),
  'DELETE /amigos/{id}': async ({ conta, id, pessoas }) =>
    (await pessoas.desfazer(conta, id)) ?? falhar(pessoaNaoEncontrada),
  'GET /pessoas': async ({ conta, busca, pessoas }) => {
    const nome = busca.get('nome') ?? '';
    if (paraBusca(nome).length < LETRAS_DA_BUSCA) {
      throw pedidoInvalido(`Escreva pelo menos ${LETRAS_DA_BUSCA} letras do nome.`);
    }
    return pessoas.buscar(conta, nome);
  },
  'GET /pessoas/{id}': async ({ conta, id, pessoas }) =>
    (await pessoas.pessoa(conta, id)) ?? falhar(pessoaNaoEncontrada),
  'GET /pessoas/{id}/jogos': async ({ conta, id, steam, pessoas }) => {
    const origem = (await pessoas.origemDosJogos(conta, id)) ?? falhar(jogosEscondidos);
    return {
      jogos: await lerJogosDe(steam, origem.steam).catch((erro: unknown) => {
        // A mensagem de sempre ensina a pessoa a abrir o próprio perfil.
        throw erro instanceof ErroDoApp && erro.codigo === 'perfil_privado' ? jogosEscondidos() : erro;
      }),
      aMao: jogosAMao(origem.guardado),
    };
  },
  'PUT /perfil': async ({ conta, corpo, pessoas }) => {
    const { publico } = await corpo();
    if (typeof publico !== 'boolean') throw pedidoInvalido('Diga se o perfil é público.');
    return (await pessoas.publicar(conta, publico)) ? { publico } : falhar(semPerfil);
  },

  'GET /guardado': async ({ conta, pessoas }) => ({
    dados: JSON.parse((await pessoas.guardado(conta)) ?? 'null'),
  }),
  'PUT /guardado': async ({ conta, corpo, pessoas }) =>
    (await pessoas.guardar(conta, JSON.stringify(await corpo()))) ? {} : falhar(semPerfil),
};

const falhar = (erro: () => ErroDoApp): never => {
  throw erro();
};

async function lerCorpo(pedido: Request): Promise<Record<string, unknown>> {
  const recusar = () => pedidoInvalido('Não deu para ler o que o app mandou.');
  // O Content-Length evita ler à toa, mas quem pede pode mentir ou não mandar.
  if (Number(pedido.headers.get('Content-Length')) > LETRAS_DO_CORPO * 4) throw recusar();
  const texto = await pedido.text();
  if (texto.length > LETRAS_DO_CORPO) throw recusar();
  let corpo: unknown;
  try {
    corpo = JSON.parse(texto);
  } catch {
    throw recusar();
  }
  if (typeof corpo !== 'object' || !corpo || Array.isArray(corpo)) throw recusar();
  return corpo as Record<string, unknown>;
}

/** Diz qual segredo falta, sem mostrar valor nenhum, para dar para corrigir. */
function conferirSegredos({ CHAVE_STEAM, SEGREDO_DA_SESSAO }: Partial<Ambiente>) {
  const problemas = [];
  if (!CHAVE_STEAM) problemas.push('CHAVE_STEAM não chegou ao servidor');
  if (!SEGREDO_DA_SESSAO) problemas.push('SEGREDO_DA_SESSAO não chegou ao servidor');
  // Com um segredo curto, alguém poderia adivinhá-lo e forjar uma sessão.
  else if (SEGREDO_DA_SESSAO.length < 32) problemas.push('SEGREDO_DA_SESSAO tem menos de 32 letras');
  if (problemas.length > 0) {
    throw new ErroDoApp(500, 'servidor_mal_configurado', `${problemas.join('; ')}.`);
  }
}

async function limitar(ambiente: Ambiente, quem: string) {
  // Se o contador da Cloudflare falhar, é melhor atender sem limite do que parar.
  const { success } = await Promise.resolve()
    .then(() => ambiente.LIMITE.limit({ key: quem }))
    .catch((erro: unknown) => {
      console.error('limite de pedidos', erro);
      return { success: true };
    });
  if (!success) {
    throw new ErroDoApp(429, 'muitos_pedidos', 'Muitos pedidos seguidos. Espere um minuto.');
  }
}

/** Os dados são da pessoa: nada de cópia em caches no caminho. */
const json = (dados: unknown, status = 200) =>
  Response.json(dados, { status, headers: { 'Cache-Control': 'no-store' } });

/** Sem Referrer, para o código de login não vazar para a próxima página. */
const ir = (endereco: string) =>
  new Response(null, {
    status: 302,
    headers: { Location: endereco, 'Cache-Control': 'no-store', 'Referrer-Policy': 'no-referrer' },
  });
