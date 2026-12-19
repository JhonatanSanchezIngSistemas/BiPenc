import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../repositorios/remoto/payment_events_repository.dart';
import '../utilidades/registro_app.dart';

/// Servicio de recepción y conciliación de pagos Yape / Yape Audio.
/// Solo el celular receptor requiere activar "Acceso a notificaciones";
/// Caja consulta los pagos VozPay mediante `public.payment_events`.
class ServicioYape {
  static final ServicioYape _instance = ServicioYape._();
  factory ServicioYape() => _instance;
  ServicioYape._();

  static const _controlChannel =
      MethodChannel('com.jhonatan.bipenc/yape_control');
  static const _eventsChannel = EventChannel('com.jhonatan.bipenc/yape_events');
  static final PaymentEventsRepository _paymentEvents =
      SupabasePaymentEventsRepository();

  final _controller = StreamController<EventoYape>.broadcast();
  StreamSubscription<dynamic>? _sub;
  bool _started = false;

  Stream<EventoYape> get stream => _controller.stream;

  /// Verifica si este dispositivo tiene permiso de lectura de notificaciones.
  Future<bool> estaAutorizado() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final ok = await _controlChannel
          .invokeMethod<bool>('isNotificationAccessEnabled');
      return ok ?? false;
    } catch (e) {
      RegistroApp.warn('Error verificando permiso Yape: $e', tag: 'YAPE');
      return false;
    }
  }

  /// Abre la pantalla de Android para activar Acceso a Notificaciones.
  Future<void> abrirAjustesNotificaciones() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _controlChannel.invokeMethod<bool>('openNotificationSettings');
    } catch (e) {
      RegistroApp.warn('No se pudo abrir ajustes Yape: $e', tag: 'YAPE');
    }
  }

  /// Inicia la escucha nativa de notificaciones de Yape / Yape Audio.
  Future<void> start() async {
    if (_started || kIsWeb || !Platform.isAndroid) return;
    _started = true;
    _sub = _eventsChannel.receiveBroadcastStream().listen(
      (event) {
        if (event is! Map) return;
        final ev = parsearNotificacionYape(
          title: (event['title'] ?? '').toString(),
          text: (event['text'] ?? '').toString(),
          bigText: (event['bigText'] ?? '').toString(),
          packageName: (event['packageName'] ?? '').toString(),
        );
        if (ev == null) {
          RegistroApp.warn(
            'Notificación Yape descartada/no parseada: pkg=${event['packageName']} title=${event['title']}',
            tag: 'YAPE',
          );
          return;
        }
        _controller.add(ev);
        unawaited(_registrarEnSupabase(ev));
      },
      onError: (Object err) {
        RegistroApp.warn('Error en stream Yape: $err', tag: 'YAPE');
      },
    );
  }

  Future<void> _registrarEnSupabase(EventoYape ev) async {
    final client = Supabase.instance.client;
    if (ev.monto == null || ev.monto! <= 0) return;
    if (client.auth.currentUser == null) {
      RegistroApp.warn(
        'Yape recibido sin sesión activa en BiPenc (${ev.nombre} S/${ev.monto})',
        tag: 'YAPE',
      );
      return;
    }
    try {
      await client.rpc('registrar_yape_recibido', params: {
        'p_monto': ev.monto,
        'p_pagador': ev.nombre,
        'p_origen_app': ev.origenApp,
        'p_mensaje_raw': ev.mensajeRaw,
        'p_dispositivo_receptor': Platform.localHostname,
      });
    } catch (e) {
      RegistroApp.warn('Error registrando Yape en Supabase: $e', tag: 'YAPE');
    }
  }

  /// Obtiene el resumen de ventas de toda la tienda para [fechaPeru] desde `v_ventas_resumen_diario`.
  static Future<List<Map<String, dynamic>>> obtenerResumenVentasDelDia(
    DateTime fechaPeru,
  ) async {
    final dia = _formatoDia(fechaPeru);
    final rows = await Supabase.instance.client
        .from('v_ventas_resumen_diario')
        .select(
          'dia_peru, emisor_alias, emisor_rol, tipo_doc, comprobante_nombre, metodo_pago, cantidad_ventas, total_soles',
        )
        .eq('dia_peru', dia)
        .limit(100);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<List<Map<String, dynamic>>> obtenerPaymentEventsDelDia(
    DateTime fechaPeru,
  ) =>
      _paymentEvents.obtenerPendientes(fechaPeru);

  static Stream<List<Map<String, dynamic>>> streamPaymentEventsDelDia(
    DateTime fechaPeru,
  ) =>
      _paymentEvents.streamPendientes(fechaPeru);

  static Future<List<Map<String, dynamic>>> obtenerVentasYapePlinDelDia(
    DateTime fechaPeru,
  ) =>
      _paymentEvents.obtenerVentasYapePlin(fechaPeru);

  static Future<bool> conciliarPaymentEvent({
    required String paymentEventId,
    required String ventaId,
  }) =>
      _paymentEvents.conciliar(
        paymentEventId: paymentEventId,
        ventaId: ventaId,
      );

  static bool montosCoincidenPaymentEvent(Object? recibido, Object? venta) =>
      SupabasePaymentEventsRepository.montosCoinciden(recibido, venta);

  static bool paymentEventMatchesSale(
    Map<String, dynamic> event,
    Map<String, dynamic> venta,
  ) =>
      SupabasePaymentEventsRepository.esVentaYapePlin(venta) &&
      montosCoincidenPaymentEvent(event['monto'], venta['total']);

  static String _formatoDia(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Extrae monto y pagador desde notificaciones de Yape o Yape Audio.
  @visibleForTesting
  static EventoYape? parsearNotificacionYape({
    required String title,
    required String text,
    String bigText = '',
    String packageName = '',
  }) {
    final cuerpo = bigText.trim().isNotEmpty ? bigText.trim() : text.trim();
    final combinado = '$title $cuerpo'.trim();
    if (combinado.isEmpty) return null;

    final lower = combinado.toLowerCase();
    final esIngreso = lower.contains('te envió') ||
        lower.contains('te envio') ||
        lower.contains('te yapeó') ||
        lower.contains('te yapeo') ||
        lower.contains('te plineó') ||
        lower.contains('te plineo') ||
        lower.contains('recibiste') ||
        lower.contains('pago por');
    if (!esIngreso) return null;

    final montoMatch = RegExp(
      r'S\/\.?\s*([0-9]+(?:[.,][0-9]{1,2})?)',
      caseSensitive: false,
    ).firstMatch(combinado);
    if (montoMatch == null) return null;

    final monto = double.tryParse(montoMatch.group(1)!.replaceAll(',', '.'));
    if (monto == null || monto <= 0) return null;

    String pagador = 'Cliente Yape';
    final deMatch = RegExp(
      r'(?:de|¡hola!\s*|hola\s+|yape!\s*)([A-ZÁÉÍÓÚÑa-záéíóúñ][A-ZÁÉÍÓÚÑa-záéíóúñ\s\.\*]{1,50}?)(?:\s+te\s+(?:envi|yape|pline)|$|,)',
      caseSensitive: false,
    ).firstMatch(cuerpo);
    if (deMatch != null) {
      pagador = deMatch.group(1)!.trim();
    } else {
      final antesTe = RegExp(
        r'^(?:yape!\s*)?([A-ZÁÉÍÓÚÑa-záéíóúñ][A-ZÁÉÍÓÚÑa-záéíóúñ\s\.\*]{1,50}?)\s+te\s+(?:envi|yape|pline)',
        caseSensitive: false,
      ).firstMatch(cuerpo);
      if (antesTe != null) {
        pagador = antesTe.group(1)!.trim();
      }
    }

    final codMatch = RegExp(
      r'c[oó]d\.?\s*(?:de\s*seguridad)?\s*(?:es)?\s*:?\s*(\d{3,6})',
      caseSensitive: false,
    ).firstMatch(cuerpo);

    final origen = packageName.contains('elchemo')
        ? 'YAPE_AUDIO'
        : (lower.contains('pline') ? 'PLIN' : 'YAPE');
    return EventoYape(
      nombre: pagador,
      monto: monto,
      origenApp: origen,
      mensajeRaw: combinado,
      codigoSeguridad: codMatch?.group(1),
    );
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    _started = false;
  }

  void dispose() {
    stop();
    _controller.close();
  }
}

class EventoYape {
  final String nombre;
  final double? monto;
  final String origenApp;
  final String mensajeRaw;
  final String? codigoSeguridad;

  const EventoYape({
    required this.nombre,
    this.monto,
    this.origenApp = 'YAPE',
    this.mensajeRaw = '',
    this.codigoSeguridad,
  });
}
