import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:bipenc/base/llaves.dart';
import 'package:bipenc/datos/modelos/perfil.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_configuracion.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Gestiona conectividad de red, alertas de cola de sincronización y
/// sincronización en vivo de carritos hacia Supabase.
class CajaLiveSync {
  final bool enableLiveCartSync;
  final VoidCallback onStateChanged;

  bool _isOnline = false;
  bool _syncAlert = false;
  bool _liveCartInFlight = false;
  bool _liveCartsEnabled = false;
  String _lastCartSignature = '';
  DateTime _lastLiveCartsCheck = DateTime.fromMillisecondsSinceEpoch(0);

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  Timer? _syncAlertTimer;
  Timer? _liveCartDebounce;

  static const Duration _liveCartMinInterval = Duration(seconds: 5);
  static const Duration _liveCartsCheckInterval = Duration(minutes: 5);

  CajaLiveSync({
    required this.enableLiveCartSync,
    required this.onStateChanged,
  });

  /// Indica si el dispositivo reporta conectividad activa.
  bool get isOnline => _isOnline;

  /// Indica si existen elementos en alerta en la cola de sincronización local.
  bool get syncAlert => _syncAlert;

  /// Inicia el monitoreo de conectividad, carritos en vivo y alertas de sync.
  void iniciarMonitores() {
    _initConnectivity();
    refreshLiveCartsSetting();
    _startSyncAlertMonitor();
  }

  /// Libera timers y suscripciones activas.
  void dispose() {
    _connectivitySub?.cancel();
    _syncAlertTimer?.cancel();
    _liveCartDebounce?.cancel();
  }

  /// Programa una sincronización debounced del estado actual de los carritos.
  void scheduleLiveCartSync({
    required List<List<ItemCarrito>> carritos,
    required int activeIndex,
    required int maxClientes,
  }) {
    if (!enableLiveCartSync || !_isOnline) return;
    refreshLiveCartsSetting();
    if (!_liveCartsEnabled) return;
    final perfil = ServicioSesion().perfil;
    if (perfil == null) return;

    final signature = _buildCartSignature(carritos, activeIndex);
    if (signature == _lastCartSignature) return;
    _lastCartSignature = signature;

    _liveCartDebounce?.cancel();
    _liveCartDebounce = Timer(_liveCartMinInterval, () async {
      if (_liveCartInFlight) return;
      _liveCartInFlight = true;
      try {
        final payload = _buildCartPayload(
          perfil: perfil,
          carritos: carritos,
          activeIndex: activeIndex,
          maxClientes: maxClientes,
        );
        await ServicioBackend.upsertCarritoEnVivo(payload);
      } catch (e, st) {
        RegistroApp.warn(
          'Fallo en sincronización de carrito en vivo',
          tag: 'LIVE_CART',
          error: e,
          stackTrace: st,
        );
      } finally {
        _liveCartInFlight = false;
      }
    });
  }

  /// Refresca el flag de carritos en vivo respetando su intervalo mínimo.
  Future<void> refreshLiveCartsSetting({bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        now.difference(_lastLiveCartsCheck) < _liveCartsCheckInterval) {
      return;
    }
    _lastLiveCartsCheck = now;
    try {
      _liveCartsEnabled = await ServicioConfiguracion.getLiveCartsEnabled();
    } catch (e) {
      RegistroApp.warn(
        'No se pudo refrescar configuración de carritos en vivo',
        tag: 'CONFIG',
        error: e,
      );
    }
  }

  void _initConnectivity() {
    _connectivitySub = Connectivity()
        .onConnectivityChanged
        .listen((List<ConnectivityResult> results) {
      final wasOnline = _isOnline;
      _isOnline = !results.contains(ConnectivityResult.none);
      onStateChanged();
      if (wasOnline != _isOnline && scaffoldMessengerKey.currentState != null) {
        scaffoldMessengerKey.currentState!.showSnackBar(SnackBar(
          content: Row(children: [
            Icon(_isOnline ? Icons.cloud_done : Icons.cloud_off,
                color: Colors.white),
            const SizedBox(width: 8),
            Text(_isOnline
                ? 'En línea ✅'
                : '🔴 Modo Offline — datos en SQLite'),
          ]),
          backgroundColor: _isOnline ? TokensColor.exito : TokensColor.error,
          duration: Duration(seconds: _isOnline ? 2 : 4),
        ));
      }
    });
  }

  void _startSyncAlertMonitor() {
    _checkSyncAlert();
    _syncAlertTimer?.cancel();
    _syncAlertTimer =
        Timer.periodic(const Duration(minutes: 2), (_) => _checkSyncAlert());
  }

  Future<void> _checkSyncAlert() async {
    final hasAlert = await ServicioDbLocal.existeSyncQueueV2EnAlerta();
    if (hasAlert != _syncAlert) {
      _syncAlert = hasAlert;
      onStateChanged();
    }
  }

  String _buildCartSignature(
    List<List<ItemCarrito>> carritos,
    int activeIndex,
  ) {
    final items = carritos[activeIndex];
    final total = _cartTotal(items).toStringAsFixed(2);
    final sigItems = items
        .map((i) => '${i.producto.id}:${i.cantidad}:${i.precioActual}')
        .join('|');
    return '$activeIndex|${items.length}|$total|$sigItems';
  }

  Map<String, dynamic> _buildCartPayload({
    required Perfil perfil,
    required List<List<ItemCarrito>> carritos,
    required int activeIndex,
    required int maxClientes,
  }) {
    final activeItems = carritos[activeIndex];
    final itemsPreview = activeItems
        .take(5)
        .map((i) => {
              'nombre': i.producto.nombre,
              'cantidad': i.cantidad,
              'precio': i.precioActual,
              'subtotal': i.subtotal,
            })
        .toList();

    final cartsSummary = List.generate(maxClientes, (i) {
      final list = carritos[i];
      return {
        'index': i,
        'items_count': list.length,
        'total': _cartTotal(list),
      };
    });

    return {
      'alias': perfil.alias,
      'rol': perfil.rol,
      'device_id': perfil.deviceId,
      'active_cart_index': activeIndex,
      'active_cart_total': _cartTotal(activeItems),
      'active_cart_items_count': activeItems.length,
      'carts': cartsSummary,
      'items_preview': itemsPreview,
    };
  }

  double _cartTotal(List<ItemCarrito> items) {
    var total = 0.0;
    for (final i in items) {
      total += i.subtotal;
    }
    return total;
  }
}
