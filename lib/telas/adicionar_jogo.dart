import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/campo.dart';
import '../componentes/tela_com_voltar.dart';
import '../dados/estado.dart';
import '../dados/modelos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

/// Põe na lista um jogo de uma plataforma que o app não consegue ler.
class TelaAdicionarJogo extends StatefulWidget {
  const TelaAdicionarJogo({super.key, this.plataforma});

  final Plataforma? plataforma;

  @override
  State<TelaAdicionarJogo> createState() => _TelaAdicionarJogoState();
}

class _TelaAdicionarJogoState extends State<TelaAdicionarJogo> {
  final _nome = TextEditingController();
  late Plataforma _plataforma =
      widget.plataforma ?? Plataforma.semLigacao.first;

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
    if (!EstadoDoApp.of(context).adicionarAMao(nome, _plataforma)) {
      avisar(context, 'Você já tem $nome ${_plataforma.onde}.');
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
      Text('Adicionar jogo', style: Textos.titulo),
      const SizedBox(height: 6),
      Text(
        'O app ainda não consegue ler PlayStation e Epic. Os jogos que você '
        'adicionar entram na lista, mas não dão pontos de nível.',
        style: Textos.corpo.copyWith(color: Cores.textoSuave),
      ),
      const SizedBox(height: 20),
      Text('Onde você tem o jogo?', style: Textos.secao),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final plataforma in Plataforma.semLigacao)
            Filtro(
              texto: plataforma.nome,
              plataforma: plataforma,
              escolhido: plataforma == _plataforma,
              aoTocar: () => setState(() => _plataforma = plataforma),
            ),
        ],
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
