import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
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

/// Lê a conta Steam da pessoa pelo servidor do app (pasta servidor/), junto com as
/// do Xbox e do PlayStation, se ela as ligou.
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
    final login = await _abrirLogin(Plataforma.steam, 'Steam');
    if (login == null) return false;
    final resposta = await _pedir(
      http.Request('POST', _servidor.replace(path: '/steam/sessao'))
        ..body = jsonEncode(login),
    );
    await _cofre.write(
      key: _chaveDaSessao,
      value: (resposta as Map)['sessao'] as String,
    );
    return true;
  }

  @override
  Future<bool> ligarXbox() async {
    final login = await _abrirLogin(Plataforma.xbox, 'Microsoft');
    if (login == null) return false;
    await _pedirDaConta('PUT', '/xbox', corpo: login);
    return true;
  }

  @override
  Future<LigacaoDoPlayStation> ligarPlayStation(String nome) async {
    final ligacao = await _pedirDaConta(
      'PUT',
      '/playstation',
      corpo: {'nome': nome},
    ) as Map;
    return (
      ligada: ligacao['ligada'] as bool,
      nome: ligacao['nome'] as String,
      codigo: ligacao['codigo'] as String,
    );
  }

  @override
  Future<void> desligar(Plataforma plataforma) =>
      _pedirDaConta('DELETE', '/${plataforma.name}');

  /// Abre a página de login de [dona] e devolve o que o servidor precisa para
  /// confirmar. Nulo se a pessoa desistiu.
  Future<Map<String, String>?> _abrirLogin(
    Plataforma plataforma,
    String dona,
  ) async {
    // Só quem tem o segredo consegue usar o código que volta pelo endereço.
    final sorteio = Random.secure();
    final segredo = _emTexto(List.generate(32, (_) => sorteio.nextInt(256)));
    final desafio = _emTexto(sha256.convert(ascii.encode(segredo)).bytes);
    final String volta;
    try {
      volta = await _abrirPagina(
        _servidor.replace(
          path: '/${plataforma.name}/entrar',
          queryParameters: {'desafio': desafio},
        ),
      );
    } on PlatformException catch (erro) {
      if (erro.code == 'CANCELED') return null;
      throw ErroDeDados('Não deu para abrir a página da $dona.');
    }
    final resposta = Uri.parse(volta).queryParameters;
    if (resposta['codigo'] case final codigo?) {
      return {'codigo': codigo, 'segredo': segredo};
    }
    throw ErroDeDados(
      resposta['erro'] == 'xbox_desligado'
          ? 'A ligação com o Xbox ainda não está pronta. Tente outro dia.'
          : 'A $dona não confirmou o login. Tente de novo.',
    );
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
    return bibliotecaDasContas(conta as Map, desejos as List, DateTime.now());
  }

  @override
  Future<List<Detalhes>> detalhar(Jogo jogo) async {
    final lidos = <Detalhes>[];
    ErroDeDados? falha;
    for (final edicao in jogo.minhasEdicoes.toList().reversed) {
      if (edicao.progresso == null) continue;
      final caminho = edicao.plataforma == Plataforma.steam
          ? '/jogos/${jogo.id}'
          : '/${edicao.plataforma.name}/${edicao.id}';
      try {
        final detalhes = await _pedirDaConta('GET', caminho) as Map;
        lidos.add(detalhesDoJogo(edicao.plataforma, detalhes));
      } on ErroDeDados catch (erro) {
        // Uma loja fora do ar não esconde o que a outra sabe.
        falha = erro;
      }
    }
    if (lidos.isEmpty && falha != null) throw falha;
    return lidos;
  }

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
Biblioteca bibliotecaDasContas(Map conta, List desejos, DateTime agora) {
  // O servidor pode demorar uns minutos a mais que o app para atualizar.
  final xbox = conta['xbox'] as Map?;
  final playstation = conta['playstation'] as Map?;
  final contas = {
    Plataforma.steam: conta,
    Plataforma.xbox: ?xbox,
    Plataforma.playstation: ?playstation,
  };
  final criador = conta['perfil']['criador'] == true;
  final jogos = _jogosDasContas({
    for (final MapEntry(key: plataforma, value: conta) in contas.entries)
      plataforma: conta['jogos'] as List,
  });
  return Biblioteca(
    perfil: Perfil(
      nome: conta['perfil']['nome'] as String,
      foto: conta['perfil']['foto'] as String?,
      criador: criador,
      pontosPorPlataforma: {
        for (final MapEntry(key: plataforma, value: conta) in contas.entries)
          plataforma: conta['pontos'] as int,
      },
      pontosAcimaDoLimite: contas.values.fold(
        0,
        (soma, conta) => soma + (conta['pontosAcimaDoLimite'] as int),
      ),
      conquistasPorRaridade: {
        for (final raridade in Raridade.values)
          raridade: contas.values.fold(
            0,
            (soma, conta) =>
                soma + (conta['conquistasPorRaridade'][raridade.name] as int),
          ),
      },
    ),
    jogos: jogos,
    recentes: _recentes(contas),
    cacadas: _cacadas(contas, jogos),
    desejos: [for (final desejo in desejos) _desejo(desejo as Map)],
    contas: [
      ContaLigada(Plataforma.steam, 'Atualizada às ${horario(agora)}'),
      if (xbox != null) _contaDoXbox(xbox),
      if (playstation != null)
        _contaDoPlayStation(playstation, criador: criador),
    ],
  );
}

ContaLigada _contaDoXbox(Map xbox) {
  final vencida = xbox['vencida'] as bool;
  final faltaLer = xbox['faltaLer'] as int;
  return ContaLigada(Plataforma.xbox, switch (faltaLer) {
    _ when vencida => 'O acesso venceu',
    0 => xbox['gamertag'] as String,
    1 => 'Falta ler 1 jogo. Puxe a tela para baixo',
    _ => 'Faltam ler $faltaLer jogos. Puxe a tela para baixo',
  }, vencida: vencida);
}

ContaLigada _contaDoPlayStation(Map conta, {required bool criador}) {
  final fechada = conta['fechada'] as bool;
  final parada = conta['parada'] as bool;
  final faltaLer = conta['faltaLer'] as int;
  return ContaLigada(
    Plataforma.playstation,
    switch (faltaLer) {
      _ when fechada => 'Seu histórico de jogos está fechado na PSN',
      // Só quem cuida do servidor consegue resolver.
      _ when parada && criador =>
        'A conta da PSN do app não entra mais. Troque o CODIGO_DA_PSN na '
            'Cloudflare',
      _ when parada => 'A leitura está parada. Seus pontos continuam',
      0 => conta['nome'] as String,
      1 => 'Lendo seus jogos: falta 1. Ele chega sozinho',
      _ => 'Lendo seus jogos: faltam $faltaLer. Eles chegam sozinhos',
    },
    vencida: fechada,
    chegando: faltaLer > 0 && !fechada && !parada,
  );
}

/// Quantas conquistas recentes mostrar somando todas as contas.
const _quantasRecentes = 10;

/// Da mais nova para a mais antiga.
List<ConquistaRecente> _recentes(Map<Plataforma, Map> contas) {
  final recentes = [
    for (final MapEntry(key: plataforma, value: conta) in contas.entries)
      for (final recente in conta['recentes'] as List)
        ConquistaRecente(
          _conquista(recente as Map),
          recente['jogo'] as String,
          plataforma,
          ganhaEm: DateTime.fromMillisecondsSinceEpoch(
            (recente['ganhaEm'] as int) * 1000,
          ),
        ),
  ];
  mergeSort(recentes, compare: (a, b) => b.ganhaEm!.compareTo(a.ganhaEm!));
  return recentes.take(_quantasRecentes).toList();
}

/// Uma por jogo, na ordem de [jogos].
List<Cacada> _cacadas(Map<Plataforma, Map> contas, List<Jogo> jogos) => [
  for (final jogo in jogos)
    ?[
      for (final edicao in jogo.minhasEdicoes)
        for (final cacada
            in contas[edicao.plataforma]?['cacadas'] as List? ?? const [])
          if ('${cacada['id']}' == (edicao.id ?? jogo.id))
            Cacada(
              jogo: jogo.id,
              pontos: cacada['pontos'] as int,
              conquistas: [
                for (final conquista in cacada['conquistas'] as List)
                  _conquista(conquista as Map),
              ],
            ),
    ].firstOrNull,
];

/// Lê a resposta de /jogos/{id}, /xbox/{id} ou /playstation/{id} do servidor.
Detalhes detalhesDoJogo(Plataforma plataforma, Map jogo) => Detalhes(
  plataforma: plataforma,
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
    platina: review['platina'] as bool? ?? false,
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

/// Lê a resposta de /pessoas/{id}/jogos: os das contas e os adicionados à mão.
List<Jogo> _jogosDeOutra(Map resposta) {
  final jogos = _jogosDasContas({
    Plataforma.steam: resposta['jogos'] as List,
    Plataforma.xbox: resposta['xbox'] as List? ?? const [],
    Plataforma.playstation: resposta['playstation'] as List? ?? const [],
  });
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

/// Junta em um só o jogo que está em mais de uma conta, com a Steam primeiro. Quem
/// diz que é o mesmo é o servidor, em "steam" e em "xbox". Do último jogo aberto ao
/// mais antigo.
List<Jogo> _jogosDasContas(Map<Plataforma, List> contas) {
  final juntos = <String, Map<Plataforma, Map>>{};
  for (final MapEntry(key: plataforma, value: jogos) in contas.entries) {
    for (final jogo in jogos.cast<Map>()) {
      final id = switch (jogo) {
        _ when plataforma == Plataforma.steam => '${jogo['id']}',
        {'steam': final int daSteam} => '$daSteam',
        {'xbox': final String doXbox} => 'xbox-$doXbox',
        _ => '${plataforma.name}-${jogo['id']}',
      };
      (juntos[id] ??= {})[plataforma] = jogo;
    }
  }
  final jogos = [
    for (final MapEntry(key: id, value: contas) in juntos.entries)
      _jogo(id, contas),
  ];
  // Mantém a ordem da conta entre os jogos que nunca foram abertos.
  mergeSort(jogos, compare: (a, b) => b.$1 - a.$1);
  return [for (final (_, jogo) in jogos) jogo];
}

/// O jogo e quando a pessoa o abriu pela última vez em alguma conta, em segundos.
/// Nos jogos de outra pessoa, o servidor não diz quando nem quais conquistas ela
/// ganhou, só quantas.
(int, Jogo) _jogo(String id, Map<Plataforma, Map> contas) {
  final minutos = [for (final jogo in contas.values) ?jogo['minutos'] as int?];
  return (
    contas.values.map((jogo) => jogo['aberto'] as int? ?? 0).reduce(max),
    Jogo(
      id: id,
      nome: contas.values.first['nome'] as String,
      horas: _horas(minutos.isEmpty ? null : minutos.reduce((a, b) => a + b)),
      capa: contas.values
          .map((jogo) => jogo['capa'] as String?)
          .nonNulls
          .firstOrNull,
      edicoes: [
        for (final MapEntry(key: plataforma, value: jogo) in contas.entries)
          Edicao.daConta(
            plataforma,
            _progresso(jogo),
            id: plataforma == Plataforma.steam ? null : '${jogo['id']}',
          ),
      ],
    ),
  );
}

Progresso _progresso(Map jogo) {
  final conquistas = _conquistas(jogo['conquistas'] ?? const []);
  return Progresso(
    ganhas: jogo['ganhas'] as int? ?? conquistas.length,
    total: jogo['total'] as int,
    platina: jogo['platina'] as bool? ?? false,
    conquistas: conquistas,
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
