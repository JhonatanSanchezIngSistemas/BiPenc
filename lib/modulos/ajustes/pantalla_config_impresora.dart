import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:bipenc/servicios/servicio_impresion.dart';
import 'package:bipenc/servicios/cola_impresion.dart';
import 'package:bipenc/datos/modelos/configuracion_negocio.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

class PantallaConfigImpresora extends StatefulWidget {
  const PantallaConfigImpresora({super.key});

  @override
  State<PantallaConfigImpresora> createState() => _PantallaConfigImpresoraState();
}

class _PantallaConfigImpresoraState extends State<PantallaConfigImpresora> {
  List<BluetoothInfo> _devices = [];
  bool _scanning = false;
  String? _savedMac;

  // Controladores para la cabecera del ticket
  final _nombreCtrl = TextEditingController();
  final _rucCtrl = TextEditingController();
  final _dirCtrl = TextEditingController();
  final _telCtrl = TextEditingController();
  final _serieCtrl = TextEditingController();
  String _selectedCodePage = 'CP1252';
  String _selectedPaperSize = '80';
  static const _codePages = ['CP1252'];
  static const _paperSizes = ['80', '58'];

  @override
  void initState() {
    super.initState();
    _loadSavedPrinter();
  }

  Future<void> _loadSavedPrinter() async {
    final prefs = await SharedPreferences.getInstance();
    final def = ConfiguracionNegocio.defaultConfig();
    setState(() {
      _savedMac = prefs.getString('printer_mac');
      _nombreCtrl.text = prefs.getString('biz_nombre') ?? def.nombre;
      _rucCtrl.text = prefs.getString('biz_ruc') ?? def.ruc;
      _dirCtrl.text = prefs.getString('biz_dir') ?? def.direccion;
      _telCtrl.text =
          prefs.getString('thermal_tel') ?? prefs.getString('biz_tel') ?? def.telefono;
      _serieCtrl.text = prefs.getString('biz_serie') ?? def.serie;
      _selectedCodePage =
          prefs.getString('thermal_code_page')?.toUpperCase() ?? 'CP1252';
      _selectedPaperSize =
          (prefs.getString('thermal_paper_size') ?? '80').trim();
    });
    // Escaneo automático al entrar para mejorar UX
    _scanDevices();
  }

  Future<void> _saveHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('biz_nombre', _nombreCtrl.text.trim());
    await prefs.setString('biz_ruc', _rucCtrl.text.trim());
    await prefs.setString('biz_dir', _dirCtrl.text.trim());
    await prefs.setString('biz_tel', _telCtrl.text.trim());
    await prefs.setString('thermal_tel', _telCtrl.text.trim());
    await prefs.setString(
        'biz_serie',
        _serieCtrl.text.trim().isEmpty
            ? 'B001'
            : _serieCtrl.text.trim().toUpperCase());
    await prefs.setString('thermal_code_page', _selectedCodePage);
    await prefs.setString('thermal_paper_size', _selectedPaperSize);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Cabecera guardada'), backgroundColor: TokensColor.exito),
      );
    }
  }

  Future<void> _probarImpresion() async {
    await _saveHeaders();
    final ok = await ServicioImpresion().imprimirPruebaCalibracion();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Prueba enviada a la impresora'
              : 'No se pudo imprimir ahora. Se encoló para reintento.',
        ),
        backgroundColor: ok ? TokensColor.exito : TokensColor.advertencia,
      ),
    );
  }

  Future<void> _scanDevices() async {
    if (_scanning) return;
    setState(() => _scanning = true);

    // Gestión de Permisos Android 12+ (Constitución Art 1.2)
    Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
    ].request();

    if (statuses[Permission.bluetoothScan] != PermissionStatus.granted ||
        statuses[Permission.bluetoothConnect] != PermissionStatus.granted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Permisos de Bluetooth denegados. Activalos en Ajustes.'),
            backgroundColor: TokensColor.error,
          ),
        );
      }
      setState(() => _scanning = false);
      return;
    }

    // Verificar si el BT está encendido físicamente y pedir activarlo si no
    var btEnabled = await PrintBluetoothThermal.bluetoothEnabled;
    if (!btEnabled) {
      btEnabled = await ServicioImpresion().solicitarActivarBluetooth(
        abrirAjustesSiBloqueado: true,
      );
      if (!btEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Activa el Bluetooth para detectar la impresora')),
          );
        }
        setState(() => _scanning = false);
        return;
      }
    }

    final results = await PrintBluetoothThermal.pairedBluetooths;
    final filtered = results.where(_isLikelyPrinter).toList();
    setState(() {
      _devices = filtered.isNotEmpty ? filtered : results;
      _scanning = false;
    });
  }

  bool _isLikelyPrinter(BluetoothInfo d) {
    final name = d.name.toLowerCase();
    const printerHints = [
      'printer',
      'print',
      'thermal',
      'e802',
      '80mm',
      'xprinter',
      'rpp',
      'mtp',
      'pt-',
      'pt210',
      'pos',
      'xp-',
      'epson',
      'tm-',
      'esc',
      'rp-',
      'mpt',
    ];
    return printerHints.any(name.contains);
  }

  Future<void> _selectPrinter(BluetoothInfo device) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('printer_mac', device.macAdress);
    await prefs.setString('printer_name', device.name);

    setState(() => _savedMac = device.macAdress);

    // Intentar conectar inmediatamente
    await ServicioImpresion().intentarReconectar();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ticketera configurada: ${device.name}'),
          backgroundColor: TokensColor.exito,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final enTab = context.findAncestorWidgetOfExactType<TabBarView>() != null;
    return Scaffold(
      backgroundColor: tema.scaffoldBackgroundColor,
      appBar: enTab
          ? null
          : AppBar(
              title: const Text('Configurar Impresora'),
              backgroundColor: cs.surface,
              actions: [
                if (_scanning)
                  const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                else
                  IconButton(
                      icon: const Icon(Icons.refresh), onPressed: _scanDevices),
              ],
            ),
      body: _devices.isEmpty
          ? _buildEmptyState()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildHeaderSection(),
                const SizedBox(height: 16),
                _buildQueueSection(),
                const SizedBox(height: 24),
                Text('DISPOSITIVOS VINCULADOS',
                    style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2)),
                const SizedBox(height: 8),
                ..._devices.map((d) {
                  final isSelected = d.macAdress == _savedMac;
                  return Card(
                    color: isSelected ? cs.primaryContainer : cs.surface,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                          color: isSelected ? cs.primary : cs.outline),
                    ),
                    child: ListTile(
                      leading: Icon(Icons.print,
                          color: isSelected ? cs.primary : cs.onSurfaceVariant),
                      title: Text(d.name,
                          style: TextStyle(
                              color: cs.onSurface,
                              fontWeight: FontWeight.bold)),
                      subtitle: Text(d.macAdress,
                          style: TextStyle(
                              color: cs.onSurfaceVariant, fontSize: 12)),
                      trailing: isSelected
                          ? Icon(Icons.check_circle, color: cs.primary)
                          : Icon(Icons.circle_outlined,
                              color: cs.onSurfaceVariant),
                      onTap: () => _selectPrinter(d),
                    ),
                  );
                }),
              ],
            ),
    );
  }

  Widget _buildEmptyState() {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.bluetooth_searching,
                size: 64, color: cs.onSurfaceVariant),
            const SizedBox(height: 16),
            Text('No se detectaron impresoras',
                style: TextStyle(color: cs.onSurfaceVariant)),
            const SizedBox(height: 8),
            Text(
                'En Android vincula primero "BlueTooth Printer" (PIN: 1234)\nen Ajustes Bluetooth. Desconecta la PC si está en uso.',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(220, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _scanDevices,
              icon: const Icon(Icons.bluetooth_connected),
              label: const Text('Activar Bluetooth y buscar'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(220, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => _selectPrinter(
                BluetoothInfo(
                  name: 'BlueTooth Printer (E802B)',
                  macAdress: '04:7F:0E:4D:18:0F',
                ),
              ),
              icon: const Icon(Icons.print_rounded),
              label: const Text('Conectar E802B (04:7F:0E:4D:18:0F)'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderSection() {
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: cs.outline)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('CABECERA DEL TICKET',
                style: TextStyle(
                    color: cs.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13)),
            const SizedBox(height: 16),
            _buildTextField(
                _nombreCtrl, 'Nombre de la Empresa', Icons.business),
            const SizedBox(height: 12),
            _buildTextField(
                _rucCtrl, 'RUC / Identificación', Icons.badge_outlined),
            const SizedBox(height: 12),
            _buildTextField(
                _dirCtrl, 'Dirección / Localidad', Icons.location_on_outlined),
            const SizedBox(height: 12),
            _buildTextField(
                _telCtrl, 'Teléfono (ticket)', Icons.phone_outlined),
            const SizedBox(height: 12),
            TextField(
              controller: _serieCtrl,
              enabled: false,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14),
              decoration: InputDecoration(
                labelText: 'Serie boleta (automática por sistema)',
                helperText: 'Se maneja por correlativo del sistema y usuario.',
                helperStyle:
                    TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                labelStyle:
                    TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                prefixIcon: Icon(Icons.confirmation_num_outlined,
                    color: cs.primary, size: 20),
                filled: true,
                fillColor: cs.surfaceContainerHighest,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: cs.outline)),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedPaperSize,
              decoration: InputDecoration(
                labelText: 'Ancho de papel',
                helperText: 'Usa 80mm para PT-210, 58mm para modelos compactos',
                labelStyle:
                    TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                filled: true,
                fillColor: cs.surfaceContainerHighest,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: cs.outline)),
              ),
              dropdownColor: cs.surface,
              items: _paperSizes
                  .map((sz) =>
                      DropdownMenuItem(value: sz, child: Text('$sz mm')))
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                setState(() => _selectedPaperSize = v);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedCodePage,
              decoration: InputDecoration(
                labelText: 'Code page (caracteres)',
                helperText: 'Fijado en CP1252 (estable para acentos)',
                labelStyle:
                    TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                filled: true,
                fillColor: cs.surfaceContainerHighest,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: cs.outline)),
              ),
              dropdownColor: cs.surface,
              items: _codePages
                  .map((cp) => DropdownMenuItem(value: cp, child: Text(cp)))
                  .toList(),
              onChanged: null,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saveHeaders,
              icon: const Icon(Icons.save),
              label: const Text('GUARDAR CABECERA'),
              style: FilledButton.styleFrom(
                backgroundColor: cs.primary,
                foregroundColor: cs.onPrimary,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _probarImpresion,
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('IMPRIMIR PRUEBA'),
              style: OutlinedButton.styleFrom(
                foregroundColor: cs.primary,
                side: BorderSide(color: cs.primary),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _previewTicket,
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Ver preview texto'),
              style: TextButton.styleFrom(
                foregroundColor: cs.primary,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQueueSection() {
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Cola de impresión',
                style: TextStyle(
                    color: cs.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13)),
            const SizedBox(height: 12),
            FutureBuilder<Map<String, dynamic>>(
              future: ColaImpresion.obtenerEstadisticas(),
              builder: (context, snap) {
                final data = snap.data ??
                    const {'pendientes': 0, 'impresos': 0, 'fallidos': 0};
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _badge('Pendientes', data['pendientes'], TokensColor.advertencia),
                    _badge('Impresos', data['impresos'], TokensColor.exito),
                    _badge('Fallidos', data['fallidos'], cs.error),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await ColaImpresion.procesarCola();
                      if (mounted) setState(() {});
                    },
                    icon: const Icon(Icons.playlist_play),
                    label: const Text('Reprocesar ahora'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: cs.primary,
                      side: BorderSide(color: cs.primary),
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await ColaImpresion.vaciar();
                      if (mounted) setState(() {});
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Vaciar cola'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: cs.error,
                      side: BorderSide(color: cs.error),
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _badge(String label, int value, Color color) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(label, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Text(
            '$value',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField(
      TextEditingController ctrl, String label, IconData icon) {
    final cs = Theme.of(context).colorScheme;
    return TextField(
      controller: ctrl,
      style: TextStyle(color: cs.onSurface, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
        prefixIcon: Icon(icon, color: cs.primary, size: 20),
        filled: true,
        fillColor: cs.surfaceContainerHighest,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: cs.outline)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: cs.outline)),
      ),
    );
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _rucCtrl.dispose();
    _dirCtrl.dispose();
    _telCtrl.dispose();
    _serieCtrl.dispose();
    super.dispose();
  }

  void _previewTicket() {
    final dummyItem = ItemCarrito(
      producto: Producto(
        id: 'p1',
        skuCode: 'SKU001',
        nombre: 'Producto Demo',
        presentaciones: const [],
      ),
      presentacion: Presentacion.unit,
      cantidad: 1,
    );
    final text = ServicioImpresion.renderTicketPreview(
      items: [dummyItem],
      total: dummyItem.subtotal,
      serie: 'B001',
      correlativo: 'TEST-001',
      cliente: 'Cliente Demo',
      vendedor: 'Preview',
      metodoPago: 'efectivo',
      montoRecibido: 10,
      vuelto: 4.5,
    );
    showDialog(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          backgroundColor: cs.surface,
          title: Text('Preview Ticket', style: TextStyle(color: cs.onSurface)),
          content: SingleChildScrollView(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'monospace',
                color: cs.onSurface,
                fontSize: 12,
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('Cerrar', style: TextStyle(color: cs.primary)))
          ],
        );
      },
    );
  }
}
