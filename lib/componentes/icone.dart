import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/modelos.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

/// Ícones de traço do design, em assets/icones.
enum Icones {
  inicio('home'),
  jogos('jogos'),
  desejos('heart'),
  reviews('review'),
  perfil('user'),
  amigos('amigos'),
  voltar('back'),
  avancar('go'),
  fechar('x'),
  buscar('search'),
  filtro('filtro'),
  ordem('ordem'),
  cadeado('lock'),
  certo('check'),
  denunciar('flag'),
  sairDoApp('ext'),
  pata('pata');

  const Icones(this._arquivo);

  final String _arquivo;

  String get caminho => 'assets/icones/$_arquivo.svg';
}

/// Desenho de uma cor só. É decorativo: o texto ao lado é que é lido em voz
/// alta pelo leitor de tela.
class Icone extends StatelessWidget {
  Icone(Icones icone, {super.key, this.tamanho = 24, this.cor = Cores.texto})
    : _caminho = icone.caminho;

  Icone.plataforma(
    Plataforma plataforma, {
    super.key,
    this.tamanho = 16,
    this.cor = Cores.texto,
  }) : _caminho = plataforma.logo;

  final String _caminho;
  final double tamanho;
  final Color cor;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    _caminho,
    width: tamanho,
    height: tamanho,
    colorFilter: ColorFilter.mode(cor, BlendMode.srcIn),
    excludeFromSemantics: true,
  );
}

/// Logo e nome da plataforma, sempre juntos.
class NomeDaPlataforma extends StatelessWidget {
  const NomeDaPlataforma(
    this.plataforma, {
    super.key,
    this.cor = Cores.textoSuave,
    this.tamanho = 14,
  });

  final Plataforma plataforma;
  final Color cor;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icone.plataforma(plataforma, tamanho: tamanho, cor: cor),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          plataforma.nome,
          style: Textos.pequeno.copyWith(color: cor),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}

/// Nota em patas, de 1 a 5.
class Patas extends StatelessWidget {
  const Patas(this.nota, {super.key, this.vazia = Cores.linha});

  final int nota;
  final Color vazia;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$nota de 5 patas',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 3,
      children: [
        for (var i = 1; i <= 5; i++)
          Icone(
            Icones.pata,
            tamanho: 18,
            cor: i <= nota ? Cores.dourado : vazia,
          ),
      ],
    ),
  );
}
