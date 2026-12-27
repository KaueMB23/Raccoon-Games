import { DurableObject } from 'cloudflare:workers';
import {
  exchangeAccessCodeForAuthTokens,
  exchangeNpssoForAccessCode,
  exchangeRefreshTokenForAuthTokens,
  type AuthTokensResponse,
} from 'psn-api';
import { destrancar, trancar } from './assinatura.ts';
import type { Ambiente } from './index.ts';
import { comPrazo, semContas } from './playstation.ts';

/**
 * Quantas consultas a Sony aceita da mesma conta em 15 minutos. Ela não diz: quem
 * mantém a psn-api fala em umas 300.
 */
const LIMITE = 280;
const JANELA = 15 * 60_000;

/** As leituras que correm sozinhas deixam estas para quem está com o app aberto. */
const PARA_QUEM_ESPERA = 60;

const ESPERA = 10_000;
const DESCANSO = 10 * 60_000;
const UM_DIA = 24 * 60 * 60_000;

interface Entrada {
  acesso: string;
  /** Em milissegundos, como os outros momentos daqui. */
  acessoVence: number;
  renovacao: string;
  renovacaoVence: number;
  entrou: number;
  /** Se entrou com o CODIGO_DA_PSN ou renovando a entrada anterior. */
  como: 'codigo' | 'renovacao';
}

/** Como foi a última entrada com o CODIGO_DA_PSN. */
interface TesteDoCodigo {
  em: number;
  vale: boolean;
}

/** O acesso para fazer as consultas, ou por que não dá para fazê-las agora. */
export type Reserva = { acesso: string } | { espere: number } | 'parada';

/**
 * A conta da PSN que é só do app, usada para ler a conta de todo mundo. Existe uma
 * só, para as leituras de todos caberem juntas no limite da Sony.
 */
export class ContaDaSony extends DurableObject<Ambiente> {
  #entrando: Promise<Entrada | null> | null = null;
  /** Depois de uma recusa, para não insistir a cada pessoa que abre o app. */
  #tentarDepoisDe = 0;

  /**
   * Separa `quantas` consultas. Com `sozinha`, ninguém está esperando a leitura. Se
   * não couberem agora, diz em quantos milissegundos tentar de novo.
   */
  async reservar(quantas: number, { sozinha = false } = {}): Promise<Reserva> {
    const entrada = await this.#entrar();
    if (!entrada) return 'parada';
    const agora = Date.now();
    const gastos = this.#gastos(agora);
    let sobram = LIMITE - (sozinha ? PARA_QUEM_ESPERA : 0) - quantas;
    for (const gasto of gastos) sobram -= gasto.quantas;
    if (sobram >= 0) {
      this.ctx.storage.kv.put('gastos', [...gastos, { em: agora, quantas }]);
      return { acesso: entrada.acesso };
    }
    // As mais antigas saem da conta primeiro.
    const ultima = gastos.find(({ quantas }) => (sobram += quantas) >= 0) ?? gastos.at(-1);
    return { espere: (ultima?.em ?? agora) + JANELA - agora };
  }

  /** Para quem cuida do servidor saber se está tudo bem. Não mostra o acesso. */
  async situacao() {
    const entrada = await this.#entrar();
    const teste = this.ctx.storage.kv.get<TesteDoCodigo>('codigo');
    const usadas = this.#gastos(Date.now()).reduce((soma, { quantas }) => soma + quantas, 0);
    return {
      funcionando: entrada !== null,
      entrou: entrada && { em: new Date(entrada.entrou).toISOString(), com: entrada.como },
      venceEmDias: entrada && Math.floor((entrada.renovacaoVence - Date.now()) / UM_DIA),
      codigo: teste ? { em: new Date(teste.em).toISOString(), vale: teste.vale } : null,
      problema: this.ctx.storage.kv.get<string>('problema') ?? null,
      consultas: { usadas, limite: LIMITE },
    };
  }

  /** Uma vez por dia, entra de novo mesmo que ninguém abra o app. */
  override async alarm(): Promise<void> {
    await this.#entrar({ deNovo: true });
  }

  /** Nula se nem a renovação nem o código da conta valem mais. */
  async #entrar({ deNovo = false } = {}): Promise<Entrada | null> {
    const guardada = await this.#guardada();
    if (guardada && !deNovo && guardada.acessoVence > Date.now() + ESPERA) return guardada;
    if (!deNovo && Date.now() < this.#tentarDepoisDe) return null;
    // Dois pedidos juntos usariam a mesma renovação duas vezes.
    return (this.#entrando ??= this.#entrarDeNovo(guardada).finally(() => (this.#entrando = null)));
  }

  /**
   * Renovar dá outro acesso, mas a Sony não adia o prazo de uns 10 dias, contado da
   * entrada com o código. Por isso o código é usado uma vez por dia: o prazo recomeça
   * e, se ele não valer mais, ainda sobram dias para trocá-lo.
   */
  async #entrarDeNovo(antes: Entrada | null): Promise<Entrada | null> {
    // Se falhar tudo, tenta outra vez amanhã: o código pode ter sido trocado.
    await this.ctx.storage.setAlarm(Date.now() + UM_DIA);
    const codigo = this.env.CODIGO_DA_PSN?.trim();
    const problemas: string[] = [];
    const tentar = async (como: Entrada['como'], fazer: () => Promise<AuthTokensResponse>) => {
      try {
        const nova = await comPrazo(fazer(), AbortSignal.timeout(ESPERA));
        if (!nova.accessToken) throw new Error('a Sony não devolveu o acesso');
        return await this.#guardar(nova, como);
      } catch (erro) {
        problemas.push(`${como}: ${erro instanceof Error ? semContas(erro.message) : 'falhou'}`);
        return null;
      }
    };

    const renovar = async () =>
      antes && tentar('renovacao', () => exchangeRefreshTokenForAuthTokens(antes.renovacao));
    const usarCodigo = async () => {
      if (!codigo) return null;
      const nova = await tentar('codigo', async () =>
        exchangeAccessCodeForAuthTokens(await exchangeNpssoForAccessCode(codigo)),
      );
      this.ctx.storage.kv.put<TesteDoCodigo>('codigo', { em: Date.now(), vale: nova !== null });
      return nova;
    };

    const testado = this.ctx.storage.kv.get<TesteDoCodigo>('codigo')?.em ?? 0;
    const [primeiro, depois] =
      Date.now() - testado >= UM_DIA ? [usarCodigo, renovar] : [renovar, usarCodigo];
    const entrada = (await primeiro()) ?? (await depois());
    if (!codigo) problemas.push('CODIGO_DA_PSN não chegou ao servidor');
    if (problemas.length > 0) {
      console.error('entrar na psn', problemas.join('; '));
      this.ctx.storage.kv.put('problema', problemas.join('; '));
    } else {
      this.ctx.storage.kv.delete('problema');
    }
    this.#tentarDepoisDe = entrada ? 0 : Date.now() + DESCANSO;
    // O acesso anterior pode valer por mais uns minutos.
    return entrada ?? (antes && antes.acessoVence > Date.now() ? antes : null);
  }

  async #guardar(nova: AuthTokensResponse, como: Entrada['como']): Promise<Entrada> {
    const agora = Date.now();
    const entrada: Entrada = {
      acesso: nova.accessToken,
      acessoVence: agora + nova.expiresIn * 1000,
      renovacao: nova.refreshToken,
      renovacaoVence: agora + nova.refreshTokenExpiresIn * 1000,
      entrou: agora,
      como,
    };
    this.ctx.storage.kv.put(
      'entrada',
      await trancar(this.env.SEGREDO_DA_SESSAO, JSON.stringify(entrada)),
    );
    return entrada;
  }

  async #guardada(): Promise<Entrada | null> {
    const trancada = this.ctx.storage.kv.get<string>('entrada');
    const aberta = trancada && (await destrancar(this.env.SEGREDO_DA_SESSAO, trancada));
    return aberta ? (JSON.parse(aberta) as Entrada) : null;
  }

  #gastos = (agora: number) =>
    (this.ctx.storage.kv.get<{ em: number; quantas: number }[]>('gastos') ?? []).filter(
      ({ em }) => em > agora - JANELA,
    );
}
