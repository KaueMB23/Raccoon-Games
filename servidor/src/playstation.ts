/**
 * Teste, para saber se dá para ler troféus do PlayStation daqui. O app ainda não
 * usa nada disto.
 *
 * A Sony não oferece leitura oficial. A psn-api usa os mesmos endereços do
 * aplicativo dela, com uma conta que é só do Raccoon Games. O código da conta de
 * um usuário nunca deve passar por aqui, porque vale como a senha dele.
 */
import {
  exchangeAccessCodeForAuthTokens,
  exchangeNpssoForAccessCode,
  getProfileFromUserName,
  getTitleTrophies,
  getUserTitles,
  getUserTrophiesEarnedForTitle,
  type AuthorizationPayload,
  type TrophyTitle,
} from 'psn-api';
import { resumo } from './assinatura.ts';
import { ErroDoApp, naoEncontrado, pedidoInvalido } from './erros.ts';
import { raridadeDe, somar } from './raridade.ts';

/** SHA-256 da chave que libera o teste. A chave não fica no repositório. */
const RESUMO_DA_CHAVE = 'r7G2u3CcNqms5IGcQ3Kf0bX0FnrxcFZ85fCh4BSgvu0';

/**
 * Cada jogo gasta 2 consultas, e o plano grátis da Cloudflare deixa fazer 50 por
 * pedido. O resto do teste gasta 4.
 */
const JOGOS_DO_TESTE = 10;

const EM_PORTUGUES = { headerOverrides: { 'Accept-Language': 'pt-BR' } };

/** Lê os troféus de alguns jogos de `nome`, dizendo em que etapa parou se não der. */
export async function testarPlayStation(
  pedido: Request,
  nome: string | null,
  codigoDaConta: string | undefined,
  resumoDaChave = RESUMO_DA_CHAVE,
) {
  const chave = pedido.headers.get('Authorization')?.replace(/^Bearer /, '') ?? '';
  // Para os outros, este endereço não existe.
  if ((await resumo(chave)) !== resumoDaChave) throw naoEncontrado();
  if (!nome || !/^[A-Za-z][\w-]{2,15}$/.test(nome)) throw pedidoInvalido('Diga o nome na PSN.');
  if (!codigoDaConta) {
    throw new ErroDoApp(500, 'servidor_mal_configurado', 'CODIGO_DA_PSN não chegou ao servidor.');
  }

  const comeco = Date.now();
  const entrada = await etapa('entrar com a conta do app', async () => {
    const tokens = await exchangeAccessCodeForAuthTokens(
      await exchangeNpssoForAccessCode(codigoDaConta.trim()),
    );
    if (!tokens.accessToken) throw new Error('A Sony não devolveu o acesso.');
    return tokens;
  });
  const { profile } = await etapa('achar a pessoa', () => getProfileFromUserName(entrada, nome));
  const { trophyTitles, totalItemCount } = await etapa('ler os jogos', async () => {
    const jogos = await getUserTitles(entrada, profile.accountId, { limit: 100, ...EM_PORTUGUES });
    // A psn-api devolve o erro da Sony como se fosse a lista.
    if (!jogos.trophyTitles) throw new Error(JSON.stringify(jogos));
    return jogos;
  });
  const jogos = await etapa('ler os troféus', () =>
    Promise.all(
      trophyTitles
        .slice(0, JOGOS_DO_TESTE)
        .map((jogo) => lerJogo(entrada, profile.accountId, jogo)),
    ),
  );
  return {
    acessoVenceEmDias: Math.floor(entrada.refreshTokenExpiresIn / 86_400),
    // É onde a pessoa vai pôr um código para provar que a conta é dela.
    veSobreMim: typeof profile.aboutMe === 'string',
    totalDeJogos: totalItemCount,
    jogos,
    milissegundos: Date.now() - comeco,
  };
}

async function lerJogo(entrada: AuthorizationPayload, conta: string, jogo: TrophyTitle) {
  const { npCommunicationId: id, npServiceName } = jogo;
  const opcoes = { npServiceName, ...EM_PORTUGUES };
  const [lista, daPessoa] = await Promise.all([
    getTitleTrophies(entrada, id, 'all', opcoes),
    getUserTrophiesEarnedForTitle(entrada, conta, id, 'all', opcoes),
  ]);
  if (!lista.trophies) throw new Error(JSON.stringify(lista));
  const ganhos = daPessoa.trophies.filter((trofeu) => trofeu.earned);
  const comRaridade = ganhos.filter((trofeu) => trofeu.trophyEarnedRate !== undefined);
  return {
    nome: jogo.trophyTitleName,
    plataforma: jogo.trophyTitlePlatform,
    trofeus: lista.trophies.length,
    ganhos: ganhos.length,
    comRaridade: comRaridade.length,
    pontos: somar(
      comRaridade.map((trofeu) => ({ raridade: raridadeDe(Number(trofeu.trophyEarnedRate)) })),
    ),
    // Para ver se vem em português.
    exemplo: lista.trophies.find((trofeu) => trofeu.trophyName)?.trophyName ?? null,
  };
}

async function etapa<T>(nome: string, fazer: () => Promise<T>): Promise<T> {
  try {
    return await fazer();
  } catch (erro) {
    const motivo = erro instanceof Error ? erro.message.trim().slice(0, 300) : 'sem motivo';
    throw new ErroDoApp(502, 'playstation_parou', `Parou em "${nome}": ${motivo}`);
  }
}
