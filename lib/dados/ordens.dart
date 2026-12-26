import 'formatos.dart';
import 'modelos.dart';

/// Uma das opções de uma lista em que só uma vale por vez.
abstract interface class Opcao {
  String get nome;
}

/// Quais jogos aparecem, pelo que a pessoa já fez neles.
///
/// Dos adicionados à mão o app não sabe, e eles só aparecem em [todos].
enum SituacaoDoJogo implements Opcao {
  todos('Todos os jogos'),
  nuncaJogados('Nunca jogados'),
  emAndamento('Em andamento'),
  encerrados('Casos encerrados');

  const SituacaoDoJogo(this.nome);

  @override
  final String nome;

  bool vale(Jogo jogo) {
    final progresso = jogo.edicaoPrincipal.progresso;
    // Jogos antigos da Steam podem ter conquistas e nenhuma hora.
    final nuncaJogado =
        jogo.horas == null && progresso?.ganhas == 0 && !_foiAberto(jogo);
    return switch (this) {
      todos => true,
      nuncaJogados => nuncaJogado,
      emAndamento => progresso != null && !nuncaJogado && !progresso.completo,
      encerrados => progresso?.completo ?? false,
    };
  }
}

/// Fora da Steam, as contas só listam os jogos que a pessoa já abriu, mesmo sem
/// dizer as horas.
bool _foiAberto(Jogo jogo) =>
    jogo.minhasEdicoes.any((e) => !e.aMao && e.plataforma != Plataforma.steam);

enum OrdemDosJogos implements Opcao {
  /// Como a conta manda: do último jogo aberto ao mais antigo.
  recentes('Mais recentes'),
  alfabetica('Nome, de A a Z'),
  horas('Mais horas'),
  completos('Mais completos');

  const OrdemDosJogos(this.nome);

  @override
  final String nome;

  List<Jogo> aplicar(List<Jogo> jogos) => switch (this) {
    recentes => jogos,
    alfabetica => _ordenar(jogos, (j) => j.nome),
    horas => _ordenar(jogos, (j) => j.nome, (j) => _doMaior(j.horas)),
    completos => _ordenar(jogos, (j) => j.nome, (j) {
      final progresso = j.edicaoPrincipal.progresso;
      return progresso == null || progresso.semConquistas
          ? null
          : _doMaior(progresso.fracao);
    }),
  };
}

enum OrdemDosDesejos implements Opcao {
  menorPreco('Menor preço'),
  maiorPreco('Maior preço'),
  desconto('Maior desconto'),
  alfabetica('Nome, de A a Z'),

  /// Como a pessoa arrumou a lista na loja.
  daSteam('Ordem da Steam');

  const OrdemDosDesejos(this.nome);

  @override
  final String nome;

  List<Desejo> aplicar(List<Desejo> desejos) => switch (this) {
    daSteam => desejos,
    alfabetica => _ordenar(desejos, (d) => d.nome),
    menorPreco => _ordenar(
      desejos,
      (d) => d.nome,
      (d) => d.melhorOferta.centavos,
    ),
    maiorPreco => _ordenar(
      desejos,
      (d) => d.nome,
      (d) => _doMaior(d.melhorOferta.centavos),
    ),
    desconto => _ordenar(
      desejos,
      (d) => d.nome,
      (d) => _doMaior(d.melhorOferta.desconto),
    ),
  };
}

/// Faz o maior número vir primeiro em [_ordenar].
num? _doMaior(num? numero) => numero == null ? null : -numero;

/// Do menor [numero] ao maior. Quem não tem número fica no fim, e o empate segue
/// a ordem alfabética.
List<T> _ordenar<T>(
  List<T> itens,
  String Function(T) nome, [
  num? Function(T)? numero,
]) {
  final fichas = [
    for (final item in itens)
      (item: item, numero: numero?.call(item), nome: paraBusca(nome(item))),
  ];
  fichas.sort((a, b) {
    final porNumero = switch ((a.numero, b.numero)) {
      (final a?, final b?) => a.compareTo(b),
      (null, null) => 0,
      (null, _) => 1,
      (_, null) => -1,
    };
    return porNumero != 0 ? porNumero : a.nome.compareTo(b.nome);
  });
  return [for (final ficha in fichas) ficha.item];
}
