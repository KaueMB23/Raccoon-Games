import { paraBusca } from './pessoas.ts';

/** As mesmas de `Plataforma` em lib/dados/modelos.dart. */
const PLATAFORMAS = ['steam', 'playstation', 'xbox', 'epic'];

const LETRAS_DO_NOME = 200;

/** O mesmo limite do campo de texto do app, em lib/telas/escrever_review.dart. */
const LETRAS_DA_REVIEW = 4000;

/** Duas ou mais seguidas. Sem juntar, uma review só ocuparia a lista de todo mundo. */
const LINHAS_VAZIAS = /\n(?:[^\S\n]*\n){2,}/g;

/** Por pessoa, contra spam. Ficam as mais novas, que o app manda primeiro. */
const REVIEWS = 500;

/**
 * Os jogos adicionados à mão, tirados da cópia do que a pessoa fez no app.
 *
 * A cópia vem do celular dela e pode ter qualquer coisa. Aqui só passa o que
 * tem o formato certo, para não quebrar o app de quem visita o perfil.
 */
export function jogosAMao(guardado: string | null): { nome: string; plataformas: string[] }[] {
  return lista(guardado, 'jogos').flatMap((jogo) => {
    const nome = texto(jogo.nome, LETRAS_DO_NOME);
    const plataformas = Array.isArray(jogo.plataformas)
      ? PLATAFORMAS.filter((p) => (jogo.plataformas as unknown[]).includes(p))
      : [];
    return nome && plataformas.length > 0 ? [{ nome, plataformas }] : [];
  });
}

/** Uma review do jeito que a pessoa escreveu, ainda sem conferir as conquistas. */
export interface ReviewDaCopia {
  jogo: string;
  plataforma: string;
  nota: number;
  texto: string;
  spoiler: boolean;
  destaque: boolean;
  /** Tudo o que o app mandou. Se mudar, a review precisa ser publicada de novo. */
  origem: string;
}

/**
 * As reviews da cópia, no máximo uma por jogo e só as que têm o formato certo.
 * Sem a data em `escrita`, a review é de quando o app dizia que ninguém mais a
 * via, e a pessoa ainda não escolheu publicar. As conquistas, as horas e a capa
 * que o app mandou ficam de fora: quem as diz para os outros é a Steam.
 */
export function reviewsDaCopia(guardado: string | null): ReviewDaCopia[] {
  const porJogo = new Map<string, ReviewDaCopia>();
  for (const review of lista(guardado, 'reviews')) {
    const { nota, plataforma } = review;
    const jogo = texto(review.jogo, LETRAS_DO_NOME);
    const escrito = texto(review.texto, LETRAS_DA_REVIEW).replace(LINHAS_VAZIAS, '\n\n');
    const serve =
      paraBusca(jogo) &&
      escrito &&
      typeof nota === 'number' &&
      [1, 2, 3, 4, 5].includes(nota) &&
      typeof plataforma === 'string' &&
      PLATAFORMAS.includes(plataforma) &&
      typeof review.escrita === 'number';
    if (!serve || porJogo.has(paraBusca(jogo))) continue;
    porJogo.set(paraBusca(jogo), {
      jogo,
      plataforma,
      nota,
      texto: escrito,
      spoiler: review.spoiler === true,
      destaque: review.destaque === true,
      origem: JSON.stringify(review),
    });
    if (porJogo.size === REVIEWS) break;
  }
  return [...porJogo.values()];
}

function lista(guardado: string | null, qual: 'jogos' | 'reviews'): Record<string, unknown>[] {
  const itens = (JSON.parse(guardado ?? '{}') as Record<string, unknown>)[qual];
  return Array.isArray(itens) ? itens.filter((item) => typeof item === 'object' && item !== null) : [];
}

/** Vazio se não for um texto. Meia letra, como um emoji cortado, trava o app. */
const texto = (valor: unknown, limite: number) =>
  typeof valor === 'string' ? valor.trim().slice(0, limite).toWellFormed() : '';
