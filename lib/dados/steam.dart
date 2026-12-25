import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'feitos.dart';
import 'formatos.dart';
import 'jogos_a_mao.dart';
import 'modelos.dart';
import 'nivel.dart';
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
  Future<void> sair() async {
    final sessao = await _sessao();
    await _cofre.delete(key: _chaveDaSessao);
    if (sessao == null) return;
    try {
      await _pedirCom(sessao, 'DELETE', '/sessao');
    } on ErroDeDados {
      // Sem internet, a sessão já saiu do celular, que era o único a tê-la.
    }
  }

  @override
  Future<void> apagarConta() async {
    await _pedirDaConta('DELETE', '/perfil');
    await _cofre.delete(key: _chaveDaSessao);
  }

  @override
  Future<Biblioteca> carregar() async {
    final [conta, desejos] = await Future.wait([
      // Com "perfil", o servidor cria ou atualiza o que os outros veem.
      _pedirDaConta('GET', '/biblioteca', busca: {'perfil': '1'}),
      _pedirDaConta('GET', '/desejos'),
    ]);
    return bibliotecaDaSteam(conta as Map, desejos as List, DateTime.now());
  }

  @override
  Future<Detalhes?> detalhar(Jogo jogo) async => jogo.estaEm(Plataforma.steam)
      ? detalhesDaSteam(await _pedirDaConta('GET', '/jogos/${jogo.id}') as Map)
      : null;

  @override
  Future<({Feitos? feitos, Situacao situacao})> lerFeitos() async {
    final guardado = await _pedirDaConta('GET', '/guardado') as Map;
    final dados = guardado['dados'] as Map?;
    try {
      return (
        feitos: dados == null ? null : Feitos.deJson(dados),
        situacao: _situacao(guardado),
      );
    } on Object {
      // Uma versão mais nova do app pode ter guardado de outro jeito.
      throw const ErroDeDados(
        'Não deu para ler o que está guardado na sua conta. Atualize o app.',
      );
    }
  }

  @override
  Future<Situacao> guardarFeitos(Feitos feitos) async => _situacao(
    // Com "reviews", o servidor também mostra as reviews para os outros.
    await _pedirDaConta(
      'PUT',
      '/guardado',
      busca: {'reviews': '1'},
      corpo: feitos.paraJson(),
    ) as Map,
  );

  @override
  Future<PaginaDeReviews> reviews({String jogo = '', int pular = 0}) async {
    final pagina = await _pedirDaConta(
      'GET',
      '/reviews',
      busca: {if (jogo.isNotEmpty) 'jogo': jogo, 'pular': '$pular'},
    ) as Map;
    return PaginaDeReviews(
      reviews: [
        for (final review in pagina['reviews'] as List) _review(review as Map),
      ],
      temMais: pagina['temMais'] as bool,
      media: (pagina['media'] as num?)?.toDouble(),
      quantas: pagina['quantas'] as int? ?? 0,
    );
  }

  @override
  Future<void> acharUtil(String review, {required bool util}) =>
      _pedirDaConta(util ? 'PUT' : 'DELETE', '/reviews/$review/util');

  @override
  Future<void> denunciar(String review, MotivoDaDenuncia motivo) =>
      _pedirDaConta(
        'PUT',
        '/reviews/$review/denuncia',
        corpo: {'motivo': motivo.name},
      );

  @override
  Future<List<Denuncia>> denuncias() async => [
    for (final denuncia in await _pedirDaConta('GET', '/denuncias') as List)
      Denuncia(
        _review(denuncia['review'] as Map),
        motivos: {
          for (final motivo in MotivoDaDenuncia.values)
            if (denuncia['motivos'][motivo.name] case final int quantas)
              motivo: quantas,
        },
        tirada: denuncia['tirada'] as bool,
      ),
  ];

  @override
  Future<void> julgar(String review, {required bool tirar}) =>
      _pedirDaConta('PUT', '/denuncias/$review', corpo: {'tirar': tirar});

  @override
  Future<Circulo> amigos() async {
    final circulo = await _pedirDaConta('GET', '/amigos') as Map;
    return Circulo(
      pessoas: [
        for (final pessoa in circulo['pessoas'] as List) _pessoa(pessoa as Map),
      ],
      bloqueadas: [
        // O servidor pode demorar uns minutos a mais que o app para atualizar.
        for (final pessoa in circulo['bloqueados'] as List? ?? const [])
          _pessoa(pessoa as Map),
      ],
      perfilPublico: circulo['publico'] as bool,
    );
  }

  @override
  Future<List<Pessoa>> buscarPessoas(String nome) async => [
    for (final pessoa in await _pedirDaConta(
      'GET',
      '/pessoas',
      busca: {'nome': nome},
    ) as List)
      _pessoa(pessoa as Map),
  ];

  @override
  Future<Pessoa> pessoa(String id) async =>
      _pessoa(await _pedirDaConta('GET', '/pessoas/$id') as Map);

  @override
  Future<List<Jogo>> jogosDe(String id) async =>
      _jogosDeOutra(await _pedirDaConta('GET', '/pessoas/$id/jogos') as Map);

  @override
  Future<Pessoa> adicionarAmigo(String id) async =>
      _pessoa(await _pedirDaConta('PUT', '/amigos/$id') as Map);

  @override
  Future<Pessoa> desfazerAmizade(String id) async =>
      _pessoa(await _pedirDaConta('DELETE', '/amigos/$id') as Map);

  @override
  Future<void> bloquear(String id) => _pedirDaConta('PUT', '/bloqueados/$id');

  @override
  Future<void> desbloquear(String id) =>
      _pedirDaConta('DELETE', '/bloqueados/$id');

  @override
  Future<void> mudarPerfilPublico(bool publico) =>
      _pedirDaConta('PUT', '/perfil', corpo: {'publico': publico});

  Future<Object?> _pedirDaConta(
    String metodo,
    String caminho, {
    Map<String, String>? busca,
    Object? corpo,
  }) async {
    final sessao = await _sessao();
    if (sessao == null) {
      throw const ErroDeDados(
        'Entre com a Steam para ver seus jogos.',
        MotivoDoErro.semLogin,
      );
    }
    return _pedirCom(sessao, metodo, caminho, busca: busca, corpo: corpo);
  }

  Future<Object?> _pedirCom(
    String sessao,
    String metodo,
    String caminho, {
    Map<String, String>? busca,
    Object? corpo,
  }) {
    final pedido = http.Request(
      metodo,
      _servidor.replace(path: caminho, queryParameters: busca),
    )..headers['Authorization'] = 'Bearer $sessao';
    if (corpo != null) pedido.body = jsonEncode(corpo);
    return _pedir(pedido);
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
        criador: conta['perfil']['criador'] == true,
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
            ganhaEm: DateTime.fromMillisecondsSinceEpoch(
              (recente['ganhaEm'] as int) * 1000,
            ),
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

Pessoa _pessoa(Map pessoa) => Pessoa(
  id: pessoa['id'] as String,
  nome: pessoa['nome'] as String,
  foto: pessoa['foto'] as String?,
  pontos: pessoa['pontos'] as int,
  conquistas: pessoa['conquistas'] as int,
  casos: pessoa['casos'] as int,
  relacao: Relacao.values.byName(pessoa['relacao'] as String),
  mostraJogos: pessoa['mostraJogos'] as bool,
);

Situacao _situacao(Map guardado) => (
  publicado: guardado['publicado'] == true,
  foraDoAr: {
    // O servidor pode demorar uns minutos a mais que o app para atualizar.
    ...(guardado['foraDoAr'] as List? ?? const []).cast<String>(),
  },
);

Review _review(Map review) {
  final {
    'id': String id,
    'nome': String nome,
    'foto': String? foto,
    'pontos': int pontos,
  } = review['autor'] as Map;
  return Review(
    id: review['id'] as String,
    idDoAutor: id,
    autor: nome,
    fotoDoAutor: foto,
    nivelDoAutor: Nivel.dosPontos(pontos).numero,
    jogo: review['jogo'] as String,
    capa: review['capa'] as String?,
    plataforma: Plataforma.values.byName(review['plataforma'] as String),
    horas: _horas(review['minutos'] as int?),
    ganhas: review['ganhas'] as int?,
    total: review['total'] as int?,
    nota: review['nota'] as int,
    texto: review['texto'] as String,
    spoiler: review['spoiler'] as bool,
    destaque: review['destaque'] as bool,
    uteis: review['uteis'] as int,
    acheiUtil: review['acheiUtil'] as bool,
    escrita: DateTime.fromMillisecondsSinceEpoch(review['escrita'] as int),
  );
}

/// Nulas quando a pessoa nunca jogou ou a Steam não informou.
int? _horas(int? minutos) =>
    minutos == null || minutos == 0 ? null : minutos ~/ 60;

/// Lê a resposta de /pessoas/{id}/jogos: os da Steam e os adicionados à mão.
List<Jogo> _jogosDeOutra(Map resposta) {
  final jogos = [
    for (final jogo in resposta['jogos'] as List)
      _jogo(jogo as Map, ganhas: jogo['ganhas'] as int),
  ];
  for (final aMao in resposta['aMao'] as List) {
    final nome = aMao['nome'] as String;
    for (final plataforma in aMao['plataformas'] as List) {
      juntarAMao(
        jogos,
        nome,
        Plataforma.values.byName(plataforma as String),
        id: 'a-mao-$nome',
      );
    }
  }
  return jogos;
}

/// Os jogos de outra pessoa vêm só com o número de conquistas, em [ganhas].
Jogo _jogo(Map jogo, {int? ganhas}) {
  final conquistas = _conquistas(jogo['conquistas'] ?? const []);
  return Jogo(
    id: '${jogo['id']}',
    nome: jogo['nome'] as String,
    horas: _horas(jogo['minutos'] as int),
    capa: jogo['capa'] as String?,
    edicoes: [
      Edicao(
        Plataforma.steam,
        Progresso(
          ganhas: ganhas ?? conquistas.length,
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
