import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tema/cores.dart';
import '../tema/tema.dart';
import 'icone.dart';

/// Campo de texto com o contorno do design, lavanda quando em uso.
class Campo extends StatelessWidget {
  const Campo({
    super.key,
    required this.dica,
    this.controlador,
    this.aoDigitar,
    this.aoEnviar,
    this.foco = false,
    this.icone,
    this.linhas = 1,
    this.limite,
    this.acao,
    this.corrigir = true,
  });

  final String dica;
  final TextEditingController? controlador;
  final ValueChanged<String>? aoDigitar;

  /// A pessoa tocou no botão do teclado.
  final ValueChanged<String>? aoEnviar;

  /// Abre o teclado assim que a tela aparece.
  final bool foco;
  final Icones? icone;

  /// Altura mínima em linhas. Acima de uma, o campo cresce com o texto.
  final int linhas;

  /// Quantas letras cabem.
  final int? limite;
  final TextInputAction? acao;

  /// O teclado sugere palavras e começa com maiúscula. Atrapalha em um nome de
  /// usuário.
  final bool corrigir;

  @override
  Widget build(BuildContext context) {
    final borda = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(width: larguraContorno),
    );
    return TextField(
      controller: controlador,
      onChanged: aoDigitar,
      onSubmitted: aoEnviar,
      autofocus: foco,
      minLines: linhas,
      maxLines: linhas == 1 ? 1 : linhas * 2,
      textInputAction: acao,
      inputFormatters: [
        if (limite != null) LengthLimitingTextInputFormatter(limite),
      ],
      autocorrect: corrigir,
      enableSuggestions: corrigir,
      textCapitalization: corrigir
          ? TextCapitalization.sentences
          : TextCapitalization.none,
      style: Textos.corpo,
      decoration: InputDecoration(
        filled: true,
        fillColor: Cores.cartao,
        hintText: dica,
        hintStyle: Textos.corpo.copyWith(color: Cores.textoSuave),
        contentPadding: const EdgeInsets.all(14),
        isDense: true,
        prefixIcon: icone == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(left: 14, right: 10),
                child: Icone(icone!, tamanho: 22, cor: Cores.textoSuave),
              ),
        prefixIconConstraints: const BoxConstraints(),
        enabledBorder: borda,
        focusedBorder: borda.copyWith(
          borderSide: const BorderSide(
            width: larguraContorno,
            color: Cores.lavanda,
          ),
        ),
      ),
    );
  }
}
