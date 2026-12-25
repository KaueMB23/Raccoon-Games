import { DurableObject } from 'cloudflare:workers';
import type { Ambiente } from './index.ts';

/** Quantas pessoas uma busca mostra. */
const RESULTADOS = 20;

/** Como a outra pessoa está para quem pergunta. */
export type Relacao = 'nenhuma' | 'enviado' | 'recebido' | 'amigos';

/** O que todo mundo vê de cada um. */
export interface Resumo {
  nome: string;
  foto: string | null;
  pontos: number;
  conquistas: number;
  /** Jogos com todas as conquistas. */
  casos: number;
}

export interface Pessoa extends Resumo {
  /** Sorteado aqui. O número da conta Steam não sai para os outros. */
  id: string;
  relacao: Relacao;
  /** Quem pergunta pode ver os jogos: são amigos ou o perfil é público. */
  mostraJogos: boolean;
}

/**
 * Quem usa o app, as amizades e a cópia do que cada um fez nele.
 *
 * Existe um só para o app inteiro. O banco SQLite dele nasce junto com o
 * servidor, sem nada para criar no painel da Cloudflare. Cada método roda de uma
 * vez, então dois pedidos ao mesmo tempo não se atropelam.
 *
 * `conta` é sempre o número da Steam de quem está pedindo, vindo da sessão.
 */
export class Pessoas extends DurableObject<Ambiente> {
  constructor(contexto: DurableObjectState, ambiente: Ambiente) {
    super(contexto, ambiente);
    this.#sql(`CREATE TABLE IF NOT EXISTS pessoas (
      id TEXT PRIMARY KEY,
      steam TEXT NOT NULL UNIQUE,
      nome TEXT NOT NULL,
      nome_de_busca TEXT NOT NULL,
      foto TEXT,
      pontos INTEGER NOT NULL,
      conquistas INTEGER NOT NULL,
      casos INTEGER NOT NULL,
      publico INTEGER NOT NULL DEFAULT 0
    )`);
    // Uma linha por par de pessoas, seja quem for que pediu.
    this.#sql(`CREATE TABLE IF NOT EXISTS amizades (
      quem_pediu TEXT NOT NULL REFERENCES pessoas (id),
      quem_recebeu TEXT NOT NULL REFERENCES pessoas (id),
      aceita INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (quem_pediu, quem_recebeu)
    )`);
    this.#sql('CREATE INDEX IF NOT EXISTS amizades_recebidas ON amizades (quem_recebeu)');
    this.#sql(`CREATE TABLE IF NOT EXISTS guardados (
      pessoa TEXT PRIMARY KEY REFERENCES pessoas (id),
      dados TEXT NOT NULL
    )`);
  }

  /** Cria a pessoa na primeira vez. Depois, só atualiza o resumo dela. */
  salvar(conta: string, { nome, foto, pontos, conquistas, casos }: Resumo): void {
    this.#sql(
      `INSERT INTO pessoas (id, steam, nome, nome_de_busca, foto, pontos, conquistas, casos)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT (steam) DO UPDATE SET
        nome = excluded.nome,
        nome_de_busca = excluded.nome_de_busca,
        foto = excluded.foto,
        pontos = excluded.pontos,
        conquistas = excluded.conquistas,
        casos = excluded.casos`,
      crypto.randomUUID(),
      conta,
      nome,
      paraBusca(nome),
      foto,
      pontos,
      conquistas,
      casos,
    );
  }

  /** Amigos e pedidos, dos dois lados. Nulo se a pessoa ainda não foi salva. */
  amigos(conta: string): { publico: boolean; pessoas: Pessoa[] } | null {
    const eu = this.#quem(conta);
    if (!eu) return null;
    const pessoas = this.#pessoas(
      `FROM amizades a
      JOIN pessoas p ON p.id = iif(a.quem_pediu = ?1, a.quem_recebeu, a.quem_pediu)
      WHERE a.quem_pediu = ?1 OR a.quem_recebeu = ?1
      ORDER BY p.nome_de_busca`,
      eu.id,
    );
    return { publico: eu.publico === 1, pessoas };
  }

  /** Quem tem `nome` no nome, com os mais parecidos primeiro. */
  buscar(conta: string, nome: string): Pessoa[] {
    return this.#pessoas(
      `FROM pessoas p ${COM_AMIZADE}
      WHERE instr(p.nome_de_busca, ?2) > 0 AND p.id <> ?1
      ORDER BY p.nome_de_busca <> ?2, instr(p.nome_de_busca, ?2) <> 1, p.pontos DESC
      LIMIT ${RESULTADOS}`,
      this.#quem(conta)?.id ?? '',
      paraBusca(nome),
    );
  }

  /** Nulo se `id` não existe ou é de quem pergunta. */
  pessoa(conta: string, id: string): Pessoa | null {
    const [pessoa] = this.#pessoas(
      `FROM pessoas p ${COM_AMIZADE} WHERE p.id = ?2 AND p.id <> ?1`,
      this.#quem(conta)?.id ?? '',
      id,
    );
    return pessoa ?? null;
  }

  /**
   * De onde ler os jogos de outra pessoa: a conta Steam e a cópia do que ela fez
   * no app. Nulo se quem pergunta não pode ver.
   */
  origemDosJogos(conta: string, id: string): { steam: string; guardado: string | null } | null {
    if (!this.pessoa(conta, id)?.mostraJogos) return null;
    const [{ steam }] = this.#sql<{ steam: string }>('SELECT steam FROM pessoas WHERE id = ?', id) as [
      { steam: string },
    ];
    return { steam, guardado: this.guardado(steam) };
  }

  /** Pede amizade ou, se a outra pessoa já tinha pedido, aceita. */
  adicionar(conta: string, id: string): Pessoa | null {
    const eu = this.#quem(conta);
    const outra = this.pessoa(conta, id);
    if (!eu || !outra) return null;
    if (outra.relacao === 'nenhuma') {
      this.#sql('INSERT INTO amizades (quem_pediu, quem_recebeu) VALUES (?, ?)', eu.id, id);
    } else if (outra.relacao === 'recebido') {
      this.#sql('UPDATE amizades SET aceita = 1 WHERE quem_pediu = ? AND quem_recebeu = ?', id, eu.id);
    }
    return this.pessoa(conta, id);
  }

  /** Desfaz a amizade, recusa o pedido recebido ou cancela o enviado. */
  desfazer(conta: string, id: string): Pessoa | null {
    const eu = this.#quem(conta);
    const outra = this.pessoa(conta, id);
    if (!eu || !outra) return null;
    this.#sql(
      `DELETE FROM amizades
      WHERE (quem_pediu = ?1 AND quem_recebeu = ?2) OR (quem_pediu = ?2 AND quem_recebeu = ?1)`,
      eu.id,
      id,
    );
    return this.pessoa(conta, id);
  }

  /** Mostrar os jogos a todos ou só aos amigos. Falso se a pessoa ainda não foi salva. */
  publicar(conta: string, publico: boolean): boolean {
    if (!this.#quem(conta)) return false;
    this.#sql('UPDATE pessoas SET publico = ? WHERE steam = ?', publico ? 1 : 0, conta);
    return true;
  }

  /** O que a pessoa fez no app, no formato que o app mandou. */
  guardado(conta: string): string | null {
    const [linha] = this.#sql<{ dados: string }>(
      'SELECT dados FROM guardados WHERE pessoa = ?',
      this.#quem(conta)?.id ?? '',
    );
    return linha?.dados ?? null;
  }

  /** Troca a cópia inteira. Falso se a pessoa ainda não foi salva. */
  guardar(conta: string, dados: string): boolean {
    const eu = this.#quem(conta);
    if (!eu) return false;
    this.#sql('INSERT OR REPLACE INTO guardados (pessoa, dados) VALUES (?, ?)', eu.id, dados);
    return true;
  }

  /** Lê pessoas como `?1` as vê. Em `de`, as tabelas são `p` e `a`. */
  #pessoas(de: string, eu: string, ...valores: string[]): Pessoa[] {
    return this.#sql<Omit<Pessoa, 'mostraJogos'> & { mostraJogos: number }>(
      `SELECT p.id, p.nome, p.foto, p.pontos, p.conquistas, p.casos,
        CASE
          WHEN a.aceita = 1 THEN 'amigos'
          WHEN a.quem_pediu = ?1 THEN 'enviado'
          WHEN a.quem_recebeu = ?1 THEN 'recebido'
          ELSE 'nenhuma'
        END AS relacao,
        p.publico = 1 OR a.aceita IS 1 AS mostraJogos
      ${de}`,
      eu,
      ...valores,
    ).map((pessoa) => ({ ...pessoa, mostraJogos: pessoa.mostraJogos === 1 }));
  }

  #quem(conta: string): { id: string; publico: number } | undefined {
    return this.#sql<{ id: string; publico: number }>(
      'SELECT id, publico FROM pessoas WHERE steam = ?',
      conta,
    )[0];
  }

  #sql<T>(comando: string, ...valores: (string | number | null)[]): T[] {
    return this.ctx.storage.sql.exec(comando, ...valores).toArray() as T[];
  }
}

const COM_AMIZADE = `LEFT JOIN amizades a
  ON (a.quem_pediu = ?1 AND a.quem_recebeu = p.id)
  OR (a.quem_recebeu = ?1 AND a.quem_pediu = p.id)`;

/** Sem acentos nem maiúsculas, para "teo" achar "Téo". */
export const paraBusca = (texto: string) =>
  texto.normalize('NFD').replace(/\p{M}/gu, '').trim().toLowerCase();
