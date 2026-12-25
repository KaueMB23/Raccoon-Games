import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raccoon_games/dados/atualizacao.dart';
import 'package:raccoon_games/dados/repositorio.dart';

import 'github_falso.dart';

Matcher _erro(String trecho) => throwsA(
  isA<ErroDeDados>().having((e) => e.mensagem, 'mensagem', contains(trecho)),
);

void main() {
  test('o versao.json descreve o APK publicado', () {
    final apk = File('apk/raccoon-games.apk');
    final publicada = VersaoPublicada.doJson(
      jsonDecode(File('apk/versao.json').readAsStringSync()) as Map,
    );
    expect(publicada.tamanho, apk.lengthSync());
    expect(publicada.sha256, '${sha256.convert(apk.readAsBytesSync())}');
  });

  test('só avisa de versão mais nova e limpa o que sobrou', () async {
    final github = GitHubFalso();
    final atualizador = github.atualizador();
    github.pasta.createSync();
    await atualizador.procurar();
    expect(atualizador.nova, isNull);
    expect(github.pasta.existsSync(), isFalse);

    github.numero = 6;
    await atualizador.procurar();
    expect(atualizador.nova?.nome, '0.4.0');

    // Sem internet, o aviso que já estava na tela continua.
    github.semInternet = true;
    await atualizador.procurar();
    expect(atualizador.nova?.nome, '0.4.0');
  });

  test('baixa, confere e aproveita o que já baixou', () async {
    final github = GitHubFalso(numero: 6);
    final atualizador = github.atualizador();
    await atualizador.procurar();
    await atualizador.atualizar();
    expect(github.instalados.single.readAsBytesSync(), GitHubFalso.apk);
    expect(atualizador.baixado, isNull);

    // A pessoa desistiu na tela do Android e tocou de novo.
    await atualizador.atualizar();
    expect(github.instalados, hasLength(2));
    expect(github.pedidos, ['versao.json', 'raccoon-games.apk']);
  });

  test('não instala o que não chegou certo', () async {
    final github = GitHubFalso(numero: 6)..sha = 'outro';
    final atualizador = github.atualizador();
    await atualizador.procurar();
    await expectLater(atualizador.atualizar(), _erro('sendo publicada'));

    github.semInternet = true;
    await expectLater(atualizador.atualizar(), _erro('Confira a internet'));
    expect(atualizador.baixado, isNull);
    expect(github.instalados, isEmpty);
  });
}
