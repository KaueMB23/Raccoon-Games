import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raccoon_games/dados/atualizacao.dart';

/// Entrega o versao.json e o APK como o GitHub, para um app na versão 5.
class GitHubFalso {
  GitHubFalso({this.numero = 5});

  static final apk = List.generate(1000, (i) => i % 256);

  /// Número da versão publicada.
  int numero;
  String sha = '${sha256.convert(apk)}';
  bool semInternet = false;

  final pedidos = <String>[];

  /// Os arquivos que chegaram à instalação do Android.
  final instalados = <File>[];

  final pasta = Directory(
    '${Directory.systemTemp.createTempSync('raccoon').path}/atualizacao',
  );

  Atualizador atualizador() {
    addTearDown(() => pasta.parent.deleteSync(recursive: true));
    return Atualizador(
      versao: '0.3.2',
      numero: 5,
      pasta: pasta,
      cliente: MockClient.streaming(_responder),
      instalar: (apk) async => instalados.add(File(apk)),
    );
  }

  Future<http.StreamedResponse> _responder(http.BaseRequest pedido, _) async {
    final arquivo = pedido.url.pathSegments.last;
    pedidos.add(arquivo);
    if (semInternet) throw http.ClientException('sem internet');
    return http.StreamedResponse(switch (arquivo) {
      'versao.json' => Stream.value(
        utf8.encode(
          jsonEncode({
            'versao': '0.4.0',
            'numero': numero,
            'tamanho': apk.length,
            'sha256': sha,
          }),
        ),
      ),
      _ => Stream.fromIterable([apk.sublist(0, 500), apk.sublist(500)]),
    }, 200);
  }
}
