import 'package:material_ui/material_ui.dart';

import '../componentes/amizade.dart';
import '../componentes/blocos.dart';
import '../componentes/cartao_da_review.dart';
import '../componentes/tela_com_voltar.dart';
import '../dados/estado.dart';
import '../dados/modelos.dart';
import '../rotas.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';

/// Onde quem criou o app decide o que fazer com as reviews denunciadas.
class TelaDenuncias extends StatelessWidget {
  const TelaDenuncias({super.key});

  @override
  Widget build(BuildContext context) {
    final denuncias = EstadoDoApp.of(context).denuncias;
    final paraVer = denuncias.where((d) => !d.tirada);
    final tiradas = denuncias.where((d) => d.tirada);
    return TelaComVoltar(
      voltarPara: Rotas.reviews,
      children: [
        Text('Denúncias', style: Textos.titulo),
        const SizedBox(height: 8),
        Text(
          paraVer.isEmpty
              ? 'Nenhuma review para olhar agora.'
              : 'Até você decidir, elas continuam no ar para quem não '
                    'denunciou.',
          style: Textos.corpo.copyWith(color: Cores.textoSuave),
        ),
        const SizedBox(height: 14),
        for (final denuncia in paraVer) _Denunciada(denuncia),
        if (tiradas.isNotEmpty) ...[
          Text('Fora do ar', style: Textos.secao),
          const SizedBox(height: 10),
          for (final denuncia in tiradas) _Denunciada(denuncia),
        ],
      ],
    );
  }
}

class _Denunciada extends StatelessWidget {
  _Denunciada(this.denuncia) : super(key: ValueKey(denuncia.review.id));

  final Denuncia denuncia;

  Future<void> _julgar(BuildContext context, {required bool tirar}) async {
    final estado = EstadoDoApp.ler(context);
    if (!await tentar(context, () => estado.julgar(denuncia, tirar: tirar))) {
      return;
    }
    if (!context.mounted) return;
    avisar(
      context,
      tirar
          ? 'A review saiu do ar. Quem escreveu vê isso no cartão dela.'
          : denuncia.tirada
          ? 'A review voltou ao ar.'
          : 'A review continua no ar.',
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (denuncia.motivos.isNotEmpty) ...[
          Text(
            [
              for (final MapEntry(key: motivo, value: quantas)
                  in denuncia.motivos.entries)
                quantas == 1 ? motivo.nome : '${motivo.nome} ($quantas)',
            ].join(', '),
            style: Textos.corpoForte,
          ),
          const SizedBox(height: 8),
        ],
        CartaoDaReview(denuncia.review, soLeitura: true),
        const SizedBox(height: 10),
        UmDeCadaVez(
          construir: (fazer) => Row(
            spacing: 10,
            children: [
              Expanded(
                child: Pilula(
                  cor: Cores.linha,
                  corDoTexto: Cores.texto,
                  aoTocar: () => fazer(() => _julgar(context, tirar: false)),
                  child: Text(denuncia.tirada ? 'Pôr de volta' : 'Manter'),
                ),
              ),
              if (!denuncia.tirada)
                Expanded(
                  child: Pilula(
                    aoTocar: () => fazer(() => _julgar(context, tirar: true)),
                    child: const Text('Tirar do ar'),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
