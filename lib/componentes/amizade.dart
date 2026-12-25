import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../dados/repositorio.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';
import 'blocos.dart';
import 'icone.dart';
import 'imagem.dart';
import 'tela_com_voltar.dart';

/// Faz [acao] e, se não der certo, explica o motivo. Devolve se deu.
Future<bool> tentar(BuildContext context, Future<void> Function() acao) async {
  try {
    await acao();
    return true;
  } on ErroDeDados catch (erro) {
    if (context.mounted) avisar(context, erro.mensagem);
    return false;
  }
}

/// Uma pessoa na lista. Tocar abre o perfil dela.
class LinhaDaPessoa extends StatelessWidget {
  const LinhaDaPessoa(this.pessoa, {super.key});

  final Pessoa pessoa;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: Semantics(
                button: true,
                child: InkWell(
                  onTap: () => context.go(Rotas.pessoa(pessoa.id)),
                  child: _Resumo(pessoa),
                ),
              ),
            ),
            if (pessoa.relacao == Relacao.nenhuma) BotaoDeAdicionar(pessoa),
          ],
        ),
        if (pessoa.relacao == Relacao.recebido) RespostaAoPedido(pessoa),
      ],
    ),
  );
}

class _Resumo extends StatelessWidget {
  const _Resumo(this.pessoa);

  final Pessoa pessoa;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(width: larguraContorno),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14 - larguraContorno),
          child: FotoDoPerfil(pessoa.foto),
        ),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(pessoa.nome, style: Textos.nomeDoJogo),
            Text(
              'Nível ${pessoa.nivel}, ${milhar(pessoa.conquistas)} conquistas',
              style: Textos.pequeno,
            ),
            if (pessoa.relacao == Relacao.enviado)
              Text(
                'Pedido enviado',
                style: Textos.pequeno.copyWith(color: Cores.lavanda),
              ),
          ],
        ),
      ),
      if (pessoa.relacao != Relacao.nenhuma)
        Icone(Icones.avancar, tamanho: 22, cor: Cores.textoSuave),
    ],
  );
}

/// Pede amizade para [pessoa].
class BotaoDeAdicionar extends StatelessWidget {
  const BotaoDeAdicionar(this.pessoa, {super.key, this.largo = false});

  final Pessoa pessoa;
  final bool largo;

  @override
  Widget build(BuildContext context) => UmDeCadaVez(
    construir: (fazer) {
      Future<void> adicionar() => fazer(() => _adicionar(context, pessoa));
      return largo
          ? Pilula.larga(
              aoTocar: adicionar,
              child: const Text('Adicionar amigo'),
            )
          : Pilula(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              aoTocar: adicionar,
              child: Text(
                'Adicionar',
                semanticsLabel: 'Adicionar ${pessoa.nome}',
              ),
            );
    },
  );
}

/// Aceita ou recusa o pedido que [pessoa] fez.
class RespostaAoPedido extends StatelessWidget {
  const RespostaAoPedido(this.pessoa, {super.key});

  final Pessoa pessoa;

  @override
  Widget build(BuildContext context) => UmDeCadaVez(
    construir: (fazer) => Row(
      spacing: 10,
      children: [
        Expanded(
          child: Pilula(
            aoTocar: () => fazer(() => _adicionar(context, pessoa)),
            child: Text('Aceitar', semanticsLabel: 'Aceitar ${pessoa.nome}'),
          ),
        ),
        Expanded(
          child: Pilula(
            cor: Cores.linha,
            corDoTexto: Cores.texto,
            aoTocar: () => fazer(() => _desfazer(context, pessoa)),
            child: Text('Recusar', semanticsLabel: 'Recusar ${pessoa.nome}'),
          ),
        ),
      ],
    ),
  );
}

/// O que dá para fazer na página de [pessoa], conforme como a amizade está.
class AcoesDaAmizade extends StatelessWidget {
  const AcoesDaAmizade(this.pessoa, {super.key});

  final Pessoa pessoa;

  @override
  Widget build(BuildContext context) => switch (pessoa.relacao) {
    Relacao.nenhuma => BotaoDeAdicionar(pessoa, largo: true),
    Relacao.recebido => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Text('Você recebeu um pedido de amizade', style: Textos.corpoForte),
        RespostaAoPedido(pessoa),
      ],
    ),
    Relacao.enviado => _Situacao(
      'Pedido enviado',
      acao: 'Cancelar pedido',
      aoTocar: () => _desfazer(context, pessoa),
    ),
    Relacao.amigos => _Situacao(
      'Vocês são amigos',
      acao: 'Desfazer amizade',
      aoTocar: () async {
        final confirmou = await confirmar(
          context,
          titulo: 'Desfazer amizade?',
          texto:
              '${pessoa.nome} sai da sua lista de amigos, e você sai da lista '
              'de ${pessoa.nome}. Para voltar, é preciso um novo pedido.',
          sim: 'Desfazer',
        );
        if (confirmou && context.mounted) await _desfazer(context, pessoa);
      },
    ),
  };
}

class _Situacao extends StatelessWidget {
  const _Situacao(this.texto, {required this.acao, required this.aoTocar});

  final String texto;
  final String acao;
  final Future<void> Function() aoTocar;

  @override
  Widget build(BuildContext context) => UmDeCadaVez(
    construir: (fazer) => Row(
      spacing: 8,
      children: [
        Icone(Icones.certo, tamanho: 20, cor: Cores.lavanda),
        Expanded(child: Text(texto, style: Textos.corpoForte)),
        BotaoDeTexto(acao, aoTocar: () => fazer(aoTocar)),
      ],
    ),
  );
}

/// Bloqueia [pessoa] e volta para a lista de amigos.
class BotaoDeBloquear extends StatelessWidget {
  const BotaoDeBloquear(this.pessoa, {super.key});

  final Pessoa pessoa;

  Future<void> _bloquear(BuildContext context) async {
    final confirmou = await confirmar(
      context,
      titulo: 'Bloquear ${pessoa.nome}?',
      texto:
          'Vocês deixam de ser amigos e não se acham mais no app. '
          '${pessoa.nome} não recebe aviso. Dá para desbloquear em Amigos.',
      sim: 'Bloquear',
    );
    if (!confirmou || !context.mounted) return;
    final amizades = EstadoDoApp.ler(context).amizades;
    if (!await tentar(context, () => amizades.bloquear(pessoa))) return;
    if (!context.mounted) return;
    avisar(context, 'Você bloqueou ${pessoa.nome}.');
    voltar(context, Rotas.amigos);
  }

  @override
  Widget build(BuildContext context) => UmDeCadaVez(
    construir: (fazer) => BotaoDeTexto(
      'Bloquear',
      aoTocar: () => fazer(() => _bloquear(context)),
    ),
  );
}

/// Alguém que a pessoa bloqueou, com o botão para voltar atrás.
class LinhaDeBloqueio extends StatelessWidget {
  const LinhaDeBloqueio(this.pessoa, {super.key});

  final Pessoa pessoa;

  @override
  Widget build(BuildContext context) => UmDeCadaVez(
    construir: (fazer) => Row(
      spacing: 12,
      children: [
        Expanded(child: Text(pessoa.nome, style: Textos.nomeDoJogo)),
        BotaoDeTexto(
          'Desbloquear',
          aoTocar: () => fazer(
            () => tentar(
              context,
              () => EstadoDoApp.ler(context).amizades.desbloquear(pessoa),
            ),
          ),
        ),
      ],
    ),
  );
}

Future<void> _adicionar(BuildContext context, Pessoa pessoa) async {
  final amizades = EstadoDoApp.ler(context).amizades;
  if (!await tentar(context, () => amizades.adicionar(pessoa))) return;
  if (!context.mounted) return;
  avisar(
    context,
    amizades.pessoa(pessoa.id)?.relacao == Relacao.amigos
        ? 'Agora você e ${pessoa.nome} são amigos.'
        : 'Pedido enviado para ${pessoa.nome}.',
  );
}

Future<void> _desfazer(BuildContext context, Pessoa pessoa) =>
    tentar(context, () => EstadoDoApp.ler(context).amizades.desfazer(pessoa));

/// Ignora novos toques enquanto o servidor não responde ao primeiro.
class UmDeCadaVez extends StatefulWidget {
  const UmDeCadaVez({super.key, required this.construir});

  final Widget Function(
    Future<void> Function(Future<void> Function() acao) fazer,
  )
  construir;

  @override
  State<UmDeCadaVez> createState() => _UmDeCadaVezState();
}

class _UmDeCadaVezState extends State<UmDeCadaVez> {
  bool _fazendo = false;

  Future<void> _fazer(Future<void> Function() acao) async {
    if (_fazendo) return;
    setState(() => _fazendo = true);
    await acao();
    if (mounted) setState(() => _fazendo = false);
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: _fazendo ? .5 : 1,
    duration: const Duration(milliseconds: 120),
    child: widget.construir(_fazer),
  );
}
