import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'formatos.dart';
import 'modelos.dart';
import 'repositorio.dart';

/// Abre uma página fora do app e devolve o endereço que o trouxe de volta.
typedef AbrirPagina = Future<String> Function(Uri pagina);

/// Lê a conta Steam da pessoa pelo servidor do app (pasta servidor/).
class RepositorioSteam implements Repositorio {
  RepositorioSteam(
    this._servidor, {
    required this._abrirPagina,
    http.Client? cliente,
    this._cofre = const FlutterSecureStorage(),
  }) : _cliente = cliente ?? http.Client();

  static const _chaveDaSessao = 'sessao_steam';
  static const _espera = Duration(seconds: 30);

  final Uri _servidor;
  final AbrirPagina _abrirPagina;
  final http.Client _cliente;
  final FlutterSecureStorage _cofre;

  @override
  Future<bool> temConta() async => await _sessao() != null;

  /// Se o celular não conseguir mais abrir o que foi guardado, a pessoa só
  /// precisa entrar de novo.
  Future<String?> _sessao() async {
    try {
      return await _cofre.read(key: _chaveDaSessao);
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<bool> entrarNaSteam() async {
    // Só quem tem o segredo consegue usar o código que volta pelo endereço.
    final sorteio = Random.secure();
    final segredo = _emTexto(List.generate(32, (_) => sorteio.nextInt(256)));
    final desafio = _emTexto(sha256.convert(ascii.encode(segredo)).bytes);
    final String volta;
    try {
      volta = await _abrirPagina(
        _servidor.replace(
          path: '/steam/entrar',
          queryParameters: {'desafio': desafio},
        ),
      );
    } on PlatformException catch (erro) {
      if (erro.code == 'CANCELED') return false;
      throw const ErroDeDados('Não deu para abrir a página da Steam.');
    }
    final codigo = Uri.parse(volta).queryParameters['codigo'];
    if (codigo == null) {
      throw const ErroDeDados('A Steam não confirmou o login. Tente de novo.');
    }
    final resposta = await _pedir(
      http.Request('POST', _servidor.replace(path: '/steam/sessao'))
        ..body = jsonEncode({'codigo': codigo, 'segredo': segredo}),
    );
    await _cofre.write(
      key: _chaveDaSessao,
      value: (resposta as Map)['sessao'] as String,
    );
    return true;
  }

  static String _emTexto(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  @override
  Future<void> sair() => _cofre.delete(key: _chaveDaSessao);

  @override
  Future<Biblioteca> carregar() async {
    final [conta, desejos] = await Future.wait([
      _ler('/biblioteca'),
      _ler('/desejos'),
    ]);
    return bibliotecaDaSteam(conta as Map, desejos as List, DateTime.now());
  }

  @override
  Future<Detalhes?> detalhar(Jogo jogo) async => jogo.estaEm(Plataforma.steam)
      ? detalhesDaSteam(await _ler('/jogos/${jogo.id}') as Map)
      : null;

  Future<Object?> _ler(String caminho) async {
    final sessao = await _sessao();
    if (sessao == null) {
      throw const ErroDeDados(
        'Entre com a Steam para ver seus jogos.',
        MotivoDoErro.semLogin,
      );
    }
    return _pedir(
      http.Request('GET', _servidor.replace(path: caminho))
        ..headers['Authorization'] = 'Bearer $sessao',
    );
  }

  Future<Object?> _pedir(http.Request pedido) async {
    final http.Response resposta;
    try {
      resposta = await _cliente
          .send(pedido)
          .then(http.Response.fromStream)
          .timeout(_espera);
    } on Exception {
      throw const ErroDeDados(
        'Não deu para falar com o servidor. Confira a internet e tente de '
        'novo.',
      );
    }
    final Object? dados;
    try {
      dados = jsonDecode(utf8.decode(resposta.bodyBytes));
    } on FormatException {
      throw const ErroDeDados(
        'O servidor respondeu algo estranho. Tente de novo daqui a pouco.',
      );
    }
    if (resposta.statusCode == 200) return dados;
    final {'erro': String erro, 'mensagem': String mensagem} = dados as Map;
    throw ErroDeDados(mensagem, switch (erro) {
      'sem_login' => MotivoDoErro.semLogin,
      'perfil_privado' => MotivoDoErro.perfilPrivado,
      _ => MotivoDoErro.falha,
    });
  }
}

/// Junta as respostas de /biblioteca e /desejos do servidor.
Biblioteca bibliotecaDaSteam(Map conta, List desejos, DateTime agora) =>
    Biblioteca(
      perfil: Perfil(
        nome: conta['perfil']['nome'] as String,
        foto: conta['perfil']['foto'] as String?,
        pontosPorPlataforma: {Plataforma.steam: conta['pontos'] as int},
        pontosAcimaDoLimite: conta['pontosAcimaDoLimite'] as int,
        conquistasPorRaridade: {
          for (final raridade in Raridade.values)
            raridade: conta['conquistasPorRaridade'][raridade.name] as int,
        },
      ),
      jogos: [for (final jogo in conta['jogos'] as List) _jogo(jogo as Map)],
      recentes: [
        for (final recente in conta['recentes'] as List)
          ConquistaRecente(
            _conquista(recente),
            recente['jogo'] as String,
            Plataforma.steam,
          ),
      ],
      cacadas: [
        for (final cacada in conta['cacadas'] as List)
          Cacada(
            jogo: '${cacada['id']}',
            pontos: cacada['pontos'] as int,
            conquistas: [
              for (final conquista in cacada['conquistas'] as List)
                _conquista(conquista as Map),
            ],
          ),
      ],
      desejos: [for (final desejo in desejos) _desejo(desejo as Map)],
      contas: [
        ContaLigada(Plataforma.steam, 'Atualizada às ${horario(agora)}'),
      ],
    );

/// Lê a resposta de /jogos/{id} do servidor.
Detalhes detalhesDaSteam(Map jogo) => Detalhes(
  plataforma: Plataforma.steam,
  ficha: Ficha(
    genero: jogo['genero'] as String?,
    ano: jogo['ano'] as int?,
    descricao: jogo['descricao'] as String?,
  ),
  cena: jogo['cena'] as String?,
  faltam: _conquistas(jogo['faltam']),
);

Jogo _jogo(Map jogo) {
  final conquistas = _conquistas(jogo['conquistas']);
  final minutos = jogo['minutos'] as int;
  return Jogo(
    id: '${jogo['id']}',
    nome: jogo['nome'] as String,
    horas: minutos == 0 ? null : minutos ~/ 60,
    capa: jogo['capa'] as String?,
    edicoes: [
      Edicao(
        Plataforma.steam,
        Progresso(
          ganhas: conquistas.length,
          total: jogo['total'] as int,
          conquistas: conquistas,
        ),
      ),
    ],
  );
}

Desejo _desejo(Map desejo) => Desejo(
  nome: desejo['nome'] as String,
  capa: desejo['capa'] as String?,
  emBreve: desejo['emBreve'] as bool,
  melhorOferta: Oferta(
    Plataforma.steam,
    desejo['centavos'] as int?,
    Uri.parse(desejo['link'] as String),
    centavosAntes: desejo['centavosAntes'] as int?,
  ),
);

/// Da mais rara para a mais comum.
List<Conquista> _conquistas(Object? lista) =>
    [for (final conquista in lista as List) _conquista(conquista as Map)]
      ..sort((a, b) => a.raridade.index - b.raridade.index);

Conquista _conquista(Map conquista) => Conquista(
  conquista['nome'] as String,
  Raridade.values.byName(conquista['raridade'] as String),
  comoGanhar: conquista['comoGanhar'] as String?,
);
