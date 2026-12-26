import { DurableObject } from 'cloudflare:workers';
import { marcaDe } from './assinatura.ts';
import { nomeSolto } from './biblioteca.ts';
import {
  asQueFaltam,
  responder,
  separar,
  VALIDADE_DO_JOGO,
  type ConquistaLida,
  type JogoDaConta,
  type Resposta,
} from './contas.ts';
import {
  ErroDoApp,
  playstationOcupado,
  playstationParado,
  semPlayStation,
} from './erros.ts';
import type { Ambiente } from './index.ts';
import { agora } from './login.ts';
import { CONSULTAS, PlayStation, type TituloDaPsn } from './playstation.ts';

/** O app desiste em 30 segundos, e a leitura da Steam corre junto. */
const ESPERA = 20_000;

/** Em segundos. Quem atualiza a tela toda hora não gasta as consultas dos outros. */
const VALIDADE_DA_LISTA = 5 * 60;

/** A Cloudflare grátis deixa fazer 50 consultas por vez, e a lista pode gastar 5. */
const JOGOS_POR_LOTE = 20;

/** Se o objeto parar no meio de um lote, a leitura continua depois disto. */
const RETOMADA = 2 * 60_000;

/** Mude se [JogoDaConta] mudar, para os jogos guardados serem lidos de novo. */
const FORMATO = 1;

export interface GuardadaDoPlayStation {
  /** O ID online da pessoa. */
  nome: string;
  /** A pessoa fechou o histórico de jogos, e nada mais dá para ler. */
  fechada: boolean;
  /** A conta da PSN que é do app não consegue entrar. */
  parada: boolean;
  /** Quantos jogos ainda não foram lidos. Eles chegam sozinhos, aos poucos. */
  faltaLer: number;
  /** Do último aberto ao mais antigo. */
  jogos: JogoDaConta[];
}

/** Sem `ligada`, a pessoa ainda precisa pôr o código no perfil dela na PSN. */
export interface Ligacao {
  ligada: boolean;
  nome: string;
  codigo: string;
}

interface Conta {
  id: string;
  nome: string;
  fechada: boolean;
  parada: boolean;
  /** Quando a lista de jogos foi lida, em segundos. */
  lista: number;
}

/** O que muda quando a pessoa ganha um troféu ou o jogo recebe novos. */
type ComVersao = Pick<TituloDaPsn, 'servico'> & { versao: string };
type JogoGuardado = JogoDaConta & ComVersao & { lido: number };
type NaFila = TituloDaPsn & ComVersao & { minutos: number | null };

/**
 * A conta do PlayStation que uma pessoa ligou e os jogos dela. Como a do Xbox,
 * existe uma para cada pessoa, com o número da conta Steam como nome.
 *
 * Todo mundo divide o limite de uma conta só da PSN, e cada jogo gasta 2 consultas.
 * Por isso os jogos entram em uma fila, e um alarme lê um lote por vez, mesmo com o
 * app fechado. Uma conta de 300 jogos leva cerca de meia hora na primeira vez.
 */
export class ContaPlayStation extends DurableObject<Ambiente> {
  #lendo: Promise<void> | null = null;

  /**
   * Liga a conta com o ID online `nome`, se ela for mesmo da `pessoa`: quem é dono
   * consegue escrever o código no "Sobre mim". Sem o código lá, devolve qual é.
   */
  ligar(nome: string, pessoa: string): Promise<Resposta<Ligacao>> {
    return responder(async () => {
      const psn = await this.#psn(CONSULTAS.pessoa + CONSULTAS.titulos);
      const achada = await psn.pessoa(nome);
      // Também diz já no começo se o histórico de jogos está fechado.
      await psn.titulos(achada.id);
      const codigo = await codigoDe(this.env.SEGREDO_DA_SESSAO, pessoa, achada.id);
      const ligacao = { ligada: false, nome: achada.nome, codigo };
      const jaLigada = this.#conta()?.id === achada.id;
      if (!jaLigada && !nomeSolto(achada.sobreMim).includes(codigo)) return ligacao;

      if (!jaLigada) await this.desligar();
      this.#guardar({ id: achada.id, nome: achada.nome, fechada: false, parada: false, lista: 0 });
      // Começa já, enquanto o app ainda vai pedir a biblioteca.
      await this.ctx.storage.setAlarm(Date.now());
      return { ...ligacao, ligada: true };
    });
  }

  /** Esquece a conta e tudo o que veio dela. */
  async desligar(): Promise<void> {
    await this.ctx.storage.deleteAlarm();
    await this.ctx.storage.deleteAll();
  }

  /**
   * A conta com o que mudou desde a última vez, até onde couber. Se a Sony não
   * responder, vem como estava. Nula se não há conta ligada.
   */
  async atualizada(): Promise<GuardadaDoPlayStation | null> {
    if (!this.#conta()) return null;
    let relogio: ReturnType<typeof setTimeout> | undefined;
    const cansar = new Promise((pronto) => (relogio = setTimeout(pronto, ESPERA)));
    await Promise.race([this.#ler(), cansar]);
    clearTimeout(relogio);
    return this.guardada();
  }

  /** Como a conta estava na última leitura. */
  guardada(): GuardadaDoPlayStation | null {
    const conta = this.#conta();
    if (!conta) return null;
    const { nome, fechada, parada } = conta;
    const guardados = new Map(this.ctx.storage.kv.list<JogoGuardado>({ prefix: 'jogo:' }));
    return {
      nome,
      fechada,
      parada,
      faltaLer: this.#fila().filter(({ id }) => !guardados.has(`jogo:${id}`)).length,
      jogos: [...guardados.values()]
        .map(({ versao, lido, servico, ...jogo }) => jogo)
        .sort((a, b) => b.aberto - a.aberto),
    };
  }

  /** Os troféus que faltam em um jogo, no formato de `lerJogo` da Steam. */
  detalhes(id: string) {
    return responder(async () => {
      const conta = this.#conta();
      if (!conta) throw semPlayStation();
      const jogo = this.#jogo(id);
      if (!jogo) {
        throw new ErroDoApp(404, 'jogo_nao_encontrado', 'Esse jogo não está na sua conta do PlayStation.');
      }
      const psn = await this.#psn(CONSULTAS.trofeus);
      const { nome } = jogo;
      // A lista de troféus não traz mais nada sobre o jogo.
      const semFicha = { genero: null, ano: null, descricao: null, cena: null };
      return { nome, ...semFicha, faltam: asQueFaltam(await psn.trofeus(conta.id, jogo)) };
    });
  }

  /** Lê o próximo lote da fila. */
  override async alarm(): Promise<void> {
    if (this.#conta()) await this.#ler({ sozinha: true });
  }

  /** O alarme e o app aberto podem chegar juntos. */
  #ler({ sozinha = false } = {}): Promise<void> {
    return (this.#lendo ??= this.#atualizar(sozinha).finally(() => (this.#lendo = null)));
  }

  async #atualizar(sozinha: boolean): Promise<void> {
    const { id, lista } = this.#conta()!;
    try {
      if (lista < agora() - VALIDADE_DA_LISTA && !(sozinha && this.#fila().length > 0)) {
        await this.#lerLista(id);
      }
      await this.#lerLote(id, sozinha);
    } catch (erro) {
      const codigo = erro instanceof ErroDoApp ? erro.codigo : null;
      // O motivo dos outros já está nos registros, de onde a falha aconteceu.
      if (!codigo) console.error('ler o playstation', erro);
      // O que ficou na fila continua na próxima vez que o app pedir a biblioteca.
      if (codigo !== 'playstation_ocupado') await this.ctx.storage.deleteAlarm();
      const conta = this.#conta();
      if (conta?.id !== id) return;
      if (codigo === 'historico_fechado') this.#guardar({ ...conta, fechada: true });
      if (codigo === 'playstation_parado') this.#guardar({ ...conta, parada: true });
    }
  }

  /** Põe na fila os jogos que mudaram, a começar pelos últimos que a pessoa jogou. */
  async #lerLista(conta: string): Promise<void> {
    const psn = await this.#psn(CONSULTAS.titulos + CONSULTAS.jogados);
    const [titulos, jogados] = await Promise.all([
      psn.titulos(conta),
      // Sem o tempo de jogo, o resto ainda serve.
      psn.jogados(conta).catch(() => null),
    ]);
    // A pessoa pode ter desligado ou trocado a conta enquanto as respostas vinham.
    const ligada = this.#conta();
    if (ligada?.id !== conta) return;

    const fila: NaFila[] = [];
    for (const titulo of titulos) {
      const antes = this.#jogo(titulo.id);
      const nome = nomeSolto(titulo.nome);
      const jogado = jogados?.get(nome);
      // O tempo das versões do PS4 e do PS5 vem somado, e só uma fica com ele.
      jogados?.delete(nome);
      const minutos = jogados ? (jogado?.minutos ?? null) : (antes?.minutos ?? null);
      const aberto = Math.max(titulo.aberto, jogado?.aberto ?? 0);
      const { platina } = titulo;
      const novo = { ...titulo, aberto, minutos, versao: versaoDe(titulo) };
      if (antes?.versao !== novo.versao || antes.lido < agora() - VALIDADE_DO_JOGO) {
        if (titulo.ganhos > 0) fila.push(novo);
        else this.#guardarJogo(novo, []);
      } else if (antes.aberto !== aberto || antes.minutos !== minutos || antes.platina !== platina) {
        const jogo = { ...antes, aberto, minutos, platina };
        this.ctx.storage.kv.put<JogoGuardado>(`jogo:${titulo.id}`, jogo);
      }
    }
    // Os que a pessoa escondeu na PSN somem daqui também.
    const existem = new Set(titulos.map((t) => `jogo:${t.id}`));
    for (const [chave] of [...this.ctx.storage.kv.list({ prefix: 'jogo:' })]) {
      if (!existem.has(chave)) this.ctx.storage.kv.delete(chave);
    }
    this.#porNaFila(fila.sort((a, b) => b.aberto - a.aberto));
    this.#guardar({ ...ligada, lista: agora(), fechada: false, parada: false });
  }

  async #lerLote(conta: string, sozinha: boolean): Promise<void> {
    const lote = this.#fila().slice(0, JOGOS_POR_LOTE);
    if (lote.length === 0) return;
    await this.ctx.storage.setAlarm(Date.now() + RETOMADA);
    const psn = await this.#psn(lote.length * CONSULTAS.trofeus, sozinha);
    const lidos = await Promise.allSettled(lote.map((titulo) => psn.trofeus(conta, titulo)));
    if (this.#conta()?.id !== conta) return;

    for (const [i, lido] of lidos.entries()) {
      if (lido.status === 'fulfilled') this.#guardarJogo(lote[i]!, lido.value);
    }
    const falha = lidos.find((lido) => lido.status === 'rejected');
    // Com um lote inteiro perdido, o problema é da Sony, e não de um jogo.
    if (falha && !lidos.some((lido) => lido.status === 'fulfilled')) throw falha.reason;
    // Um jogo que falhou sozinho sai da fila e volta na próxima leitura da lista.
    const resto = this.#fila().slice(lote.length);
    this.#porNaFila(resto);
    if (resto.length > 0) await this.ctx.storage.setAlarm(Date.now());
    else await this.ctx.storage.deleteAlarm();
  }

  /** Reserva `quantas` consultas no limite que é de todos. */
  async #psn(quantas: number, sozinha = false): Promise<PlayStation> {
    const reserva = await this.env.SONY.getByName('todas').reservar(quantas, { sozinha });
    if (reserva === 'parada') throw playstationParado();
    if ('espere' in reserva) {
      if (this.#fila().length > 0) await this.ctx.storage.setAlarm(Date.now() + reserva.espere);
      throw playstationOcupado();
    }
    return new PlayStation(reserva.acesso, AbortSignal.timeout(ESPERA));
  }

  #guardarJogo({ ganhos, ...titulo }: NaFila, lidas: ConquistaLida[]): void {
    this.ctx.storage.kv.put<JogoGuardado>(`jogo:${titulo.id}`, {
      ...titulo,
      ...separar(lidas),
      lido: agora(),
    });
  }

  #conta = () => this.ctx.storage.kv.get<Conta>('conta');
  #guardar = (conta: Conta) => this.ctx.storage.kv.put('conta', conta);
  #jogo = (id: string) => this.ctx.storage.kv.get<JogoGuardado>(`jogo:${id}`);
  #fila = () => this.ctx.storage.kv.get<NaFila[]>('fila') ?? [];
  #porNaFila = (fila: NaFila[]) => this.ctx.storage.kv.put('fila', fila);
}

const versaoDe = ({ aberto, ganhos, total }: TituloDaPsn) =>
  [FORMATO, aberto, ganhos, total].join('|');

/**
 * O que a pessoa escreve no "Sobre mim" para provar que a conta é dela. Sai sempre
 * igual, então não precisa ser guardado, e só serve para esta pessoa e esta conta.
 */
async function codigoDe(segredo: string, pessoa: string, conta: string): Promise<string> {
  const marca = await marcaDe(segredo, `playstation.${pessoa}.${conta}`);
  let numero = 0;
  for (const letra of marca) numero = (numero * 31 + letra.charCodeAt(0)) % 1_000_000;
  return `raccoon${String(numero).padStart(6, '0')}`;
}
