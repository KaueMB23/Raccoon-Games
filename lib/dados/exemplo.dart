import 'modelos.dart';
import 'repositorio.dart';

/// Dados inventados, os mesmos do protótipo do design.
class RepositorioExemplo implements Repositorio {
  const RepositorioExemplo();

  @override
  Future<Biblioteca> carregar() async => _biblioteca;
}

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
const _molaNova = Conquista('Mola nova', Raridade.comum);
const _acordou = Conquista('Acordou', Raridade.comum);
const _voltaPerfeita = Conquista('Volta perfeita', Raridade.incomum);
const _primeiroPouso = Conquista('Primeiro pouso', Raridade.comum);

final _jogos = [
  Jogo(
    id: 'noite-no-beco',
    nome: 'Noite no Beco',
    genero: 'Aventura furtiva',
    ano: 2024,
    descricao:
        'Você é um gato de rua que precisa atravessar a cidade antes do '
        'amanhecer. Use telhados, sombras e latas de lixo para despistar a '
        'patrulha. O caminho muda a cada noite.',
    horas: 42,
    capa: _capa('beco'),
    cena: _capa('beco_cena'),
    nota: 4.2,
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
          faltam: [
            _fantasma,
            Conquista(
              'Colecionador',
              Raridade.rara,
              comoGanhar: 'Ache os 40 itens perdidos',
            ),
            Conquista(
              'Madrugada',
              Raridade.incomum,
              comoGanhar: 'Jogue das 0h às 5h',
            ),
          ],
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
    genero: 'Corrida',
    ano: 2023,
    descricao:
        'Corridas malucas em pistas alagadas no meio do mangue. A maré sobe '
        'durante a prova e abre atalhos novos. Dá para jogar com até quatro '
        'pessoas na mesma tela.',
    horas: 18,
    capa: _capa('kart'),
    nota: 4,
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
    genero: 'Estratégia espacial',
    ano: 2022,
    descricao:
        'Comande a última estação em volta de um planeta que está morrendo. '
        'Cuide do oxigênio, da equipe e das rotas de fuga. Cada decisão custa '
        'tempo, e ele é curto.',
    horas: 63,
    capa: _capa('orbita'),
    cena: _capa('orbita_cena'),
    nota: 4.6,
    edicoes: const [
      Edicao(
        Plataforma.playstation,
        Progresso(
          ganhas: 33,
          total: 52,
          conquistas: [
            _primeiroPouso,
            Conquista('Sem perdas', Raridade.rara),
            Conquista('Oxigênio de sobra', Raridade.incomum),
          ],
          faltam: [
            Conquista(
              'Último a sair',
              Raridade.ultraRara,
              comoGanhar: 'Salve toda a equipe',
            ),
            Conquista(
              'Órbita limpa',
              Raridade.rara,
              comoGanhar: 'Termine sem danos na estação',
            ),
          ],
        ),
      ),
    ],
  ),
  Jogo(
    id: 'vale-de-sal',
    nome: 'Vale de Sal',
    genero: 'Exploração',
    ano: 2025,
    descricao:
        'Uma viagem tranquila por um deserto branco cheio de ruínas. Siga o '
        'rio, resolva enigmas com luz e descubra quem viveu ali. Não tem '
        'combate.',
    horas: 9,
    capa: _capa('sal'),
    edicoes: const [
      Edicao(
        Plataforma.epic,
        Progresso(
          ganhas: 6,
          total: 24,
          conquistas: [
            Conquista('Luz dobrada', Raridade.incomum),
            Conquista('Primeiro oásis', Raridade.comum),
            Conquista('Nascente', Raridade.comum),
          ],
        ),
      ),
      Edicao(Plataforma.steam),
      Edicao(Plataforma.playstation),
    ],
  ),
  Jogo(
    id: 'torre-nove',
    nome: 'Torre Nove',
    genero: 'Terror e enigmas',
    ano: 2021,
    descricao:
        'Um faroleiro sumiu e a luz da torre continua acesa. Suba nove '
        'andares, cada um com uma regra diferente, e descubra o que ficou lá '
        'em cima.',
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
            Conquista('Porta da frente', Raridade.comum),
          ],
        ),
      ),
    ],
  ),
  Jogo(
    id: 'ferrugem',
    nome: 'Ferrugem',
    genero: 'Ação e plataforma',
    ano: 2020,
    descricao:
        'Um robô esquecido acorda em um ferro-velho e quer voltar para casa. '
        'Troque peças para pular mais alto, escavar ou lutar contra as '
        'máquinas que restaram.',
    horas: 11,
    capa: _capa('ferrugem'),
    edicoes: const [
      Edicao(
        Plataforma.playstation,
        Progresso(
          ganhas: 8,
          total: 46,
          conquistas: [
            Conquista('Escavador', Raridade.incomum),
            _molaNova,
            _acordou,
          ],
        ),
      ),
      Edicao(
        Plataforma.steam,
        Progresso(
          ganhas: 3,
          total: 46,
          conquistas: [Conquista('Ímã', Raridade.comum), _molaNova, _acordou],
        ),
      ),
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
    pontosPorPlataforma: {
      Plataforma.steam: 5680,
      Plataforma.playstation: 3950,
      Plataforma.xbox: 2390,
      Plataforma.epic: 1250,
    },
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
    ConquistaRecente(_primeiroPouso, 'Última Órbita', Plataforma.playstation),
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
  reviews: [
    Review(
      autor: 'Raccoon',
      nivelDoAutor: 27,
      jogo: 'Noite no Beco',
      capa: _capa('beco'),
      plataforma: Plataforma.steam,
      horas: 42,
      nota: 5,
      texto:
          'O beco muda a cada noite e nunca cansa. As conquistas de '
          'furtividade são difíceis, mas justas.',
      minha: true,
      destaque: true,
    ),
    Review(
      autor: 'Bia',
      nivelDoAutor: 34,
      jogo: 'Kart do Mangue',
      capa: _capa('kart'),
      plataforma: Plataforma.xbox,
      horas: 38,
      nota: 4,
      texto:
          'Ótimo para jogar com amigos no sofá. Faltou mais pista, mas a '
          'chuva muda tudo.',
      uteis: 24,
    ),
    Review(
      autor: 'Téo',
      nivelDoAutor: 19,
      jogo: 'Baralho Maldito',
      capa: _capa('carta'),
      plataforma: Plataforma.xbox,
      horas: 12,
      nota: 3,
      texto:
          'As cartas são lindas e o começo prende. Depois do terceiro chefe '
          'fica repetitivo.',
      uteis: 9,
    ),
  ],
  contas: const [
    ContaLigada(Plataforma.steam, 'Atualizada há 5 minutos'),
    ContaLigada(Plataforma.playstation, 'Atualizada há 1 hora'),
    ContaLigada(Plataforma.xbox, 'Atualizada há 5 minutos'),
    ContaLigada(
      Plataforma.epic,
      'Acesso vencido, pontos salvos',
      vencida: true,
    ),
  ],
);
