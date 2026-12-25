import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/modelos.dart';

/// Guarda no celular as imagens da internet, para não baixar as capas a cada
/// abertura do app. O padrão do pacote é pouco para uma biblioteca grande.
final _guardadas = CacheManager(
  Config(
    'imagens',
    maxNrOfCacheObjects: 2000,
    stalePeriod: const Duration(days: 60),
  ),
);

/// Desenho do app ou imagem da internet, preenchendo o espaço todo.
class Imagem extends StatelessWidget {
  const Imagem(this.endereco, {super.key, required this.reserva});

  final String endereco;

  /// O que aparece enquanto a imagem não chega ou se ela não abrir.
  final Widget reserva;

  @override
  Widget build(BuildContext context) => endereco.startsWith('assets/')
      ? SvgPicture.asset(
          endereco,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        )
      : ExcludeSemantics(
          child: LayoutBuilder(
            builder: (context, espaco) => CachedNetworkImage(
              imageUrl: endereco,
              cacheManager: _guardadas,
              width: espaco.maxWidth,
              height: espaco.maxHeight,
              fit: BoxFit.cover,
              // Abre a imagem só no tamanho da altura em que ela aparece.
              memCacheHeight:
                  (espaco.maxHeight * MediaQuery.devicePixelRatioOf(context))
                      .ceil(),
              fadeInDuration: const Duration(milliseconds: 150),
              placeholder: (_, _) => reserva,
              errorWidget: (_, _, _) => reserva,
            ),
          ),
        );
}

/// Foto da conta ou, sem ela, o guaxinim.
class FotoDoPerfil extends StatelessWidget {
  const FotoDoPerfil(this.perfil, {super.key});

  final Perfil perfil;

  @override
  Widget build(BuildContext context) {
    final guaxinim = Image.asset(
      'assets/mascote/avatar.webp',
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    );
    return switch (perfil.foto) {
      final foto? => Imagem(foto, reserva: guaxinim),
      null => guaxinim,
    };
  }
}
