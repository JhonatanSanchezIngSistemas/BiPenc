import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../servicios/servicio_db_local.dart';
import '../../servicios/servicio_backend.dart';
import '../../servicios/servicio_yape.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';

class PantallaCierreCaja extends StatefulWidget {
  const PantallaCierreCaja({super.key});

  @override
  State<PantallaCierreCaja> createState() => _PantallaCierreCajaState();
}

class _PantallaCierreCajaState extends State<PantallaCierreCaja> {
  bool _isLoading = true;

  int? _turnoId;
  String? _turnoAbiertoAt;
  double _montoApertura = 0;

  double _totalEfectivo = 0;
  double _totalYapePlin = 0;
  double _totalTarjeta = 0;
  int _conteoVentas = 0;

  DateTime _fechaSeleccionada = DateTime.now();
  List<Map<String, dynamic>> _resumenCloud = [];
  List<Map<String, dynamic>> _paymentEventsDia = [];
  List<Map<String, dynamic>> _ventasYapePlinDia = [];
  final Map<String, String> _paymentEventSales = {};
  String? _conciliandoPaymentEventId;
  bool _yapeAutorizado = false;

  double get _granTotal => _totalEfectivo + _totalYapePlin + _totalTarjeta;
  double get _teoricoEfectivoCaja => _montoApertura + _totalEfectivo;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _isLoading = true);
    final resumen = await ServicioDbLocal.obtenerResumenTurnoActual();
    final turno = resumen['turno'] as Map<String, dynamic>?;
    final yapeOk = await ServicioYape().estaAutorizado();
    List<Map<String, dynamic>> cloud = [];
    List<Map<String, dynamic>> paymentEvents = [];
    List<Map<String, dynamic>> ventasYapePlin = [];
    try {
      cloud = await ServicioYape.obtenerResumenVentasDelDia(_fechaSeleccionada);
      paymentEvents =
          await ServicioYape.obtenerPaymentEventsDelDia(_fechaSeleccionada);
      ventasYapePlin =
          await ServicioYape.obtenerVentasYapePlinDelDia(_fechaSeleccionada);
    } catch (e, st) {
      RegistroApp.warn(
        'Error consultando resumen de ventas o Yapes del día en nube',
        tag: 'CIERRE_CAJA',
        error: e,
        stackTrace: st,
      );
    }
    if (!mounted) return;
    setState(() {
      _turnoId = turno == null ? null : (turno['id'] as num).toInt();
      _turnoAbiertoAt = turno?['abierto_at']?.toString();
      _montoApertura = turno == null
          ? 0
          : ((turno['monto_apertura'] ?? 0) as num).toDouble();
      _conteoVentas = (resumen['conteo_ventas'] as int?) ?? 0;
      _totalEfectivo = ((resumen['total_efectivo'] ?? 0) as num).toDouble();
      _totalYapePlin = ((resumen['total_yapeplin'] ?? 0) as num).toDouble();
      _totalTarjeta = ((resumen['total_tarjeta'] ?? 0) as num).toDouble();
      _yapeAutorizado = yapeOk;
      _resumenCloud = cloud;
      _paymentEventsDia = paymentEvents;
      _ventasYapePlinDia = ventasYapePlin;
      _isLoading = false;
    });
  }

  Future<void> _seleccionarFecha() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaSeleccionada,
      firstDate: DateTime(2025, 1, 1),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked == null) return;
    setState(() => _fechaSeleccionada = picked);
    await _refresh();
  }

  Future<void> _abrirTurno() async {
    final ctrl = TextEditingController(text: '0.00');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Abrir turno de caja'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Monto de apertura (efectivo)',
            border: OutlineInputBorder(),
            prefixText: 'S/. ',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Abrir')),
        ],
      ),
    );
    if (ok != true) return;

    final monto = double.tryParse(ctrl.text.replaceAll(',', '.')) ?? 0;
    final alias = await ServicioBackend.obtenerAliasVendedorActual();
    await ServicioDbLocal.abrirTurnoCaja(
        montoApertura: monto, aliasUsuario: alias);
    await _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Turno de caja abierto')),
    );
  }

  Future<void> _cerrarTurno() async {
    if (_turnoId == null) return;
    final ctrl =
        TextEditingController(text: _teoricoEfectivoCaja.toStringAsFixed(2));
    final obsCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cerrar turno de caja'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                    'Teórico en caja: S/. ${_teoricoEfectivoCaja.toStringAsFixed(2)}'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Monto real contado',
                  border: OutlineInputBorder(),
                  prefixText: 'S/. ',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: obsCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Observaciones (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cerrar turno')),
        ],
      ),
    );
    if (ok != true) return;

    final real = double.tryParse(ctrl.text.replaceAll(',', '.')) ?? 0;
    final alias = await ServicioBackend.obtenerAliasVendedorActual();
    final closed = await ServicioDbLocal.cerrarTurnoCaja(
      turnoId: _turnoId!,
      montoCierreReal: real,
      aliasUsuario: alias,
      observaciones: obsCtrl.text.trim().isEmpty ? null : obsCtrl.text.trim(),
    );
    await _refresh();
    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(closed
            ? 'Turno cerrado correctamente'
            : 'No se pudo cerrar el turno'),
        backgroundColor: closed
            ? TokensColor.exitoSolidoPara(isDark)
            : TokensColor.errorSolidoPara(isDark),
      ),
    );
  }

  Future<void> _enviarReporteWhatsApp() async {
    if (_turnoId == null) return;
    final msg = '''*REPORTE TURNO CAJA - BiPenc*
Apertura: ${_turnoAbiertoAt ?? '-'}
-----------------------------------
Apertura: S/.${_montoApertura.toStringAsFixed(2)}
Efectivo Ventas: S/.${_totalEfectivo.toStringAsFixed(2)}
Yape/Plin: S/.${_totalYapePlin.toStringAsFixed(2)}
Tarjetas: S/.${_totalTarjeta.toStringAsFixed(2)}
-----------------------------------
Tickets: $_conteoVentas
Total Ventas: S/.${_granTotal.toStringAsFixed(2)}
Teórico en Caja: S/.${_teoricoEfectivoCaja.toStringAsFixed(2)}
''';

    final textUrl = Uri.encodeComponent(msg);
    final url = Uri.parse('https://wa.me/?text=$textUrl');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir WhatsApp')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    if (_isLoading) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final hayTurnoAbierto = _turnoId != null;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Caja por Turno'),
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              color: hayTurnoAbierto
                  ? theme.colorScheme.primaryContainer
                  : theme.colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hayTurnoAbierto ? 'Turno abierto' : 'Sin turno abierto',
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text('Apertura: ${_turnoAbiertoAt ?? '-'}'),
                    Text(
                        'Monto apertura: S/. ${_montoApertura.toStringAsFixed(2)}'),
                    const SizedBox(height: 12),
                    if (!hayTurnoAbierto)
                      FilledButton.icon(
                        onPressed: _abrirTurno,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        icon: const Icon(Icons.play_circle_outline),
                        label: const Text('Abrir turno'),
                      )
                    else
                      FilledButton.icon(
                        onPressed: _cerrarTurno,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: const Text('Cerrar turno'),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _buildRow('Tickets válidos', _conteoVentas.toDouble(),
                Icons.receipt_long, Colors.blue,
                isCurrency: false),
            _buildRow(
                'Efectivo ventas', _totalEfectivo, Icons.money, Colors.green),
            _buildRow(
                'Yape / Plin', _totalYapePlin, Icons.qr_code, Colors.purple),
            _buildRow(
                'Tarjetas', _totalTarjeta, Icons.credit_card, Colors.orange),
            const Divider(height: 30),
            _buildRow('Total ventas', _granTotal, Icons.payments_outlined,
                Colors.teal),
            _buildRow('Teórico en caja', _teoricoEfectivoCaja,
                Icons.account_balance_wallet_outlined, Colors.indigo),
            const SizedBox(height: 20),
            _buildSeccionResumenDia(),
            const SizedBox(height: 16),
            _buildSeccionPaymentEvents(),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: hayTurnoAbierto ? _enviarReporteWhatsApp : null,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
              ),
              icon: const Icon(Icons.share),
              label: const Text('Compartir reporte por WhatsApp'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                setState(() => _isLoading = true);
                try {
                  await ServicioBackend.subirVentasPendientes();
                  await ServicioBackend.procesarSyncQueue();
                  await ServicioBackend.procesarSyncQueueV2();
                  final purged = await ServicioDbLocal.purgarDatosAntiguos();
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                        content: Text(
                            'Sincronización exitosa. Datos purgados: $purged')),
                  );
                } finally {
                  if (mounted) setState(() => _isLoading = false);
                }
              },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
              ),
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('Sincronizar ahora'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(
    String label,
    double value,
    IconData icon,
    Color color, {
    bool isCurrency = true,
  }) {
    final text = isCurrency
        ? 'S/. ${value.toStringAsFixed(2)}'
        : value.toInt().toString();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.1),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label)),
          Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildSeccionResumenDia() {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final fechaLabel = DateFormat('dd/MM/yyyy').format(_fechaSeleccionada);
    final totalCloud = _resumenCloud.fold<double>(
      0,
      (acc, r) => acc + ((r['total_soles'] ?? 0) as num).toDouble(),
    );

    return Card(
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Resumen del Día',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _seleccionarFecha,
                  icon: const Icon(Icons.calendar_today, size: 15),
                  label: Text(fechaLabel),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Ventas nube ($fechaLabel): S/. ${totalCloud.toStringAsFixed(2)}',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  _yapeAutorizado
                      ? Icons.verified
                      : Icons.notifications_active_outlined,
                  size: 16,
                  color: _yapeAutorizado
                      ? TokensColor.exitoPara(isDark)
                      : TokensColor.advertenciaPara(isDark),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _yapeAutorizado
                        ? 'Receptor Yape / Yape Audio activo en este celular'
                        : 'Receptor Yape inactivo en este celular',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                if (!_yapeAutorizado)
                  TextButton(
                    onPressed: () async {
                      await ServicioYape().abrirAjustesNotificaciones();
                    },
                    child: const Text('Activar'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSeccionPaymentEvents() {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Card(
      color: cs.surface,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pagos recibidos por VozPay',
              style: TextStyle(
                color: cs.onSurface,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 8),
            if (_paymentEventsDia.isEmpty)
              const Text('No hay pagos pendientes para esta fecha.')
            else
              ..._paymentEventsDia.map(_buildPaymentEventCard),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentEventCard(Map<String, dynamic> event) {
    final id = event['id']?.toString() ?? '';
    final amount = (event['monto'] as num?)?.toDouble() ?? 0;
    final sales = _ventasYapePlinDia
        .where((sale) => ServicioYape.paymentEventMatchesSale(event, sale))
        .toList();
    final selected = _paymentEventSales[id];
    final selectedIsValid = sales.any((sale) => sale['id'] == selected);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildPaymentEventSummary(event, amount),
            _buildPaymentSaleOptions(
              id,
              sales,
              selectedIsValid ? selected : null,
            ),
            _buildPaymentConciliationButton(id, selected, selectedIsValid),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentEventSummary(
    Map<String, dynamic> event,
    double amount,
  ) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${event['remitente'] ?? 'Cliente'} · ${event['wallet'] ?? 'Pago'}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Text('S/ ${amount.toStringAsFixed(2)} · ${event['fecha_recibido']}'),
        ],
      );

  Widget _buildPaymentSaleOptions(
    String eventId,
    List<Map<String, dynamic>> sales,
    String? selectedId,
  ) {
    if (sales.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('Sin venta Yape/Plin del mismo monto para conciliar.'),
      );
    }
    return _buildPaymentSaleSelector(eventId, sales, selectedId);
  }

  Widget _buildPaymentConciliationButton(
    String eventId,
    String? saleId,
    bool selectedIsValid,
  ) =>
      FilledButton.tonal(
        onPressed: selectedIsValid && _conciliandoPaymentEventId == null
            ? () => _conciliarPaymentEvent(eventId, saleId!)
            : null,
        child: Text(
          _conciliandoPaymentEventId == eventId
              ? 'Conciliando…'
              : 'Conciliar pago recibido',
        ),
      );

  Widget _buildPaymentSaleSelector(
    String eventId,
    List<Map<String, dynamic>> sales,
    String? selectedId,
  ) =>
      DropdownButtonFormField<String>(
        initialValue: selectedId,
        decoration: const InputDecoration(
          labelText: 'Seleccionar venta del mismo monto',
          isDense: true,
        ),
        items: _paymentSaleItems(sales),
        onChanged: (value) {
          if (value == null) return;
          setState(() => _paymentEventSales[eventId] = value);
        },
      );

  List<DropdownMenuItem<String>> _paymentSaleItems(
    List<Map<String, dynamic>> sales,
  ) =>
      [
        for (final sale in sales)
          DropdownMenuItem(
            value: sale['id'].toString(),
            child: Text(
              '${sale['correlativo'] ?? sale['id']} · S/ ${((sale['total'] ?? 0) as num).toStringAsFixed(2)}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ];

  Future<void> _conciliarPaymentEvent(String eventId, String ventaId) async {
    setState(() => _conciliandoPaymentEventId = eventId);
    try {
      final ok = await ServicioYape.conciliarPaymentEvent(
        paymentEventId: eventId,
        ventaId: ventaId,
      );
      if (!mounted) return;
      _mostrarResultadoConciliacion(ok);
      if (ok) await _refresh();
    } catch (e, st) {
      _mostrarErrorConciliacion(e, st);
    } finally {
      if (mounted) setState(() => _conciliandoPaymentEventId = null);
    }
  }

  void _mostrarResultadoConciliacion(bool ok) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Pago conciliado con la venta' : 'El pago ya no está disponible',
        ),
      ),
    );
  }

  void _mostrarErrorConciliacion(Object error, StackTrace stackTrace) {
    RegistroApp.warn(
      'No se pudo conciliar payment_event desde cierre de caja',
      tag: 'CIERRE_CAJA',
      error: error,
      stackTrace: stackTrace,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No se pudo conciliar el pago recibido')),
    );
  }
}
