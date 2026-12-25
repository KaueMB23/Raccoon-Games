import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'repositorio.dart';

/// Onde fica sempre a versão mais nova: o APK e o versao.json que o descreve.
/// Os aplicativos já instalados procuram aqui, então este endereço não pode
/// mudar.
final _publicado = Uri.parse(
  'https://raw.githubusercontent.com/KaueMB23/Raccoon-Games/main/apk/',
);

/// Uma versão publicada do app, como está em apk/versao.json.
class VersaoPublicada {
  VersaoPublicada.doJson(Map json)
    : nome = json['versao'] as String,
      numero = json['numero'] as int,
      tamanho = json['tamanho'] as int,
      sha256 = json['sha256'] as String;

  /// Como a pessoa vê a versão: 0.4.0.
  final String nome;

  /// Sempre cresce. É o que diz qual versão é mais nova.
  final int numero;

  /// Em bytes.
  final int tamanho;
  final String sha256;
}

/// Procura uma versão nova do app, baixa e pede ao Android para instalar.
class Atualizador extends ChangeNotifier {
  Atualizador({
    required this.versao,
    required this._numero,
    required this._pasta,
    http.Client? cliente,
    this._instalar = _abrirInstalacao,
  }) : _cliente = cliente ?? http.Client();

  static const _espera = Duration(seconds: 30);
  static const _android = MethodChannel('com.raccoongames.app/atualizacao');

  /// A versão instalada, como a pessoa a vê.
  final String versao;
  final int _numero;

  /// Só para a versão baixada. É apagada depois de atualizar.
  final Directory _pasta;
  final http.Client _cliente;
  final Future<void> Function(String apk) _instalar;

  VersaoPublicada? _nova;
  double? _baixado;

  static Atualizador of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<EscopoDaAtualizacao>()!
      .notifier!;

  /// A versão que dá para instalar. Nula se esta já é a mais nova.
  VersaoPublicada? get nova => _nova;

  /// Quanto já chegou, de 0 a 1. Em 1, está instalando. Nulo se está parado.
  double? get baixado => _baixado;

  /// Vê se saiu versão nova. Se não der, fica para a próxima vez, sem
  /// incomodar a pessoa.
  Future<void> procurar() async {
    final VersaoPublicada publicada;
    try {
      final resposta = await _cliente
          .get(_publicado.resolve('versao.json'))
          .timeout(_espera);
      if (resposta.statusCode != 200) return;
      publicada = VersaoPublicada.doJson(jsonDecode(resposta.body) as Map);
    } on Exception {
      return;
    }
    if (_baixado != null) return;
    if (publicada.numero > _numero) {
      _nova = publicada;
    } else {
      _nova = null;
      if (_pasta.existsSync()) _pasta.deleteSync(recursive: true);
    }
    notifyListeners();
  }

  /// Baixa a versão nova e a instala. Do Android 12 em diante, o app costuma
  /// fechar aqui, já trocado. Nos outros casos abre a tela do Android, e se a
  /// pessoa desistir a próxima vez aproveita o que já foi baixado.
  Future<void> atualizar() async {
    final nova = _nova;
    if (nova == null || _baixado != null) return;
    final apk = File('${_pasta.path}/raccoon-games-${nova.numero}.apk');
    _andou(0);
    try {
      if (!await _confere(apk, nova)) {
        await _baixar(apk, nova);
        // Logo depois de publicar, o GitHub pode entregar por uns minutos o
        // APK anterior com o versao.json novo.
        if (!await _confere(apk, nova)) {
          throw const ErroDeDados(
            'A versão nova ainda está sendo publicada. Tente de novo em '
            'alguns minutos.',
          );
        }
      }
      _andou(1);
      await _instalar(apk.path);
    } on ErroDeDados {
      rethrow;
    } on FileSystemException {
      throw const ErroDeDados(
        'Não deu para guardar a versão nova. Confira o espaço livre no '
        'celular.',
      );
    } on PlatformException {
      throw const ErroDeDados('O Android não instalou a versão nova.');
    } on Exception {
      throw const ErroDeDados(
        'Não deu para baixar a versão nova. Confira a internet e tente de '
        'novo.',
      );
    } finally {
      _baixado = null;
      notifyListeners();
    }
  }

  Future<bool> _confere(File apk, VersaoPublicada nova) async =>
      apk.existsSync() &&
      '${await sha256.bind(apk.openRead()).first}' == nova.sha256;

  Future<void> _baixar(File apk, VersaoPublicada nova) async {
    if (_pasta.existsSync()) _pasta.deleteSync(recursive: true);
    _pasta.createSync(recursive: true);
    final resposta = await _cliente
        .send(http.Request('GET', _publicado.resolve('raccoon-games.apk')))
        .timeout(_espera);
    if (resposta.statusCode != 200) {
      throw HttpException('O GitHub respondeu ${resposta.statusCode}');
    }
    var chegou = 0;
    await resposta.stream
        .timeout(_espera)
        .map((parte) {
          chegou += parte.length;
          _andou(chegou / nova.tamanho);
          return parte;
        })
        .pipe(apk.openWrite());
  }

  /// Redesenha só quando muda a porcentagem inteira.
  void _andou(double fracao) {
    final antes = _baixado;
    _baixado = fracao.clamp(0, 1);
    if (antes == null || (antes * 100).floor() != (_baixado! * 100).floor()) {
      notifyListeners();
    }
  }

  /// Quem confere a assinatura e troca o app é o Android (MainActivity.kt).
  static Future<void> _abrirInstalacao(String apk) =>
      _android.invokeMethod('instalar', apk);
}

/// Entrega o [Atualizador] para as telas e as redesenha quando ele muda.
class EscopoDaAtualizacao extends InheritedNotifier<Atualizador> {
  const EscopoDaAtualizacao({
    super.key,
    required Atualizador atualizador,
    required super.child,
  }) : super(notifier: atualizador);
}
