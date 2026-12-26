import 'feitos.dart';
import 'formatos.dart';
import 'modelos.dart';
import 'repositorio.dart';

/// Dados inventados, os mesmos do protótipo do design. Servem para os testes e
/// para rodar o app sem servidor.
class RepositorioExemplo implements Repositorio {
  final _pessoas = {for (final pessoa in _exemplos) pessoa.id: pessoa};

  @override
  Future<bool> temConta() async => true;

  @override
  Future<Biblioteca> carregar() async => _biblioteca;

  /// O exemplo já traz tudo na lista.
  @override
  Future<List<Detalhes>> detalhar(Jogo jogo) async => const [];

  @override
  Future<bool> entrarNaSteam() async => true;

  @override
  Future<bool> ligarXbox() async => true;

  @override
  Future<LigacaoDoPlayStation> ligarPlayStation(String nome) async =>
      (ligada: true, nome: nome, codigo: 'raccoon123456');

  @override
  Future<void> desligar(Plataforma plataforma) async {}

  @override
  Future<void> sair() async {}

  @override
  Future<void> apagarConta() async {}

  static const Situacao _situacao = (publicado: true, foraDoAr: {});

  @override
  Future<({Feitos? feitos, Situacao situacao})> lerFeitos() async =>
      (feitos: Feitos(reviews: [_minhaReview]), situacao: _situacao);

  @override
  Future<Situacao> guardarFeitos(Feitos feitos) async => _situacao;

  @override
  Future<PaginaDeReviews> reviews({String jogo = '', int pular = 0}) async {
    bool doJogo(Review review) =>
        jogo.isEmpty || paraBusca(review.jogo) == paraBusca(jogo);
    final notas = [
      for (final review in [_minhaReview, ..._dosOutros])
        if (doJogo(review)) review.nota,
    ];
    return PaginaDeReviews(
      reviews: _dosOutros.where(doJogo).toList(),
      media: notas.isEmpty
          ? null
          : notas.reduce((a, b) => a + b) / notas.length,
      quantas: notas.length,
    );
  }

  @override
  Future<void> acharUtil(String review, {required bool util}) async {}

  @override
  Future<void> denunciar(String review, MotivoDaDenuncia motivo) async {}

  @override
  Future<List<Denuncia>> denuncias() async => const [];

  @override
  Future<void> julgar(String review, {required bool tirar}) async {}

  @override
  Future<Circulo> amigos() async => Circulo(
    pessoas: [
      for (final pessoa in _pessoas.values)
        if (pessoa.relacao != Relacao.nenhuma) pessoa,
    ],
    perfilPublico: false,
  );

  @override
  Future<List<Pessoa>> buscarPessoas(String nome) async => [
    for (final pessoa in _pessoas.values)
      if (paraBusca(pessoa.nome).contains(paraBusca(nome))) pessoa,
  ];

  @override
  Future<Pessoa> pessoa(String id) async => _pessoas[id]!;

  @override
  Future<List<Jogo>> jogosDe(String id) async => _jogos.skip(1).toList();

  @override
  Future<Pessoa> adicionarAmigo(String id) async {
    final aceitou = _pessoas[id]!.relacao == Relacao.recebido;
    return _pessoas[id] = _pessoas[id]!.com(
      aceitou ? Relacao.amigos : Relacao.enviado,
      mostraJogos: aceitou,
    );
  }

  @override
  Future<Pessoa> desfazerAmizade(String id) async =>
      _pessoas[id] = _pessoas[id]!.semRelacao();

  @override
  Future<void> bloquear(String id) async => _pessoas.remove(id);

  @override
  Future<void> desbloquear(String id) async {}

  @override
  Future<void> mudarPerfilPublico(bool publico) async {}
}

const _exemplos = [
  Pessoa(
    id: 'bia',
    nome: 'Bia',
    pontos: 20100,
    conquistas: 812,
    casos: 9,
    relacao: Relacao.recebido,
  ),
  Pessoa(
    id: 'teo',
    nome: 'Téo',
    pontos: 6300,
    conquistas: 254,
    casos: 2,
    relacao: Relacao.amigos,
    mostraJogos: true,
  ),
  Pessoa(id: 'nina', nome: 'Nina', pontos: 14000, conquistas: 530, casos: 0),
];

String _capa(String nome) => 'assets/capas/$nome.svg';

const _semRastro = Conquista(
  'Sem deixar rastro',
  Raridade.rara,
  comoGanhar: 'Passe pela patrulha sem alarme',
);
const _primeiraFuga = Conquista('Primeira fuga', Raridade.comum);
const _fantasma = Conquista(
  'Fantasma do telhado',
  Raridade.ultraRara,
  comoGanhar: 'Termine sem ser visto',
);
const _colecionador = Conquista(
  'Colecionador',
  Raridade.rara,
  comoGanhar: 'Ache os 40 itens perdidos',
);
const _madrugada = Conquista(
  'Madrugada',
  Raridade.incomum,
  comoGanhar: 'Jogue das 0h às 5h',
);
const _voltaPerfeita = Conquista('Volta perfeita', Raridade.incomum);
const _portaDaFrente = Conquista('Porta da frente', Raridade.comum);

final _jogos = [
  Jogo(
    id: 'noite-no-beco',
    nome: 'Noite no Beco',
    edicoesCompletas: true,
    ficha: const Ficha(
      genero: 'Aventura furtiva',
      ano: 2024,
      descricao:
          'Você é um gato de rua que precisa atravessar a cidade antes do '
          'amanhecer. Use telhados, sombras e latas de lixo para despistar a '
          'patrulha. O caminho muda a cada noite.',
    ),
    horas: 42,
    capa: _capa('beco'),
    cena: _capa('beco_cena'),
    edicoes: const [
      Edicao(
        Plataforma.steam,
        Progresso(
          ganhas: 27,
          total: 30,
          conquistas: [
            _semRastro,
            Conquista('Sete vidas', Raridade.incomum),
            _primeiraFuga,
          ],
          faltam: [_fantasma, _colecionador, _madrugada],
        ),
      ),
      Edicao(
        Plataforma.xbox,
        Progresso(
          ganhas: 6,
          total: 30,
          conquistas: [
            Conquista('Gato de telhado', Raridade.incomum),
            _primeiraFuga,
            Conquista('Soneca', Raridade.comum),
          ],
          faltam: [
            _fantasma,
            _semRastro,
            Conquista(
              'Boca a boca',
              Raridade.incomum,
              comoGanhar: 'Fale com todos no beco',
            ),
          ],
        ),
      ),
      Edicao(Plataforma.playstation),
    ],
  ),
  Jogo(
    id: 'kart-do-mangue',
    nome: 'Kart do Mangue',
    edicoesCompletas: true,
    ficha: const Ficha(
      genero: 'Corrida',
      ano: 2023,
      descricao:
          'Corridas malucas em pistas alagadas no meio do mangue. A maré sobe '
          'durante a prova e abre atalhos novos. Dá para jogar com até quatro '
          'pessoas na mesma tela.',
    ),
    horas: 18,
    capa: _capa('kart'),
    edicoes: const [
      Edicao(
        Plataforma.xbox,
        Progresso(
          ganhas: 21,
          total: 40,
          conquistas: [
            _voltaPerfeita,
            Conquista('Maré cheia', Raridade.rara),
            Conquista('Largada', Raridade.comum),
          ],
        ),
      ),
      Edicao(Plataforma.steam),
    ],
  ),
  Jogo(
    id: 'ultima-orbita',
    nome: 'Última Órbita',
    edicoesCompletas: true,
    ficha: const Ficha(
      genero: 'Estratégia espacial',
      ano: 2022,
      descricao:
          'Comande a última estação em volta de um planeta que está morrendo. '
          'Cuide do oxigênio, da equipe e das rotas de fuga. Cada decisão custa '
          'tempo, e ele é curto.',
    ),
    capa: _capa('orbita'),
    cena: _capa('orbita_cena'),
    edicoes: const [Edicao.aMao(Plataforma.playstation)],
  ),
  Jogo(
    id: 'vale-de-sal',
    nome: 'Vale de Sal',
    edicoesCompletas: true,
    ficha: const Ficha(
      genero: 'Exploração',
      ano: 2025,
      descricao:
          'Uma viagem tranquila por um deserto branco cheio de ruínas. Siga o '
          'rio, resolva enigmas com luz e descubra quem viveu ali. Não tem '
          'combate.',
    ),
    capa: _capa('sal'),
    edicoes: const [
      Edicao.aMao(Plataforma.epic),
      Edicao(Plataforma.steam),
      Edicao(Plataforma.playstation),
    ],
  ),
  Jogo(
    id: 'torre-nove',
    nome: 'Torre Nove',
    edicoesCompletas: true,
    ficha: const Ficha(
      genero: 'Terror e enigmas',
      ano: 2021,
      descricao:
          'Um faroleiro sumiu e a luz da torre continua acesa. Suba nove '
          'andares, cada um com uma regra diferente, e descubra o que ficou lá '
          'em cima.',
    ),
    horas: 27,
    capa: _capa('torre'),
    edicoes: const [
      Edicao(
        Plataforma.steam,
        Progresso(
          ganhas: 14,
          total: 35,
          conquistas: [
            Conquista('Sem lanterna', Raridade.rara),
            Conquista('Quinto andar', Raridade.incomum),
            _portaDaFrente,
          ],
        ),
      ),
    ],
  ),
  Jogo(
    id: 'ferrugem',
    nome: 'Ferrugem',
    edicoesCompletas: true,
    ficha: const Ficha(
      genero: 'Ação e plataforma',
      ano: 2020,
      descricao:
          'Um robô esquecido acorda em um ferro-velho e quer voltar para casa. '
          'Troque peças para pular mais alto, escavar ou lutar contra as '
          'máquinas que restaram.',
    ),
    horas: 11,
    capa: _capa('ferrugem'),
    edicoes: const [
      Edicao(
        Plataforma.steam,
        Progresso(
          ganhas: 8,
          total: 46,
          conquistas: [
            Conquista('Escavador', Raridade.incomum),
            Conquista('Mola nova', Raridade.comum),
            Conquista('Acordou', Raridade.comum),
          ],
        ),
      ),
      Edicao.aMao(Plataforma.playstation),
      Edicao(Plataforma.xbox),
    ],
  ),
];

// Os jogos são inventados, então os links abrem a página inicial de cada loja.
final _lojas = {
  Plataforma.steam: Uri.https('store.steampowered.com', '/'),
  Plataforma.epic: Uri.https('store.epicgames.com', '/pt-BR/'),
  Plataforma.playstation: Uri.https('store.playstation.com', '/pt-br/'),
  Plataforma.xbox: Uri.https('www.xbox.com', '/pt-BR/games'),
};

Oferta _oferta(Plataforma plataforma, int centavos, {int? antes}) =>
    Oferta(plataforma, centavos, _lojas[plataforma]!, centavosAntes: antes);

final _biblioteca = Biblioteca(
  perfil: const Perfil(
    nome: 'Raccoon',
    criador: true,
    pontosPorPlataforma: {Plataforma.steam: 8630, Plataforma.xbox: 4640},
    conquistasPorRaridade: {
      Raridade.ultraRara: 14,
      Raridade.rara: 62,
      Raridade.incomum: 158,
      Raridade.comum: 350,
    },
  ),
  jogos: _jogos,
  recentes: const [
    ConquistaRecente(_semRastro, 'Noite no Beco', Plataforma.steam),
    ConquistaRecente(_voltaPerfeita, 'Kart do Mangue', Plataforma.xbox),
    ConquistaRecente(_portaDaFrente, 'Torre Nove', Plataforma.steam),
  ],
  cacadas: const [
    Cacada(
      jogo: 'noite-no-beco',
      pontos: 235,
      conquistas: [_colecionador, _madrugada, _fantasma],
    ),
    Cacada(
      jogo: 'torre-nove',
      pontos: 360,
      conquistas: [
        Conquista(
          'Nono andar',
          Raridade.rara,
          comoGanhar: 'Chegue ao topo da torre',
        ),
        Conquista(
          'Sem olhar para trás',
          Raridade.ultraRara,
          comoGanhar: 'Suba três andares sem descer nenhuma escada',
        ),
        Conquista(
          'Luz própria',
          Raridade.ultraRara,
          comoGanhar: 'Termine sem acender a lanterna',
        ),
      ],
    ),
  ],
  desejos: [
    Desejo(
      nome: 'Baralho Maldito',
      capa: _capa('carta'),
      melhorOferta: _oferta(Plataforma.steam, 4495, antes: 8990),
      outrasOfertas: [
        _oferta(Plataforma.epic, 8990),
        _oferta(Plataforma.xbox, 9490),
      ],
    ),
    Desejo(
      nome: 'Ferrugem 2',
      capa: _capa('ferrugem'),
      melhorOferta: _oferta(Plataforma.playstation, 16740, antes: 27900),
      outrasOfertas: [_oferta(Plataforma.steam, 19990)],
    ),
    Desejo(
      nome: 'Órbita Zero',
      capa: _capa('orbita'),
      melhorOferta: _oferta(Plataforma.epic, 12990),
      outrasOfertas: [
        _oferta(Plataforma.steam, 13990),
        _oferta(Plataforma.xbox, 14990),
      ],
    ),
  ],
  contas: const [
    ContaLigada(Plataforma.steam, 'Atualizada há 5 minutos'),
    ContaLigada(Plataforma.xbox, 'Atualizada há 2 horas'),
  ],
);

final _minhaReview = Review(
  autor: 'Raccoon',
  nivelDoAutor: 27,
  jogo: 'Noite no Beco',
  capa: _capa('beco'),
  plataforma: Plataforma.steam,
  horas: 42,
  ganhas: 27,
  total: 30,
  nota: 5,
  texto:
      'O beco muda a cada noite e nunca cansa. As conquistas de '
      'furtividade são difíceis, mas justas.',
  minha: true,
  destaque: true,
  escrita: DateTime(2026, 12, 20),
);

final _dosOutros = [
  Review(
    id: 'review-da-bia',
    idDoAutor: 'bia',
    autor: 'Bia',
    nivelDoAutor: 34,
    jogo: 'Kart do Mangue',
    capa: _capa('kart'),
    plataforma: Plataforma.xbox,
    horas: 38,
    ganhas: 40,
    total: 40,
    nota: 4,
    texto:
        'Ótimo para jogar com amigos no sofá. Faltou mais pista, mas a '
        'chuva muda tudo.',
    uteis: 24,
    escrita: DateTime(2026, 12, 19),
  ),
  Review(
    id: 'review-do-teo',
    idDoAutor: 'teo',
    autor: 'Téo',
    nivelDoAutor: 19,
    jogo: 'Baralho Maldito',
    capa: _capa('carta'),
    plataforma: Plataforma.xbox,
    horas: 12,
    ganhas: 9,
    total: 32,
    nota: 3,
    texto:
        'As cartas são lindas e o começo prende. Depois do terceiro chefe '
        'fica repetitivo.',
    uteis: 9,
    escrita: DateTime(2026, 12, 18),
  ),
];
