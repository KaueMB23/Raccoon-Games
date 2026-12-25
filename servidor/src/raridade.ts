/** Mesmas faixas e pontos de `Raridade` em lib/dados/modelos.dart. */
export const PONTOS = { ultraRara: 150, rara: 60, incomum: 25, comum: 10 } as const;

export type Raridade = keyof typeof PONTOS;

export function raridadeDe(porcento: number): Raridade {
  if (porcento <= 5) return 'ultraRara';
  if (porcento <= 20) return 'rara';
  if (porcento <= 50) return 'incomum';
  return 'comum';
}
