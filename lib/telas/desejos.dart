import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/escolha.dart';
import '../componentes/icone.dart';
import '../componentes/ligar_steam.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../dados/ordens.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

class TelaDesejos extends StatefulWidget {
  const TelaDesejos({super.key});

  @override
  State<TelaDesejos> createState() => _TelaDesejosState();
}

class _TelaDesejosState extends State<TelaDesejos> {
  bool _soPromocao = false;
  OrdemDosDesejos _ordem = OrdemDosDesejos.menorPreco;

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    final desejos = _ordem.aplicar([
      for (final desejo in estado.desejos)
        if (!_soPromocao || desejo.emPromocao) desejo,
    ]);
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
              if (estado.desejos.isNotEmpty)
                Escolha(
                  titulo: 'Ordenar por',
                  icone: Icones.ordem,
                  opcoes: OrdemDosDesejos.values,
                  atual: _ordem,
                  aoEscolher: (o) => setState(() => _ordem = o),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (!estado.temConta)
            const ConviteDaSteam(
              'Sua lista de desejos aparece aqui, com o preço e o botão que '
              'abre a loja.',
            )
          else if (desejos.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Text(
                estado.desejos.isEmpty
                    ? 'Sua lista de desejos da Steam está vazia.'
                    : 'Nenhum jogo da lista está em promoção agora.',
                textAlign: TextAlign.center,
                style: Textos.corpo.copyWith(color: Cores.textoSuave),
              ),
            ),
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
                  _Preco(desejo),
                  const SizedBox(height: 7),
                  _BotaoDeCompra(desejo.melhorOferta),
                ],
              ),
            ),
          ],
        ),
        if (desejo.outrasOfertas.isEmpty)
          const SizedBox(height: 10)
        else ...[
          const SizedBox(height: 4),
          Wrap(
            spacing: 18,
            children: [
              for (final oferta in desejo.outrasOfertas) _OutraOferta(oferta),
            ],
          ),
        ],
      ],
    ),
  );
}

class _Preco extends StatelessWidget {
  const _Preco(this.desejo);

  final Desejo desejo;

  @override
  Widget build(BuildContext context) {
    final oferta = desejo.melhorOferta;
    final desconto = oferta.desconto;
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(switch (oferta.centavos) {
          null => desejo.emBreve ? 'Em breve' : 'Sem preço na loja',
          0 => 'Grátis',
          final centavos => reais(centavos),
        }, style: Textos.secao.copyWith(fontWeight: FontWeight.w800)),
        if (desconto == null) ...[
          if (desejo.outrasOfertas.isNotEmpty)
            Text('menor preço', style: Textos.pequeno),
        ] else ...[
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
      aoTocar: () => abrirPagina(context, oferta.link),
      altura: 46,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          spacing: 7,
          children: [
            Icone.plataforma(oferta.plataforma, tamanho: 18, cor: Cores.tinta),
            Text(
              oferta.centavos == null || oferta.centavos == 0
                  ? 'Ver ${oferta.plataforma.naLoja}'
                  : 'Comprar ${oferta.plataforma.naLoja}',
            ),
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
      onTap: () => abrirPagina(context, oferta.link),
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: alturaDeToque),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            Icone.plataforma(oferta.plataforma, tamanho: 15),
            Text(
              [
                oferta.plataforma.nome,
                if (oferta.centavos case final centavos?) reais(centavos),
              ].join(' '),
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
