import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../tema/cores.dart';
import 'avisos.dart';
import 'novidades.dart';

/// Os avisos do Android.
class NotificadorDoAndroid implements Notificador {
  final _avisos = AndroidFlutterLocalNotificationsPlugin();

  @override
  Future<TipoDeAviso?> abrir(ValueChanged<TipoDeAviso> aoTocar) async {
    await _avisos.initialize(
      settings: const AndroidInitializationSettings('ic_aviso'),
      onDidReceiveNotificationResponse: (toque) {
        if (_tipoDe(toque) case final tipo?) aoTocar(tipo);
      },
    );
    final abertura = await _avisos.getNotificationAppLaunchDetails();
    return abertura != null && abertura.didNotificationLaunchApp
        ? _tipoDe(abertura.notificationResponse)
        : null;
  }

  static TipoDeAviso? _tipoDe(NotificationResponse? toque) =>
      TipoDeAviso.values.asNameMap()[toque?.payload];

  @override
  Future<bool> permitido() async =>
      await _avisos.areNotificationsEnabled() ?? false;

  @override
  Future<void> pedirPermissao() => _avisos.requestNotificationsPermission();

  @override
  Future<void> abrirAjustes() => _avisos.openAppNotificationSettings();

  @override
  Future<void> mostrar(Aviso aviso) => _avisos.show(
    // O mesmo aviso mostrado duas vezes ocupa um lugar só.
    id: '${aviso.titulo}\n${aviso.texto}'.hashCode & 0x7fffffff,
    title: aviso.titulo,
    body: aviso.texto,
    notificationDetails: AndroidNotificationDetails(
      aviso.tipo.name,
      aviso.tipo.nome,
      channelDescription: aviso.tipo.descricao,
      color: Cores.xadrezClaro,
      // Mostra o texto inteiro quando a pessoa abre o aviso.
      styleInformation: BigTextStyleInformation(aviso.texto),
    ),
    payload: aviso.tipo.name,
  );

  @override
  Future<void> limpar() => _avisos.cancelAll();
}
