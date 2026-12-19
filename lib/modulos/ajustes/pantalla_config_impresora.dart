import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import 'package:bipenc/servicios/cola_impresion.dart';
import 'package:bipenc/servicios/servicio_impresion.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

import 'componentes/impresora/impresora_cabecera_seccion.dart';
import 'componentes/impresora/impresora_dispositivos_seccion.dart';
import 'componentes/impresora/impresora_preferencias.dart';
import 'componentes/impresora/impresora_preview_dialog.dart';

/// Pantalla para vincular impresora térmica Bluetooth, configurar la cabecera
/// del ticket, gestionar la cola de impresión y ejecutar pruebas de calibración.
class PantallaConfigImpresora extends StatefulWidget {
  const PantallaConfigImpresora({super.key, this.embebida = false});

  /// Indica si la vista está embebida dentro de un `TabBarView` / `Scaffold` padre.
  final bool embebida;

  @override
  State<PantallaConfigImpresora> createState() =>
      _PantallaConfigImpresoraState();
}

class _PantallaConfigImpresoraState extends State<PantallaConfigImpresora> {
  final _prefs = ImpresoraPreferencias();
  List<BluetoothInfo> _devices = [];
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _loadSavedPrinter();
  }

  Future<void> _loadSavedPrinter() async {
    await _prefs.cargar();
    if (mounted) setState(() {});
    _scanDevices();
  }

  Future<void> _saveHeaders() async {
    await _prefs.guardarCabecera();
    if (!mounted) return;
    _mostrarSnack('Cabecera guardada', color: TokensColor.exito);
  }

  Future<void> _probarImpresion() async {
    await _saveHeaders();
    final ok = await ServicioImpresion().imprimirPruebaCalibracion();
    if (!mounted) return;
    _mostrarSnack(
      ok
          ? 'Prueba enviada a la impresora'
          : 'No se pudo imprimir ahora. Se encoló para reintento.',
      color: ok ? TokensColor.exito : TokensColor.advertencia,
    );
  }

  Future<void> _scanDevices() async {
    if (_scanning) return;
    setState(() => _scanning = true);

    if (!await _asegurarPermisosBluetooth() || !await _asegurarBtEncendido()) {
      if (mounted) setState(() => _scanning = false);
      return;
    }

    final results = await PrintBluetoothThermal.pairedBluetooths;
    final filtered =
        results.where(ImpresoraPreferencias.esPosibleImpresora).toList();
    if (!mounted) return;
    setState(() {
      _devices = filtered.isNotEmpty ? filtered : results;
      _scanning = false;
    });
  }

  Future<bool> _asegurarPermisosBluetooth() async {
    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
    ].request();
    final ok = statuses[Permission.bluetoothScan] == PermissionStatus.granted &&
        statuses[Permission.bluetoothConnect] == PermissionStatus.granted;
    if (!ok && mounted) {
      _mostrarSnack(
        'Permisos de Bluetooth denegados. Activalos en Ajustes.',
        color: TokensColor.error,
      );
    }
    return ok;
  }

  Future<bool> _asegurarBtEncendido() async {
    var btEnabled = await PrintBluetoothThermal.bluetoothEnabled;
    if (btEnabled) return true;
    btEnabled = await ServicioImpresion().solicitarActivarBluetooth(
      abrirAjustesSiBloqueado: true,
    );
    if (!btEnabled && mounted) {
      _mostrarSnack('Activa el Bluetooth para detectar la impresora');
    }
    return btEnabled;
  }

  Future<void> _selectPrinter(BluetoothInfo device) async {
    await _prefs.guardarImpresora(device);
    if (mounted) setState(() {});
    await ServicioImpresion().intentarReconectar();
    if (!mounted) return;
    _mostrarSnack(
      'Ticketera configurada: ${device.name}',
      color: TokensColor.exito,
    );
  }

  Future<void> _reprocesarCola() async {
    await ColaImpresion.procesarCola();
    if (mounted) setState(() {});
  }

  Future<void> _vaciarCola() async {
    await ColaImpresion.vaciar();
    if (mounted) setState(() {});
  }

  void _mostrarSnack(String mensaje, {Color? color}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: color),
    );
  }

  @override
  void dispose() {
    _prefs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final contenido = _devices.isEmpty
        ? EstadoVacioImpresoras(
            onBuscar: _scanDevices,
            onConectarE802B: () => _selectPrinter(
              BluetoothInfo(
                name: 'BlueTooth Printer (E802B)',
                macAdress: '04:7F:0E:4D:18:0F',
              ),
            ),
          )
        : _buildListaConfiguracion();

    if (widget.embebida) {
      return SafeArea(top: false, child: contenido);
    }

    return Scaffold(
      backgroundColor: tema.scaffoldBackgroundColor,
      appBar: _buildAppBar(tema.colorScheme),
      body: contenido,
    );
  }

  Widget _buildListaConfiguracion() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SeccionCabeceraImpresora(
          preferencias: _prefs,
          onCambioPaperSize: (v) =>
              setState(() => _prefs.selectedPaperSize = v),
          onGuardar: _saveHeaders,
          onProbarImpresion: _probarImpresion,
          onPreviewTicket: () => mostrarPreviewTicketImpresora(context),
        ),
        const SizedBox(height: 16),
        SeccionColaImpresion(
          onReprocesar: _reprocesarCola,
          onVaciar: _vaciarCola,
        ),
        const SizedBox(height: 24),
        SeccionDispositivosImpresora(
          devices: _devices,
          savedMac: _prefs.savedMac,
          onSelect: _selectPrinter,
        ),
      ],
    );
  }

  AppBar _buildAppBar(ColorScheme cs) {
    return AppBar(
      title: const Text('Configurar Impresora'),
      backgroundColor: cs.surface,
      actions: [
        if (_scanning)
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _scanDevices,
          ),
      ],
    );
  }
}
