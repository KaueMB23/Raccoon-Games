import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'dados/estado.dart';
import 'dados/exemplo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencias = SharedPreferencesAsync();
  final (biblioteca, jaEntrou) = await (
    const RepositorioExemplo().carregar(),
    preferencias.getBool('ja_entrou'),
  ).wait;
  runApp(
    RaccoonGames(
      estado: EstadoDoApp(biblioteca),
      jaEntrou: jaEntrou ?? false,
      aoEntrarOuSair: (entrou) => preferencias.setBool('ja_entrou', entrou),
    ),
  );
}
