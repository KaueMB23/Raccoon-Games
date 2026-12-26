import 'dart:math';

import 'package:flutter/foundation.dart';

import 'formatos.dart';
import 'modelos.dart';
import 'nivel.dart';

/// O que pode virar uma notificação. No Android, cada um é um canal, que a pessoa
/// também liga e desliga nos ajustes do celular.
enum TipoDeAviso {
  conquista('Conquista nova', 'Quando você ganha uma conquista.'),
  nivel('Quando eu subir de nível', 'Quando seus pontos fazem você subir.'),
  promocao(
    'Promoção na lista de desejos',
    'Quando um jogo da sua lista de desejos entra em promoção.',
  );

  const TipoDeAviso(this.nome, this.descricao);

  final String nome;
  final String descricao;
}

/// Uma notificação. Aparece também com a tela bloqueada, então só fala de jogo,
/// conquista e preço.
@immutable
class Aviso {
  const Aviso(this.tipo, this.titulo, this.texto);

  final TipoDeAviso tipo;
  final String titulo;
  final String texto;
}

/// Até onde a pessoa já foi avisada.
@immutable
class JaVisto {
  const JaVisto({
    required this.ultimaConquista,
    required this.nivel,
    required this.promocoes,
    this.contas = const {Plataforma.steam},
  });

  factory JaVisto.deJson(Map dados) => JaVisto(
    ultimaConquista: DateTime.fromMillisecondsSinceEpoch(
      dados['ultimaConquista'] as int,
    ),
    nivel: dados['nivel'] as int,
    promocoes: (dados['promocoes'] as Map).cast(),
    contas: {
      // Até a versão 0.5.1 só havia a Steam.
      for (final nome in dados['contas'] as List? ?? const ['steam'])
        Plataforma.values.byName(nome as String),
    },
  );

  final DateTime ultimaConquista;
  final int nivel;

  /// O preço de cada promoção em andamento, em centavos, pelo link da loja.
  final Map<String, int> promocoes;

  /// As contas que já tinham sido lidas.
  final Set<Plataforma> contas;

  Map<String, Object> paraJson() => {
    'ultimaConquista': ultimaConquista.millisecondsSinceEpoch,
    'nivel': nivel,
    'promocoes': promocoes,
    'contas': [for (final conta in contas) conta.name],
  };
}

/// O que mudou em [biblioteca] desde [antes], e o que guardar para a próxima vez.
///
/// Sem [antes], é a primeira leitura da conta: as conquistas e o nível que a
/// pessoa já tinha não são novidade, mas as promoções de agora são. Vale o mesmo
/// para uma conta que acabou de ser ligada.
(List<Aviso>, JaVisto) procurarNovidades(
  Biblioteca biblioteca,
  JaVisto? antes, {
  required DateTime agora,
}) {
  final nivel = Nivel.dosPontos(biblioteca.perfil.pontos);
  // Enquanto os jogos de uma conta nova chegam, o nível sobe sem ser novidade.
  final chegando = {
    for (final conta in biblioteca.contas)
      if (conta.chegando) conta.plataforma,
  };
  final contas = {
    ...?antes?.contas,
    Plataforma.steam,
    // Uma conta sem pontos pode estar só esperando a primeira leitura.
    for (final MapEntry(key: plataforma, value: pontos)
        in biblioteca.perfil.pontosPorPlataforma.entries)
      if (pontos > 0 && !chegando.contains(plataforma)) plataforma,
  };
  final contasAntes = antes?.contas ?? const <Plataforma>{};
  final nivelAntes = contas.length > contasAntes.length || chegando.isNotEmpty
      ? max(antes?.nivel ?? 0, nivel.numero)
      : antes!.nivel;

  final conquistas = [
    for (final recente in biblioteca.recentes)
      if (recente.ganhaEm case final ganhaEm?
          when antes != null &&
              contasAntes.contains(recente.plataforma) &&
              ganhaEm.isAfter(antes.ultimaConquista))
        recente,
  ];
  final ultimaConquista = [
    ?antes?.ultimaConquista,
    for (final recente in biblioteca.recentes) ?recente.ganhaEm,
  ].fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);

  // Um jogo que não veio desta vez continua como estava, para uma falha da loja
  // não virar aviso repetido quando ele voltar.
  final promocoes = {...?antes?.promocoes};
  final baixaram = <Desejo>[];
  for (final desejo in biblioteca.desejos) {
    final jogo = '${desejo.melhorOferta.link}';
    final precoAntes = promocoes.remove(jogo);
    if (!desejo.emPromocao) continue;
    final preco = promocoes[jogo] = desejo.melhorOferta.centavos!;
    if (precoAntes == null || preco < precoAntes) baixaram.add(desejo);
  }

  return (
    [
      if (conquistas.isNotEmpty) _dasConquistas(conquistas),
      if (nivel.numero > nivelAntes)
        Aviso(
          TipoDeAviso.nivel,
          'Você chegou ao nível ${nivel.numero}!',
          'Faltam ${milhar(nivel.faltam)} pontos para o próximo.',
        ),
      if (baixaram.isNotEmpty) _dasPromocoes(baixaram),
    ],
    JaVisto(
      // Sem nenhuma conquista ainda, só contam as que vierem a partir de agora.
      ultimaConquista: ultimaConquista ?? agora,
      // A raridade varia com o tempo e pode tirar uns pontos. Voltar ao mesmo
      // nível não é novidade.
      nivel: nivel.numero > nivelAntes ? nivel.numero : nivelAntes,
      promocoes: promocoes,
      contas: contas,
    ),
  );
}

Aviso _dasConquistas(List<ConquistaRecente> novas) {
  final pontos = novas.fold(0, (soma, r) => soma + r.conquista.raridade.pontos);
  if (novas case [final nova]) {
    return Aviso(
      TipoDeAviso.conquista,
      'Conquista nova: ${nova.conquista.nome}',
      '${nova.jogo} · ${nova.conquista.raridade.nome} · +$pontos pontos',
    );
  }
  final jogos = {for (final nova in novas) nova.jogo};
  return Aviso(
    TipoDeAviso.conquista,
    '${novas.length} conquistas novas · +$pontos pontos',
    [
      for (final jogo in jogos)
        '$jogo: ${[for (final nova in novas)
          if (nova.jogo == jogo) nova.conquista.nome].join(', ')}',
    ].join('\n'),
  );
}

/// Em uma grande promoção da loja, metade da lista pode baixar no mesmo dia.
const _promocoesNoTexto = 5;

Aviso _dasPromocoes(List<Desejo> baixaram) {
  if (baixaram case [Desejo(:final nome, melhorOferta: final oferta)]) {
    return Aviso(
      TipoDeAviso.promocao,
      '$nome está em promoção',
      oferta.centavos == 0
          ? 'De graça ${oferta.plataforma.naLoja}. Antes custava '
                '${reais(oferta.centavosAntes!)}.'
          : 'De ${reais(oferta.centavosAntes!)} por '
                '${reais(oferta.centavos!)} ${oferta.plataforma.naLoja} '
                '(−${oferta.desconto}%).',
    );
  }
  final maiores = [...baixaram]
    ..sort((a, b) => b.melhorOferta.desconto! - a.melhorOferta.desconto!);
  final sobram = maiores.length - _promocoesNoTexto;
  return Aviso(
    TipoDeAviso.promocao,
    '${baixaram.length} jogos da sua lista estão em promoção',
    [
      for (final Desejo(:nome, melhorOferta: oferta) in maiores.take(
        _promocoesNoTexto,
      ))
        '$nome: ${oferta.centavos == 0 ? 'de graça' : reais(oferta.centavos!)} '
            '(−${oferta.desconto}%)',
      if (sobram > 0) 'E mais $sobram.',
    ].join('\n'),
  );
}
