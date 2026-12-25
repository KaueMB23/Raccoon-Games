import 'dart:io';

import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'dados/atualizacao.dart';
import 'dados/estado.dart';
import 'dados/exemplo.dart';
import 'dados/gaveta.dart';
import 'dados/steam.dart';

/// Endereço do servidor do app, escolhido ao gerar o APK. Sem ele, o app abre
/// com os dados de exemplo.
const _servidor = String.fromEnvironment('SERVIDOR');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencias = SharedPreferencesAsync();
  final estado = _servidor.isEmpty
      ? EstadoDoApp(const RepositorioExemplo())
      : EstadoDoApp(
          RepositorioSteam(Uri.parse(_servidor), abrirPagina: _abrirPagina),
          gaveta: Gaveta(preferencias),
        );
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
    ),
  );
}

/// O login termina em com.raccoongames.app://steam, que só este app abre.
Future<String> _abrirPagina(Uri pagina) => FlutterWebAuth2.authenticate(
  url: '$pagina',
  callbackUrlScheme: 'com.raccoongames.app',
);
