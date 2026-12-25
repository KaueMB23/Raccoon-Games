import 'package:material_ui/material_ui.dart';

import '../dados/estado.dart';
import '../dados/repositorio.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';
import 'blocos.dart';

/// Botão que abre o login da Steam no navegador e avisa se algo der errado.
class BotaoDaSteam extends StatefulWidget {
  const BotaoDaSteam({
    super.key,
    this.texto = 'Conectar',
    this.largo = false,
    this.aoEntrar,
  });

  final String texto;
  final bool largo;

  /// Chamado quando a conta foi ligada e os dados começaram a chegar.
  final VoidCallback? aoEntrar;

  @override
  State<BotaoDaSteam> createState() => _BotaoDaSteamState();
}

class _BotaoDaSteamState extends State<BotaoDaSteam> {
  bool _abrindo = false;

  Future<void> _entrar() async {
    if (_abrindo) return;
    setState(() => _abrindo = true);
    try {
      final entrou = await EstadoDoApp.ler(context).entrarNaSteam();
      if (entrou) widget.aoEntrar?.call();
    } on ErroDeDados catch (erro) {
      if (mounted) avisar(context, erro.mensagem);
    } finally {
      if (mounted) setState(() => _abrindo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final texto = Text(_abrindo ? 'Abrindo...' : widget.texto);
    return widget.largo
        ? Pilula.larga(aoTocar: _entrar, child: texto)
        : Pilula(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            aoTocar: _entrar,
            child: texto,
          );
  }
}

/// Aparece no lugar dos dados para quem ainda não ligou nenhuma conta.
class ConviteDaSteam extends StatelessWidget {
  const ConviteDaSteam(this.motivo, {super.key});

  /// O que a pessoa ganha ao ligar a conta nesta tela.
  final String motivo;

  @override
  Widget build(BuildContext context) => Cartao(
    raio: 18,
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Ligue sua conta Steam', style: Textos.secao),
        const SizedBox(height: 6),
        Text(motivo, style: Textos.corpo.copyWith(color: Cores.textoSuave)),
        const SizedBox(height: 14),
        const BotaoDaSteam(texto: 'Entrar com a Steam', largo: true),
      ],
    ),
  );
}
