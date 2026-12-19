import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/cliente.dart';
import '../../datos/modelos/presentacion.dart';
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: res.ok
            ? (res.estadoSunat == 'aceptado'
                ? (isDark ? const Color(0xFF15803D) : TokensColor.exito)
                : (isDark ? const Color(0xFFB45309) : TokensColor.advertencia))
            : (isDark ? const Color(0xFFB91C1C) : TokensColor.error),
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

  bool _esPendienteAprobacion(Map<String, dynamic> row) {
    final corrStr = (row['correlativo'] ?? '').toString().trim();
    final estadoLocal = (row['estado_sunat'] ?? '').toString().toLowerCase();
    final estadoRemoto =
        (_sunatEstadoPorCorr[corrStr]?['estado_sunat'] ?? '')
            .toString()
            .toLowerCase();
    return estadoLocal == 'pendiente_aprobacion' ||
        estadoRemoto == 'pendiente_aprobacion';
  }

  void _mostrarAvisoPendienteAprobacion() {
    RegistroApp.info(
      'Bloqueo impresión/PDF: pendiente de aprobación Admin',
      tag: 'UX_ACCION',
    );
    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Esperando aprobación del Administrador antes de emitir e imprimir.',
        ),
        backgroundColor:
            isDark ? const Color(0xFFB45309) : TokensColor.advertencia,
      ),
    );
  }

  Future<void> _reimprimir(Map<String, dynamic> row) async {
    if ((row['anulado'] ?? 0) == 1) {
      if (!mounted) return;
      final isDark = Theme.of(context).brightness == Brightness.dark;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
              'La boleta está anulada. No se puede reimprimir como válida.'),
          backgroundColor:
              isDark ? const Color(0xFFB45309) : TokensColor.advertencia,
        ),
      );
      return;
    }
    if (_esPendienteAprobacion(row)) {
      _mostrarAvisoPendienteAprobacion();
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Reimpresión enviada'
            : 'No se pudo imprimir ahora, quedó en cola'),
        backgroundColor: ok
            ? (isDark ? const Color(0xFF15803D) : TokensColor.exito)
            : (isDark ? const Color(0xFFB45309) : TokensColor.advertencia),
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
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          backgroundColor: cs.surface,
          title: Text(
            'Preview Ticket',
            style: TextStyle(color: cs.onSurface),
          ),
          content: SingleChildScrollView(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'monospace',
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Cerrar',
                style: TextStyle(color: cs.primary),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _abrirOpcionesPdf(Map<String, dynamic> row) async {
    if ((row['anulado'] ?? 0) == 1) {
      if (!mounted) return;
      final isDark = Theme.of(context).brightness == Brightness.dark;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('La boleta está anulada.'),
          backgroundColor:
              isDark ? const Color(0xFFB45309) : TokensColor.advertencia,
        ),
      );
      return;
    }
    if (_esPendienteAprobacion(row)) {
      _mostrarAvisoPendienteAprobacion();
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
      final isDark = Theme.of(context).brightness == Brightness.dark;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'SUNAT (${res.estadoSunat.toUpperCase()}): ${res.sunatDescription ?? correlativo}',
          ),
          backgroundColor: aceptado
              ? (isDark ? const Color(0xFF15803D) : TokensColor.exito)
              : (isDark ? const Color(0xFFB45309) : TokensColor.advertencia),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final isDark = Theme.of(context).brightness == Brightness.dark;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error SUNAT ($correlativo): $e'),
          backgroundColor:
              isDark ? const Color(0xFFB91C1C) : TokensColor.error,
        ),
      );
    }
  }

  Future<void> _anularBoleta(Map<String, dynamic> row) async {
    if (!ServicioSesion().puedeAnularVentas) {
      if (!mounted) return;
      final isDark = Theme.of(context).brightness == Brightness.dark;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Acceso restringido: No tienes permiso para anular comprobantes.'),
          backgroundColor:
              isDark ? const Color(0xFFB91C1C) : TokensColor.error,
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
        final isDark = Theme.of(context).brightness == Brightness.dark;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('El motivo para baja SUNAT debe tener al menos 5 caracteres.'),
            backgroundColor:
                isDark ? const Color(0xFFB45309) : TokensColor.advertencia,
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
      final isDark = Theme.of(context).brightness == Brightness.dark;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('No se pudo anular localmente'),
          backgroundColor:
              isDark ? const Color(0xFFB91C1C) : TokensColor.error,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          cloudOk
              ? 'Boleta anulada y sincronizada (SUNAT pendiente)'
              : 'Boleta anulada localmente (pendiente de sincronizar/SUNAT)',
        ),
        backgroundColor: cloudOk
            ? (isDark ? const Color(0xFF15803D) : TokensColor.exito)
            : (isDark ? const Color(0xFFB45309) : TokensColor.advertencia),
      ),
    );
  }

  Future<void> _editarNotaVentaEnCaja(Map<String, dynamic> row) async {
    final correlativo = (row['correlativo'] ?? '').toString().trim();
    RegistroApp.info('Editar NV en Caja: $correlativo', tag: 'UX_ACCION');
    final confirmar = await _confirmarEdicionNotaVenta(correlativo, row['id']);
    if (!confirmar || !mounted) return;

    final items = await _reconstruirItemsParaCaja(row);
    if (!mounted) return;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se encontraron productos en esta nota de venta'),
          backgroundColor: TokensColor.advertencia,
        ),
      );
      return;
    }

    final anuladaOk = await _anularNvParaEdicion(row, correlativo);
    if (!anuladaOk || !mounted) return;

    _cargarItemsYIrACaja(row, items);
  }

  Future<bool> _confirmarEdicionNotaVenta(
    String correlativo,
    dynamic rawId,
  ) async {
    final etiqueta = correlativo.isNotEmpty ? correlativo : 'Ticket #$rawId';
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar en Caja'),
        content: Text(
          'Los productos de $etiqueta se cargarán en Caja para editar y la nota anterior quedará anulada. ¿Continuar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    return res == true;
  }

  Future<List<ItemCarrito>> _reconstruirItemsParaCaja(
    Map<String, dynamic> row,
  ) async {
    final rawItems = await _extraerRawItemsDeRow(row);
    final resultado = <ItemCarrito>[];
    for (var i = 0; i < rawItems.length; i++) {
      final item = await _construirItemCarritoSeguro(rawItems[i], i);
      if (item != null) resultado.add(item);
    }
    return resultado;
  }

  Future<List<Map<String, dynamic>>> _extraerRawItemsDeRow(
    Map<String, dynamic> row,
  ) async {
    final desdeItems = _decodificarListaItems(row['items']);
    if (desdeItems.isNotEmpty) return desdeItems;

    final ventaId = row['id'] as int?;
    if (ventaId != null) {
      try {
        final locales = await ServicioDbLocal.obtenerItemsDeVenta(ventaId);
        if (locales.isNotEmpty) return locales;
      } catch (e) {
        RegistroApp.warn('Error leyendo venta_items para NV $ventaId: $e',
            tag: 'BOLETAS');
      }
    }
    return _decodificarListaItems(row['items_json']);
  }

  List<Map<String, dynamic>> _decodificarListaItems(dynamic fuente) {
    if (fuente == null) return const [];
    dynamic decoded = fuente;
    if (fuente is String) {
      if (fuente.trim().isEmpty) return const [];
      try {
        decoded = jsonDecode(fuente);
      } catch (e) {
        RegistroApp.warn('Error decodificando items de NV: $e', tag: 'BOLETAS');
        return const [];
      }
    }
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList(growable: false);
  }

  Future<ItemCarrito?> _construirItemCarritoSeguro(
    Map<String, dynamic> raw,
    int idx,
  ) async {
    final prodId = _primerTexto(raw, ['producto_id', 'id', 'sku_code', 'sku']);
    final nombre = _primerTexto(
      raw,
      ['producto_nombre', 'nombre', 'productoName', 'name'],
      fallback: 'Producto',
    );
    final presId = _primerTexto(raw, ['presentacion_id'], fallback: 'unid');
    final presNombre = _primerTexto(
      raw,
      ['presentacion_nombre', 'presentacion', 'presentation_name'],
      fallback: 'Unitario',
    );
    final cantRaw = raw['cantidad'] ?? 1;
    final cant =
        cantRaw is num ? cantRaw.toInt() : (int.tryParse('$cantRaw') ?? 1);
    final cantidadFinal = cant > 0 ? cant : 1;
    final precioOverride = _parseDoubleNullable(raw['precio_override']);
    final precioFinal = precioOverride ??
        _parseDoubleItem(
          raw['precio_unitario'] ??
              raw['precio_normal'] ??
              raw['precio'] ??
              raw['price'],
        );
    final afectacionIgv = (raw['afectacion_igv'] ?? '10').toString();

    final catalogoProd = await _buscarProductoCatalogoSeguro(prodId);
    if (catalogoProd != null) {
      return _crearItemDesdeCatalogo(
        producto: catalogoProd,
        presId: presId,
        cantidad: cantidadFinal,
        precioFinal: precioFinal,
        precioOverride: precioOverride,
        lockManual: raw['precio_lock_manual'] == true,
        afectacionIgv: afectacionIgv,
      );
    }
    return _crearItemGenericoNv(
      prodId: prodId,
      idx: idx,
      nombre: nombre,
      presNombre: presNombre,
      cantidad: cantidadFinal,
      precioFinal: precioFinal,
      afectacionIgv: afectacionIgv,
    );
  }

  ItemCarrito _crearItemDesdeCatalogo({
    required Producto producto,
    required String presId,
    required int cantidad,
    required double precioFinal,
    required double? precioOverride,
    required bool lockManual,
    required String afectacionIgv,
  }) {
    final pres = producto.presentaciones.isNotEmpty
        ? producto.presentaciones.firstWhere(
            (p) => p.id == presId,
            orElse: () => producto.presentaciones.first,
          )
        : Presentacion.unit;
    final precioBase = pres.getPriceByType('NORMAL');
    final usaOverride = precioOverride != null ||
        (precioFinal > 0 && (precioFinal - precioBase).abs() > 0.009);
    return ItemCarrito(
      producto: producto,
      presentacion: pres,
      cantidad: cantidad,
      manualPriceOverride: usaOverride ? precioFinal : null,
      manualPriceLocked: lockManual || usaOverride,
      afectacionIgv: afectacionIgv,
    );
  }

  ItemCarrito _crearItemGenericoNv({
    required String prodId,
    required int idx,
    required String nombre,
    required String presNombre,
    required int cantidad,
    required double precioFinal,
    required String afectacionIgv,
  }) {
    final sufijo = prodId.isNotEmpty
        ? prodId
        : '${DateTime.now().millisecondsSinceEpoch % 10000}-$idx';
    final genId = prodId.startsWith('GEN-') ? prodId : 'GEN-$sufijo';
    final genProd = Producto(
      id: genId,
      skuCode: genId,
      nombre: nombre.isEmpty ? 'Producto NV' : nombre,
      categoria: 'Otros',
      presentaciones: [
        Presentacion(
          id: 'unid',
          skuCode: genId,
          name: presNombre.isEmpty ? 'Unitario' : presNombre,
          conversionFactor: 1,
          prices: [PuntoPrecio(type: 'NORMAL', amount: precioFinal)],
        ),
      ],
    );
    return ItemCarrito(
      producto: genProd,
      presentacion: genProd.presentaciones.first,
      cantidad: cantidad,
      manualPriceOverride: precioFinal,
      manualPriceLocked: true,
      afectacionIgv: afectacionIgv,
    );
  }

  String _primerTexto(
    Map<String, dynamic> map,
    List<String> keys, {
    String fallback = '',
  }) {
    for (final k in keys) {
      final val = map[k]?.toString().trim() ?? '';
      if (val.isNotEmpty) return val;
    }
    return fallback;
  }

  Future<Producto?> _buscarProductoCatalogoSeguro(String productoId) async {
    if (productoId.isEmpty) return null;
    try {
      return await ServicioDbLocal.getProductoById(productoId);
    } catch (e) {
      RegistroApp.warn('No se pudo consultar catálogo para $productoId: $e',
          tag: 'BOLETAS');
      return null;
    }
  }

  double _parseDoubleItem(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  double? _parseDoubleNullable(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  Future<bool> _anularNvParaEdicion(
    Map<String, dynamic> row,
    String correlativo,
  ) async {
    const motivo = 'Reabierta para edición en Caja';
    final alias = await ServicioBackend.obtenerAliasVendedorActual();
    final ventaId = row['id'] as int?;
    if (ventaId != null) {
      final localOk = await ServicioDbLocal.anularVentaLocal(
        ventaId: ventaId,
        motivo: motivo,
        aliasUsuario: alias,
      );
      if (!localOk) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No se pudo anular la nota de venta localmente'),
              backgroundColor: TokensColor.error,
            ),
          );
        }
        return false;
      }
      await ServicioDbLocal.logAudit(
        accion: 'EDITAR_NV_EN_CAJA',
        usuario: alias,
        detalle: 'ID=$ventaId correlativo=$correlativo motivo=$motivo',
      );
    }

    if (correlativo.isNotEmpty) {
      try {
        await ServicioBackend.anularVentaEnNube(
          correlativo: correlativo,
          motivo: motivo,
          aliasUsuario: alias,
        );
      } catch (e) {
        RegistroApp.warn(
          'Anulación remota best-effort falló para NV $correlativo: $e',
          tag: 'BOLETAS',
        );
      }
    }
    return true;
  }

  void _cargarItemsYIrACaja(
    Map<String, dynamic> row,
    List<ItemCarrito> items,
  ) {
    final caja = context.read<ProveedorCaja>();
    caja.vaciarCarrito();
    caja.items.addAll(items);
    final doc = (row['documento_cliente'] ?? '').toString().trim();
    final nombre = (row['nombre_cliente'] ?? '').toString().trim();
    final docLimpio = doc == '00000000' ? '' : doc;
    if (docLimpio.isNotEmpty || nombre.isNotEmpty) {
      caja.setCliente(Cliente(nombre: nombre, documento: docLimpio));
    }
    caja.cambiarCarrito(caja.activeCartIndex);
    context.go('/pos');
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
      final isDark = Theme.of(context).brightness == Brightness.dark;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.error ?? res.descripcion ?? 'No se pudo comunicar la baja a SUNAT.',
          ),
          backgroundColor:
              isDark ? const Color(0xFFB91C1C) : TokensColor.error,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = res.estadoSunat == 'aceptado'
        ? (isDark ? const Color(0xFF86EFAC) : TokensColor.exitoTexto)
        : (isDark ? const Color(0xFFFDE68A) : TokensColor.advertenciaTexto);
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
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final totalVisible = visibles.fold<double>(
      0,
      (s, v) => s + ((v['total'] ?? 0) as num).toDouble(),
    );
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Boletas'),
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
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
                          color: cs.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _Metrica(
                          label: 'Anuladas',
                          value: '$anuladasCount',
                          color: isDark
                              ? const Color(0xFFF87171)
                              : TokensColor.error,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _Metrica(
                          label: 'Pend. Sync',
                          value: '$pendientesSync',
                          color: isDark
                              ? const Color(0xFFFBBF24)
                              : TokensColor.advertencia,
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
                              final esNotaVenta = corrUpper.startsWith('NV');
                              final sunatRow = _sunatEstadoPorCorr[corrStr];
                              final estadoSunat =
                                  (sunatRow?['estado_sunat'] ??
                                          v['estado_sunat'] ??
                                          '')
                                      .toString()
                                      .toLowerCase();
                              final sunatAceptado =
                                  esComprobanteSunat && estadoSunat == 'aceptado';
                              final pendienteAprobacion =
                                  estadoSunat == 'pendiente_aprobacion';

                              final Color cardBg = cs.surface;
                              final Color borderCol;
                              final String badgeText;
                              final Color badgeBg;
                              final Color badgeColor;
                              if (anulada) {
                                borderCol = (isDark
                                        ? const Color(0xFFF87171)
                                        : TokensColor.error)
                                    .withValues(alpha: 0.45);
                                badgeText = 'ANULADO';
                                badgeBg = isDark
                                    ? const Color(0xFF7F1D1D)
                                    : TokensColor.errorContenedor;
                                badgeColor = isDark
                                    ? const Color(0xFFFCA5A5)
                                    : TokensColor.errorTexto;
                              } else if (!esComprobanteSunat) {
                                borderCol = cs.outlineVariant;
                                badgeText = 'NOTA INTERNA';
                                badgeBg = cs.surfaceContainerHighest;
                                badgeColor = cs.onSurfaceVariant;
                              } else if (sunatAceptado) {
                                borderCol = (isDark
                                        ? const Color(0xFF4ADE80)
                                        : TokensColor.exito)
                                    .withValues(alpha: 0.45);
                                badgeText = 'SUNAT ACEPTADO';
                                badgeBg = isDark
                                    ? const Color(0xFF14532D)
                                    : TokensColor.exitoContenedor;
                                badgeColor = isDark
                                    ? const Color(0xFF86EFAC)
                                    : TokensColor.exitoTexto;
                              } else if (pendienteAprobacion) {
                                borderCol = cs.outlineVariant;
                                badgeText = 'PEND. APROBACIÓN';
                                badgeBg = cs.surfaceContainerHighest;
                                badgeColor = cs.onSurfaceVariant;
                              } else {
                                borderCol = (isDark
                                        ? const Color(0xFFFBBF24)
                                        : TokensColor.advertencia)
                                    .withValues(alpha: 0.5);
                                badgeText = 'PENDIENTE SUNAT';
                                badgeBg = isDark
                                    ? const Color(0xFF78350F)
                                    : TokensColor.advertenciaContenedor;
                                badgeColor = isDark
                                    ? const Color(0xFFFDE68A)
                                    : TokensColor.advertenciaTexto;
                              }

                              return Card(
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                color: cardBg,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: borderCol, width: 1.2),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                      14, 12, 14, 12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              corrStr.isNotEmpty
                                                  ? corrStr
                                                  : 'Ticket #${v['id']}',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 15,
                                                color: cs.onSurface,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: badgeBg,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border:
                                                  Border.all(color: borderCol),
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
                                      const SizedBox(height: 6),
                                      Text(
                                        'Total: S/. ${total.toStringAsFixed(2)} • $fecha\n'
                                        'Estado: ${anulada ? 'ANULADO' : 'VIGENTE'} • Sync: ${estadoSync ? 'OK' : 'PENDIENTE'}',
                                        style: TextStyle(
                                          color: cs.onSurfaceVariant,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      _AccionesBoleta(
                                        anulada: anulada,
                                        esComprobanteSunat: esComprobanteSunat,
                                        esNotaVenta: esNotaVenta,
                                        sunatAceptado: sunatAceptado,
                                        pendienteAprobacion:
                                            pendienteAprobacion,
                                        onPreview: () => _previewTicket(v),
                                        onReimprimir: () => _reimprimir(v),
                                        onPdf: () => _abrirOpcionesPdf(v),
                                        onSunat: () => _enviarASunat(v),
                                        onAnular: () => _anularBoleta(v),
                                        onEditarEnCaja: () =>
                                            _editarNotaVentaEnCaja(v),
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
                    style: TextStyle(
                        color: cs.onSurfaceVariant,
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

class _AccionesBoleta extends StatelessWidget {
  final bool anulada;
  final bool esComprobanteSunat;
  final bool esNotaVenta;
  final bool sunatAceptado;
  final bool pendienteAprobacion;
  final VoidCallback onPreview;
  final VoidCallback onReimprimir;
  final VoidCallback onPdf;
  final VoidCallback onSunat;
  final VoidCallback onAnular;
  final VoidCallback? onEditarEnCaja;

  const _AccionesBoleta({
    required this.anulada,
    required this.esComprobanteSunat,
    this.esNotaVenta = false,
    required this.sunatAceptado,
    this.pendienteAprobacion = false,
    required this.onPreview,
    required this.onReimprimir,
    required this.onPdf,
    required this.onSunat,
    required this.onAnular,
    this.onEditarEnCaja,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final errorColor = isDark ? const Color(0xFFF87171) : TokensColor.error;
    final sunatColor = sunatAceptado
        ? (isDark ? const Color(0xFF4ADE80) : TokensColor.exito)
        : (isDark ? const Color(0xFFFBBF24) : TokensColor.advertencia);
    final bloquearImpresion = anulada || pendienteAprobacion;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (pendienteAprobacion && !anulada)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Esperando aprobación del Administrador antes de emitir e imprimir.',
              style: TextStyle(
                fontSize: 12,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: bloquearImpresion
                    ? null
                    : () {
                        RegistroApp.info(
                          'Botón Imprimir boleta',
                          tag: 'UX_ACCION',
                        );
                        onReimprimir();
                      },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.print_outlined, size: 18),
                label: const Text('Imprimir'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: bloquearImpresion
                    ? null
                    : () {
                        RegistroApp.info(
                          'Botón PDF boleta',
                          tag: 'UX_ACCION',
                        );
                        onPdf();
                      },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('PDF'),
              ),
            ),
            const SizedBox(width: 8),
            PopupMenuButton<String>(
          tooltip: 'Más acciones',
          onSelected: (value) {
            switch (value) {
              case 'preview':
                onPreview();
              case 'editar_caja':
                onEditarEnCaja?.call();
              case 'sunat':
                RegistroApp.info('Botón Enviar a SUNAT', tag: 'UX_ACCION');
                onSunat();
              case 'anular':
                RegistroApp.info('Botón Anular / Baja SUNAT', tag: 'UX_ACCION');
                onAnular();
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: 'preview',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.visibility_outlined),
                title: Text('Vista previa'),
              ),
            ),
            if (!anulada && esNotaVenta)
              const PopupMenuItem(
                value: 'editar_caja',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.edit_note_outlined),
                  title: Text('Editar en Caja'),
                ),
              ),
            if (!anulada && esComprobanteSunat)
              PopupMenuItem(
                value: 'sunat',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    sunatAceptado
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_upload_outlined,
                    color: sunatColor,
                  ),
                  title: Text(
                    sunatAceptado ? 'Verificar en SUNAT' : 'Enviar a SUNAT',
                  ),
                ),
              ),
            if (!anulada)
              PopupMenuItem(
                value: 'anular',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.block_outlined, color: errorColor),
                  title: Text(
                    'Anular / Baja SUNAT',
                    style: TextStyle(color: errorColor),
                  ),
                ),
              ),
          ],
          child: Container(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Icon(Icons.more_horiz, color: cs.onSurfaceVariant),
          ),
        ),
          ],
        ),
      ],
    );
  }
}

class _Metrica extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Metrica(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: cs.surface,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)),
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
          _chip(context, _BoletaFilter.todas, 'Todas'),
          const SizedBox(width: 8),
          _chip(context, _BoletaFilter.vigentes, 'Vigentes'),
          const SizedBox(width: 8),
          _chip(context, _BoletaFilter.anuladas, 'Anuladas'),
          const SizedBox(width: 8),
          _chip(context, _BoletaFilter.pendientesSync, 'Pend. Sync'),
          const SizedBox(width: 8),
          _chip(context, _BoletaFilter.bajasSunat, 'Bajas SUNAT'),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, _BoletaFilter f, String label) {
    final cs = Theme.of(context).colorScheme;
    final active = filter == f;
    return InkWell(
      onTap: () => onChanged(f),
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: active ? cs.primary : cs.surface,
          border: Border.all(
              color: active ? cs.primary : cs.outlineVariant),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: active ? cs.onPrimary : cs.onSurfaceVariant,
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}
