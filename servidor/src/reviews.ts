import { lerJogosChamados, nomeSolto } from './biblioteca.ts';
import type { ContaXbox } from './conta_xbox.ts';
import { ErroDoApp } from './erros.ts';
import type { ReviewDaCopia } from './guardado.ts';
import { paraBusca, type Pessoas, type ReviewConferida } from './pessoas.ts';
import type { Steam } from './steam.ts';

/**
 * Mostra a todo mundo as reviews que `conta` acabou de escrever ou mudar. As
 * conquistas de cada uma são as que a Steam informa agora, ou as da última leitura
 * do Xbox. Se a Steam não responder, nada vai ao ar: a cópia continua guardada, e
 * o app manda de novo depois.
 */
export async function publicar(
  reviews: ReviewDaCopia[],
  { conta, criador, steam, pessoas, xbox }: {
    conta: string;
    criador: boolean;
    steam: Steam;
    pessoas: DurableObjectStub<Pessoas>;
    xbox: DurableObjectStub<ContaXbox>;
  },
): Promise<void> {
  if (reviews.length === 0) return;
  try {
    const conferidas = await conferir(steam, xbox, conta, reviews);
    await pessoas.porNoAr(
      conta,
      conferidas.map((review) => ({ ...review, destaque: review.destaque && criador })),
    );
  } catch (erro) {
    console.error('publicar reviews', erro);
  }
}

/**
 * Junta a cada review o que a loja sabe do jogo. O app conhece os jogos pelo nome
 * que veio dela, então é por ele que se acha o jogo aqui.
 */
async function conferir(
  steam: Steam,
  xbox: DurableObjectStub<ContaXbox>,
  conta: string,
  reviews: ReviewDaCopia[],
): Promise<ReviewConferida[]> {
  const naSteam = reviews.filter((r) => r.plataforma === 'steam');
  const nomes = new Set(naSteam.map((r) => paraBusca(r.jogo)));
  const jogos = nomes.size > 0 ? await lerJogosChamados(steam, conta, nomes).catch(semOsPrivados) : [];
  // Com nomes repetidos, fica o jogo aberto há menos tempo, que vem primeiro.
  const porNome = new Map(jogos.reverse().map((jogo) => [paraBusca(jogo.nome), jogo]));
  const doXbox = reviews.some((r) => r.plataforma === 'xbox') ? await xbox.guardada() : null;
  return reviews.map((review) => {
    const jogo =
      review.plataforma === 'xbox'
        ? // Um jogo que a pessoa também tem na Steam fica no app com o nome de lá.
          doXbox?.jogos.find((j) => nomeSolto(j.nome) === nomeSolto(review.jogo))
        : naSteam.includes(review)
          ? porNome.get(paraBusca(review.jogo))
          : undefined;
    const comConquistas = jogo !== undefined && jogo.total > 0;
    return {
      ...review,
      capa: jogo?.capa ?? null,
      minutos: jogo?.minutos ?? null,
      ganhas: comConquistas ? jogo.conquistas.length : null,
      total: comConquistas ? jogo.total : null,
    };
  });
}

/** Com o perfil fechado na Steam, a review sai sem as conquistas. */
function semOsPrivados(erro: unknown): [] {
  if (erro instanceof ErroDoApp && erro.codigo === 'perfil_privado') return [];
  throw erro;
}
