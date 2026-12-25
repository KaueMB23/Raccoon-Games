import 'modelos.dart';

/// De onde vêm os dados do app.
///
/// Hoje só existe o de exemplo (exemplo.dart). A ligação real com Steam, Epic,
/// PlayStation e Xbox entra aqui como outra implementação, sem mexer nas telas.
abstract interface class Repositorio {
  Future<Biblioteca> carregar();
}
