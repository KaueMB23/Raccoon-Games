import 'package:material_ui/material_ui.dart';

import '../componentes/amizade.dart';
import '../componentes/blocos.dart';
import '../componentes/campo.dart';
import '../componentes/icone.dart';
import '../componentes/tela_com_voltar.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

/// Busca pelo nome, pedidos de amizade e a lista de amigos.
class TelaAmigos extends StatefulWidget {
  const TelaAmigos({super.key, this.buscarJa = false});

  /// Abre com o teclado pronto para escrever o nome.
  final bool buscarJa;

  @override
  State<TelaAmigos> createState() => _TelaAmigosState();
}

class _TelaAmigosState extends State<TelaAmigos> {
  /// O mesmo mínimo que o servidor aceita.
  static const _letras = 2;

  final _nome = TextEditingController();
  bool _buscando = false;

  /// O que foi buscado e quem apareceu. Nulo antes da primeira busca.
  ({String nome, List<String> ids})? _achados;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    final nome = _nome.text.trim();
    if (_buscando) return;
    if (nome.length < _letras) {
      avisar(context, 'Escreva pelo menos $_letras letras do nome.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _buscando = true);
    await tentar(context, () async {
      final ids = await EstadoDoApp.ler(context).amizades.buscar(nome);
      _achados = (nome: nome, ids: ids);
    });
    if (mounted) setState(() => _buscando = false);
  }

  @override
  Widget build(BuildContext context) {
    final amizades = EstadoDoApp.of(context).amizades;
    final amigos = amizades.amigos;
    final recebidos = amizades.pedidosRecebidos;
    final enviados = amizades.pedidosEnviados;
    return TelaComVoltar(
      voltarPara: Rotas.perfil,
      children: [
        Text('Amigos', style: Textos.titulo),
        const SizedBox(height: 16),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: Campo(
                controlador: _nome,
                dica: 'Nome na Steam',
                icone: Icones.buscar,
                acao: TextInputAction.search,
                aoEnviar: (_) => _buscar(),
                foco: widget.buscarJa,
              ),
            ),
            Pilula(
              altura: 50,
              aoTocar: _buscar,
              child: Text(_buscando ? 'Buscando' : 'Buscar'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Aparece quem já entrou no Raccoon Games com a Steam.',
          style: Textos.pequeno,
        ),
        if (_achados case (:final nome, :final ids)) ...[
          const SizedBox(height: 20),
          Text(
            ids.isEmpty ? 'Ninguém com "$nome"' : 'Resultados para "$nome"',
            style: Textos.secao,
          ),
          if (ids.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Confira o nome. A pessoa também precisa ter aberto o app pelo '
                'menos uma vez na versão nova.',
                style: Textos.corpo.copyWith(color: Cores.textoSuave),
              ),
            )
          else
            _Pessoas([for (final id in ids) ?amizades.pessoa(id)]),
        ],
        if (recebidos.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Pedidos para você', style: Textos.secao),
          _Pessoas(recebidos),
        ],
        const SizedBox(height: 20),
        Text(
          amigos.isEmpty
              ? 'Seus amigos'
              : 'Seus amigos (${milhar(amigos.length)})',
          style: Textos.secao,
        ),
        if (amigos.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(switch (amizades.erro) {
              final erro? => erro.mensagem,
              null when !amizades.carregou => 'Buscando seus amigos...',
              null => 'Quando alguém aceitar seu pedido, aparece aqui.',
            }, style: Textos.corpo.copyWith(color: Cores.textoSuave)),
          )
        else
          _Pessoas(amigos),
        if (enviados.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Esperando resposta', style: Textos.secao),
          _Pessoas(enviados),
        ],
        if (amizades.bloqueadas case final bloqueadas
            when bloqueadas.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Quem você bloqueou', style: Textos.secao),
          for (final pessoa in bloqueadas)
            LinhaDeBloqueio(pessoa, key: ValueKey(pessoa.id)),
        ],
      ],
    );
  }
}

class _Pessoas extends StatelessWidget {
  const _Pessoas(this.pessoas);

  final List<Pessoa> pessoas;

  @override
  Widget build(BuildContext context) => ListaComMais(
    quantos: pessoas.length,
    linha: (i) => LinhaDaPessoa(pessoas[i], key: ValueKey(pessoas[i].id)),
  );
}
