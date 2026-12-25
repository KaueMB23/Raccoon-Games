import { DurableObject } from 'cloudflare:workers';
import { destrancar, trancar } from './assinatura.ts';
import { ErroDoApp, semXbox, xboxDesligado } from './erros.ts';
import type { Ambiente } from './index.ts';
import { agora } from './login.ts';
import { entrarNoXbox, renovar, trocarCodigo, type Acesso, type Cadastro } from './microsoft.ts';
import { PONTOS, raridadeDe, type Raridade } from './raridade.ts';
import {
  capaDoXbox,
  doXbox360,
  imagemDoXbox,
  segundos,
  Xbox,
  type ConquistaDoXbox,
  type Titulo,
} from './xbox.ts';

/** O app desiste em 30 segundos, e a leitura da Steam corre junto. */
const ESPERA = 20_000;

/** A raridade muda com o tempo, então os jogos parados também são relidos. */
const VALIDADE_DO_JOGO = 30 * 24 * 60 * 60;

/** Mude se [JogoDoXbox] mudar, para os jogos guardados serem lidos de novo. */
const FORMATO = 1;

/** Quantas conquistas por fazer guardar de cada jogo, para as caçadas. */
const SUGESTOES = 6;

export interface JogoDoXbox {
  id: string;
  nome: string;
  capa: string | null;
  /** Nulos se o jogo não conta o tempo. */
  minutos: number | null;
  /** Quando a pessoa abriu pela última vez, em segundos. */
  aberto: number;
  total: number;
  conquistas: { nome: string; raridade: Raridade; ganhaEm: number }[];
  /** As que mais compensam tentar, da melhor para a pior. */
  sugestoes: { nome: string; raridade: Raridade; comoGanhar: string }[];
}

export interface Guardada {
  gamertag: string;
  /** A Microsoft não aceita mais o acesso. A pessoa precisa entrar de novo. */
  vencida: boolean;
  /** Quantos jogos não couberam na última leitura e vêm na próxima. */
  faltaLer: number;
  /** Do último aberto ao mais antigo. */
  jogos: JogoDoXbox[];
}

/** Um erro lançado aqui dentro chega lá fora sem o código dele. Assim ele vai. */
export type Resposta<T> = { certo: T } | { erro: { status: number; codigo: string; mensagem: string } };

export function abrir<T>(resposta: Resposta<T>): T {
  if ('certo' in resposta) return resposta.certo;
  const { status, codigo, mensagem } = resposta.erro;
  throw new ErroDoApp(status, codigo, mensagem);
}

async function responder<T>(fazer: () => Promise<T>): Promise<Resposta<T>> {
  try {
    return { certo: await fazer() };
  } catch (erro) {
    if (!(erro instanceof ErroDoApp)) throw erro;
    return { erro: { status: erro.status, codigo: erro.codigo, mensagem: erro.message } };
  }
}

interface Conta {
  xuid: string;
  gamertag: string;
  /** Trancada com o segredo do servidor. */
  renovacao: string;
  vencida: boolean;
  faltaLer: number;
}

type JogoGuardado = JogoDoXbox & {
  /** Muda quando a pessoa joga ou o jogo ganha conquistas. */
  versao: string;
  lido: number;
};

/** O cadastro na Microsoft, ou nulo se quem publica o servidor não o criou. */
export const cadastroDoXbox = ({ APP_DO_XBOX, SEGREDO_DO_XBOX }: Ambiente): Cadastro | null =>
  APP_DO_XBOX && SEGREDO_DO_XBOX ? { id: APP_DO_XBOX.trim(), segredo: SEGREDO_DO_XBOX.trim() } : null;

/**
 * A conta do Xbox que uma pessoa ligou e os jogos dela.
 *
 * Existe um para cada pessoa, com o número da conta Steam como nome, e só guarda
 * algo de quem ligou o Xbox. Os jogos ficam aqui porque o Xbox responde devagar e
 * com muito texto: só são lidos de novo os que mudaram, e a leitura não cabe nos
 * 10 ms de processamento que o servidor tem por pedido. Aqui são 30 segundos.
 */
export class ContaXbox extends DurableObject<Ambiente> {
  #acesso: Acesso | null = null;
  #entrando: Promise<void> | null = null;
  #lendo: Promise<void> | null = null;

  /** Troca o código do login pelo acesso e guarda a conta, no lugar de outra. */
  ligar(login: { codigo: string; segredo: string; origem: string }): Promise<Resposta<{ gamertag: string }>> {
    return responder(async () => {
      const prazo = AbortSignal.timeout(ESPERA);
      const { entrada, renovacao } = await trocarCodigo(this.#cadastro(), login, prazo);
      const acesso = await entrarNoXbox(entrada, prazo);
      const { xuid, gamertag } = acesso;
      const trancada = await trancar(this.env.SEGREDO_DA_SESSAO, renovacao);
      if (this.#conta()?.xuid !== xuid) await this.desligar();
      this.#guardar({ xuid, gamertag, renovacao: trancada, vencida: false, faltaLer: 0 });
      this.#acesso = acesso;
      return { gamertag };
    });
  }

  /** Esquece a conta e tudo o que veio dela. */
  async desligar(): Promise<void> {
    this.#acesso = null;
    await this.ctx.storage.deleteAll();
  }

  /**
   * A conta com o que mudou desde a última vez. Se o Xbox não responder, vem como
   * estava, para a pessoa não perder pontos por isso. Nula se não há conta ligada.
   */
  async atualizada(): Promise<Guardada | null> {
    if (!this.#conta()) return null;
    // O app aberto e a conferida com ele fechado podem chegar juntos.
    await (this.#lendo ??= this.#atualizar().finally(() => (this.#lendo = null)));
    return this.guardada();
  }

  /** Como a conta estava na última leitura. */
  guardada(): Guardada | null {
    const conta = this.#conta();
    if (!conta) return null;
    const { gamertag, vencida, faltaLer } = conta;
    const jogos = [...this.ctx.storage.kv.list<JogoGuardado>({ prefix: 'jogo:' })]
      .map(([, { versao, lido, ...jogo }]) => jogo)
      .sort((a, b) => b.aberto - a.aberto);
    return { gamertag, vencida, faltaLer, jogos };
  }

  /** Descrição do jogo e as conquistas dele, no formato de `lerJogo` da Steam. */
  detalhes(id: string) {
    return responder(async () => {
      const xbox = await this.#entrar(AbortSignal.timeout(ESPERA));
      if (!xbox) throw semXbox();
      const titulo = await xbox.titulo(id);
      if (!titulo) throw new ErroDoApp(404, 'jogo_nao_encontrado', 'O Xbox não conhece esse jogo.');
      const daqui = this.#jogo(id)?.conquistas ?? [];
      const todas = doXbox360(titulo)
        ? await xbox.faltamNo360(id, new Set(daqui.map((c) => c.nome)))
        : (await xbox.conquistas([id])).get(id);
      const { detail } = titulo;
      const ano = new Date(detail?.releaseDate ?? '').getUTCFullYear();
      return {
        nome: titulo.name,
        genero: detail?.genres?.[0] ?? null,
        // Jogos sem data vêm com um ano impossível.
        ano: ano > 1970 && ano < 2100 ? ano : null,
        descricao: (detail?.shortDescription || detail?.description)?.trim() || null,
        cena: imagemDoXbox(titulo.images, ['SuperHeroArt', 'TitledHeroArt']),
        faltam: (todas ?? [])
          .filter((c) => c.ganhaEm === null)
          .map(({ nome, comoGanhar, secreta, porcento }) => ({
            nome,
            raridade: raridadeDe(porcento ?? 100),
            comoGanhar: secreta ? null : comoGanhar,
          })),
      };
    });
  }

  async #atualizar(): Promise<void> {
    try {
      const xbox = await this.#entrar(AbortSignal.timeout(ESPERA));
      if (xbox) await this.#lerJogos(xbox);
    } catch (erro) {
      // O acesso pode ter parado de valer antes da hora: o próximo pedido pega outro.
      this.#acesso = null;
      // O motivo já está nos registros, de onde a falha aconteceu.
      if (!(erro instanceof ErroDoApp)) console.error('ler o xbox', erro);
    }
  }

  async #lerJogos(xbox: Xbox): Promise<void> {
    const { xuid } = this.#conta()!;
    const titulos = await xbox.titulos();
    const mudaram = titulos.filter((titulo) => {
      const antes = this.#jogo(titulo.titleId);
      return antes?.versao !== versaoDe(titulo) || antes.lido < agora() - VALIDADE_DO_JOGO;
    });
    const comConquistas = mudaram.filter((t) => t.achievement?.totalGamerscore);
    const novos = comConquistas.filter((t) => !doXbox360(t));
    const [conquistas, do360, minutos] = await Promise.all([
      xbox.conquistas(novos.map((t) => t.titleId)),
      novos.length < comConquistas.length ? xbox.ganhasNo360() : new Map<string, ConquistaDoXbox[]>(),
      // Sem o tempo de jogo, o resto ainda serve.
      xbox.minutos(mudaram.map((t) => t.titleId)).catch(() => new Map<string, number>()),
    ]);

    // A pessoa pode ter desligado ou trocado a conta enquanto as respostas vinham.
    const conta = this.#conta();
    if (conta?.xuid !== xuid) return;
    let faltaLer = 0;
    for (const titulo of mudaram) {
      const { titleId: id, achievement } = titulo;
      const lidas = !achievement?.totalGamerscore
        ? []
        : doXbox360(titulo)
          ? do360 && (do360.get(id) ?? [])
          : conquistas.get(id);
      if (!lidas) {
        faltaLer++;
        continue;
      }
      this.ctx.storage.kv.put<JogoGuardado>(`jogo:${id}`, {
        ...paraJogo(titulo, lidas),
        minutos: minutos.get(id) ?? this.#jogo(id)?.minutos ?? null,
        versao: versaoDe(titulo),
        lido: agora(),
      });
    }
    // Os que a pessoa escondeu no Xbox somem daqui também.
    const existem = new Set(titulos.map((t) => `jogo:${t.titleId}`));
    for (const [chave] of [...this.ctx.storage.kv.list({ prefix: 'jogo:' })]) {
      if (!existem.has(chave)) this.ctx.storage.kv.delete(chave);
    }
    this.#guardar({ ...conta, faltaLer });
  }

  /** Nulo se não há conta ou se ela venceu. */
  async #entrar(prazo: AbortSignal): Promise<Xbox | null> {
    if (!this.#acesso || this.#acesso.vence < Date.now() + ESPERA) {
      // Dois pedidos juntos usariam a mesma renovação duas vezes.
      await (this.#entrando ??= this.#renovar(prazo).finally(() => (this.#entrando = null)));
    }
    return this.#acesso && new Xbox(this.#acesso, prazo);
  }

  async #renovar(prazo: AbortSignal): Promise<void> {
    this.#acesso = null;
    const antes = this.#conta();
    if (!antes || antes.vencida) return;
    const { SEGREDO_DA_SESSAO } = this.env;
    const renovacao = await destrancar(SEGREDO_DA_SESSAO, antes.renovacao);
    const nova = renovacao && (await renovar(this.#cadastro(), renovacao, prazo));
    const trancada = nova && (await trancar(SEGREDO_DA_SESSAO, nova.renovacao));
    // A pessoa pode ter desligado a conta ou entrado de novo no meio disso.
    const conta = this.#conta();
    if (conta?.renovacao !== antes.renovacao) return;
    if (!nova || !trancada) {
      this.#guardar({ ...conta, vencida: true });
      return;
    }
    this.#guardar({ ...conta, renovacao: trancada });
    const acesso = await entrarNoXbox(nova.entrada, prazo);
    if (this.#conta()?.renovacao === trancada) this.#acesso = acesso;
  }

  #cadastro(): Cadastro {
    const cadastro = cadastroDoXbox(this.env);
    if (!cadastro) throw xboxDesligado();
    return cadastro;
  }

  #conta = () => this.ctx.storage.kv.get<Conta>('conta');
  #guardar = (conta: Conta) => this.ctx.storage.kv.put('conta', conta);
  #jogo = (id: string) => this.ctx.storage.kv.get<JogoGuardado>(`jogo:${id}`);
}

const versaoDe = ({ achievement, titleHistory }: Titulo) =>
  [
    FORMATO,
    titleHistory?.lastTimePlayed,
    achievement?.currentGamerscore,
    achievement?.totalGamerscore,
  ].join('|');

function paraJogo(titulo: Titulo, lidas: ConquistaDoXbox[]): Omit<JogoDoXbox, 'minutos'> {
  const comRaridade = lidas.map((c) => ({ ...c, raridade: raridadeDe(c.porcento ?? 100) }));
  return {
    id: titulo.titleId,
    nome: titulo.name,
    capa: capaDoXbox(titulo),
    aberto: segundos(titulo.titleHistory?.lastTimePlayed),
    // Só os jogos do Xbox 360 dizem o total, e deles só vêm as ganhas.
    total: doXbox360(titulo) ? titulo.achievement!.totalAchievements : lidas.length,
    conquistas: comRaridade.flatMap(({ nome, raridade, ganhaEm }) =>
      ganhaEm === null ? [] : [{ nome, raridade, ganhaEm }],
    ),
    sugestoes: comRaridade
      .filter((c) => c.ganhaEm === null && !c.secreta && c.comoGanhar && c.porcento)
      .sort((a, b) => PONTOS[b.raridade] * b.porcento! - PONTOS[a.raridade] * a.porcento!)
      .slice(0, SUGESTOES)
      .map(({ nome, raridade, comoGanhar }) => ({ nome, raridade, comoGanhar: comoGanhar! })),
  };
}
