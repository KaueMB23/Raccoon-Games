import 'package:material_ui/material_ui.dart';

import '../componentes/blocos.dart';
import '../componentes/icone.dart';
import '../componentes/rank.dart';
import '../componentes/tela_com_voltar.dart';
import '../dados/estado.dart';
import '../dados/formatos.dart';
import '../dados/modelos.dart';
import '../dados/nivel.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

const _coresDasPlataformas = {
  Plataforma.steam: Cores.lavanda,
  Plataforma.xbox: Cores.dourado,
  Plataforma.playstation: Cores.texto,
};

class TelaMeuNivel extends StatelessWidget {
  const TelaMeuNivel({super.key});

  @override
  Widget build(BuildContext context) {
    final estado = EstadoDoApp.of(context);
    final nivel = estado.nivel;
    final perfil = estado.perfil;
    return TelaComVoltar(
      voltarPara: Rotas.inicio,
      children: [
        Text('Nível ${nivel.numero}', style: Textos.titulo),
        const SizedBox(height: 6),
        Text(switch (perfil.pontosPorPlataforma.keys.toList()) {
          [] => 'Ligue uma conta para ganhar pontos',
          [final unica] => '${milhar(perfil.pontos)} pontos ${unica.onde}',
          final varias =>
            '${milhar(perfil.pontos)} pontos somando '
                '${emLista([for (final p in varias) p.nome])}',
        }, style: Textos.corpo.copyWith(fontSize: 17, color: Cores.textoSuave)),
        const SizedBox(height: 12),
        CartaoDosRanks(nivel.rank),
        if (perfil.pontos > 0) ...[
          const SizedBox(height: 12),
          Cartao(
            raio: 18,
            child: _PontosPorPlataforma(perfil.pontosPorPlataforma),
          ),
        ],
        const SizedBox(height: 16),
        Text('Quanto mais rara, mais vale', style: Textos.secao),
        const SizedBox(height: 4),
        Text(
          'Se repetir em outra plataforma, conta só uma vez. Jogos adicionados '
          'à mão não dão pontos. Cada jogo soma no máximo '
          '${milhar(Nivel.limitePorJogo)}, para ninguém subir só com jogos de '
          'conquista fácil.',
          style: Textos.pequeno.copyWith(fontSize: 15),
        ),
        const SizedBox(height: 10),
        for (final raridade in Raridade.values) ...[
          const Divisoria(),
          _LinhaDeRaridade(
            raridade,
            perfil.conquistasPorRaridade[raridade] ?? 0,
          ),
        ],
        if (perfil.pontosAcimaDoLimite > 0) ...[
          const Divisoria(),
          _AcimaDoLimite(perfil.pontosAcimaDoLimite),
        ],
        const Divisoria(),
        const SizedBox(height: 10),
        Text(
          'Até o nível ${Nivel.virada}, cada nível pede ${Nivel.passo} pontos '
          'a mais que o anterior. Depois, só ${Nivel.passoDepois} a mais. Do '
          '${nivel.numero} ao ${nivel.numero + 1} são ${milhar(nivel.custo)}.',
          style: Textos.pequeno.copyWith(fontSize: 15),
        ),
      ],
    );
  }
}

class _PontosPorPlataforma extends StatelessWidget {
  const _PontosPorPlataforma(this.pontos);

  final Map<Plataforma, int> pontos;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('De onde vêm seus pontos', style: Textos.secao),
      const SizedBox(height: 12),
      Container(
        height: 34,
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.all(larguraContorno),
        decoration: BoxDecoration(
          color: Cores.contorno,
          borderRadius: BorderRadius.circular(10),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: Row(
            spacing: 3,
            children: [
              for (final MapEntry(key: plataforma, value: valor)
                  in pontos.entries)
                if (valor > 0)
                  Expanded(
                    flex: valor,
                    child: ColoredBox(
                      color: _coresDasPlataformas[plataforma]!,
                      child: const SizedBox.expand(),
                    ),
                  ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      for (final MapEntry(key: plataforma, value: valor) in pontos.entries)
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              spacing: 10,
              children: [
                Icone.plataforma(
                  plataforma,
                  tamanho: 20,
                  cor: _coresDasPlataformas[plataforma]!,
                ),
                Expanded(child: Text(plataforma.nome, style: Textos.corpo)),
                Text(
                  milhar(valor),
                  style: Textos.corpo.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class _LinhaDeRaridade extends StatelessWidget {
  const _LinhaDeRaridade(this.raridade, this.quantas);

  final Raridade raridade;
  final int quantas;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        spacing: 12,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 58),
            child: Text(
              '+${raridade.pontos}',
              style: Textos.secao.copyWith(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: Cores.dourado,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(raridade.nome, style: Textos.corpoForte),
                Text(raridade.faixa, style: Textos.pequeno),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                milhar(quantas * raridade.pontos),
                style: Textos.corpo.copyWith(fontWeight: FontWeight.w700),
              ),
              Text('${milhar(quantas)} conquistas', style: Textos.pequeno),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Fecha a conta: as linhas de raridade menos isto dão o total de pontos.
class _AcimaDoLimite extends StatelessWidget {
  const _AcimaDoLimite(this.pontos);

  final int pontos;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Text('Passou do limite por jogo', style: Textos.corpoForte),
          ),
          Text(
            '−${milhar(pontos)}',
            style: Textos.corpo.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    ),
  );
}
