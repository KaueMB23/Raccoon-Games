import 'formatos.dart';
import 'modelos.dart';

/// Põe em [jogos] um jogo adicionado à mão. Devolve falso se ele já está lá na
/// mesma plataforma.
///
/// Junta com o mesmo jogo, se ele já estiver na lista. Procura também pelo nome,
/// porque em cada loja o [id] é outro.
bool juntarAMao(
  List<Jogo> jogos,
  String nome,
  Plataforma plataforma, {
  required String id,
}) {
  final edicao = Edicao.aMao(plataforma);
  final i = jogos.indexWhere(
    (j) => j.id == id || paraBusca(j.nome) == paraBusca(nome),
  );
  if (i < 0) {
    jogos.insert(0, Jogo(id: id, nome: nome, edicoes: [edicao]));
    return true;
  }
  final jogo = jogos[i];
  if (jogo.estaEm(plataforma)) return false;
  jogos[i] = jogo.comEdicoes([
    for (final e in jogo.edicoes)
      if (e.plataforma != plataforma) e,
    edicao,
  ]);
  return true;
}
