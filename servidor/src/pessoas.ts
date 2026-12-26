import { DurableObject } from 'cloudflare:workers';
import { reviewsDaCopia, type ReviewDaCopia } from './guardado.ts';
import type { Ambiente } from './index.ts';
import { agora, VALIDADE_DA_SESSAO, type Sessao } from './login.ts';

/** Quantas pessoas uma busca mostra. */
const RESULTADOS = 20;

/** Quantos pedidos de amizade sem resposta cada um pode ter, contra spam. */
const PEDIDOS_SEM_RESPOSTA = 50;

/** Quantas reviews vêm de cada vez. */
const REVIEWS_POR_VEZ = 30;

/** Quantas denúncias quem criou o app vê de cada vez. */
const DENUNCIAS_POR_VEZ = 50;

/** Os mesmos de `MotivoDaDenuncia` em lib/dados/modelos.dart. */
const MOTIVOS = ['ofensa', 'propaganda', 'spoiler', 'outro'];

/** Como a outra pessoa está para quem pergunta. */
export type Relacao = 'nenhuma' | 'enviado' | 'recebido' | 'amigos';

/** O que todo mundo vê de cada um. */
export interface Resumo {
  nome: string;
  foto: string | null;
  pontos: number;
  conquistas: number;
  /** Jogos com todas as conquistas ou com a platina. */
  casos: number;
}

export interface Pessoa extends Resumo {
  /** Sorteado aqui. O número da conta Steam não sai para os outros. */
  id: string;
  relacao: Relacao;
  /** Quem pergunta pode ver os jogos: são amigos ou o perfil é público. */
  mostraJogos: boolean;
}

/** O que a loja confirmou de um jogo quando a review foi escrita. */
interface Conferido {
  capa: string | null;
  minutos: number | null;
  /** Nulas se o jogo não tem conquistas ou a loja não deixou ver. */
  ganhas: number | null;
  total: number | null;
  platina: boolean;
}

export type ReviewConferida = ReviewDaCopia & Conferido;

export interface Review extends Omit<ReviewDaCopia, 'origem'>, Conferido {
  id: string;
  /** Nome, foto e pontos de agora, e não de quando a review foi escrita. */
  autor: Pick<Pessoa, 'id' | 'nome' | 'foto' | 'pontos'>;
  /** Quando foi ao ar pela primeira vez, em milissegundos. */
  escrita: number;
  uteis: number;
  acheiUtil: boolean;
}

/** Uma review que alguém denunciou, como quem criou o app a vê. */
export interface Denuncia {
  review: Review;
  /** Quantas pessoas deram cada motivo. Quem elas são não sai daqui. */
  motivos: Record<string, number>;
  /** Já foi tirada do ar. */
  tirada: boolean;
}

/** Como as reviews da pessoa estão para os outros. */
export interface Situacao {
  /** As que estão na cópia já aparecem iguais para todo mundo. */
  publicado: boolean;
  /** Os jogos das que foram tiradas do ar depois de uma denúncia. */
  foraDoAr: string[];
}

/**
 * Quem usa o app, as amizades, as reviews e a cópia do que cada um fez nele.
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
    // As reviews como todo mundo vê. A cópia, acima, é só de quem escreveu.
    this.#sql(`CREATE TABLE IF NOT EXISTS reviews (
      id TEXT PRIMARY KEY,
      pessoa TEXT NOT NULL REFERENCES pessoas (id),
      jogo TEXT NOT NULL,
      jogo_de_busca TEXT NOT NULL,
      plataforma TEXT NOT NULL,
      nota INTEGER NOT NULL,
      texto TEXT NOT NULL,
      spoiler INTEGER NOT NULL,
      destaque INTEGER NOT NULL,
      capa TEXT,
      minutos INTEGER,
      ganhas INTEGER,
      total INTEGER,
      origem TEXT NOT NULL,
      escrita INTEGER NOT NULL,
      tirada INTEGER NOT NULL DEFAULT 0,
      UNIQUE (pessoa, jogo_de_busca)
    )`);
    // Veio depois, e o banco que já está no ar não a tem.
    const colunas = this.#sql<{ name: string }>('PRAGMA table_info(reviews)');
    if (!colunas.some(({ name }) => name === 'platina')) {
      this.#sql('ALTER TABLE reviews ADD COLUMN platina INTEGER NOT NULL DEFAULT 0');
    }
    this.#sql('CREATE INDEX IF NOT EXISTS reviews_do_jogo ON reviews (jogo_de_busca)');
    this.#sql('CREATE INDEX IF NOT EXISTS reviews_em_ordem ON reviews (destaque, escrita)');
    this.#sql(`CREATE TABLE IF NOT EXISTS uteis (
      review TEXT NOT NULL REFERENCES reviews (id),
      quem TEXT NOT NULL REFERENCES pessoas (id),
      PRIMARY KEY (review, quem)
    )`);
    // `vista` quando quem criou o app já decidiu. A linha fica, para a review
    // continuar escondida de quem a denunciou.
    this.#sql(`CREATE TABLE IF NOT EXISTS denuncias (
      review TEXT NOT NULL REFERENCES reviews (id),
      quem TEXT NOT NULL REFERENCES pessoas (id),
      motivo TEXT NOT NULL,
      vista INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (review, quem)
    )`);
    // `bloqueada` é o id da pessoa ou, se ela apagou a conta, a marca dela.
    this.#sql(`CREATE TABLE IF NOT EXISTS bloqueios (
      quem TEXT NOT NULL REFERENCES pessoas (id),
      bloqueada TEXT NOT NULL,
      PRIMARY KEY (quem, bloqueada)
    )`);
    this.#sql('CREATE INDEX IF NOT EXISTS bloqueios_recebidos ON bloqueios (bloqueada)');
    // As sessões que pararam de valer antes do prazo: uma só, pela chave dela, ou
    // todas as de uma conta apagada, pela marca. Somem quando venceriam sozinhas.
    this.#sql(`CREATE TABLE IF NOT EXISTS encerradas (
      qual TEXT PRIMARY KEY,
      emitidas_ate INTEGER NOT NULL,
      vence INTEGER NOT NULL
    )`);
  }

  /** A pessoa saiu desta sessão ou apagou a conta depois de entrar nela. */
  encerrada({ chave, marca, emitida }: Sessao): boolean {
    const linhas = this.#sql(
      'SELECT 1 FROM encerradas WHERE qual IN (?, ?) AND emitidas_ate >= ?',
      chave,
      marca,
      emitida,
    );
    return linhas.length > 0;
  }

  encerrar({ chave, emitida }: Sessao): void {
    this.#encerrar(chave, emitida);
  }

  /**
   * Apaga tudo o que é da pessoa e encerra as sessões dela em todos os celulares.
   *
   * Quem a tinha bloqueado continua protegido se ela voltar: no lugar do id fica a
   * marca, que não diz de quem é.
   */
  apagar({ conta, marca }: Sessao): void {
    const eu = this.#quem(conta);
    if (eu) {
      this.#sql('UPDATE bloqueios SET bloqueada = ? WHERE bloqueada = ?', marca, eu.id);
      this.#sql('DELETE FROM bloqueios WHERE quem = ?', eu.id);
      this.#sql('DELETE FROM amizades WHERE quem_pediu = ?1 OR quem_recebeu = ?1', eu.id);
      for (const tabela of ['uteis', 'denuncias']) {
        this.#sql(
          `DELETE FROM ${tabela}
          WHERE quem = ?1 OR review IN (SELECT id FROM reviews WHERE pessoa = ?1)`,
          eu.id,
        );
      }
      this.#sql('DELETE FROM reviews WHERE pessoa = ?', eu.id);
      this.#sql('DELETE FROM guardados WHERE pessoa = ?', eu.id);
      this.#sql('DELETE FROM pessoas WHERE id = ?', eu.id);
    }
    this.#encerrar(marca, agora());
  }

  #encerrar(qual: string, emitidasAte: number): void {
    this.#sql('DELETE FROM encerradas WHERE vence < ?', agora());
    this.#sql(
      'INSERT OR REPLACE INTO encerradas (qual, emitidas_ate, vence) VALUES (?, ?, ?)',
      qual,
      emitidasAte,
      agora() + VALIDADE_DA_SESSAO,
    );
  }

  /** Cria a pessoa na primeira vez. Depois, só atualiza o resumo dela. */
  salvar(sessao: Sessao, { nome, foto, pontos, conquistas, casos }: Resumo): void {
    // Ler a Steam demora, e a pessoa pode ter apagado a conta nesse meio-tempo.
    if (this.encerrada(sessao)) return;
    const { conta, marca } = sessao;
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
    // Se a pessoa voltou depois de apagar a conta, quem a bloqueou não a vê.
    const { id } = this.#quem(conta)!;
    this.#sql('UPDATE bloqueios SET bloqueada = ? WHERE bloqueada = ?', id, marca);
  }

  /**
   * Amigos e pedidos, dos dois lados, e quem a pessoa bloqueou. Nulo se ela ainda
   * não foi salva.
   */
  amigos(conta: string): { publico: boolean; pessoas: Pessoa[]; bloqueados: Pessoa[] } | null {
    const eu = this.#quem(conta);
    if (!eu) return null;
    const pessoas = this.#pessoas(
      `FROM amizades a
      JOIN pessoas p ON p.id = iif(a.quem_pediu = ?1, a.quem_recebeu, a.quem_pediu)
      WHERE a.quem_pediu = ?1 OR a.quem_recebeu = ?1
      ORDER BY p.nome_de_busca`,
      eu.id,
    );
    const bloqueados = this.#pessoas(
      `FROM bloqueios b
      JOIN pessoas p ON p.id = b.bloqueada ${COM_AMIZADE}
      WHERE b.quem = ?1
      ORDER BY p.nome_de_busca`,
      eu.id,
    );
    return { publico: eu.publico === 1, pessoas, bloqueados };
  }

  /**
   * Quem tem `nome` no nome, com os mais parecidos primeiro. Nulo se quem pergunta
   * ainda não foi salvo: sem o id não dá para saber quem o bloqueou.
   */
  buscar(conta: string, nome: string): Pessoa[] | null {
    const eu = this.#quem(conta);
    if (!eu) return null;
    return this.#pessoas(
      `FROM pessoas p ${COM_AMIZADE}
      WHERE instr(p.nome_de_busca, ?2) > 0 AND p.id <> ?1 AND ${SEM_BLOQUEIO}
      ORDER BY p.nome_de_busca <> ?2, instr(p.nome_de_busca, ?2) <> 1, p.pontos DESC
      LIMIT ${RESULTADOS}`,
      eu.id,
      paraBusca(nome),
    );
  }

  /** Nulo se `id` não existe, é de quem pergunta ou um dos dois bloqueou o outro. */
  pessoa(conta: string, id: string): Pessoa | null {
    const eu = this.#quem(conta);
    if (!eu) return null;
    const [pessoa] = this.#pessoas(
      `FROM pessoas p ${COM_AMIZADE} WHERE p.id = ?2 AND p.id <> ?1 AND ${SEM_BLOQUEIO}`,
      eu.id,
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
    return { steam, guardado: this.#copia(id) };
  }

  /** Pede amizade ou, se a outra pessoa já tinha pedido, aceita. */
  adicionar(conta: string, id: string): Pessoa | 'pedidos demais' | null {
    const eu = this.#quem(conta);
    const outra = this.pessoa(conta, id);
    if (!eu || !outra) return null;
    if (outra.relacao === 'nenhuma') {
      const [enviados] = this.#sql<{ quantos: number }>(
        'SELECT count(*) AS quantos FROM amizades WHERE quem_pediu = ? AND aceita = 0',
        eu.id,
      );
      if (enviados!.quantos >= PEDIDOS_SEM_RESPOSTA) return 'pedidos demais';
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
    this.#separar(eu.id, id);
    return this.pessoa(conta, id);
  }

  /**
   * Desfaz a amizade, e os dois deixam de se achar no app. Falso se `id` não existe
   * ou é de quem pede.
   */
  bloquear(conta: string, id: string): boolean {
    const eu = this.#quem(conta);
    const existe = this.#sql('SELECT 1 FROM pessoas WHERE id = ?', id).length > 0;
    if (!eu || !existe || id === eu.id) return false;
    this.#separar(eu.id, id);
    this.#sql('INSERT OR IGNORE INTO bloqueios (quem, bloqueada) VALUES (?, ?)', eu.id, id);
    return true;
  }

  desbloquear(conta: string, id: string): void {
    const eu = this.#quem(conta);
    if (eu) this.#sql('DELETE FROM bloqueios WHERE quem = ? AND bloqueada = ?', eu.id, id);
  }

  #separar(uma: string, outra: string): void {
    this.#sql(
      `DELETE FROM amizades
      WHERE (quem_pediu = ?1 AND quem_recebeu = ?2) OR (quem_pediu = ?2 AND quem_recebeu = ?1)`,
      uma,
      outra,
    );
  }

  /** Mostrar os jogos a todos ou só aos amigos. Falso se a pessoa ainda não foi salva. */
  publicar(conta: string, publico: boolean): boolean {
    if (!this.#quem(conta)) return false;
    this.#sql('UPDATE pessoas SET publico = ? WHERE steam = ?', publico ? 1 : 0, conta);
    return true;
  }

  /** O que a pessoa fez no app, no formato que o app mandou. */
  guardado(conta: string): { dados: string | null } & Situacao {
    return { dados: this.#copia(this.#quem(conta)?.id ?? ''), ...this.situacao(conta) };
  }

  situacao(conta: string): Situacao {
    const id = this.#quem(conta)?.id ?? '';
    const { mudaram, sobraram } = this.#porPublicar(id);
    const tiradas = this.#sql<{ jogo: string }>(
      "SELECT jogo FROM reviews WHERE pessoa = ? AND tirada = 1 AND texto <> ''",
      id,
    );
    return {
      publicado: mudaram.length === 0 && sobraram.length === 0,
      foraDoAr: tiradas.map((r) => r.jogo),
    };
  }

  /**
   * Troca a cópia inteira. Com `publicar`, tira do ar as reviews que a pessoa
   * apagou e devolve as que mudaram, para conferir na Steam e mandar para
   * [porNoAr]. Nulo se a pessoa ainda não foi salva.
   */
  guardar(conta: string, dados: string, publicar: boolean): ReviewDaCopia[] | null {
    const eu = this.#quem(conta);
    if (!eu) return null;
    this.#sql('INSERT OR REPLACE INTO guardados (pessoa, dados) VALUES (?, ?)', eu.id, dados);
    if (!publicar) return [];
    const { mudaram, sobraram } = this.#porPublicar(eu.id);
    for (const review of sobraram) this.#tirarReview(review);
    return mudaram;
  }

  /** Põe as reviews no ar. Quem edita uma não perde o lugar dela nem os úteis. */
  porNoAr(conta: string, reviews: ReviewConferida[]): void {
    const eu = this.#quem(conta);
    if (!eu) return;
    // Ler a Steam demora, e a pessoa pode ter mudado a review nesse meio-tempo.
    const esperadas = new Set(this.#porPublicar(eu.id).mudaram.map((r) => r.origem));
    // Do fim para o começo: o app manda as mais novas primeiro.
    for (const r of reviews.filter((r) => esperadas.has(r.origem)).toReversed()) {
      this.#sql(
        `INSERT INTO reviews (id, pessoa, jogo, jogo_de_busca, plataforma, nota, texto, spoiler,
          destaque, capa, minutos, ganhas, total, platina, origem, escrita)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT (pessoa, jogo_de_busca) DO UPDATE SET
          jogo = excluded.jogo,
          plataforma = excluded.plataforma,
          nota = excluded.nota,
          texto = excluded.texto,
          spoiler = excluded.spoiler,
          destaque = excluded.destaque,
          capa = excluded.capa,
          minutos = excluded.minutos,
          ganhas = excluded.ganhas,
          total = excluded.total,
          platina = excluded.platina,
          origem = excluded.origem`,
        crypto.randomUUID(),
        eu.id,
        r.jogo,
        paraBusca(r.jogo),
        r.plataforma,
        r.nota,
        r.texto,
        r.spoiler ? 1 : 0,
        r.destaque ? 1 : 0,
        r.capa,
        r.minutos,
        r.ganhas,
        r.total,
        r.platina ? 1 : 0,
        r.origem,
        Date.now(),
      );
    }
  }

  /**
   * As reviews dos outros, com as destacadas primeiro e depois as mais novas. As
   * de quem pergunta não vêm, porque já estão no celular dela.
   *
   * Com `jogo`, só as dele, mais a média e quantas são, contando a de quem
   * pergunta.
   */
  reviews(
    conta: string,
    { jogo, pular }: { jogo: string | null; pular: number },
  ): { reviews: Review[]; temMais: boolean; media: number | null; quantas: number | null } | null {
    const eu = this.#quem(conta)?.id;
    if (!eu) return null;
    const daqui = `FROM reviews r JOIN pessoas p ON p.id = r.pessoa
      WHERE ${NO_AR} ${jogo === null ? '' : 'AND r.jogo_de_busca = ?2'}
        AND NOT EXISTS (SELECT 1 FROM denuncias WHERE review = r.id AND quem = ?1)`;
    const doJogo = paraBusca(jogo ?? '');
    const linhas = this.#sql<LinhaDeReview>(
      `SELECT ${CAMPOS_DA_REVIEW} ${daqui} AND p.id <> ?1
      ORDER BY r.destaque DESC, r.escrita DESC, r.rowid DESC
      LIMIT ${REVIEWS_POR_VEZ + 1} OFFSET ?3`,
      eu,
      doJogo,
      pular,
    );
    const [soma] =
      jogo === null
        ? []
        : this.#sql<{ media: number | null; quantas: number }>(
            `SELECT avg(r.nota) AS media, count(*) AS quantas ${daqui}`,
            eu,
            doJogo,
          );
    return {
      reviews: linhas.slice(0, REVIEWS_POR_VEZ).map(paraReview),
      temMais: linhas.length > REVIEWS_POR_VEZ,
      media: soma?.media ?? null,
      quantas: soma?.quantas ?? null,
    };
  }

  /** Falso se a review não existe, é de quem pede ou um dos dois bloqueou o outro. */
  acharUtil(conta: string, review: string, util: boolean): boolean {
    const eu = this.#quem(conta);
    if (!eu || !this.#podeVer(eu.id, review)) return false;
    this.#sql(
      util
        ? 'INSERT OR IGNORE INTO uteis (review, quem) VALUES (?, ?)'
        : 'DELETE FROM uteis WHERE review = ? AND quem = ?',
      review,
      eu.id,
    );
    return true;
  }

  /**
   * Esconde a review de quem denunciou e a põe na lista de quem criou o app.
   * Falso se a pessoa não pode vê-la.
   */
  denunciar(conta: string, review: string, motivo: string): boolean {
    const eu = this.#quem(conta);
    if (!eu || !this.#podeVer(eu.id, review)) return false;
    this.#sql(
      'INSERT OR IGNORE INTO denuncias (review, quem, motivo) VALUES (?, ?, ?)',
      review,
      eu.id,
      motivo,
    );
    return true;
  }

  /**
   * O que quem criou o app precisa olhar, com as mais denunciadas primeiro, e
   * depois o que já tirou do ar. Aqui bloqueio não conta: senão, bastaria
   * bloquear essa pessoa para escapar.
   */
  denuncias(conta: string): Denuncia[] {
    const linhas = this.#sql<LinhaDeReview & { tirada: number; motivos: string | null }>(
      `SELECT ${CAMPOS_DA_REVIEW}, r.tirada, group_concat(d.motivo) AS motivos
      FROM reviews r
      JOIN pessoas p ON p.id = r.pessoa
      LEFT JOIN denuncias d ON d.review = r.id
      WHERE r.texto <> ''
      GROUP BY r.id
      HAVING r.tirada = 1 OR sum(d.vista = 0) > 0
      ORDER BY r.tirada, count(d.quem) DESC, r.escrita DESC
      LIMIT ${DENUNCIAS_POR_VEZ}`,
      this.#quem(conta)?.id ?? '',
    );
    return linhas.map(({ tirada, motivos, ...linha }) => {
      const dados = motivos?.split(',') ?? [];
      return {
        review: paraReview(linha),
        motivos: Object.fromEntries(
          MOTIVOS.filter((m) => dados.includes(m)).map((m) => [m, dados.filter((d) => d === m).length]),
        ),
        tirada: tirada === 1,
      };
    });
  }

  /**
   * Tira a review do ar, ou a deixa ou põe de volta. Falso se ela não existe ou o
   * autor já a apagou: a linha vazia que sobra não pode voltar ao ar.
   */
  julgar(review: string, tirar: boolean): boolean {
    const existe = this.#sql("SELECT 1 FROM reviews WHERE id = ? AND texto <> ''", review);
    if (existe.length === 0) return false;
    this.#sql('UPDATE reviews SET tirada = ? WHERE id = ?', tirar ? 1 : 0, review);
    this.#sql('UPDATE denuncias SET vista = 1 WHERE review = ?', review);
    return true;
  }

  /** A review é de outra pessoa e está no ar para `eu`, mesmo que já denunciada. */
  #podeVer(eu: string, review: string): boolean {
    const linhas = this.#sql(
      `SELECT 1 FROM reviews r JOIN pessoas p ON p.id = r.pessoa
      WHERE r.id = ?2 AND p.id <> ?1 AND ${NO_AR}`,
      eu,
      review,
    );
    return linhas.length > 0;
  }

  #copia(id: string): string | null {
    const [linha] = this.#sql<{ dados: string }>('SELECT dados FROM guardados WHERE pessoa = ?', id);
    return linha?.dados ?? null;
  }

  /**
   * A diferença entre a cópia da pessoa e o que todo mundo vê: as reviews novas ou
   * mudadas e os ids das que ela apagou.
   */
  #porPublicar(id: string): { mudaram: ReviewDaCopia[]; sobraram: string[] } {
    const daCopia = new Map(reviewsDaCopia(this.#copia(id)).map((r) => [paraBusca(r.jogo), r]));
    const noAr = this.#sql<{ id: string; jogo_de_busca: string; origem: string }>(
      'SELECT id, jogo_de_busca, origem FROM reviews WHERE pessoa = ?',
      id,
    );
    const iguais = new Set(
      noAr.filter((r) => daCopia.get(r.jogo_de_busca)?.origem === r.origem).map((r) => r.jogo_de_busca),
    );
    return {
      mudaram: [...daCopia].filter(([jogo]) => !iguais.has(jogo)).map(([, review]) => review),
      // Sem origem, é uma que já foi esvaziada por [#tirarReview].
      sobraram: noAr.filter((r) => r.origem && !daCopia.has(r.jogo_de_busca)).map((r) => r.id),
    };
  }

  /**
   * A pessoa apagou a review. Se ela tinha sido tirada do ar, sobra a linha sem o
   * texto, para a proibição não sumir escrevendo de novo sobre o mesmo jogo.
   */
  #tirarReview(id: string): void {
    this.#sql('DELETE FROM uteis WHERE review = ?', id);
    this.#sql("UPDATE reviews SET texto = '', origem = '' WHERE id = ? AND tirada = 1", id);
    this.#sql(
      'DELETE FROM denuncias WHERE review IN (SELECT id FROM reviews WHERE id = ? AND tirada = 0)',
      id,
    );
    this.#sql('DELETE FROM reviews WHERE id = ? AND tirada = 0', id);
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

type LinhaDeReview = Omit<Review, 'autor' | 'spoiler' | 'destaque' | 'platina' | 'acheiUtil'> &
  Pick<Pessoa, 'nome' | 'foto' | 'pontos'> & {
    autor: string;
    spoiler: number;
    destaque: number;
    platina: number;
    acheiUtil: number;
  };

const COM_AMIZADE = `LEFT JOIN amizades a
  ON (a.quem_pediu = ?1 AND a.quem_recebeu = p.id)
  OR (a.quem_recebeu = ?1 AND a.quem_pediu = p.id)`;

/** Nenhum dos dois bloqueou o outro. */
const SEM_BLOQUEIO = `NOT EXISTS (
  SELECT 1 FROM bloqueios
  WHERE (quem = ?1 AND bloqueada = p.id) OR (quem = p.id AND bloqueada = ?1)
)`;

/** A review `r`, de `p`, aparece para `?1`. */
const NO_AR = `r.tirada = 0 AND ${SEM_BLOQUEIO}`;

/** O que uma [LinhaDeReview] tem, com `r` e `p` como em [NO_AR]. */
const CAMPOS_DA_REVIEW = `r.id, r.jogo, r.plataforma, r.nota, r.texto, r.spoiler, r.destaque,
  r.capa, r.minutos, r.ganhas, r.total, r.platina, r.escrita, p.id AS autor, p.nome, p.foto, p.pontos,
  (SELECT count(*) FROM uteis WHERE review = r.id) AS uteis,
  EXISTS (SELECT 1 FROM uteis WHERE review = r.id AND quem = ?1) AS acheiUtil`;

const paraReview = ({
  autor,
  nome,
  foto,
  pontos,
  spoiler,
  destaque,
  platina,
  acheiUtil,
  ...review
}: LinhaDeReview): Review => ({
  ...review,
  spoiler: spoiler === 1,
  destaque: destaque === 1,
  platina: platina === 1,
  acheiUtil: acheiUtil === 1,
  autor: { id: autor, nome, foto, pontos },
});

export const motivoValido = (motivo: unknown): motivo is string =>
  typeof motivo === 'string' && MOTIVOS.includes(motivo);

/** Sem acentos nem maiúsculas, para "teo" achar "Téo". */
export const paraBusca = (texto: string) =>
  texto.normalize('NFD').replace(/\p{M}/gu, '').trim().toLowerCase();
