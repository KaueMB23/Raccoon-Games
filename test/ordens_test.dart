import 'package:flutter_test/flutter_test.dart';
import 'package:raccoon_games/dados/modelos.dart';
import 'package:raccoon_games/dados/ordens.dart';

Jogo _jogo(String nome, {int? horas, int ganhas = 0, int total = 0}) => Jogo(
  id: nome,
  nome: nome,
  horas: horas,
  edicoes: [Edicao(Plataforma.steam, Progresso(ganhas: ganhas, total: total))],
);

Desejo _desejo(String nome, int? centavos, [int? antes]) => Desejo(
  nome: nome,
  melhorOferta: Oferta(
    Plataforma.steam,
    centavos,
    Uri.https('loja.test', nome),
    centavosAntes: antes,
  ),
);

void main() {
  final jogos = [
    _jogo('Zebra', horas: 0, ganhas: 1, total: 4),
    _jogo('Único', horas: 90, ganhas: 5, total: 5),
    _jogo('Barco', total: 10),
    _jogo('Árvore', horas: 12),
    const Jogo(
      id: 'mao',
      nome: 'Caderno',
      edicoes: [Edicao.aMao(Plataforma.epic)],
    ),
  ];
  List<String> jogosEm(OrdemDosJogos ordem) => [
    for (final jogo in ordem.aplicar(jogos)) jogo.nome,
  ];

  test('jogos por nome ignoram acento', () {
    expect(jogosEm(OrdemDosJogos.alfabetica), [
      'Árvore',
      'Barco',
      'Caderno',
      'Único',
      'Zebra',
    ]);
  });

  test('jogos sem horas ou sem conquistas ficam no fim', () {
    expect(jogosEm(OrdemDosJogos.horas), [
      'Único',
      'Árvore',
      'Zebra',
      'Barco',
      'Caderno',
    ]);
    expect(jogosEm(OrdemDosJogos.completos), [
      'Único',
      'Zebra',
      'Barco',
      'Árvore',
      'Caderno',
    ]);
  });

  test('cada jogo de uma conta ligada tem uma situação só', () {
    List<String> em(SituacaoDoJogo situacao) => [
      for (final jogo in jogos.where(situacao.vale)) jogo.nome,
    ];
    expect(em(SituacaoDoJogo.todos), hasLength(5));
    expect(em(SituacaoDoJogo.nuncaJogados), ['Barco']);
    expect(em(SituacaoDoJogo.emAndamento), ['Zebra', 'Árvore']);
    expect(em(SituacaoDoJogo.encerrados), ['Único']);
  });

  test('desejos sem preço ficam no fim nas duas direções', () {
    final desejos = [
      _desejo('Em breve', null),
      _desejo('Caro', 19990),
      _desejo('Promoção', 4495, 8990),
      _desejo('Grátis', 0),
      _desejo('Barato', 4495),
      _desejo('Queima', 9000, 36000),
    ];
    List<String> em(OrdemDosDesejos ordem) => [
      for (final desejo in ordem.aplicar(desejos)) desejo.nome,
    ];
    expect(em(OrdemDosDesejos.menorPreco), [
      'Grátis',
      'Barato',
      'Promoção',
      'Queima',
      'Caro',
      'Em breve',
    ]);
    expect(em(OrdemDosDesejos.maiorPreco), [
      'Caro',
      'Queima',
      'Barato',
      'Promoção',
      'Grátis',
      'Em breve',
    ]);
    expect(em(OrdemDosDesejos.desconto).take(2), ['Queima', 'Promoção']);
    expect(em(OrdemDosDesejos.daSteam).first, 'Em breve');
  });
}
