import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dados/modelos.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';
import 'fundos.dart';
import 'icone.dart';
import 'imagem.dart';

/// Cartão com o contorno preto grosso do design.
class Cartao extends StatelessWidget {
  const Cartao({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.raio = 16,
    this.cor = Cores.cartao,
    this.borda = Cores.contorno,
    this.fundo,
    this.aoTocar,
  });

  final Widget child;
  final EdgeInsets padding;
  final double raio;
  final Color cor;
  final Color borda;

  /// Desenho atrás do conteúdo, como o xadrez.
  final Widget? fundo;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final conteudo = Padding(padding: padding, child: child);
    return Container(
      padding: const EdgeInsets.all(larguraContorno),
      decoration: BoxDecoration(
        color: borda,
        borderRadius: BorderRadius.circular(raio),
      ),
      child: Material(
        color: cor,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(raio - larguraContorno),
        child: InkWell(
          onTap: aoTocar,
          child: fundo == null
              ? conteudo
              : Stack(
                  children: [
                    Positioned.fill(child: fundo!),
                    conteudo,
                  ],
                ),
        ),
      ),
    );
  }
}

/// Capa do jogo com contorno. Sem [imagem], ou enquanto ela não chega, mostra a
/// inicial do [nome].
class Capa extends StatelessWidget {
  const Capa(
    this.imagem, {
    super.key,
    required this.nome,
    this.largura = 54,
    this.altura = 72,
    this.raio = 8,
  });

  final String? imagem;
  final String nome;
  final double largura;
  final double altura;
  final double raio;

  @override
  Widget build(BuildContext context) {
    final inicial = ExcludeSemantics(
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned.fill(child: Xadrez()),
          Text(
            nome.characters.first.toUpperCase(),
            textScaler: TextScaler.noScaling,
            style: Textos.titulo.copyWith(fontSize: altura * .45),
          ),
        ],
      ),
    );
    return Container(
      width: largura,
      height: altura,
      padding: const EdgeInsets.all(larguraContorno),
      decoration: BoxDecoration(
        color: Cores.contorno,
        borderRadius: BorderRadius.circular(raio),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(raio - larguraContorno),
        child: switch (imagem) {
          final imagem? => Imagem(imagem, reserva: inicial),
          null => inicial,
        },
      ),
    );
  }
}

class Barra extends StatelessWidget {
  const Barra(this.fracao, {super.key, this.altura = 6});

  final double fracao;
  final double altura;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      height: altura,
      alignment: Alignment.centerLeft,
      decoration: ShapeDecoration(
        color: Cores.linha,
        shape: const StadiumBorder(),
      ),
      child: FractionallySizedBox(
        widthFactor: fracao.clamp(0, 1),
        heightFactor: 1,
        child: const DecoratedBox(
          decoration: ShapeDecoration(
            color: Cores.lavanda,
            shape: StadiumBorder(),
          ),
        ),
      ),
    ),
  );
}

/// Botão em forma de pílula.
class Pilula extends StatelessWidget {
  const Pilula({
    super.key,
    required this.child,
    required this.aoTocar,
    this.cor = Cores.lavanda,
    this.corDoTexto = Cores.tinta,
    this.altura = alturaDeToque,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
    this.tamanhoDoTexto = 16,
    this.peso = FontWeight.w700,
    this.selecionada,
  });

  /// Botão largo do fim das telas.
  const Pilula.larga({
    super.key,
    required this.child,
    required this.aoTocar,
    this.cor = Cores.lavanda,
  }) : corDoTexto = Cores.tinta,
       altura = 52,
       padding = const EdgeInsets.symmetric(horizontal: 18),
       tamanhoDoTexto = 18,
       peso = FontWeight.w700,
       selecionada = null;

  final Widget child;
  final VoidCallback aoTocar;
  final Color cor;
  final Color corDoTexto;
  final double altura;
  final EdgeInsets padding;
  final double tamanhoDoTexto;
  final FontWeight peso;

  /// Preenchido só em botões que ligam e desligam, como os filtros.
  final bool? selecionada;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: selecionada,
    child: Material(
      color: cor,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoTocar,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: altura),
          child: Padding(
            padding: padding,
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: DefaultTextStyle.merge(
                style: Textos.corpo.copyWith(
                  color: corDoTexto,
                  fontSize: tamanhoDoTexto,
                  fontWeight: peso,
                ),
                textAlign: TextAlign.center,
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Ação discreta, em texto sublinhado.
class BotaoDeTexto extends StatelessWidget {
  const BotaoDeTexto(this.texto, {super.key, required this.aoTocar});

  final String texto;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => Center(
    widthFactor: 1,
    heightFactor: 1,
    child: Semantics(
      button: true,
      child: InkWell(
        onTap: aoTocar,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Text(
            texto,
            style: Textos.corpoForte.copyWith(
              color: Cores.lavanda,
              decoration: TextDecoration.underline,
              decorationColor: Cores.lavanda,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Pílula de filtro: lavanda quando escolhida.
class Filtro extends StatelessWidget {
  const Filtro({
    super.key,
    required this.texto,
    required this.escolhido,
    required this.aoTocar,
    this.plataforma,
  });

  final String texto;
  final bool escolhido;
  final VoidCallback aoTocar;
  final Plataforma? plataforma;

  @override
  Widget build(BuildContext context) {
    final cor = escolhido ? Cores.tinta : Cores.texto;
    return Pilula(
      aoTocar: aoTocar,
      selecionada: escolhido,
      cor: escolhido ? Cores.lavanda : Cores.cartao,
      corDoTexto: cor,
      peso: FontWeight.w600,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          if (plataforma != null)
            Icone.plataforma(plataforma!, tamanho: 17, cor: cor),
          Text(texto),
        ],
      ),
    );
  }
}

class BotaoRedondo extends StatelessWidget {
  const BotaoRedondo({
    super.key,
    required this.icone,
    required this.descricao,
    required this.aoTocar,
    this.cor = Colors.transparent,
    this.corDoIcone = Cores.texto,
    this.tamanhoDoIcone = 22,
  });

  final Icones icone;
  final String descricao;
  final VoidCallback aoTocar;
  final Color cor;
  final Color corDoIcone;
  final double tamanhoDoIcone;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: descricao,
    child: Material(
      color: cor,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoTocar,
        child: SizedBox.square(
          dimension: alturaDeToque,
          child: Center(
            child: Icone(icone, tamanho: tamanhoDoIcone, cor: corDoIcone),
          ),
        ),
      ),
    ),
  );
}

/// Linha com um interruptor do lado direito.
class LinhaDeMarcar extends StatelessWidget {
  const LinhaDeMarcar({
    super.key,
    required this.titulo,
    required this.marcada,
    required this.aoMudar,
    this.cor = Cores.lavanda,
  });

  final Widget titulo;
  final bool marcada;
  final ValueChanged<bool> aoMudar;
  final Color cor;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: () => aoMudar(!marcada),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: DefaultTextStyle.merge(style: Textos.corpo, child: titulo),
            ),
            Checkbox(
              value: marcada,
              onChanged: (v) => aoMudar(v ?? false),
              activeColor: cor,
              checkColor: Cores.tinta,
              side: const BorderSide(color: Cores.textoSuave, width: 2),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Linha fina entre itens de uma lista.
class Divisoria extends StatelessWidget {
  const Divisoria({super.key});

  @override
  Widget build(BuildContext context) =>
      const SizedBox(height: 1, child: ColoredBox(color: Cores.linha));
}

/// Lista na vertical com uma [Divisoria] entre os itens.
class ComDivisorias extends StatelessWidget {
  const ComDivisorias({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, filho) in children.indexed) ...[
        if (i > 0) const Divisoria(),
        filho,
      ],
    ],
  );
}

/// [ComDivisorias] para listas que podem ser enormes: mostra o começo e um botão
/// para ver mais.
class ListaComMais extends StatefulWidget {
  const ListaComMais({super.key, required this.quantos, required this.linha});

  final int quantos;
  final Widget Function(int i) linha;

  static const noComeco = 10;
  static const porVez = 40;

  @override
  State<ListaComMais> createState() => _ListaComMaisState();
}

class _ListaComMaisState extends State<ListaComMais> {
  int _limite = ListaComMais.noComeco;

  @override
  Widget build(BuildContext context) {
    final visiveis = min(_limite, widget.quantos);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ComDivisorias(
          children: [for (var i = 0; i < visiveis; i++) widget.linha(i)],
        ),
        if (visiveis < widget.quantos)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Pilula(
              cor: Cores.linha,
              corDoTexto: Cores.texto,
              aoTocar: () => setState(() => _limite += ListaComMais.porVez),
              child: Text('Ver mais (${widget.quantos - visiveis})'),
            ),
          ),
      ],
    );
  }
}

/// Nome, detalhe e pontos de uma conquista.
class LinhaDeConquista extends StatelessWidget {
  const LinhaDeConquista({
    super.key,
    required this.conquista,
    required this.detalhe,
    this.jaContou = false,
  });

  final Conquista conquista;
  final Widget detalhe;

  /// A mesma conquista já valeu pontos em outra plataforma.
  final bool jaContou;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(conquista.nome, style: Textos.corpoForte),
                DefaultTextStyle.merge(style: Textos.pequeno, child: detalhe),
              ],
            ),
          ),
          if (jaContou)
            Icone(Icones.certo, tamanho: 22, cor: Cores.textoSuave)
          else
            Text(
              '+${conquista.raridade.pontos}',
              semanticsLabel: '${conquista.raridade.pontos} pontos',
              style: Textos.secao.copyWith(
                color: Cores.dourado,
                fontWeight: FontWeight.w800,
              ),
            ),
        ],
      ),
    ),
  );
}

/// Recado que some sozinho. Com [desfazer], traz um botão para voltar atrás.
void avisar(BuildContext context, String texto, {VoidCallback? desfazer}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(texto),
        persist: false,
        action: desfazer == null
            ? null
            : SnackBarAction(
                label: 'Desfazer',
                textColor: Cores.xadrezEscuro,
                onPressed: desfazer,
              ),
      ),
    );
}

/// Pergunta antes de algo que a pessoa pode não querer. [sim] diz o que o botão
/// faz.
Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  required String texto,
  required String sim,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Cores.cartao,
        title: Text(titulo, style: Textos.secao),
        content: Text(texto, style: Textos.corpo),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(sim),
          ),
        ],
      ),
    ) ??
    false;

/// Abre [pagina] no navegador ou no aplicativo dela.
Future<void> abrirPagina(BuildContext context, Uri pagina) async {
  final abriu = await launchUrl(
    pagina,
    mode: LaunchMode.externalApplication,
  ).catchError((_) => false);
  if (!abriu && context.mounted) {
    avisar(context, 'Não deu para abrir a página. Tente de novo.');
  }
}
