import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'dados/atualizacao.dart';
import 'dados/estado.dart';
import 'rotas.dart';
import 'tema/tema.dart';

class RaccoonGames extends StatefulWidget {
  const RaccoonGames({
    super.key,
    required this.estado,
    required this.atualizador,
    required this.jaEntrou,
    required this.aoEntrarOuSair,
  });

  final EstadoDoApp estado;
  final Atualizador atualizador;

  /// Quem já passou pelas boas-vindas abre o app direto no Início.
  final bool jaEntrou;
  final ValueChanged<bool> aoEntrarOuSair;

  @override
  State<RaccoonGames> createState() => _RaccoonGamesState();
}

class _RaccoonGamesState extends State<RaccoonGames> {
  late final GoRouter _rotas = criarRotas(
    inicial: widget.jaEntrou ? Rotas.inicio : Rotas.boasVindas,
    aoEntrarOuSair: widget.aoEntrarOuSair,
  );

  /// Quem deixa o app aberto também fica sabendo da versão nova.
  late final AppLifecycleListener _aoVoltar;

  @override
  void initState() {
    super.initState();
    unawaited(widget.atualizador.procurar());
    _aoVoltar = AppLifecycleListener(onResume: widget.atualizador.procurar);
  }

  @override
  void dispose() {
    _aoVoltar.dispose();
    _rotas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EscopoDoEstado(
    estado: widget.estado,
    child: EscopoDaAtualizacao(
      atualizador: widget.atualizador,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: barrasDoSistema,
        child: MaterialApp.router(
          title: 'Raccoon Games',
          debugShowCheckedModeBanner: false,
          theme: temaRaccoon(),
          // Menus do sistema, como copiar e colar, também em português.
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: _rotas,
        ),
      ),
    ),
  );
}
