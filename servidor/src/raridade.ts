/** Mesmas faixas e pontos de `Raridade` em lib/dados/modelos.dart. */
export const PONTOS = { ultraRara: 150, rara: 60, incomum: 25, comum: 10 } as const;

export type Raridade = keyof typeof PONTOS;

/**
 * O máximo que um jogo soma no nível. Sem ele, um jogo feito só para dar
 * conquistas valeria mais que dezenas de jogos de verdade. Completar um jogo
 * comum fica abaixo disso. O mesmo valor está em lib/dados/nivel.dart.
 */
export const LIMITE_POR_JOGO = 3000;

export function raridadeDe(porcento: number): Raridade {
  if (porcento <= 5) return 'ultraRara';
  if (porcento <= 20) return 'rara';
  if (porcento <= 50) return 'incomum';
  return 'comum';
}

export const somar = (conquistas: { raridade: Raridade }[]) =>
  conquistas.reduce((soma, { raridade }) => soma + PONTOS[raridade], 0);
