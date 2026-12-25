import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../tema/tema.dart';
import 'blocos.dart';
import 'icone.dart';

/// Tela interna que rola, com o botão de voltar no alto.
class TelaComVoltar extends StatelessWidget {
  const TelaComVoltar({
    super.key,
    required this.voltarPara,
    required this.children,
  });

  /// Usado quando a tela foi aberta direto, sem nada atrás.
  final String voltarPara;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(margemDaTela, 8, margemDaTela, 20),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Transform.translate(
            offset: const Offset(-10, 0),
            child: BotaoRedondo(
              icone: Icones.voltar,
              descricao: 'Voltar',
              aoTocar: () => voltar(context, voltarPara),
            ),
          ),
        ),
        const SizedBox(height: 4),
        ...children,
      ],
    ),
  );
}

void voltar(BuildContext context, String seNaoDer) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(seNaoDer);
  }
}
