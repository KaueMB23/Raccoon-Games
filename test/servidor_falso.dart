import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raccoon_games/dados/steam.dart';

/// Responde como o servidor de verdade, com uma conta inventada.
class ServidorFalso {
  ServidorFalso({bool contaLigada = true}) {
    FlutterSecureStorage.setMockInitialValues({
      if (contaLigada) 'sessao_steam': _sessao,
    });
  }

  static const _sessao = 'sessao-valida';

  /// Resposta de erro, no lugar da normal, para cada endereço.
  final erros = <String, (int, String)>{};
  final pedidos = <String>[];

  /// Segura as respostas até ser completado.
  Completer<void>? espera;

  bool semInternet = false;
  bool desistirDoLogin = false;
  bool loginRecusado = false;
  String? _desafio;

  final conta = <String, Object?>{
    'perfil': {'nome': 'Téo Teste', 'foto': null},
    'pontos': 245,
    'pontosAcimaDoLimite': 0,
    'conquistasPorRaridade': {
      'ultraRara': 1,
      'rara': 1,
      'incomum': 1,
      'comum': 1,
    },
    'recentes': [
      {
        'nome': 'Sétima vida',
        'raridade': 'rara',
        'ganhaEm': 1700000000,
        'jogo': 'Gato Quântico',
      },
    ],
    'cacadas': [
      {
        'id': 10,
        'pontos': 60,
        'conquistas': [
          {'nome': 'Observador', 'raridade': 'rara', 'comoGanhar': 'Olhe'},
        ],
      },
    ],
    'jogos': [
      {
        'id': 10,
        'nome': 'Gato Quântico',
        'minutos': 150,
        'capa': null,
        'total': 5,
        'conquistas': [
          {'nome': 'Miau', 'raridade': 'comum'},
          {'nome': 'Sétima vida', 'raridade': 'rara'},
          {'nome': 'Caixa fechada', 'raridade': 'ultraRara'},
          {'nome': 'Rato!', 'raridade': 'incomum'},
        ],
      },
      {
        'id': 20,
        'nome': 'Só Paisagem',
        'minutos': 12,
        'capa': null,
        'total': 0,
        'conquistas': <Object>[],
      },
      {
        'id': 30,
        'nome': 'Fila de Espera',
        'minutos': 0,
        'capa': null,
        'total': 60,
        'conquistas': <Object>[],
      },
    ],
  };

  final desejos = <Map<String, Object?>>[
    _desejo(1, 'Com Desconto', 2500, antes: 10000),
    _desejo(2, 'Preço Cheio', 9990),
    _desejo(3, 'De Graça', 0),
    _desejo(4, 'Ainda Não Saiu', null, emBreve: true),
  ];

  static Map<String, Object?> _desejo(
    int id,
    String nome,
    int? centavos, {
    int? antes,
    bool emBreve = false,
  }) => {
    'id': id,
    'nome': nome,
    'capa': null,
    'link': 'https://store.steampowered.com/app/$id/',
    'emBreve': emBreve,
    'centavos': centavos,
    'centavosAntes': antes,
  };

  RepositorioSteam get repositorio => RepositorioSteam(
    Uri.https('servidor.test'),
    abrirPagina: _navegador,
    cliente: MockClient(_responder),
  );

  Future<String> _navegador(Uri pagina) async {
    if (desistirDoLogin) throw PlatformException(code: 'CANCELED');
    _desafio = pagina.queryParameters['desafio'];
    return loginRecusado || pagina.path != '/steam/entrar'
        ? 'com.raccoongames.app://steam?erro=login_recusado'
        : 'com.raccoongames.app://steam?codigo=codigo-valido';
  }

  Future<http.Response> _responder(http.Request pedido) async {
    final caminho = pedido.url.path;
    pedidos.add(caminho);
    await espera?.future;
    if (semInternet) throw http.ClientException('sem internet');
    if (erros[caminho] case (final status, final erro)?) {
      return _json({'erro': erro, 'mensagem': 'Mensagem de $erro.'}, status);
    }
    if (caminho == '/steam/sessao') {
      final {'codigo': codigo, 'segredo': segredo} =
          jsonDecode(pedido.body) as Map;
      final resumo = base64Url
          .encode(sha256.convert(utf8.encode(segredo as String)).bytes)
          .replaceAll('=', '');
      return codigo == 'codigo-valido' && resumo == _desafio
          ? _json({'sessao': _sessao})
          : _json({'erro': 'login_recusado', 'mensagem': 'Não valeu.'}, 401);
    }
    if (pedido.headers['Authorization'] != 'Bearer $_sessao') {
      return _json({'erro': 'sem_login', 'mensagem': 'Entre de novo.'}, 401);
    }
    return switch (caminho) {
      '/biblioteca' => _json(conta),
      '/desejos' => _json(desejos),
      '/jogos/10' => _json({
        'id': 10,
        'nome': 'Gato Quântico',
        'genero': 'Aventura',
        'ano': 2021,
        'descricao': 'Um gato em dois lugares ao mesmo tempo.',
        'capa': null,
        'cena': null,
        'link': 'https://store.steampowered.com/app/10/',
        'total': 5,
        'ganhas': <Object>[],
        'faltam': [
          {'nome': 'Observador', 'raridade': 'rara', 'comoGanhar': 'Olhe'},
        ],
      }),
      '/jogos/30' => _json({
        'id': 30,
        'nome': 'Fila de Espera',
        'genero': null,
        'ano': null,
        'descricao': null,
        'cena': null,
        'faltam': [
          for (var i = 1; i <= 60; i++)
            {'nome': 'Senha $i', 'raridade': 'comum', 'comoGanhar': null},
        ],
      }),
      _ => _json({'erro': 'jogo_nao_encontrado', 'mensagem': 'Não há.'}, 404),
    };
  }

  static http.Response _json(Object? dados, [int status = 200]) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(dados)),
        status,
        headers: {'content-type': 'application/json'},
      );
}
