import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'feitos.dart';

/// Como a cópia da conta está em relação ao que há neste celular.
enum Copia {
  /// Este celular ainda não juntou o que tem com o que há na conta.
  nunca,

  /// Há mudanças daqui que ainda não chegaram à conta.
  pendente,

  emDia,
}

/// Guarda neste celular o que a pessoa fez no app, para abrir na hora e não
/// perder nada sem internet.
class Gaveta {
  Gaveta(this._preferencias);

  static const _chave = 'feito_no_app';

  final SharedPreferencesAsync _preferencias;

  Future<void> guardar(Feitos feitos, Copia copia) => _preferencias.setString(
    _chave,
    jsonEncode({...feitos.paraJson(), 'copia': copia.name}),
  );

  /// Se o que foi guardado não puder ser lido, o app abre sem ele em vez de
  /// travar.
  Future<(Feitos, Copia)> abrir() async {
    final texto = await _preferencias.getString(_chave);
    if (texto == null) return (const Feitos(), Copia.nunca);
    try {
      final dados = jsonDecode(texto) as Map;
      // Até a versão 0.4.1 não havia cópia na conta.
      final copia = dados['copia'] as String? ?? Copia.nunca.name;
      return (Feitos.deJson(dados), Copia.values.byName(copia));
    } on Object {
      return (const Feitos(), Copia.nunca);
    }
  }
}
