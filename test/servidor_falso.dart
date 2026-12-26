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

  /// O que a pessoa fez no app, guardado na conta dela.
  Map? guardado;

  /// Falso quando a cópia está na conta, mas não à vista dos outros.
  bool publicado = true;

  /// A Steam responde quando o servidor confere as reviews.
  bool podePublicar = true;

  /// Os jogos das reviews da pessoa que quem criou o app tirou do ar.
  final foraDoAr = <String>[];

  /// O motivo que a pessoa deu para cada review que denunciou.
  final denunciadas = <String, String>{};

  /// O que quem criou o app recebe, e o que decidiu: tirar do ar ou não.
  final denuncias = <Map<String, Object?>>[];
  final julgadas = <String, bool>{};

  /// As reviews dos outros, da mais nova para a mais antiga.
  final reviews = [
    _review('r-bia', 'bia', 'Bia', jogo: 'Gato Quântico', nota: 4, ganhas: 5),
    _review('r-nina', 'nina', 'Nina', jogo: 'Jogo da Nina', nota: 2),
  ];
  static const reviewsPorPagina = 3;

  static Map<String, Object?> _review(
    String id,
    String idDoAutor,
    String nome, {
    required String jogo,
    required int nota,
    int? ganhas,
  }) => {
    'id': id,
    'jogo': jogo,
    'plataforma': 'steam',
    'nota': nota,
    'texto': 'Review de $nome.',
    'spoiler': false,
    'destaque': false,
    'capa': null,
    'minutos': 150,
    'ganhas': ganhas,
    'total': ganhas == null ? null : 5,
    'uteis': 2,
    'acheiUtil': false,
    'escrita': DateTime(2026, 12, 1).millisecondsSinceEpoch,
    'autor': {'id': idDoAutor, 'nome': nome, 'foto': null, 'pontos': 100},
  };
  bool perfilPublico = false;

  /// Os ids de quem a pessoa do celular bloqueou.
  final bloqueados = <String>{};
  bool sessaoEncerrada = false;
  bool contaApagada = false;

  /// As outras pessoas, cada uma com a relação que tem com a do celular.
  final pessoas = [
    _pessoa('bia', 'Bia', pontos: 20100, relacao: 'recebido'),
    _pessoa('nina', 'Nina', pontos: 100),
    _pessoa('leo', 'Leo', pontos: 0, relacao: 'amigos'),
  ];

  static Map<String, Object?> _pessoa(
    String id,
    String nome, {
    required int pontos,
    String relacao = 'nenhuma',
  }) => {
    'id': id,
    'nome': nome,
    'foto': null,
    'pontos': pontos,
    'conquistas': 12,
    'casos': 1,
    'relacao': relacao,
    'mostraJogos': relacao == 'amigos',
  };

  set criador(bool criador) =>
      conta['perfil'] = {...conta['perfil']! as Map, 'criador': criador};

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
    final loja = RegExp(r'^/(steam|xbox)/entrar$').firstMatch(pagina.path)![1];
    return loginRecusado
        ? 'com.raccoongames.app://$loja?erro=login_recusado'
        : 'com.raccoongames.app://$loja?codigo=codigo-valido';
  }

  /// O código e o segredo são os do login que o celular acabou de fazer.
  bool _loginVale(http.Request pedido) {
    final {'codigo': codigo, 'segredo': segredo} =
        jsonDecode(pedido.body) as Map;
    final resumo = base64Url
        .encode(sha256.convert(utf8.encode(segredo as String)).bytes)
        .replaceAll('=', '');
    return codigo == 'codigo-valido' && resumo == _desafio;
  }

  /// Entra em [conta] quando a pessoa liga o Xbox: um jogo que ela também tem na
  /// Steam e um só de lá.
  final xbox = <String, Object?>{
    'gamertag': 'Téo no Xbox',
    'vencida': false,
    'faltaLer': 0,
    'pontos': 85,
    'pontosAcimaDoLimite': 0,
    'conquistasPorRaridade': {
      'ultraRara': 0,
      'rara': 1,
      'incomum': 1,
      'comum': 0,
    },
    'recentes': [
      {
        'nome': 'Decolagem',
        'raridade': 'incomum',
        'ganhaEm': 1800000000,
        'jogo': 'Foguete',
      },
    ],
    'cacadas': [
      {
        'id': '900',
        'pontos': 60,
        'conquistas': [
          {'nome': 'Pouso', 'raridade': 'rara', 'comoGanhar': 'Pouse'},
        ],
      },
      {
        'id': '901',
        'pontos': 10,
        'conquistas': [
          {'nome': 'Outra', 'raridade': 'comum', 'comoGanhar': 'Tente'},
        ],
      },
    ],
    'jogos': [
      {
        'id': '900',
        'steam': null,
        'nome': 'Foguete',
        'minutos': null,
        'capa': null,
        'aberto': 1800000000,
        'total': 2,
        'conquistas': [
          {'nome': 'Decolagem', 'raridade': 'incomum'},
        ],
      },
      {
        'id': '901',
        'steam': 10,
        'nome': 'Gato Quântico®',
        'minutos': 90,
        'capa': null,
        'aberto': 1600000000,
        'total': 5,
        'conquistas': [
          {'nome': 'Miau', 'raridade': 'comum'},
          {'nome': 'Só aqui', 'raridade': 'rara'},
        ],
      },
    ],
  };

  /// A pessoa já escreveu o código no perfil dela da PSN.
  bool codigoNoPerfil = false;

  /// Entra em [conta] quando a pessoa liga o PlayStation: um jogo que ela também
  /// tem na Steam, um que ela tem no Xbox e um só de lá.
  final playstation = <String, Object?>{
    'nome': 'Teo_PS',
    'fechada': false,
    'parada': false,
    'faltaLer': 0,
    'pontos': 150,
    'pontosAcimaDoLimite': 0,
    'conquistasPorRaridade': {
      'ultraRara': 1,
      'rara': 0,
      'incomum': 0,
      'comum': 0,
    },
    'recentes': [
      {
        'nome': 'Platina',
        'raridade': 'ultraRara',
        'ganhaEm': 1900000000,
        'jogo': 'Ilha',
      },
    ],
    'cacadas': <Object>[],
    'jogos': [
      {
        'id': 'NPWR1_00',
        'steam': null,
        'nome': 'Ilha',
        'minutos': 180,
        'capa': null,
        'aberto': 1900000000,
        'total': 1,
        'conquistas': [
          {'nome': 'Platina', 'raridade': 'ultraRara'},
        ],
      },
      {
        'id': 'NPWR2_00',
        'steam': 10,
        'nome': 'GATO QUÂNTICO',
        'minutos': null,
        'capa': null,
        'aberto': 1600000000,
        'total': 5,
        'conquistas': [
          {'nome': 'Miau', 'raridade': 'comum'},
        ],
      },
      {
        'id': 'NPWR3_00',
        'steam': null,
        'xbox': '900',
        'nome': 'FOGUETE',
        'minutos': null,
        'capa': null,
        'aberto': 1500000000,
        'total': 2,
        'conquistas': <Object>[],
      },
    ],
  };

  Future<http.Response> _responder(http.Request pedido) async {
    final caminho = pedido.url.path;
    pedidos.add(caminho);
    await espera?.future;
    if (semInternet) throw http.ClientException('sem internet');
    if (erros[caminho] case (final status, final erro)?) {
      return _json({'erro': erro, 'mensagem': 'Mensagem de $erro.'}, status);
    }
    if (caminho == '/steam/sessao') {
      return _loginVale(pedido)
          ? _json({'sessao': _sessao})
          : _json({'erro': 'login_recusado', 'mensagem': 'Não valeu.'}, 401);
    }
    if (pedido.headers['Authorization'] != 'Bearer $_sessao' ||
        sessaoEncerrada ||
        contaApagada) {
      return _json({'erro': 'sem_login', 'mensagem': 'Entre de novo.'}, 401);
    }
    if (caminho == '/xbox') {
      conta['xbox'] = pedido.method == 'PUT' && _loginVale(pedido)
          ? xbox
          : null;
      return _json({});
    }
    if (caminho == '/playstation') {
      final ligada = pedido.method == 'PUT' && codigoNoPerfil;
      conta['playstation'] = ligada ? playstation : null;
      return _json({
        'ligada': ligada,
        'nome': 'Teo_PS',
        'codigo': 'raccoon482913',
      });
    }
    if (_daPessoa(pedido) case final resposta?) return resposta;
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
      '/xbox/900' || '/xbox/901' => _json({
        'nome': 'Foguete',
        'genero': 'Simulação',
        'ano': 2018,
        'descricao': 'Do Xbox.',
        'cena': null,
        'faltam': [
          {'nome': 'Pouso', 'raridade': 'rara', 'comoGanhar': 'Pouse'},
        ],
      }),
      '/playstation/NPWR1_00' || '/playstation/NPWR3_00' => _json({
        'nome': 'Ilha',
        'genero': null,
        'ano': null,
        'descricao': null,
        'cena': null,
        'faltam': [
          {'nome': 'Secreto', 'raridade': 'rara', 'comoGanhar': null},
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

  /// Perfis, amizades e a cópia do que a pessoa fez no app.
  http.Response? _daPessoa(http.Request pedido) {
    final corpo = pedido.body.isEmpty ? null : jsonDecode(pedido.body) as Map;
    final partes = pedido.url.pathSegments;
    final pessoa = partes.length < 2
        ? null
        : pessoas.where((p) => p['id'] == partes[1]).firstOrNull;
    void mudar(String relacao) => pessoa!
      ..['relacao'] = relacao
      ..['mostraJogos'] = relacao == 'amigos';
    switch ((pedido.method, partes.first)) {
      case ('GET', 'guardado'):
        return _json({
          'dados': guardado,
          'publicado': publicado,
          'foraDoAr': foraDoAr,
        });
      case ('PUT', 'guardado'):
        guardado = corpo;
        publicado =
            podePublicar && pedido.url.queryParameters.containsKey('reviews');
        return _json({'publicado': publicado, 'foraDoAr': foraDoAr});
      case ('GET', 'reviews'):
        final jogo = pedido.url.queryParameters['jogo'];
        final daqui = reviews.where(
          (r) =>
              (jogo == null || r['jogo'] == jogo) &&
              !denunciadas.containsKey(r['id']),
        );
        final notas = [
          for (final review in daqui) review['nota'] as int,
          for (final review in guardado?['reviews'] as List? ?? const [])
            if (review['jogo'] == jogo) review['nota'] as int,
        ];
        final pular = int.parse(pedido.url.queryParameters['pular']!);
        return _json({
          'reviews': daqui.skip(pular).take(reviewsPorPagina).toList(),
          'temMais': daqui.length > pular + reviewsPorPagina,
          'media': jogo == null || notas.isEmpty
              ? null
              : notas.reduce((a, b) => a + b) / notas.length,
          'quantas': jogo == null ? null : notas.length,
        });
      case ('PUT', 'reviews') when partes.last == 'denuncia':
        denunciadas[partes[1]] = corpo!['motivo'] as String;
        return _json({});
      case ('GET', 'denuncias'):
        return _json(denuncias);
      case ('PUT', 'denuncias'):
        julgadas[partes[1]] = corpo!['tirar'] as bool;
        return _json({});
      case ('PUT' || 'DELETE', 'reviews'):
        final util = pedido.method == 'PUT';
        final review = reviews.firstWhere((r) => r['id'] == partes[1]);
        review
          ..['acheiUtil'] = util
          ..['uteis'] = (review['uteis'] as int) + (util ? 1 : -1);
        return _json({});
      case ('PUT', 'perfil'):
        perfilPublico = corpo!['publico'] as bool;
        return _json(corpo);
      case ('GET', 'amigos'):
        return _json({
          'publico': perfilPublico,
          'pessoas': [
            for (final pessoa in pessoas)
              if (pessoa['relacao'] != 'nenhuma') pessoa,
          ],
          'bloqueados': [
            for (final pessoa in pessoas)
              if (bloqueados.contains(pessoa['id'])) pessoa,
          ],
        });
      case ('PUT', 'bloqueados'):
        mudar('nenhuma');
        bloqueados.add(partes[1]);
        return _json({});
      case ('DELETE', 'bloqueados'):
        bloqueados.remove(partes[1]);
        return _json({});
      case ('DELETE', 'sessao'):
        sessaoEncerrada = true;
        return _json({});
      case ('DELETE', 'perfil'):
        contaApagada = true;
        return _json({});
      case ('GET', 'pessoas') when partes.length == 1:
        final nome = pedido.url.queryParameters['nome']!.toLowerCase();
        return _json([
          for (final pessoa in pessoas)
            if ('${pessoa['nome']}'.toLowerCase().contains(nome) &&
                !bloqueados.contains(pessoa['id']))
              pessoa,
        ]);
      case ('GET', 'pessoas') when partes.length == 3:
        return _json({
          'jogos': [
            {
              'id': 10,
              'nome': 'Gato Quântico',
              'minutos': 600,
              'capa': null,
              'total': 5,
              'ganhas': 2,
            },
          ],
          'aMao': [
            {
              'nome': 'gato quântico',
              'plataformas': ['epic'],
            },
            {
              'nome': 'Só na Epic',
              'plataformas': ['epic'],
            },
          ],
        });
      case ('PUT', 'amigos'):
        mudar(pessoa!['relacao'] == 'recebido' ? 'amigos' : 'enviado');
      case ('DELETE', 'amigos'):
        mudar('nenhuma');
      case ('GET', 'pessoas'):
        break;
      default:
        return null;
    }
    return pessoa == null
        ? _json({'erro': 'pessoa_nao_encontrada', 'mensagem': 'Sumiu.'}, 404)
        : _json(pessoa);
  }

  static http.Response _json(Object? dados, [int status = 200]) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(dados)),
        status,
        headers: {'content-type': 'application/json'},
      );
}
