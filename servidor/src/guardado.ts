/** As mesmas de `Plataforma` em lib/dados/modelos.dart. */
const PLATAFORMAS = ['steam', 'playstation', 'xbox', 'epic'];

const LETRAS_DO_NOME = 100;

/**
 * Os jogos adicionados à mão, tirados da cópia do que a pessoa fez no app.
 *
 * A cópia vem do celular dela e pode ter qualquer coisa. Aqui só passa o que
 * tem o formato certo, para não quebrar o app de quem visita o perfil.
 */
export function jogosAMao(guardado: string | null): { nome: string; plataformas: string[] }[] {
  const { jogos } = JSON.parse(guardado ?? '{}') as { jogos?: unknown };
  if (!Array.isArray(jogos)) return [];
  return jogos.flatMap((jogo: { nome?: unknown; plataformas?: unknown } | null) => {
    const nome = typeof jogo?.nome === 'string' ? jogo.nome.trim().slice(0, LETRAS_DO_NOME) : '';
    const plataformas = Array.isArray(jogo?.plataformas)
      ? PLATAFORMAS.filter((p) => (jogo.plataformas as unknown[]).includes(p))
      : [];
    return nome && plataformas.length > 0 ? [{ nome, plataformas }] : [];
  });
}
