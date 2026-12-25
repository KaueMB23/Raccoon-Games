import 'package:flutter/foundation.dart';

/// Nível único do app, calculado pelos pontos de todas as contas.
///
/// Ir do nível N ao N+1 custa 36 x N pontos. Todo mundo começa no nível 1.
@immutable
class Nivel {
  const Nivel._(this.numero, this.pontosNoNivel);

  factory Nivel.dosPontos(int pontos) {
    var numero = 1;
    var resto = pontos;
    while (resto >= passo * numero) {
      resto -= passo * numero;
      numero++;
    }
    return Nivel._(numero, resto);
  }

  static const passo = 36;

  final int numero;

  /// Pontos já feitos dentro do nível atual.
  final int pontosNoNivel;

  int get custo => passo * numero;
  int get faltam => custo - pontosNoNivel;
  double get progresso => pontosNoNivel / custo;
}
