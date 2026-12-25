import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'cores.dart';

/// Espaço padrão entre o conteúdo e a borda da tela.
const margemDaTela = 16.0;

/// Espessura do contorno preto de cartões e capas.
const larguraContorno = 3.0;

/// Altura mínima de qualquer coisa que se toca.
const alturaDeToque = 44.0;

abstract final class Textos {
  static const _base = TextStyle(
    fontFamily: 'Gabarito',
    color: Cores.texto,
    height: 1.35,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  static final corpo = _base.copyWith(fontSize: 16);
  static final corpoForte = corpo.copyWith(fontWeight: FontWeight.w600);
  static final pequeno = _base.copyWith(fontSize: 14, color: Cores.textoSuave);
  static final titulo = _base.copyWith(
    fontSize: 34,
    height: 1.05,
    fontWeight: FontWeight.w800,
  );
  static final secao = _base.copyWith(
    fontSize: 20,
    height: 1.2,
    fontWeight: FontWeight.w700,
  );
  static final nomeDoJogo = _base.copyWith(
    fontSize: 18,
    height: 1.2,
    fontWeight: FontWeight.w700,
  );
}

/// Ícones claros nas barras do sistema, que ficam por cima do app.
const barrasDoSistema = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.light,
);

ThemeData temaRaccoon() {
  const cores = ColorScheme.dark(
    primary: Cores.lavanda,
    onPrimary: Cores.tinta,
    secondary: Cores.dourado,
    onSecondary: Cores.tinta,
    surface: Cores.fundo,
    onSurface: Cores.texto,
    onSurfaceVariant: Cores.textoSuave,
    outline: Cores.linha,
  );
  return ThemeData(
    colorScheme: cores,
    fontFamily: 'Gabarito',
    scaffoldBackgroundColor: Cores.fundo,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: Cores.lavanda,
      selectionHandleColor: Cores.lavanda,
      selectionColor: Color(0x55CBB8F7),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Cores.texto,
      contentTextStyle: Textos.corpo.copyWith(color: Cores.tinta),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
