import { resumo } from './assinatura.ts';
import {
  jogosDasContasDe,
  lerBiblioteca,
  lerDesejos,
  lerJogo,
  lerJogosDe,
  resumoDe,
  somarContas,
} from './biblioteca.ts';
import type { ContaDaSony } from './conta_da_sony.ts';
import type { ContaPlayStation } from './conta_playstation.ts';
import { cadastroDoXbox, type ContaXbox } from './conta_xbox.ts';
import { abrir } from './contas.ts';
import {
  ErroDoApp,
  jogosEscondidos,
  naoEncontrado,
  pedidoInvalido,
  pedidosDemais,
  pessoaNaoEncontrada,
  reviewNaoEncontrada,
  semLogin,
  semPerfil,
  xboxDesligado,
} from './erros.ts';
import { jogosAMao } from './guardado.ts';
import {
  abrirSessao,
  conferirDesafio,
  enderecoDeEntrada,
  sessaoDe,
  voltarParaOApp,
  type Sessao,
} from './login.ts';
import { paginaDoXbox, voltarDoXbox } from './microsoft.ts';
import { motivoValido, paraBusca, type Pessoas } from './pessoas.ts';
import { idOnlineValido } from './playstation.ts';
import { publicar } from './reviews.ts';
import { Steam } from './steam.ts';

export { ContaDaSony } from './conta_da_sony.ts';
export { ContaPlayStation } from './conta_playstation.ts';
export { ContaXbox } from './conta_xbox.ts';
export { Pessoas } from './pessoas.ts';

/** Em letras. O pedido do login do Xbox, o maior depois da cópia, tem uns 2 mil. */
const LIMITE_DO_CORPO = 10_000;

/** A cópia do que a pessoa fez no app. Dá para guardar milhares de reviews. */
const LIMITE_DA_COPIA = 1_000_000;

const LETRAS_DA_BUSCA = 2;

/** SHA-256 da chave de quem cuida do servidor. A chave não fica no repositório. */
const RESUMO_DA_CHAVE = 'r7G2u3CcNqms5IGcQ3Kf0bX0FnrxcFZ85fCh4BSgvu0';

export interface Ambiente {
  CHAVE_STEAM: string;
  SEGREDO_DA_SESSAO: string;
  /** Número da conta Steam de quem criou o app. Sem ele, ninguém destaca review. */
  CONTA_DO_CRIADOR?: string;
  /** O cadastro do app na Microsoft. Sem os dois, ninguém liga o Xbox. */
  APP_DO_XBOX?: string;
  SEGREDO_DO_XBOX?: string;
  /** Código npsso da conta da PSN que é só do app. Sem ele, ninguém liga o PlayStation. */
  CODIGO_DA_PSN?: string;
  LIMITE: RateLimit;
  PESSOAS: DurableObjectNamespace<Pessoas>;
  XBOX: DurableObjectNamespace<ContaXbox>;
  PLAYSTATION: DurableObjectNamespace<ContaPlayStation>;
  SONY: DurableObjectNamespace<ContaDaSony>;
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
  const sessao = await sessaoDe(pedido, ambiente.SEGREDO_DA_SESSAO);
  await limitar(ambiente, sessao?.conta ?? pedido.headers.get('CF-Connecting-IP') ?? 'sem endereço');

  switch (rota) {
    case 'GET /steam/entrar':
      return ir(enderecoDeEntrada(url.origin, conferirDesafio(url.searchParams.get('desafio'))));
    case 'GET /steam/volta':
      return ir(await voltarParaOApp(url, ambiente.SEGREDO_DA_SESSAO));
    case 'POST /steam/sessao':
      return json(await abrirSessao(await lerCorpo(pedido), ambiente.SEGREDO_DA_SESSAO));
    case 'GET /xbox/entrar': {
      const desafio = conferirDesafio(url.searchParams.get('desafio'));
      const cadastro = cadastroDoXbox(ambiente);
      // Quem abriu foi o navegador do celular, então o erro precisa voltar ao app.
      return ir(
        cadastro
          ? paginaDoXbox(url.origin, desafio, cadastro)
          : 'com.raccoongames.app://xbox?erro=xbox_desligado',
      );
    }
    case 'GET /xbox/volta':
      return ir(voltarDoXbox(url));
    case 'GET /playstation/situacao': {
      const chave = pedido.headers.get('Authorization')?.replace(/^Bearer /, '') ?? '';
      // Para os outros, este endereço não existe.
      if ((await resumo(chave)) !== RESUMO_DA_CHAVE) throw naoEncontrado();
      return json(await ambiente.SONY.getByName('todas').situacao());
    }
  }

  const [, area = '', id = '', dentro = ''] =
    /^(\/[a-z]+)(?:\/([\w-]{1,40})(\/[a-z]+)?)?$/.exec(url.pathname) ?? [];
  const responderA = ROTAS[`${pedido.method} ${area}${id && '/{id}'}${dentro}`];
  if (!responderA) throw naoEncontrado();
  const pessoas = ambiente.PESSOAS.getByName('todas');
  if (!sessao || (await pessoas.encerrada(sessao))) throw semLogin();
  return json(
    await responderA({
      sessao,
      conta: sessao.conta,
      criador: sessao.conta === ambiente.CONTA_DO_CRIADOR?.trim(),
      id,
      origem: url.origin,
      busca: url.searchParams,
      corpo: (limite) => lerCorpo(pedido, limite),
      steam: new Steam(ambiente.CHAVE_STEAM),
      pessoas,
      xboxDe: (conta) => ambiente.XBOX.getByName(conta),
      playstationDe: (conta) => ambiente.PLAYSTATION.getByName(conta),
    }),
  );
}

interface PedidoDaConta {
  sessao: Sessao;
  conta: string;
  /** É a conta de quem criou o app. */
  criador: boolean;
  /** O jogo, a pessoa ou a review do endereço. Vazio nos que não têm. */
  id: string;
  /** O endereço deste servidor. */
  origem: string;
  busca: URLSearchParams;
  corpo: (limite?: number) => Promise<Record<string, unknown> | null>;
  steam: Steam;
  pessoas: DurableObjectStub<Pessoas>;
  xboxDe: (conta: string) => DurableObjectStub<ContaXbox>;
  playstationDe: (conta: string) => DurableObjectStub<ContaPlayStation>;
}

/** Os endereços que só atendem quem entrou, cada um com os dados da conta dele. */
const ROTAS: Record<string, (pedido: PedidoDaConta) => Promise<unknown>> = {
  'GET /biblioteca': async ({ sessao, conta, criador, busca, steam, pessoas, ...pedido }) => {
    const [biblioteca, xbox, playstation] = await Promise.all([
      lerBiblioteca(steam, conta),
      pedido.xboxDe(conta).atualizada(),
      pedido.playstationDe(conta).atualizada(),
    ]);
    const contas = somarContas(biblioteca, xbox, playstation);
    // Versões até a 0.4.1 não avisam que o perfil aparece para os outros, então
    // só é salvo o de quem pede.
    if (busca.has('perfil')) {
      // Sem isto a pessoa fica sem amigos, mas continua vendo os jogos.
      await pessoas
        .salvar(sessao, resumoDe(biblioteca, contas))
        .catch((erro: unknown) => console.error('salvar perfil', erro));
    }
    // Versões até a 0.5.1 só conhecem a Steam, e a 0.6.0, também o Xbox. Por isso
    // cada conta vai separada.
    return { ...biblioteca, perfil: { ...biblioteca.perfil, criador }, ...contas };
  },
  'GET /desejos': ({ conta, steam }) => lerDesejos(steam, conta),
  'GET /jogos/{id}': ({ conta, id, steam }) => {
    if (!/^\d{1,10}$/.test(id)) throw naoEncontrado();
    return lerJogo(steam, conta, Number(id));
  },

  'PUT /xbox': async ({ sessao, conta, origem, corpo, pessoas, xboxDe }) => {
    const { codigo, segredo } = (await corpo()) ?? {};
    if (typeof codigo !== 'string' || typeof segredo !== 'string') {
      throw pedidoInvalido('Falta o código do login do Xbox.');
    }
    const ligada = abrir(await xboxDe(conta).ligar({ codigo, segredo, origem }));
    // O login demora, e a pessoa pode ter apagado a conta nesse meio-tempo.
    if (await pessoas.encerrada(sessao)) {
      await xboxDe(conta).desligar();
      throw semLogin();
    }
    return ligada;
  },
  'DELETE /xbox': async ({ conta, xboxDe }) => {
    await xboxDe(conta).desligar();
    return {};
  },
  'GET /xbox/{id}': async ({ conta, id, xboxDe }) => {
    if (!/^\d{1,20}$/.test(id)) throw naoEncontrado();
    return abrir(await xboxDe(conta).detalhes(id));
  },

  'PUT /playstation': async ({ sessao, conta, corpo, pessoas, playstationDe }) => {
    const nome = (await corpo())?.nome;
    if (!idOnlineValido(nome)) {
      throw pedidoInvalido('O ID online tem de 3 a 16 letras, números, hífens ou sublinhados.');
    }
    const ligacao = abrir(await playstationDe(conta).ligar(nome, conta));
    if (await pessoas.encerrada(sessao)) {
      await playstationDe(conta).desligar();
      throw semLogin();
    }
    return ligacao;
  },
  'DELETE /playstation': async ({ conta, playstationDe }) => {
    await playstationDe(conta).desligar();
    return {};
  },
  'GET /playstation/{id}': async ({ conta, id, playstationDe }) =>
    abrir(await playstationDe(conta).detalhes(id)),

  'GET /amigos': async ({ conta, pessoas }) => (await pessoas.amigos(conta)) ?? falhar(semPerfil),
  'PUT /amigos/{id}': async ({ conta, id, pessoas }) => {
    const pessoa = (await pessoas.adicionar(conta, id)) ?? falhar(pessoaNaoEncontrada);
    return pessoa === 'pedidos demais' ? falhar(pedidosDemais) : pessoa;
  },
  'DELETE /amigos/{id}': async ({ conta, id, pessoas }) =>
    (await pessoas.desfazer(conta, id)) ?? falhar(pessoaNaoEncontrada),
  'PUT /bloqueados/{id}': async ({ conta, id, pessoas }) =>
    (await pessoas.bloquear(conta, id)) ? {} : falhar(pessoaNaoEncontrada),
  'DELETE /bloqueados/{id}': async ({ conta, id, pessoas }) => {
    await pessoas.desbloquear(conta, id);
    return {};
  },
  'GET /pessoas': async ({ conta, busca, pessoas }) => {
    const nome = busca.get('nome') ?? '';
    if (paraBusca(nome).length < LETRAS_DA_BUSCA) {
      throw pedidoInvalido(`Escreva pelo menos ${LETRAS_DA_BUSCA} letras do nome.`);
    }
    return (await pessoas.buscar(conta, nome)) ?? falhar(semPerfil);
  },
  'GET /pessoas/{id}': async ({ conta, id, pessoas }) =>
    (await pessoas.pessoa(conta, id)) ?? falhar(pessoaNaoEncontrada),
  'GET /pessoas/{id}/jogos': async ({ conta, id, steam, pessoas, xboxDe, playstationDe }) => {
    const origem = (await pessoas.origemDosJogos(conta, id)) ?? falhar(jogosEscondidos);
    const [jogos, xbox, playstation] = await Promise.all([
      lerJogosDe(steam, origem.steam).catch((erro: unknown) => {
        // A mensagem de sempre ensina a pessoa a abrir o próprio perfil.
        throw erro instanceof ErroDoApp && erro.codigo === 'perfil_privado' ? jogosEscondidos() : erro;
      }),
      xboxDe(origem.steam).guardada(),
      playstationDe(origem.steam).guardada(),
    ]);
    return {
      jogos,
      ...jogosDasContasDe(jogos, xbox, playstation),
      aMao: jogosAMao(origem.guardado),
    };
  },
  'PUT /perfil': async ({ conta, corpo, pessoas }) => {
    const publico = (await corpo())?.publico;
    if (typeof publico !== 'boolean') throw pedidoInvalido('Diga se o perfil é público.');
    return (await pessoas.publicar(conta, publico)) ? { publico } : falhar(semPerfil);
  },

  'DELETE /perfil': async ({ sessao, conta, pessoas, xboxDe, playstationDe }) => {
    await Promise.all([xboxDe(conta).desligar(), playstationDe(conta).desligar()]);
    await pessoas.apagar(sessao);
    return {};
  },
  'DELETE /sessao': async ({ sessao, pessoas }) => {
    await pessoas.encerrar(sessao);
    return {};
  },

  'GET /reviews': async ({ conta, busca, pessoas }) => {
    const pular = Number(busca.get('pular') ?? 0);
    if (!Number.isSafeInteger(pular) || pular < 0) throw pedidoInvalido('Página inválida.');
    return (await pessoas.reviews(conta, { jogo: busca.get('jogo'), pular })) ?? falhar(semPerfil);
  },
  'PUT /reviews/{id}/util': async ({ conta, id, pessoas }) =>
    (await pessoas.acharUtil(conta, id, true)) ? {} : falhar(reviewNaoEncontrada),
  'DELETE /reviews/{id}/util': async ({ conta, id, pessoas }) =>
    (await pessoas.acharUtil(conta, id, false)) ? {} : falhar(reviewNaoEncontrada),

  'PUT /reviews/{id}/denuncia': async ({ conta, id, corpo, pessoas }) => {
    const motivo = (await corpo())?.motivo;
    if (!motivoValido(motivo)) throw pedidoInvalido('Diga o motivo da denúncia.');
    return (await pessoas.denunciar(conta, id, motivo)) ? {} : falhar(reviewNaoEncontrada);
  },
  // Para os outros, estes dois endereços não existem.
  'GET /denuncias': ({ conta, criador, pessoas }) =>
    criador ? pessoas.denuncias(conta) : falhar(naoEncontrado),
  'PUT /denuncias/{id}': async ({ criador, id, corpo, pessoas }) => {
    if (!criador) throw naoEncontrado();
    const tirar = (await corpo())?.tirar;
    if (typeof tirar !== 'boolean') throw pedidoInvalido('Diga se a review sai do ar.');
    return (await pessoas.julgar(id, tirar)) ? {} : falhar(reviewNaoEncontrada);
  },

  'GET /guardado': async ({ conta, pessoas }) => {
    const { dados, ...situacao } = await pessoas.guardado(conta);
    return { dados: JSON.parse(dados ?? 'null'), ...situacao };
  },
  'PUT /guardado': async ({ conta, criador, busca, corpo, steam, pessoas, ...pedido }) => {
    const dados = await corpo(LIMITE_DA_COPIA);
    if (!dados) throw pedidoInvalido('Não deu para ler o que o app mandou.');
    // Versões até a 0.4.4 dizem que ninguém mais vê as reviews, então só são
    // publicadas as de quem pede.
    const paraPublicar = busca.has('reviews');
    const mudaram =
      (await pessoas.guardar(conta, JSON.stringify(dados), paraPublicar)) ?? falhar(semPerfil);
    if (!paraPublicar) return {};
    const contas = { xbox: pedido.xboxDe(conta), playstation: pedido.playstationDe(conta) };
    await publicar(mudaram, { conta, criador, steam, pessoas, ...contas });
    return pessoas.situacao(conta);
  },
};

const falhar = (erro: () => ErroDoApp): never => {
  throw erro();
};

/**
 * O objeto JSON que o app mandou, ou nulo se não for um. Para de ler no `limite`,
 * para um pedido gigante não ocupar a memória do servidor.
 */
async function lerCorpo(
  pedido: Request,
  limite = LIMITE_DO_CORPO,
): Promise<Record<string, unknown> | null> {
  const leitor = pedido.body?.pipeThrough(new TextDecoderStream()).getReader();
  let texto = '';
  for (let parte = await leitor?.read(); parte && !parte.done; parte = await leitor?.read()) {
    texto += parte.value;
    if (texto.length > limite) {
      await leitor?.cancel();
      throw new ErroDoApp(413, 'pedido_grande', 'O pedido passou do tamanho permitido.');
    }
  }
  try {
    const dados: unknown = JSON.parse(texto);
    return typeof dados === 'object' ? (dados as Record<string, unknown> | null) : null;
  } catch {
    return null;
  }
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
