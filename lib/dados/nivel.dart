import 'dart:math';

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

  Rank get rank => Rank.doNivel(numero);

  int get custo => custoDoNivel(numero);
  int get faltam => custo - pontosNoNivel;
  double get progresso => pontosNoNivel / custo;
}

/// Título de quem está no nível. Muda a cada [niveis] níveis, até a [lenda].
enum Rank {
  filhote('Filhote'),
  farejador('Farejador'),
  explorador('Explorador'),
  rastreador('Rastreador'),
  detetive('Detetive'),
  veterano('Veterano'),
  mestre('Mestre'),
  lenda('Lenda');

  const Rank(this.nome);

  factory Rank.doNivel(int nivel) =>
      values[min(nivel ~/ niveis, values.length - 1)];

  static const niveis = 20;

  final String nome;

  /// O primeiro nível deste rank.
  int get comeco => max(1, index * niveis);

  /// Nulo na [lenda], que não acaba.
  Rank? get proximo => this == lenda ? null : values[index + 1];

  /// "20 a 39".
  String get faixa => switch (proximo) {
    final proximo? => '$comeco a ${proximo.comeco - 1}',
    null => '$comeco ou mais',
  };
}
