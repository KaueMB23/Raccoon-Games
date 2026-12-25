import { lerBiblioteca, lerDesejos, lerJogo } from './biblioteca.ts';
import { ErroDoApp, semLogin } from './erros.ts';
import { abrirSessao, contaDaSessao, enderecoDeEntrada, voltarParaOApp } from './login.ts';
import { Steam } from './steam.ts';

/** Em letras. O maior pedido do app hoje, o do login, não passa de 500. */
const LIMITE_DO_CORPO = 10_000;

export interface Ambiente {
  CHAVE_STEAM: string;
  SEGREDO_DA_SESSAO: string;
  LIMITE: RateLimit;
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
      return json(await abrirSessao(await lerCorpo(pedido), ambiente.SEGREDO_DA_SESSAO));
  }

  const appid = /^GET \/jogos\/(\d{1,10})$/.exec(rota)?.[1];
  if (rota !== 'GET /biblioteca' && rota !== 'GET /desejos' && !appid) {
    throw new ErroDoApp(404, 'nao_encontrado', 'Esse endereço não existe.');
  }
  if (!conta) throw semLogin();
  const steam = new Steam(ambiente.CHAVE_STEAM);
  if (appid) return json(await lerJogo(steam, conta, Number(appid)));
  if (rota === 'GET /desejos') return json(await lerDesejos(steam, conta));
  return json(await lerBiblioteca(steam, conta));
}

/**
 * O objeto JSON que o app mandou, ou nulo se não for um. Para de ler no limite,
 * para um pedido gigante não ocupar a memória do servidor.
 */
async function lerCorpo(pedido: Request): Promise<Record<string, unknown> | null> {
  const leitor = pedido.body?.pipeThrough(new TextDecoderStream()).getReader();
  let texto = '';
  for (let parte = await leitor?.read(); parte && !parte.done; parte = await leitor?.read()) {
    texto += parte.value;
    if (texto.length > LIMITE_DO_CORPO) {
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
