/// 13270 vira "13.270".
String milhar(int valor) =>
    valor.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');

/// 129990 centavos viram "R$ 1.299,90".
String reais(int centavos) {
  final resto = (centavos % 100).toString().padLeft(2, '0');
  return 'R\$ ${milhar(centavos ~/ 100)},$resto';
}

/// 42 vira "42 h". Zero quer dizer que a pessoa jogou pouco.
String tempoDeJogo(int horas) =>
    horas == 0 ? 'Menos de 1 h' : '${milhar(horas)} h';

/// Quantos jogos têm todas as conquistas: "2 casos encerrados".
String casosEncerrados(int quantos) => switch (quantos) {
  0 => 'Nenhum caso encerrado',
  1 => '1 caso encerrado',
  _ => '${milhar(quantos)} casos encerrados',
};

String quantasReviews(int quantas) =>
    quantas == 1 ? '1 review' : '${milhar(quantas)} reviews';

/// 2h05 da manhã vira "02:05".
String horario(DateTime hora) =>
    '${'${hora.hour}'.padLeft(2, '0')}:${'${hora.minute}'.padLeft(2, '0')}';

/// 4.2 vira "4,2".
String umaCasa(double valor) => valor.toStringAsFixed(1).replaceAll('.', ',');

/// "Steam, Xbox e PlayStation".
String emLista(List<String> nomes) => nomes.length < 2
    ? nomes.join()
    : '${nomes.take(nomes.length - 1).join(', ')} e ${nomes.last}';

/// Tira acentos e maiúsculas, para "orbita" achar "Última Órbita".
String paraBusca(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final saida = StringBuffer();
  for (final letra in texto.trim().toLowerCase().split('')) {
    final i = de.indexOf(letra);
    saida.write(i < 0 ? letra : para[i]);
  }
  return saida.toString();
}
