import 'package:material_ui/material_ui.dart';

import '../dados/estado.dart';
import '../dados/modelos.dart';
import '../dados/repositorio.dart';
import 'blocos.dart';

/// Busca o que a lista não traz sobre um jogo e redesenha quando chega.
class ComDetalhes extends StatefulWidget {
  const ComDetalhes({super.key, required this.id, required this.construir});

  final String id;
  final Widget Function(Jogo jogo, bool buscando) construir;

  @override
  State<ComDetalhes> createState() => _ComDetalhesState();
}

class _ComDetalhesState extends State<ComDetalhes> {
  bool _buscando = true;

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  Future<void> _buscar() async {
    try {
      await EstadoDoApp.ler(context).detalhar(widget.id);
    } on ErroDeDados catch (erro) {
      if (mounted) avisar(context, erro.mensagem);
    }
    if (mounted) setState(() => _buscando = false);
  }

  @override
  Widget build(BuildContext context) {
    final jogo = EstadoDoApp.of(context).jogo(widget.id);
    // O jogo acabou de sair da lista e a tela está fechando.
    if (jogo == null) return const SizedBox.shrink();
    return widget.construir(jogo, _buscando);
  }
}
