import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../componentes/blocos.dart';
import '../componentes/icone.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

class TelaDesejos extends StatefulWidget {
  const TelaDesejos({super.key});

  @override
  State<TelaDesejos> createState() => _TelaDesejosState();
}

class _TelaDesejosState extends State<TelaDesejos> {
  bool _soPromocao = false;

  @override
  Widget build(BuildContext context) {
    final desejos = [
      for (final desejo in EstadoDoApp.of(context).desejos)
        if (!_soPromocao || desejo.emPromocao) desejo,
    ];
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(margemDaTela, 20, margemDaTela, 4),
        children: [
          Text('Desejos', style: Textos.titulo),
          const SizedBox(height: 6),
          Text(
            'A compra abre direto na loja que você escolher.',
            style: Textos.corpo.copyWith(color: Cores.textoSuave),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Filtro(
                texto: 'Todos',
                escolhido: !_soPromocao,
                aoTocar: () => setState(() => _soPromocao = false),
              ),
              Filtro(
                texto: 'Em promoção',
                escolhido: _soPromocao,
                aoTocar: () => setState(() => _soPromocao = true),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final desejo in desejos)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _CartaoDoDesejo(desejo),
            ),
        ],
      ),
    );
  }
}

Future<void> _abrirLoja(BuildContext context, Oferta oferta) async {
  final abriu = await launchUrl(
    oferta.link,
    mode: LaunchMode.externalApplication,
  ).catchError((_) => false);
  if (!abriu && context.mounted) {
    avisar(context, 'Não deu para abrir a loja. Tente de novo.');
  }
}

class _CartaoDoDesejo extends StatelessWidget {
  const _CartaoDoDesejo(this.desejo);

  final Desejo desejo;

  @override
  Widget build(BuildContext context) => Cartao(
    raio: 18,
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 14,
          children: [
            Capa(
              desejo.capa,
              nome: desejo.nome,
              largura: 78,
              altura: 104,
              raio: 10,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(desejo.nome, style: Textos.secao),
                  const SizedBox(height: 3),
                  _Preco(desejo.melhorOferta),
                  const SizedBox(height: 7),
                  _BotaoDeCompra(desejo.melhorOferta),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 18,
          children: [
            for (final oferta in desejo.outrasOfertas) _OutraOferta(oferta),
          ],
        ),
      ],
    ),
  );
}

class _Preco extends StatelessWidget {
  const _Preco(this.oferta);

  final Oferta oferta;

  @override
  Widget build(BuildContext context) {
    final desconto = oferta.desconto;
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          reais(oferta.centavos),
          style: Textos.secao.copyWith(fontWeight: FontWeight.w800),
        ),
        if (desconto == null)
          Text('menor preço', style: Textos.pequeno)
        else ...[
          Text(
            reais(oferta.centavosAntes!),
            semanticsLabel: 'antes ${reais(oferta.centavosAntes!)}',
            style: Textos.pequeno.copyWith(
              decoration: TextDecoration.lineThrough,
              decorationColor: Cores.textoSuave,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            decoration: BoxDecoration(
              color: Cores.dourado,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '−$desconto%',
              semanticsLabel: '$desconto% de desconto',
              style: Textos.pequeno.copyWith(
                color: Cores.tinta,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _BotaoDeCompra extends StatelessWidget {
  const _BotaoDeCompra(this.oferta);

  final Oferta oferta;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Pilula(
      aoTocar: () => _abrirLoja(context, oferta),
      altura: 46,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          spacing: 7,
          children: [
            Icone.plataforma(oferta.plataforma, tamanho: 18, cor: Cores.tinta),
            Text('Comprar ${oferta.plataforma.naLoja}'),
            Icone(Icones.sairDoApp, tamanho: 16, cor: Cores.tinta),
          ],
        ),
      ),
    ),
  );
}

class _OutraOferta extends StatelessWidget {
  const _OutraOferta(this.oferta);

  final Oferta oferta;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: InkWell(
      onTap: () => _abrirLoja(context, oferta),
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: alturaDeToque),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            Icone.plataforma(oferta.plataforma, tamanho: 15),
            Text(
              '${oferta.plataforma.nome} ${reais(oferta.centavos)}',
              style: Textos.pequeno.copyWith(
                color: Cores.texto,
                decoration: TextDecoration.underline,
                decorationColor: Cores.textoSuave,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
