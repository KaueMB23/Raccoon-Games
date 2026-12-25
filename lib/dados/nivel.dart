import 'package:flutter/foundation.dart';

/// Nível único do app, calculado pelos pontos de todas as contas.
///
/// Todo mundo começa no nível 1. Até o nível [virada], cada nível custa [passo]
/// pontos a mais que o anterior. Depois, só [passoDepois] a mais, para os níveis
/// altos continuarem possíveis.
@immutable
class Nivel {
  const Nivel._(this.numero, this.pontosNoNivel);

  factory Nivel.dosPontos(int pontos) {
    var numero = 1;
    var resto = pontos;
    while (resto >= custoDoNivel(numero)) {
      resto -= custoDoNivel(numero);
      numero++;
    }
    return Nivel._(numero, resto);
  }

  /// O máximo que um jogo soma, para ninguém subir só com jogos de conquista
  /// fácil. Quem aplica é o servidor, com o mesmo valor em raridade.ts.
  static const limitePorJogo = 3000;

  static const passo = 36;
  static const virada = 30;
  static const passoDepois = 2;

  /// Pontos para ir de [numero] ao nível seguinte.
  static int custoDoNivel(int numero) => numero <= virada
      ? passo * numero
      : passo * virada + passoDepois * (numero - virada);

  final int numero;

  /// Pontos já feitos dentro do nível atual.
  final int pontosNoNivel;

  int get custo => custoDoNivel(numero);
  int get faltam => custo - pontosNoNivel;
  double get progresso => pontosNoNivel / custo;
}
