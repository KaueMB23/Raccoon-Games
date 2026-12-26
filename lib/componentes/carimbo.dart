import 'package:material_ui/material_ui.dart';

import '../tema/cores.dart';
import '../tema/tema.dart';

/// Carimbo de detetive na review de quem fez todas as conquistas do jogo, ou a
/// platina. O tamanho é fixo, porque faz parte do desenho do cartão.
class CarimboCasoEncerrado extends StatelessWidget {
  const CarimboCasoEncerrado({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Caso encerrado: fez 100% do jogo',
    excludeSemantics: true,
    child: MediaQuery.withNoTextScaling(
      child: Transform.rotate(
        angle: -.12,
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: Cores.contorno,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 5),
            decoration: BoxDecoration(
              color: Cores.tinta,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: Cores.dourado, width: 2),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '100%',
                  style: Textos.secao.copyWith(
                    height: 1,
                    color: Cores.dourado,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Caso encerrado',
                  style: Textos.pequeno.copyWith(
                    fontSize: 12,
                    height: 1,
                    color: Cores.dourado,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
