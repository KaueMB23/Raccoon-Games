import 'package:material_ui/material_ui.dart';

import '../componentes/amizade.dart';
import '../componentes/blocos.dart';
import '../componentes/carimbo.dart';
import '../componentes/linha_do_jogo.dart';
import '../componentes/tela_com_voltar.dart';
import '../componentes/topo_do_perfil.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../dados/repositorio.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

/// O perfil de outra pessoa.
class TelaPessoa extends StatefulWidget {
  const TelaPessoa({super.key, required this.id});

  final String id;

  @override
  State<TelaPessoa> createState() => _TelaPessoaState();
}

class _TelaPessoaState extends State<TelaPessoa> {
  ErroDeDados? _erro;

  @override
  void initState() {
    super.initState();
    _abrir();
  }

  Future<void> _abrir() async {
    try {
      await EstadoDoApp.ler(context).amizades.abrir(widget.id);
    } on ErroDeDados catch (erro) {
      if (mounted) setState(() => _erro = erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pessoa = EstadoDoApp.of(context).amizades.pessoa(widget.id);
    if (pessoa == null) {
      return TelaComVoltar(
        voltarPara: Rotas.amigos,
        children: [
          Text(
            _erro?.mensagem ?? 'Abrindo o perfil...',
            style: Textos.corpo.copyWith(color: Cores.textoSuave),
          ),
        ],
      );
    }
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: TopoDoPerfil(
            nome: pessoa.nome,
            foto: pessoa.foto,
            nivel: pessoa.nivel,
            conquistas: pessoa.conquistas,
            voltarPara: Rotas.amigos,
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(margemDaTela, 20, margemDaTela, 0),
          sliver: SliverList.list(
            children: [
              AcoesDaAmizade(pessoa),
              const SizedBox(height: 16),
              _Casos(pessoa.casos),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: BotaoDeBloquear(pessoa),
              ),
              const SizedBox(height: 16),
              Text('Jogos', style: Textos.secao),
              const SizedBox(height: 6),
              if (!pessoa.mostraJogos)
                Text(
                  'Só os amigos de ${pessoa.nome} veem esta lista.',
                  style: Textos.corpo.copyWith(color: Cores.textoSuave),
                ),
            ],
          ),
        ),
        if (pessoa.mostraJogos) _Jogos(pessoa.id),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    );
  }
}

class _Casos extends StatelessWidget {
  const _Casos(this.quantos);

  final int quantos;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Cartao(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: Row(
        spacing: 16,
        children: [
          ExcludeSemantics(
            child: Opacity(
              opacity: quantos == 0 ? .4 : 1,
              child: const CarimboCasoEncerrado(),
            ),
          ),
          Expanded(
            child: Text(casosEncerrados(quantos), style: Textos.nomeDoJogo),
          ),
        ],
      ),
    ),
  );
}

/// A lista de jogos, que só é lida quando a pessoa pode ver.
class _Jogos extends StatefulWidget {
  const _Jogos(this.id);

  final String id;

  @override
  State<_Jogos> createState() => _JogosState();
}

class _JogosState extends State<_Jogos> {
  late final Future<List<Jogo>> _jogos = EstadoDoApp.ler(context).amizades
      .jogosDe(widget.id);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _jogos,
    builder: (context, leitura) => switch (leitura) {
      AsyncSnapshot(data: final jogos?) when jogos.isNotEmpty =>
        SliverList.builder(
          itemCount: jogos.length,
          itemBuilder: (_, i) => LinhaDoJogo(jogos[i]),
        ),
      _ => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: margemDaTela),
        sliver: SliverToBoxAdapter(
          child: Text(switch (leitura) {
            AsyncSnapshot(error: ErroDeDados(:final mensagem)) => mensagem,
            AsyncSnapshot(hasError: true) =>
              'Não deu para ler os jogos. Tente de novo daqui a pouco.',
            AsyncSnapshot(hasData: true) => 'Nenhum jogo ainda.',
            _ => 'Buscando os jogos...',
          }, style: Textos.corpo.copyWith(color: Cores.textoSuave)),
        ),
      ),
    },
  );
}
