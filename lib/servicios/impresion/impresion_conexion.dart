import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bipenc/base/llaves.dart';
import 'package:bipenc/servicios/cola_impresion.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Gestiona permisos, emparejamiento, watchdog y transporte Bluetooth termico.
class ImpresionConexion {
  static const MethodChannel _btChannel =
      MethodChannel('com.jhonatan.bipenc/bluetooth');
  static const int _chunkSize = 128;
  static const Duration _chunkDelay = Duration(milliseconds: 55);
  static const Duration _frameDelay = Duration(milliseconds: 22);
  static const Duration _rasterBandDelay = Duration(milliseconds: 45);
  static const Duration _chunkTimeout = Duration(seconds: 6);

  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();
  bool _estaConectado = false;
  Future<void>? _ongoingReconnect;
  int _failedReconnectCount = 0;
  Timer? _reconnectTimer;
  Timer? _watchdogTimer;
  bool _promptedEnableOnBoot = false;

  /// Flujo reactivo que emite el estado de conexion Bluetooth actual.
  Stream<bool> get connectionStream => _connectionController.stream;

  /// Indica si la impresora Bluetooth esta conectada segun el ultimo sondeo.
  bool get estaConectado => _estaConectado;

  /// Inicia el auto-encendido de Bluetooth (una sola vez) y el watchdog.
  void initAutoConnect() {
    if (!_isPrintSupported()) return;
    Future<void>(() async {
      await solicitarActivarBluetooth(soloSiNoPreguntado: true);
    });
    _startWatchdog();
  }

  /// Solicita permisos y pide al sistema encender el Bluetooth si esta apagado.
  Future<bool> solicitarActivarBluetooth({
    bool soloSiNoPreguntado = false,
    bool abrirAjustesSiBloqueado = false,
  }) async {
    if (!_isPrintSupported()) return false;
    if (soloSiNoPreguntado && _promptedEnableOnBoot) return _estaConectado;
    if (soloSiNoPreguntado) _promptedEnableOnBoot = true;

    final hasPerms = await _ensureBluetoothPermissions(
      abrirAjustesSiBloqueado: abrirAjustesSiBloqueado,
    );
    if (!hasPerms) return false;

    var enabled = await PrintBluetoothThermal.bluetoothEnabled;
    if (!enabled && Platform.isAndroid) {
      try {
        final ok =
            await _btChannel.invokeMethod<bool>('requestEnableBluetooth');
        enabled = ok == true || await PrintBluetoothThermal.bluetoothEnabled;
      } catch (e, st) {
        RegistroApp.warn(
          'No se pudo solicitar activar BT',
          tag: 'BT',
          error: e,
          stackTrace: st,
        );
      }
    }
    if (enabled) await intentarReconectar();
    return enabled;
  }

  /// Intenta reconectar con la impresora Bluetooth evitando llamadas concurrentes.
  Future<void> intentarReconectar() async {
    if (!_isPrintSupported()) return;
    if (_ongoingReconnect != null) {
      await _ongoingReconnect;
      return;
    }
    _ongoingReconnect = _doReconnect();
    try {
      await _ongoingReconnect;
    } finally {
      _ongoingReconnect = null;
    }
  }

  /// Verifica conexion Bluetooth activa e intenta reconectar si esta caida.
  Future<bool> ensureConnected() async {
    var conectado = await PrintBluetoothThermal.connectionStatus;
    if (!conectado) {
      await intentarReconectar();
      conectado = await PrintBluetoothThermal.connectionStatus;
    }
    return conectado;
  }

  /// Envia bloques atomicos (comandos ESC/POS o franjas `GS v 0`) sin cortar
  /// ninguna secuencia de escape a la mitad, evitando bytes corruptos como `!TOTAL`.
  Future<bool> writeFramesPaced(List<List<int>> frames) async {
    for (var i = 0; i < frames.length; i++) {
      final frame = frames[i];
      if (frame.isEmpty) continue;
      final isRaster = frame.length >= 4 &&
          frame[0] == 0x1D &&
          frame[1] == 0x76 &&
          frame[2] == 0x30;
      final ok = (frame.length <= 420)
          ? await PrintBluetoothThermal.writeBytes(frame)
              .timeout(_chunkTimeout, onTimeout: () => false)
          : await writeBytesChunked(frame);
      if (!ok) return false;
      if (i + 1 < frames.length) {
        await Future<void>.delayed(isRaster ? _rasterBandDelay : _frameDelay);
      }
    }
    return true;
  }

  /// Envia bytes en bloques seguros (max 128 B) evitando cortar secuencias
  /// `ESC`/`GS` a la mitad (prefiere cortar despues de `\n` / `0x0A`).
  Future<bool> writeBytesChunked(List<int> bytes) async {
    var i = 0;
    while (i < bytes.length) {
      var end = (i + _chunkSize < bytes.length) ? i + _chunkSize : bytes.length;
      if (end < bytes.length) {
        end = _ajustarCorteSeguro(bytes, start: i, candidate: end);
      }
      final ok = await PrintBluetoothThermal.writeBytes(bytes.sublist(i, end))
          .timeout(_chunkTimeout, onTimeout: () => false);
      if (!ok) return false;
      i = end;
      if (i < bytes.length) await Future<void>.delayed(_chunkDelay);
    }
    return true;
  }

  /// Ajusta el indice de corte para no partir una secuencia `ESC`/`GS` en dos.
  static int _ajustarCorteSeguro(
    List<int> bytes, {
    required int start,
    required int candidate,
  }) {
    // 1. Preferir cortar justo despues de un salto de linea (`0x0A`).
    for (var j = candidate; j > start + 24; j--) {
      if (bytes[j - 1] == 0x0A) return j;
    }
    // 2. Nunca dejar `ESC` (0x1B) o `GS` (0x1D) en los ultimos 8 bytes del chunk.
    for (var j = candidate - 1; j >= candidate - 8 && j > start; j--) {
      if (bytes[j] == 0x1B || bytes[j] == 0x1D) return j;
    }
    return candidate;
  }

  /// Detiene los temporizadores de reconexión y monitoreo sin cerrar el stream.
  void detenerWatchdog() {
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  /// Libera temporizadores y cierra el stream de estado Bluetooth.
  void dispose() {
    detenerWatchdog();
    _connectionController.close();
    RegistroApp.info('ServicioImpresion disposed', tag: 'BT');
  }

  void _startWatchdog() {
    if (!_isPrintSupported()) return;
    _watchdogTimer?.cancel();
    _watchdogTimer = Timer.periodic(const Duration(seconds: 20), (_) async {
      final stillConnected = await PrintBluetoothThermal.connectionStatus;
      if (stillConnected != _estaConectado) {
        _actualizarConectado(stillConnected);
      }
      if (!stillConnected) await intentarReconectar();
    });
  }

  Future<bool> _ensureBluetoothPermissions({
    bool abrirAjustesSiBloqueado = false,
  }) async {
    if (!Platform.isAndroid) return true;

    final scanStatus = await Permission.bluetoothScan.status;
    final connectStatus = await Permission.bluetoothConnect.status;
    if (scanStatus.isGranted && connectStatus.isGranted) return true;

    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
    ].request();
    final scanRes = statuses[Permission.bluetoothScan];
    final connectRes = statuses[Permission.bluetoothConnect];
    final granted = scanRes?.isGranted == true && connectRes?.isGranted == true;

    if (!granted) {
      RegistroApp.warn('Permisos Bluetooth denegados', tag: 'BT');
      if (abrirAjustesSiBloqueado &&
          (scanRes?.isPermanentlyDenied == true ||
              connectRes?.isPermanentlyDenied == true)) {
        await openAppSettings();
      }
      _mostrarAvisoPermisos();
    }
    return granted;
  }

  void _mostrarAvisoPermisos() {
    try {
      scaffoldMessengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text('Permisos Bluetooth necesarios para imprimir.'),
          backgroundColor: Colors.redAccent,
          duration: Duration(seconds: 6),
        ),
      );
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo mostrar aviso de permisos BT',
        tag: 'BT',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> _doReconnect() async {
    if (!_isPrintSupported()) return;
    if (!await _ensureBluetoothPermissions()) {
      _actualizarConectado(false);
      return;
    }
    if (await PrintBluetoothThermal.connectionStatus) {
      _actualizarConectado(true);
      return;
    }
    await _intentarConBackoff();
  }

  Future<bool> _intentarConBackoff({
    int maxIntentos = 3,
    int delayInicialMs = 500,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final savedMac = prefs.getString('printer_mac') ??
        prefs.getString('printerMac') ??
        prefs.getString('bluetooth_mac');
    final macTarget = await _resolverMacObjetivo(savedMac);

    if (macTarget.isEmpty) {
      _actualizarConectado(false);
      if (savedMac != null) _notificarNecesidadEmparejamiento();
      return false;
    }

    for (int i = 0; i < maxIntentos; i++) {
      final ok = await _intentarConexion(prefs, macTarget, i);
      if (ok) return true;
      if (i < maxIntentos - 1) {
        await Future.delayed(Duration(milliseconds: delayInicialMs * (1 << i)));
      }
    }

    _actualizarConectado(false);
    _failedReconnectCount++;
    RegistroApp.warn(
      'Impresora BT sin respuesta (intento $_failedReconnectCount)',
      tag: 'BT',
    );
    return false;
  }

  Future<String> _resolverMacObjetivo(String? savedMac) async {
    final macToConnect =
        (savedMac != null && savedMac.isNotEmpty) ? savedMac : null;
    final paired = await PrintBluetoothThermal.pairedBluetooths;
    final printer = paired.firstWhere(
      (d) => macToConnect != null && d.macAdress == macToConnect,
      orElse: () => _buscarImpresoraPorNombre(paired),
    );
    if (printer.macAdress.isNotEmpty) return printer.macAdress;
    return (savedMac == null || savedMac.isEmpty) ? '04:7F:0E:4D:18:0F' : '';
  }

  BluetoothInfo _buscarImpresoraPorNombre(List<BluetoothInfo> paired) {
    final guessed = paired.where((d) {
      final name = d.name.toLowerCase();
      return name.contains('e802') ||
          name.contains('80mm') ||
          name.contains('pt-') ||
          name.contains('pt210') ||
          name.contains('xprinter') ||
          name.contains('xp-') ||
          name.contains('rpp') ||
          name.contains('mtp') ||
          name.contains('inner') ||
          name.contains('bt-') ||
          name.contains('thermal') ||
          name.contains('printer') ||
          name.contains('pos');
    }).toList();
    return guessed.isNotEmpty
        ? guessed.first
        : BluetoothInfo(name: 'NONE', macAdress: '');
  }

  Future<bool> _intentarConexion(
    SharedPreferences prefs,
    String macTarget,
    int intento,
  ) async {
    try {
      final res =
          await PrintBluetoothThermal.connect(macPrinterAddress: macTarget);
      if (!res) return false;
      await prefs.setString('printer_mac', macTarget);
      _actualizarConectado(true);
      RegistroApp.info('BT reconectado en intento ${intento + 1}', tag: 'BT');
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
      _failedReconnectCount = 0;
      ColaImpresion.procesarCola().catchError(
        (Object e) => RegistroApp.error(
          'Error procesando cola BT',
          tag: 'BT',
          error: e,
        ),
      );
      return true;
    } catch (e, st) {
      RegistroApp.warn(
        'Intento BT $intento falló',
        tag: 'BT',
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }

  void _actualizarConectado(bool valor) {
    _estaConectado = valor;
    _connectionController.add(valor);
  }

  void _notificarNecesidadEmparejamiento() {
    try {
      scaffoldMessengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text(
            'Impresora no vinculada. Empareja Bluetooth desde ajustes del dispositivo.',
          ),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 8),
        ),
      );
    } catch (e) {
      RegistroApp.error('Error mostrando snackbar', tag: 'UI', error: e);
    }
  }

  bool _isPrintSupported() {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }
}
