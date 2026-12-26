import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/campo.dart';
import '../componentes/tela_com_voltar.dart';
import '../dados/estado.dart';
import '../dados/modelos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

/// Põe na lista um jogo da Epic, a única plataforma que o app não consegue ler.
class TelaAdicionarJogo extends StatefulWidget {
  const TelaAdicionarJogo({super.key});

  @override
  State<TelaAdicionarJogo> createState() => _TelaAdicionarJogoState();
}

class _TelaAdicionarJogoState extends State<TelaAdicionarJogo> {
  final _nome = TextEditingController();

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _adicionar() {
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      avisar(context, 'Escreva o nome do jogo.');
      return;
    }
    if (!EstadoDoApp.of(context).adicionarAMao(nome, Plataforma.epic)) {
      avisar(context, 'Você já tem $nome na Epic.');
      return;
    }
    FocusScope.of(context).unfocus();
    avisar(context, '$nome entrou na sua lista.');
    voltar(context, Rotas.jogos);
  }

  @override
  Widget build(BuildContext context) => TelaComVoltar(
    voltarPara: Rotas.jogos,
    children: [
      Text('Adicionar jogo da Epic', style: Textos.titulo),
      const SizedBox(height: 6),
      Text(
        'O app ainda não consegue ler a Epic. Os jogos que você adicionar '
        'entram na lista, mas não dão pontos de nível.',
        style: Textos.corpo.copyWith(color: Cores.textoSuave),
      ),
      const SizedBox(height: 20),
      Text('Nome do jogo', style: Textos.secao),
      const SizedBox(height: 10),
      Campo(
        controlador: _nome,
        dica: 'Como aparece na loja',
        acao: TextInputAction.done,
      ),
      const SizedBox(height: 20),
      Pilula.larga(aoTocar: _adicionar, child: const Text('Adicionar')),
    ],
  );
}
