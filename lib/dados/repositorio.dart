import 'modelos.dart';

/// De onde vêm os dados do app.
///
/// Hoje só existe o de exemplo (exemplo.dart). A ligação real com Steam e Xbox
/// entra aqui como outra implementação, sem mexer nas telas. Ela precisa falar
/// com um servidor do app: a chave da Steam não pode vir dentro do aplicativo.
abstract interface class Repositorio {
  Future<Biblioteca> carregar();
}
