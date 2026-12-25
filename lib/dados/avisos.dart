import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'modelos.dart';
import 'novidades.dart';
import 'repositorio.dart';

/// Quem põe os avisos na tela do celular.
abstract interface class Notificador {
  /// Prepara os avisos e devolve o que abriu o app, se foi um deles. [aoTocar]
  /// recebe os que forem tocados com o app já aberto.
  Future<TipoDeAviso?> abrir(ValueChanged<TipoDeAviso> aoTocar);

  /// A pessoa deixa este app mandar avisos.
  Future<bool> permitido();

  /// O Android só pergunta em versões novas e por no máximo duas vezes.
  Future<void> pedirPermissao();
  Future<void> abrirAjustes();

  Future<void> mostrar(Aviso aviso);

  /// Tira da tela os avisos que ainda estão nela.
  Future<void> limpar();
}

/// Os avisos de conquista, nível e promoção.
///
/// Não há servidor mandando: o próprio celular lê a conta, com o app aberto ou de
/// tempos em tempos com ele fechado, e avisa do que mudou desde a última leitura.
class Avisos extends ChangeNotifier {
  Avisos(this._preferencias, this._notificador);

  static const _chaveDoVisto = 'avisos_ja_vistos';
  static const _chaveDoPedido = 'avisos_pediu_permissao';
  static String _chaveDe(TipoDeAviso tipo) => 'avisar_${tipo.name}';

  final SharedPreferencesAsync _preferencias;
  final Notificador _notificador;

  final _desligados = <TipoDeAviso>{};
  final _toques = StreamController<TipoDeAviso>.broadcast();
  bool _bloqueados = false;

  /// Avisos tocados com o app já aberto.
  Stream<TipoDeAviso> get toques => _toques.stream;

  /// Os ajustes do Android não deixam este app avisar.
  bool get bloqueados => _bloqueados;

  bool ligado(TipoDeAviso tipo) => !_desligados.contains(tipo);

  /// Lê as escolhas da pessoa. Devolve o aviso que abriu o app, se foi um.
  Future<TipoDeAviso?> abrir() async {
    for (final tipo in TipoDeAviso.values) {
      if (await _preferencias.getBool(_chaveDe(tipo)) == false) {
        _desligados.add(tipo);
      }
    }
    try {
      final tocado = await _notificador.abrir(_toques.add);
      _bloqueados = !await _notificador.permitido();
      return tocado;
    } on Exception catch (erro) {
      // Sem os avisos, o resto do app ainda serve.
      debugPrint('Avisos: $erro');
      _bloqueados = true;
      return null;
    }
  }

  void ligar(TipoDeAviso tipo, bool ligado) {
    ligado ? _desligados.remove(tipo) : _desligados.add(tipo);
    unawaited(_preferencias.setBool(_chaveDe(tipo), ligado));
    notifyListeners();
  }

  /// A pessoa pode ter mudado a permissão nos ajustes do Android.
  Future<void> verPermissao() async {
    final bloqueados = !await _notificador.permitido();
    if (bloqueados == _bloqueados) return;
    _bloqueados = bloqueados;
    notifyListeners();
  }

  Future<void> abrirAjustes() => _notificador.abrirAjustes();

  /// Com o app aberto e a conta recém-lida. Na primeira vez, pede antes a
  /// permissão do Android.
  Future<void> receber(Biblioteca biblioteca) async {
    if (await _preferencias.getBool(_chaveDoPedido) == null) {
      await _preferencias.setBool(_chaveDoPedido, true);
      await _notificador.pedirPermissao();
      await verPermissao();
    }
    await _conferir(biblioteca);
  }

  /// Com o app fechado: lê a conta e avisa do que mudou. Se a leitura falhar, fica
  /// para a próxima ronda.
  Future<void> ronda(Repositorio repositorio) async {
    if (_bloqueados || TipoDeAviso.values.every(_desligados.contains)) return;
    if (!await repositorio.temConta()) return;
    final Biblioteca biblioteca;
    try {
      biblioteca = await repositorio.carregar();
    } on ErroDeDados {
      return;
    }
    // A pessoa pode ter saído da conta enquanto a resposta vinha.
    if (await repositorio.temConta()) await _conferir(biblioteca);
  }

  Future<void> _conferir(Biblioteca biblioteca) async {
    final (avisos, visto) = procurarNovidades(
      biblioteca,
      await _lerVisto(),
      agora: DateTime.now(),
    );
    await _preferencias.setString(_chaveDoVisto, jsonEncode(visto.paraJson()));
    if (!await _notificador.permitido()) return;
    for (final aviso in avisos) {
      if (ligado(aviso.tipo)) await _notificador.mostrar(aviso);
    }
  }

  Future<JaVisto?> _lerVisto() async {
    final texto = await _preferencias.getString(_chaveDoVisto);
    if (texto == null) return null;
    try {
      return JaVisto.deJson(jsonDecode(texto) as Map);
    } on Object {
      // Ilegível, vale como a primeira leitura.
      return null;
    }
  }

  /// Ao sair da conta. As escolhas da pessoa ficam, porque são do celular.
  Future<void> esquecer() async {
    await _preferencias.remove(_chaveDoVisto);
    await _notificador.limpar();
  }

  @override
  void dispose() {
    unawaited(_toques.close());
    super.dispose();
  }
}
