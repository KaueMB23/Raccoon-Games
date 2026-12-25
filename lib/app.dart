import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'dados/atualizacao.dart';
import 'dados/estado.dart';
import 'dados/novidades.dart';
import 'rotas.dart';
import 'tema/tema.dart';

class RaccoonGames extends StatefulWidget {
  const RaccoonGames({
    super.key,
    required this.estado,
    required this.atualizador,
    required this.jaEntrou,
    required this.aoEntrarOuSair,
    this.avisoTocado,
  });

  final EstadoDoApp estado;
  final Atualizador atualizador;

  /// Quem já passou pelas boas-vindas abre o app direto no Início.
  final bool jaEntrou;
  final ValueChanged<bool> aoEntrarOuSair;

  /// O aviso que abriu o app, se foi um.
  final TipoDeAviso? avisoTocado;

  @override
  State<RaccoonGames> createState() => _RaccoonGamesState();
}

class _RaccoonGamesState extends State<RaccoonGames> {
  late final GoRouter _rotas = criarRotas(
    inicial: switch (widget.avisoTocado) {
      _ when !widget.jaEntrou => Rotas.boasVindas,
      null => Rotas.inicio,
      final aviso => Rotas.doAviso(aviso),
    },
    aoEntrarOuSair: widget.aoEntrarOuSair,
  );

  /// Quem deixa o app aberto também fica sabendo da versão nova.
  late final AppLifecycleListener _aoVoltar;
  StreamSubscription<TipoDeAviso>? _toquesEmAvisos;

  @override
  void initState() {
    super.initState();
    unawaited(widget.atualizador.procurar());
    final avisos = widget.estado.avisos;
    _aoVoltar = AppLifecycleListener(
      onResume: () {
        unawaited(widget.atualizador.procurar());
        if (avisos?.verPermissao() case final vendo?) unawaited(vendo);
      },
    );
    _toquesEmAvisos = avisos?.toques.listen(_abrirAviso);
  }

  /// O que está na tela pode ser de antes do aviso.
  void _abrirAviso(TipoDeAviso tipo) {
    if (!widget.estado.temConta) return;
    _rotas.go(Rotas.doAviso(tipo));
    unawaited(widget.estado.atualizar());
  }

  @override
  void dispose() {
    if (_toquesEmAvisos?.cancel() case final parando?) unawaited(parando);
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
