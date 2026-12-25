import { lerBiblioteca, lerDesejos, lerJogo } from './biblioteca.ts';
import { ErroDoApp, semLogin } from './erros.ts';
import { abrirSessao, contaDaSessao, enderecoDeEntrada, voltarParaOApp } from './login.ts';
import { Steam } from './steam.ts';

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
  // Com um segredo vazio ou curto, qualquer um conseguiria forjar uma sessão.
  if (!ambiente.CHAVE_STEAM || !(ambiente.SEGREDO_DA_SESSAO?.length >= 32)) {
    throw new Error('Configure CHAVE_STEAM e SEGREDO_DA_SESSAO (32 letras ou mais).');
  }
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

async function limitar(ambiente: Ambiente, quem: string) {
  const { success } = await ambiente.LIMITE.limit({ key: quem });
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
