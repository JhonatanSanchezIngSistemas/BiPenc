import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';

import '../../datos/modelos/venta.dart';
import '../../modulos/caja/proveedor_caja.dart';
import '../../servicios/servicio_configuracion.dart';
import '../../servicios/servicio_db_local.dart';
import '../../servicios/servicio_pdf.dart';
import '../../servicios/servicio_impresion.dart';
import '../../servicios/servicio_backend.dart';
import '../../servicios/servicio_sesion.dart';
import '../../servicios/servicio_supabase.dart';
import '../../servicios/sunat/servicio_sunat.dart';
import 'componentes/lista_bajas_sunat.dart';
import 'logica/boletas_historial_merger.dart';
import 'package:bipenc/datos/logica/calculador_fiscal.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import '../../utilidades/registro_app.dart';

class PantallaBoletas extends StatefulWidget {
  const PantallaBoletas({super.key});

  @override
  State<PantallaBoletas> createState() => _PantallaBoletasState();
}

class _PantallaBoletasState extends State<PantallaBoletas> {
  final TextEditingController _search = TextEditingController();
  List<Map<String, dynamic>> _ventas = [];
  Map<String, Map<String, dynamic>> _sunatEstadoPorCorr = {};
  List<Map<String, dynamic>> _bajasSunat = [];
  bool _loading = true;
  bool _loadingBajas = false;
  bool _bajasCargadas = false;
  final Set<String> _consultandoBajaIds = {};
  _BoletaFilter _filter = _BoletaFilter.todas;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar({String? query}) async {
    setState(() => _loading = true);
    final q = query ?? _search.text;
    final resultados = await Future.wait<List<Map<String, dynamic>>>([
      ServicioDbLocal.buscarVentasPorCorrelativo(q, limit: 120),
      _cargarHistorialRemotoSeguro(q),
    ]);
    final merged = BoletasHistorialMerger.fusionarHistorial(
      locales: resultados[0],
      remotos: resultados[1],
    );
    final sunatMap = Map<String, Map<String, dynamic>>.from(merged.sunatMap);
    final corrsFaltantes = merged.ventas
        .map((r) => (r['correlativo'] ?? '').toString().trim())
        .where((c) =>
            (c.toUpperCase().startsWith('F') || c.toUpperCase().startsWith('B')) &&
            !sunatMap.containsKey(c))
        .toList();
    if (corrsFaltantes.isNotEmpty) {
      final extraSunat =
          await ServicioSunat().obtenerEstadosSunatPorCorrelativos(corrsFaltantes);
      sunatMap.addAll(extraSunat);
    }
    if (!mounted) return;
    setState(() {
      _ventas = merged.ventas;
      _sunatEstadoPorCorr = sunatMap;
      _loading = false;
    });
  }

  Future<List<Map<String, dynamic>>> _cargarHistorialRemotoSeguro(
    String query,
  ) async {
    try {
      return await ServicioSupabase.obtenerHistorialVentasRemoto(
        query: query,
        limit: 120,
      ).timeout(const Duration(seconds: 8));
    } catch (e) {
      RegistroApp.warn(
        'Historial remoto no disponible (modo offline): $e',
        tag: 'BOLETAS',
      );
      return const [];
    }
  }

  Future<void> _cargarBajasSunat() async {
    if (mounted) setState(() => _loadingBajas = true);
    final bajas = await ServicioSunat().obtenerHistorialBajasSunat(limit: 80);
    if (!mounted) return;
    setState(() {
      _bajasSunat = bajas;
      _bajasCargadas = true;
      _loadingBajas = false;
    });
  }

  List<Map<String, dynamic>> _bajasFiltradas() {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return _bajasSunat;
    return _bajasSunat.where((b) {
      final hay = [
        b['identificador_ra'],
        b['correlativo'],
        b['ticket_sunat'],
        b['motivo'],
        b['solicitado_alias'],
        b['estado_sunat'],
      ].map((e) => (e ?? '').toString().toLowerCase()).join(' ');
      return hay.contains(q);
    }).toList();
  }

  Future<void> _consultarTicketBaja(Map<String, dynamic> baja) async {
    final bajaId = (baja['id'] ?? '').toString().trim();
    if (bajaId.isEmpty) return;
    setState(() => _consultandoBajaIds.add(bajaId));
    final res = await ServicioSunat().consultarEstadoBajaSunat(bajaId: bajaId);
    if (!mounted) return;
    setState(() => _consultandoBajaIds.remove(bajaId));
    await Future.wait([_cargarBajasSunat(), _cargar()]);
    if (!mounted) return;
    final msg = res.ok
        ? '${res.identificadorRa ?? baja['identificador_ra'] ?? 'RA'}: '
            '${res.estadoSunat.toUpperCase()}'
            '${res.descripcion != null && res.descripcion!.isNotEmpty ? ' — ${res.descripcion}' : ''}'
        : (res.error ?? 'No se pudo consultar el ticket SUNAT.');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: res.ok
            ? (res.estadoSunat == 'aceptado'
                ? TokensColor.exito
                : TokensColor.advertencia)
            : TokensColor.error,
      ),
    );
  }

  List<Map<String, dynamic>> _ventasFiltradas() {
    return _ventas.where((v) {
      final anulada = (v['anulado'] ?? 0) == 1;
      final synced = (v['sincronizado'] ?? 0) == 1;
      switch (_filter) {
        case _BoletaFilter.vigentes:
          return !anulada;
        case _BoletaFilter.anuladas:
          return anulada;
        case _BoletaFilter.pendientesSync:
          return !synced;
        case _BoletaFilter.bajasSunat:
          return false;
        case _BoletaFilter.todas:
          return true;
      }
    }).toList();
  }

  Future<Venta> _mapVenta(Map<String, dynamic> row) async {
    final ventaId = row['id'] as int?;
    List<ItemCarrito> items = [];

    // Prioridad 1: Obtener de la tabla normalizada venta_items (Máxima Integridad)
    if (ventaId != null) {
      try {
        final itemRows = await ServicioDbLocal.obtenerItemsDeVenta(ventaId);
        if (itemRows.isNotEmpty) {
          items = itemRows.map((r) => ItemCarrito.fromLocalMap(r)).toList();
        }
      } catch (e) {
        debugPrint('Error cargando items desde tabla venta_items: $e');
      }
    }

    // Prioridad 2: Fallback al JSON (Compatibilidad o Recuperación)
    if (items.isEmpty) {
      final rawItems = (row['items_json'] ?? '[]').toString();
      final decoded = jsonDecode(rawItems);
      if (decoded is List) {
        for (final raw in decoded) {
          if (raw is Map<String, dynamic>) {
            try {
              items.add(ItemCarrito.fromJson(raw));
            } catch (e) {
              RegistroApp.warn('Item inválido en items_json de boleta: $e',
                  tag: 'BOLETAS');
            }
          } else if (raw is Map) {
            try {
              items.add(ItemCarrito.fromJson(Map<String, dynamic>.from(raw)));
            } catch (e) {
              RegistroApp.warn('Item map inválido en items_json: $e',
                  tag: 'BOLETAS');
            }
          }
        }
      }
    }

    final total = ((row['total'] ?? 0) as num).toDouble();
    final ivaRate = await ServicioConfiguracion.obtenerIGVActual();
    final desglose = CalculadorFiscal.desglosar(total, tasa: ivaRate);
    final subtotal = row['subtotal'] != null
        ? double.tryParse(row['subtotal'].toString()) ?? desglose.operacionGravada
        : desglose.operacionGravada;
    final igv = row['igv'] != null
        ? double.tryParse(row['igv'].toString()) ?? desglose.igv
        : desglose.igv;

    final correlativo = row['correlativo']?.toString();
    final corrUpper = (correlativo ?? '').toUpperCase();
    final tipo = corrUpper.startsWith('NV')
        ? TipoComprobante.notaVenta
        : (corrUpper.startsWith('F')
            ? TipoComprobante.factura
            : TipoComprobante.boleta);
    final sunatInfo = correlativo != null ? _sunatEstadoPorCorr[correlativo.trim()] : null;

    return Venta(
      id: correlativo?.isNotEmpty == true ? correlativo! : row['id'].toString(),
      correlativo: correlativo,
      fecha: DateTime.tryParse((row['creado_at'] ?? '').toString()) ??
          DateTime.now(),
      tipoComprobante: tipo,
      documentoCliente: (row['documento_cliente'] ?? '').toString().isNotEmpty
          ? row['documento_cliente'].toString()
          : '00000000',
      nombreCliente: row['nombre_cliente']?.toString(),
      operacionGravada: subtotal,
      igv: igv,
      total: total,
      metodoPago: MetodoPago.values.firstWhere(
        (e) =>
            e.name.toUpperCase() ==
            (row['metodo_pago']?.toString().toUpperCase() ?? 'EFECTIVO'),
        orElse: () => MetodoPago.efectivo,
      ),
      montoRecibido: total,
      vuelto: 0,
      items: items,
      dbId: row['id'] as int?,
      despachado: (row['despachado'] ?? 0) == 1,
      synced: (row['sincronizado'] ?? 0) == 1,
      hashCpb: sunatInfo?['sunat_hash']?.toString(),
    );
  }

  Future<void> _reimprimir(Map<String, dynamic> row) async {
    if ((row['anulado'] ?? 0) == 1) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'La boleta está anulada. No se puede reimprimir como válida.'),
          backgroundColor: TokensColor.advertencia,
        ),
      );
      return;
    }
    final venta = await _mapVenta(row);
    final ok = await ServicioImpresion().imprimirComprobante(venta);
    if (!mounted) return;
    unawaited(ServicioDbLocal.logAudit(
        accion: 'REIMPRESION',
        usuario: await ServicioImpresion.obtenerAliasVendedor(),
        detalle: 'Venta ${venta.id} ok=$ok'));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Reimpresión enviada'
            : 'No se pudo imprimir ahora, quedó en cola'),
        backgroundColor: ok ? TokensColor.exito : TokensColor.advertencia,
      ),
    );
  }

  Future<void> _exportarPdf(
    Map<String, dynamic> row, {
    required PdfPageFormat pageFormat,
    required String etiqueta,
  }) async {
    final venta = await _mapVenta(row);
    final aliasRow = row['alias_vendedor']?.toString().trim() ?? '';
    final vendedor = aliasRow.isNotEmpty
        ? aliasRow
        : await ServicioImpresion.obtenerAliasVendedor();
    final corrFinal =
        venta.correlativo?.isNotEmpty == true ? venta.correlativo! : venta.id;
    final sunatInfo = _sunatEstadoPorCorr[corrFinal.trim()];
    final tipoTexto = venta.tipoComprobante == TipoComprobante.notaVenta
        ? 'NOTA DE VENTA'
        : (venta.tipoComprobante == TipoComprobante.factura
            ? 'FACTURA ELECTRÓNICA'
            : 'BOLETA ELECTRÓNICA');
    final File pdf = await ServicioPdf.generateVentaPdf(
      items: venta.items,
      total: venta.total,
      vendedor: vendedor,
      correlativo: corrFinal,
      cliente: venta.nombreCliente,
      dniRuc: venta.documentoCliente,
      tipo: tipoTexto,
      metodoPago: venta.metodoPago.name,
      montoRecibido: venta.montoRecibido,
      vuelto: venta.vuelto,
      subtotalSinIgv: venta.operacionGravada,
      igvValue: venta.igv,
      hashCpb: venta.hashCpb,
      qrData: sunatInfo?['sunat_qr_string']?.toString(),
      pageFormat: pageFormat,
    );
    await ServicioPdf.shareVentaPdf(pdf);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('PDF generado en formato $etiqueta')),
    );
  }

  Future<void> _previewTicket(Map<String, dynamic> row) async {
    final venta = await _mapVenta(row);
    final text = ServicioImpresion.renderTicketPreview(
      items: venta.items,
      total: venta.total,
      serie: venta.correlativo?.split('-').first ?? 'B001',
      correlativo: venta.correlativo,
      cliente: venta.nombreCliente,
      dniRuc: venta.documentoCliente,
      tipo: venta.tipoComprobante == TipoComprobante.factura
          ? 'FACTURA ELECTRÓNICA'
          : 'BOLETA ELECTRÓNICA',
      vendedor: await ServicioImpresion.obtenerAliasVendedor(),
      metodoPago: venta.metodoPago.name,
      montoRecibido: venta.montoRecibido,
      vuelto: venta.vuelto,
      subtotalSinIgv: venta.operacionGravada,
      igvValue: venta.igv,
      fechaVenta: venta.fecha,
    );
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: TokensColor.superficie,
        title: const Text('Preview Ticket',
            style: TextStyle(color: TokensColor.textoPrimario)),
        content: SingleChildScrollView(
          child: Text(
            text,
            style: const TextStyle(
                fontFamily: 'monospace', color: TokensColor.textoSecundario),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar',
                style: TextStyle(color: TokensColor.primario)),
          )
        ],
      ),
    );
  }

  Future<void> _abrirOpcionesPdf(Map<String, dynamic> row) async {
    if ((row['anulado'] ?? 0) == 1) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La boleta está anulada.'),
          backgroundColor: TokensColor.advertencia,
        ),
      );
      return;
    }
    final opcion = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('PDF A4 (impresora normal)'),
              onTap: () => Navigator.pop(ctx, 'a4'),
            ),
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: const Text('PDF ticket 58mm'),
              onTap: () => Navigator.pop(ctx, '58'),
            ),
          ],
        ),
      ),
    );

    if (opcion == 'a4') {
      await _exportarPdf(
        row,
        pageFormat: PdfPageFormat.a4,
        etiqueta: 'A4',
      );
    } else if (opcion == '58') {
      await _exportarPdf(
        row,
        pageFormat: const PdfPageFormat(
          58 * PdfPageFormat.mm,
          220 * PdfPageFormat.mm,
          marginAll: 5 * PdfPageFormat.mm,
        ),
        etiqueta: '58mm',
      );
    }
  }

  Future<void> _enviarASunat(Map<String, dynamic> row) async {
    final correlativo = (row['correlativo'] ?? '').toString().trim();
    if (correlativo.isEmpty) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Enviando $correlativo a SUNAT...')),
    );

    try {
      final res = await ServicioSunat().emitirPendientePorCorrelativo(correlativo);
      if (!mounted) return;
      final aceptado = res.estadoSunat.toLowerCase() == 'aceptado';
      setState(() {
        _sunatEstadoPorCorr[correlativo] = {
          'correlativo': correlativo,
          'estado_sunat': res.estadoSunat,
          'sunat_hash': res.sunatHash,
          'sunat_qr_string': res.qrString,
        };
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'SUNAT (${res.estadoSunat.toUpperCase()}): ${res.sunatDescription ?? correlativo}',
          ),
          backgroundColor:
              aceptado ? TokensColor.exito : TokensColor.advertencia,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error SUNAT ($correlativo): $e'),
          backgroundColor: TokensColor.error,
        ),
      );
    }
  }

  Future<void> _anularBoleta(Map<String, dynamic> row) async {
    if (!ServicioSesion().puedeAnularVentas) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Acceso restringido: No tienes permiso para anular comprobantes.'),
          backgroundColor: TokensColor.error,
        ),
      );
      return;
    }
    if ((row['anulado'] ?? 0) == 1) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Este comprobante ya está anulado')),
      );
      return;
    }

    final correlativo = (row['correlativo'] ?? '').toString().trim();
    final estadoSunat =
        (_sunatEstadoPorCorr[correlativo]?['estado_sunat'] ?? '')
            .toString()
            .toLowerCase();
    final puedeComunicarBaja = correlativo.toUpperCase().startsWith('F') &&
        estadoSunat == 'aceptado' &&
        ServicioSesion().rol == RolesApp.admin;

    final ventaId = row['id'] as int?;
    if (ventaId == null && !puedeComunicarBaja) return;

    final decision = await _mostrarDialogoAnulacion(
      correlativo: correlativo,
      puedeComunicarBaja: puedeComunicarBaja,
    );
    if (decision == null) return;

    final motivo = decision.motivo;
    if (motivo.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Debes ingresar un motivo de anulación')),
      );
      return;
    }

    if (decision.enviarBajaSunat) {
      if (motivo.length < 5) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('El motivo para baja SUNAT debe tener al menos 5 caracteres.'),
            backgroundColor: TokensColor.advertencia,
          ),
        );
        return;
      }
      await _ejecutarBajaSunatOficial(
        ventaId: ventaId,
        correlativo: correlativo,
        motivo: motivo,
      );
      return;
    }

    if (ventaId == null) return;
    final alias = await ServicioBackend.obtenerAliasVendedorActual();
    final localOk = await ServicioDbLocal.anularVentaLocal(
      ventaId: ventaId,
      motivo: motivo,
      aliasUsuario: alias,
    );
    if (!localOk) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo anular localmente'),
          backgroundColor: TokensColor.error,
        ),
      );
      return;
    }

    bool cloudOk = false;
    if (correlativo.isNotEmpty) {
      cloudOk = await ServicioBackend.anularVentaEnNube(
        correlativo: correlativo,
        motivo: motivo,
        aliasUsuario: alias,
      );
    }

    await ServicioDbLocal.logAudit(
      accion: 'ANULAR_BOLETA',
      usuario: alias,
      detalle: 'ID=$ventaId correlativo=$correlativo motivo=$motivo',
    );

    if (!mounted) return;
    await _cargar();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          cloudOk
              ? 'Boleta anulada y sincronizada (SUNAT pendiente)'
              : 'Boleta anulada localmente (pendiente de sincronizar/SUNAT)',
        ),
        backgroundColor: cloudOk ? TokensColor.exito : TokensColor.advertencia,
      ),
    );
  }

  Future<({String motivo, bool enviarBajaSunat})?> _mostrarDialogoAnulacion({
    required String correlativo,
    required bool puedeComunicarBaja,
  }) async {
    final motivoCtrl = TextEditingController();
    bool enviarBaja = puedeComunicarBaja;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            puedeComunicarBaja
                ? 'Anular Factura ($correlativo)'
                : 'Anular boleta',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: motivoCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Motivo de anulación',
                  helperText: enviarBaja ? 'Mínimo 5 caracteres para SUNAT (RA)' : null,
                  border: const OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              if (puedeComunicarBaja) ...[
                const SizedBox(height: 10),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: enviarBaja,
                  onChanged: (v) => setDialogState(() => enviarBaja = v ?? true),
                  title: const Text(
                    'Comunicar Baja oficial a SUNAT (RA)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Envía Comunicación de Baja (RA) y registra el ticket SUNAT.',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(enviarBaja ? 'Enviar Baja RA' : 'Anular'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return null;
    return (motivo: motivoCtrl.text.trim(), enviarBajaSunat: enviarBaja);
  }

  Future<void> _ejecutarBajaSunatOficial({
    required int? ventaId,
    required String correlativo,
    required String motivo,
  }) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Comunicando baja oficial RA de $correlativo a SUNAT...'),
        duration: const Duration(seconds: 2),
      ),
    );

    final res = await ServicioSunat().comunicarBajaSunat(
      correlativo: correlativo,
      motivo: motivo,
    );
    if (!mounted) return;
    if (!res.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.error ?? res.descripcion ?? 'No se pudo comunicar la baja a SUNAT.',
          ),
          backgroundColor: TokensColor.error,
        ),
      );
      return;
    }

    final alias = await ServicioBackend.obtenerAliasVendedorActual();
    if (ventaId != null) {
      await ServicioDbLocal.anularVentaLocal(
        ventaId: ventaId,
        motivo: motivo,
        aliasUsuario: alias,
      );
    }
    await ServicioBackend.anularVentaEnNube(
      correlativo: correlativo,
      motivo: motivo,
      aliasUsuario: alias,
    );
    await ServicioDbLocal.logAudit(
      accion: 'COMUNICAR_BAJA_SUNAT',
      usuario: alias,
      detalle:
          'correlativo=$correlativo ra=${res.identificadorRa} ticket=${res.ticket} estado=${res.estadoSunat}',
    );

    await Future.wait([_cargar(), _cargarBajasSunat()]);
    if (!mounted) return;
    await _mostrarResultadoBajaDialog(correlativo, res);
  }

  Future<void> _mostrarResultadoBajaDialog(
    String correlativo,
    ResultadoBajaSunat res,
  ) {
    final estadoUpper = res.estadoSunat.toUpperCase();
    final color = res.estadoSunat == 'aceptado'
        ? TokensColor.exitoTexto
        : TokensColor.advertenciaTexto;
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Comunicación de Baja SUNAT'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Comprobante: $correlativo'),
            const SizedBox(height: 6),
            Text(
              'Identificador RA: ${res.identificadorRa ?? '-'}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            SelectableText('Ticket SUNAT: ${res.ticket ?? '-'}'),
            const SizedBox(height: 6),
            Text(
              'Estado: $estadoUpper',
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
            if (res.descripcion != null && res.descripcion!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(res.descripcion!.trim()),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final esVistaBajas = _filter == _BoletaFilter.bajasSunat;
    final visibles = _ventasFiltradas();
    final bajasVisibles = _bajasFiltradas();
    final anuladasCount = _ventas.where((v) => (v['anulado'] ?? 0) == 1).length;
    final pendientesSync =
        _ventas.where((v) => (v['sincronizado'] ?? 0) != 1).length;
    final totalVisible = visibles.fold<double>(
      0,
      (s, v) => s + ((v['total'] ?? 0) as num).toDouble(),
    );
    return Scaffold(
      backgroundColor: TokensColor.fondo,
      appBar: AppBar(
        title: const Text('Boletas'),
        backgroundColor: TokensColor.superficie,
        foregroundColor: TokensColor.textoPrimario,
      ),
      body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  TextField(
                    controller: _search,
                    onChanged: (_) =>
                        esVistaBajas ? setState(() {}) : _cargar(),
                    decoration: InputDecoration(
                      labelText: esVistaBajas
                          ? 'Buscar por RA, correlativo, ticket o motivo'
                          : 'Buscar por N° boleta/correlativo',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          if (esVistaBajas) {
                            setState(() {});
                          } else {
                            _cargar(query: '');
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _Metrica(
                          label: 'Visibles',
                          value: '${esVistaBajas ? bajasVisibles.length : visibles.length}',
                          color: TokensColor.primario,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _Metrica(
                          label: 'Anuladas',
                          value: '$anuladasCount',
                          color: TokensColor.error,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _Metrica(
                          label: 'Pend. Sync',
                          value: '$pendientesSync',
                          color: TokensColor.advertencia,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _FilaFiltro(
                    filter: _filter,
                    onChanged: (f) {
                      setState(() => _filter = f);
                      if (f == _BoletaFilter.bajasSunat && !_bajasCargadas) {
                        _cargarBajasSunat();
                      }
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: esVistaBajas
                  ? ListaBajasSunat(
                      bajas: bajasVisibles,
                      cargando: _loadingBajas,
                      consultandoIds: _consultandoBajaIds,
                      onRefresh: _cargarBajasSunat,
                      onConsultarTicket: _consultarTicketBaja,
                    )
                  : _loading
                  ? const Center(child: CircularProgressIndicator())
                  : visibles.isEmpty
                      ? const Center(child: Text('No hay boletas para mostrar'))
                      : RefreshIndicator(
                          onRefresh: _cargar,
                          child: ListView.builder(
                            itemCount: visibles.length,
                            itemBuilder: (_, i) {
                              final v = visibles[i];
                              final total =
                                  ((v['total'] ?? 0) as num).toDouble();
                              final anulada = (v['anulado'] ?? 0) == 1;
                              final estadoSync = (v['sincronizado'] ?? 0) == 1;
                              final creadoAt = DateTime.tryParse(
                                  (v['creado_at'] ?? '').toString());
                              final fecha = creadoAt == null
                                  ? '-'
                                  : '${creadoAt.day.toString().padLeft(2, '0')}/${creadoAt.month.toString().padLeft(2, '0')}/${creadoAt.year}';
                              final corrStr = (v['correlativo'] ?? '').toString().trim();
                              final corrUpper = corrStr.toUpperCase();
                              final esComprobanteSunat =
                                  corrUpper.startsWith('F') || corrUpper.startsWith('B');
                              final sunatRow = _sunatEstadoPorCorr[corrStr];
                              final estadoSunat =
                                  (sunatRow?['estado_sunat'] ?? '').toString().toLowerCase();
                              final sunatAceptado = esComprobanteSunat && estadoSunat == 'aceptado';

                              final Color cardBg;
                              final Color borderCol;
                              final String badgeText;
                              final Color badgeBg;
                              final Color badgeColor;
                              if (anulada) {
                                cardBg = TokensColor.superficie;
                                borderCol = TokensColor.error.withValues(alpha: 0.45);
                                badgeText = 'ANULADO';
                                badgeBg = TokensColor.errorContenedor;
                                badgeColor = TokensColor.errorTexto;
                              } else if (!esComprobanteSunat) {
                                cardBg = TokensColor.superficie;
                                borderCol = TokensColor.borde;
                                badgeText = 'NOTA INTERNA';
                                badgeBg = TokensColor.superficieElevada;
                                badgeColor = TokensColor.textoSecundario;
                              } else if (sunatAceptado) {
                                cardBg = TokensColor.superficie;
                                borderCol = TokensColor.exito.withValues(alpha: 0.45);
                                badgeText = 'SUNAT ACEPTADO';
                                badgeBg = TokensColor.exitoContenedor;
                                badgeColor = TokensColor.exitoTexto;
                              } else {
                                cardBg = TokensColor.superficie;
                                borderCol = TokensColor.advertencia.withValues(alpha: 0.5);
                                badgeText = 'PENDIENTE SUNAT';
                                badgeBg = TokensColor.advertenciaContenedor;
                                badgeColor = TokensColor.advertenciaTexto;
                              }

                              return Card(
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                color: cardBg,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: borderCol, width: 1.2),
                                ),
                                child: ListTile(
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          corrStr.isNotEmpty ? corrStr : 'Ticket #${v['id']}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: TokensColor.textoPrimario,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: badgeBg,
                                          borderRadius: BorderRadius.circular(999),
                                          border: Border.all(
                                              color: borderCol),
                                        ),
                                        child: Text(
                                          badgeText,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: badgeColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  subtitle: Text(
                                    'Total: S/. ${total.toStringAsFixed(2)} • $fecha\n'
                                    'Estado: ${anulada ? 'ANULADO' : 'VIGENTE'} • Sync: ${estadoSync ? 'OK' : 'PENDIENTE'}',
                                  ),
                                  trailing: Wrap(
                                    spacing: 4,
                                    children: [
                                      IconButton(
                                        tooltip: 'Preview',
                                        icon: const Icon(
                                            Icons.visibility_outlined),
                                        onPressed: () => _previewTicket(v),
                                      ),
                                      IconButton(
                                        tooltip: 'Reimprimir',
                                        icon: const Icon(Icons.print_outlined),
                                        onPressed: anulada
                                            ? null
                                            : () => _reimprimir(v),
                                      ),
                                      IconButton(
                                        tooltip: 'PDF',
                                        icon: const Icon(
                                            Icons.picture_as_pdf_outlined),
                                        onPressed: anulada
                                            ? null
                                            : () => _abrirOpcionesPdf(v),
                                      ),
                                      IconButton(
                                        tooltip: sunatAceptado
                                            ? 'Aceptado por SUNAT (verificar)'
                                            : 'Enviar / Reenviar a SUNAT',
                                        icon: Icon(
                                          sunatAceptado
                                              ? Icons.cloud_done_outlined
                                              : Icons.cloud_upload_outlined,
                                          color: (!anulada && esComprobanteSunat)
                                              ? (sunatAceptado
                                                  ? TokensColor.exito
                                                  : TokensColor.advertencia)
                                              : null,
                                        ),
                                        onPressed: (anulada || !esComprobanteSunat)
                                            ? null
                                            : () => _enviarASunat(v),
                                      ),
                                      IconButton(
                                        tooltip: 'Anular',
                                        icon: const Icon(Icons.block_outlined),
                                        onPressed: anulada
                                            ? null
                                            : () => _anularBoleta(v),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
            ),
            if (!(esVistaBajas ? _loadingBajas : _loading))
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    esVistaBajas
                        ? 'Bajas SUNAT visibles: ${bajasVisibles.length}'
                        : 'Total visible: S/.${totalVisible.toStringAsFixed(2)}',
                    style: const TextStyle(
                        color: TokensColor.textoSecundario,
                        fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      );
  }
}

enum _BoletaFilter { todas, vigentes, anuladas, pendientesSync, bajasSunat }

class _Metrica extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Metrica(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: TokensColor.superficie,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  color: TokensColor.textoSecundario, fontSize: 11)),
          const SizedBox(height: 1),
          Text(value,
              style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _FilaFiltro extends StatelessWidget {
  final _BoletaFilter filter;
  final ValueChanged<_BoletaFilter> onChanged;
  const _FilaFiltro({required this.filter, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _chip(_BoletaFilter.todas, 'Todas'),
          const SizedBox(width: 8),
          _chip(_BoletaFilter.vigentes, 'Vigentes'),
          const SizedBox(width: 8),
          _chip(_BoletaFilter.anuladas, 'Anuladas'),
          const SizedBox(width: 8),
          _chip(_BoletaFilter.pendientesSync, 'Pend. Sync'),
          const SizedBox(width: 8),
          _chip(_BoletaFilter.bajasSunat, 'Bajas SUNAT'),
        ],
      ),
    );
  }

  Widget _chip(_BoletaFilter f, String label) {
    final active = filter == f;
    return InkWell(
      onTap: () => onChanged(f),
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: active ? TokensColor.primario : TokensColor.superficie,
          border: Border.all(
              color: active ? TokensColor.primario : TokensColor.borde),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: active ? Colors.white : TokensColor.textoSecundario,
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}
