import 'package:flutter/foundation.dart';
import 'package:raccoon_games/dados/avisos.dart';
import 'package:raccoon_games/dados/novidades.dart';

/// Guarda os avisos em vez de mostrar na tela do celular.
class NotificadorFalso implements Notificador {
  bool deixa = true;

  /// O que a pessoa responde quando o Android pergunta.
  bool resposta = true;
  int perguntas = 0;
  int idasAosAjustes = 0;
  TipoDeAviso? abriuOApp;
  final naTela = <Aviso>[];
  late ValueChanged<TipoDeAviso> tocar;

  List<String> get titulos => [for (final aviso in naTela) aviso.titulo];

  @override
  Future<TipoDeAviso?> abrir(ValueChanged<TipoDeAviso> aoTocar) async {
    tocar = aoTocar;
    return abriuOApp;
  }

  @override
  Future<bool> permitido() async => deixa;

  @override
  Future<void> pedirPermissao() async {
    perguntas++;
    deixa = resposta;
  }

  @override
  Future<void> abrirAjustes() async => idasAosAjustes++;

  @override
  Future<void> mostrar(Aviso aviso) async => naTela.add(aviso);

  @override
  Future<void> limpar() async => naTela.clear();
}
