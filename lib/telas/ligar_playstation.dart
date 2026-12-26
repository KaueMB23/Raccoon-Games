import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../componentes/amizade.dart';
import '../componentes/blocos.dart';
import '../componentes/campo.dart';
import '../componentes/tela_com_voltar.dart';
import '../dados/estado.dart';
import '../dados/repositorio.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

final _siteDaPsn = Uri.https('www.playstation.com', '/acct/management');

/// Liga a conta do PlayStation. A Sony não tem uma página de login para outros
/// aplicativos, então a pessoa diz quem é e prova isso com um código no perfil dela.
class TelaLigarPlayStation extends StatefulWidget {
  const TelaLigarPlayStation({super.key});

  @override
  State<TelaLigarPlayStation> createState() => _TelaLigarPlayStationState();
}

class _TelaLigarPlayStationState extends State<TelaLigarPlayStation> {
  final _nome = TextEditingController();

  /// A conta que o servidor achou e o código que falta pôr nela.
  LigacaoDoPlayStation? _achada;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _ligar() async {
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      avisar(context, 'Escreva seu ID online.');
      return;
    }
    FocusScope.of(context).unfocus();
    final estado = EstadoDoApp.ler(context);
    await tentar(context, () async {
      final ligacao = await estado.ligarPlayStation(nome);
      if (!mounted) return;
      if (ligacao.ligada) {
        avisar(context, 'PlayStation ligado. Seus jogos chegam aos poucos.');
        voltar(context, Rotas.perfil);
        return;
      }
      if (_achada != null) {
        avisar(
          context,
          'O código ainda não apareceu no seu perfil. A PSN pode levar uns '
          'minutos para mostrar.',
        );
      }
      setState(() => _achada = ligacao);
    });
  }

  @override
  Widget build(BuildContext context) => TelaComVoltar(
    voltarPara: Rotas.perfil,
    children: [
      Text('Ligar o PlayStation', style: Textos.titulo),
      const SizedBox(height: 6),
      ...switch (_achada) {
        null => _quemE(),
        final achada => _provar(achada),
      },
    ],
  );

  List<Widget> _quemE() => [
    Text(
      'O app lê seus jogos e troféus pelo seu ID online. Ele nunca pede sua '
      'senha da PSN.',
      style: Textos.corpo.copyWith(color: Cores.textoSuave),
    ),
    const SizedBox(height: 20),
    Text('1. Abra seu histórico de jogos', style: Textos.secao),
    const SizedBox(height: 6),
    Text(
      'No site do PlayStation, vá em Configurações de privacidade, depois em '
      'Jogos | Mídia, e deixe Histórico de jogos em Qualquer pessoa.',
      style: Textos.corpo,
    ),
    const SizedBox(height: 10),
    _botaoDoSite(),
    const SizedBox(height: 24),
    Text('2. Diga seu ID online', style: Textos.secao),
    const SizedBox(height: 10),
    Campo(
      controlador: _nome,
      dica: 'Seu nome na PSN',
      limite: 16,
      corrigir: false,
      acao: TextInputAction.done,
    ),
    const SizedBox(height: 20),
    _botaoDeLigar('Continuar'),
  ];

  List<Widget> _provar(LigacaoDoPlayStation achada) => [
    Text(
      'Achamos ${achada.nome}. Falta mostrar que a conta é sua.',
      style: Textos.corpo.copyWith(color: Cores.textoSuave),
    ),
    const SizedBox(height: 20),
    Text('3. Escreva este código no seu perfil', style: Textos.secao),
    const SizedBox(height: 10),
    Cartao(
      padding: const EdgeInsets.all(16),
      child: Column(
        spacing: 14,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: SelectableText(
              achada.codigo,
              style: Textos.titulo.copyWith(color: Cores.dourado),
            ),
          ),
          Pilula(
            aoTocar: () async {
              await Clipboard.setData(ClipboardData(text: achada.codigo));
              if (mounted) avisar(context, 'Código copiado.');
            },
            child: const Text('Copiar código'),
          ),
        ],
      ),
    ),
    const SizedBox(height: 14),
    Text(
      'Ele vai no campo Sobre mim. No PlayStation App, toque na sua foto e em '
      'Editar perfil. No site, abra Perfil. Depois de ligar, você pode apagar.',
      style: Textos.corpo,
    ),
    const SizedBox(height: 10),
    _botaoDoSite(),
    const SizedBox(height: 24),
    _botaoDeLigar('Já escrevi'),
    const SizedBox(height: 6),
    BotaoDeTexto(
      'Usar outro ID online',
      aoTocar: () => setState(() => _achada = null),
    ),
  ];

  Widget _botaoDoSite() => Align(
    alignment: Alignment.centerLeft,
    child: Pilula(
      cor: Cores.linha,
      corDoTexto: Cores.texto,
      aoTocar: () => abrirPagina(context, _siteDaPsn),
      child: const Text('Abrir o site do PlayStation'),
    ),
  );

  Widget _botaoDeLigar(String texto) => UmDeCadaVez(
    construir: (fazer) =>
        Pilula.larga(aoTocar: () => fazer(_ligar), child: Text(texto)),
  );
}
