import 'dart:io';

import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'app.dart';
import 'dados/atualizacao.dart';
import 'dados/avisos.dart';
import 'dados/estado.dart';
import 'dados/exemplo.dart';
import 'dados/gaveta.dart';
import 'dados/notificador.dart';
import 'dados/steam.dart';

/// Endereço do servidor do app, escolhido ao gerar o APK. Sem ele, o app abre
/// com os dados de exemplo.
const _servidor = String.fromEnvironment('SERVIDOR');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencias = SharedPreferencesAsync();
  final estado = _servidor.isEmpty
      ? EstadoDoApp(RepositorioExemplo())
      : EstadoDoApp(
          _steam,
          gaveta: Gaveta(preferencias),
          avisos: Avisos(preferencias, NotificadorDoAndroid()),
        );
  // Antes de ler a conta, para o que chegar já respeitar as escolhas da pessoa.
  final avisoTocado = await estado.avisos?.abrir();
  final (jaEntrou, app, temporarios, _) = await (
    preferencias.getBool('ja_entrou'),
    PackageInfo.fromPlatform(),
    getTemporaryDirectory(),
    estado.abrir(),
  ).wait;
  runApp(
    RaccoonGames(
      estado: estado,
      atualizador: Atualizador(
        versao: app.version,
        numero: int.parse(app.buildNumber),
        // A mesma pasta de android/app/src/main/res/xml/atualizacao.xml.
        pasta: Directory('${temporarios.path}/atualizacao'),
      ),
      jaEntrou: jaEntrou ?? false,
      aoEntrarOuSair: (entrou) => preferencias.setBool('ja_entrou', entrou),
      avisoTocado: avisoTocado,
    ),
  );
  if (_servidor.isNotEmpty) await _marcarRondas();
}

RepositorioSteam get _steam =>
    RepositorioSteam(Uri.parse(_servidor), abrirPagina: _abrirPagina);

/// O login termina em com.raccoongames.app://steam, que só este app abre.
Future<String> _abrirPagina(Uri pagina) => FlutterWebAuth2.authenticate(
  url: '$pagina',
  callbackUrlScheme: 'com.raccoongames.app',
);

/// O Android passa a chamar [ronda] mesmo com o app fechado ou depois de o
/// celular reiniciar. Ele escolhe a hora exata, para poupar bateria.
Future<void> _marcarRondas() async {
  // A tela de perfil.dart diz este tempo à pessoa.
  const intervalo = Duration(hours: 3);
  await Workmanager().initialize(ronda);
  await Workmanager().registerPeriodicTask(
    'ronda',
    'ronda',
    frequency: intervalo,
    // Ao abrir, o próprio app já confere.
    initialDelay: intervalo,
    constraints: Constraints(networkType: NetworkType.connected),
    // Mantém o relógio que já estava correndo.
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
  );
}

/// Roda sem tela, em um pedaço do app separado de [main].
@pragma('vm:entry-point')
void ronda() => Workmanager().executeTask((_, _) async {
  final avisos = Avisos(SharedPreferencesAsync(), NotificadorDoAndroid());
  await avisos.abrir();
  await avisos.ronda(_steam);
  return true;
});
