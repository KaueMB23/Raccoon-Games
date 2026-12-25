import 'package:material_ui/material_ui.dart';

import '../dados/formatos.dart';
import '../tema/cores.dart';
import '../tema/tema.dart';
import 'blocos.dart';
import 'fundos.dart';
import 'icone.dart';
import 'imagem.dart';
import 'tela_com_voltar.dart';

/// Foto, nome e nível sobre o céu, no alto do próprio perfil e do de outra
/// pessoa.
class TopoDoPerfil extends StatelessWidget {
  const TopoDoPerfil({
    super.key,
    required this.nome,
    required this.foto,
    required this.nivel,
    required this.conquistas,
    this.voltarPara,
  });

  final String nome;
  final String? foto;
  final int nivel;
  final int conquistas;

  /// Com ele, aparece o botão de voltar.
  final String? voltarPara;

  @override
  Widget build(BuildContext context) {
    final alto = MediaQuery.paddingOf(context).top;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(width: 4)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Ceu(
              semente: 5,
              luas: [(esquerda: null, direita: 38, topo: alto + 34, raio: 34)],
            ),
          ),
          if (voltarPara case final destino?)
            Positioned(
              left: 6,
              top: alto + 8,
              child: BotaoRedondo(
                icone: Icones.voltar,
                descricao: 'Voltar',
                aoTocar: () => voltar(context, destino),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              margemDaTela,
              alto + (voltarPara == null ? 24 : 60),
              margemDaTela,
              28,
            ),
            child: Row(
              spacing: 16,
              children: [
                Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: Cores.lavanda, width: 4),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: FotoDoPerfil(foto),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(nome, style: Textos.titulo),
                      const SizedBox(height: 6),
                      Text(
                        'Nível $nivel',
                        style: Textos.corpoForte.copyWith(fontSize: 17),
                      ),
                      Text(
                        '${milhar(conquistas)} conquistas',
                        style: Textos.corpo.copyWith(color: Cores.textoSuave),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
