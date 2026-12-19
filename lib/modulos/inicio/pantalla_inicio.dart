import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import '../../servicios/cola_impresion.dart';
import '../../servicios/servicio_db_local.dart';
import '../../servicios/servicio_impresion.dart';
import '../../servicios/servicio_sesion.dart';
import '../../servicios/servicio_yape.dart';
import '../../utilidades/registro_app.dart';
import 'componentes/grid_acciones_inicio.dart';
import 'componentes/selector_fecha_inicio.dart';
import 'componentes/tarjeta_ventas_dia.dart';

/// Pantalla de inicio operativa de BiPenc con métricas diarias, selector de
/// fecha, accesos rápidos y estado de conexiones.
class PantallaInicio extends StatefulWidget {
  const PantallaInicio({super.key});

  @override
  State<PantallaInicio> createState() => _PantallaInicioState();
}

class _PantallaInicioState extends State<PantallaInicio> {
  int _dayOffset = 0;
  bool _isLoading = true;
  _EstadisticasInicio _stats = const _EstadisticasInicio();
  StreamSubscription<bool>? _btSub;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  @override
  void initState() {
    super.initState();
    _btSub = ServicioImpresion().connectionStream.listen((connected) {
      if (mounted) {
        setState(() {
          _stats = _stats.copyWith(printerConnected: connected);
        });
      }
    });
    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      if (mounted) {
        setState(() {
          _stats = _stats.copyWith(
            isOnline: !results.contains(ConnectivityResult.none),
          );
        });
      }
    });
    _cargarDatos();
  }

  @override
  void dispose() {
    _btSub?.cancel();
    _connSub?.cancel();
    super.dispose();
  }

  Future<void> _cargarDatos() async {
    if (mounted) setState(() => _isLoading = true);

    try {
      final results = await Future.wait([
        ServicioDbLocal.getUltimasVentas(limit: 300),
        ServicioDbLocal.obtenerVentasPendientes(),
        ColaImpresion.obtenerEstadisticas(),
        Connectivity().checkConnectivity(),
        ServicioYape().estaAutorizado(),
        _cargarPendientesSunat(),
      ]);

      final ventas = results[0] as List<Map<String, dynamic>>;
      final pendientesSync = results[1] as List<Map<String, dynamic>>;
      final printStats = results[2] as Map<String, dynamic>;
      final conn = results[3] as List<ConnectivityResult>;
      final yapeOk = results[4] as bool;
      final pendientesSunat = results[5] as int;

      final fechaBase = _fechaSoloDia(
        DateTime.now().add(Duration(days: _dayOffset)),
      );
      final resumen = _calcularResumenPorFecha(ventas, fechaBase);

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _stats = _EstadisticasInicio(
          ventasDia: resumen.cantidad,
          totalDia: resumen.total,
          barras7Dias: resumen.barras7Dias,
          facturasDia: resumen.facturas,
          boletasDia: resumen.boletas,
          notasVentaDia: resumen.notasVenta,
          pendientesSunat: pendientesSunat,
          pendientesSync: pendientesSync.length,
          pendientesPrint: (printStats['pendientes'] ?? 0) as int,
          isOnline: !conn.contains(ConnectivityResult.none),
          printerConnected: ServicioImpresion().estaConectado,
          yapeActivo: yapeOk,
        );
      });
    } catch (e, st) {
      RegistroApp.warn(
        'Error cargando inicio',
        tag: 'INICIO',
        error: e,
        stackTrace: st,
      );
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<int> _cargarPendientesSunat() async {
    if (ServicioSesion().rol != RolesApp.admin) return 0;
    try {
      final res = await Supabase.instance.client
          .from('ventas')
          .select('id')
          .eq('estado_sunat', 'pendiente_aprobacion')
          .eq('anulado', false)
          .limit(50);
      return (res as List).length;
    } catch (e, st) {
      RegistroApp.warn(
        'Error consultando pendientes SUNAT en inicio',
        tag: 'INICIO',
        error: e,
        stackTrace: st,
      );
      return 0;
    }
  }

  DateTime _fechaSoloDia(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  _ResumenFecha _calcularResumenPorFecha(
    List<Map<String, dynamic>> ventas,
    DateTime fechaObjetivo,
  ) {
    final dias = List<DateTime>.generate(
      7,
      (i) => fechaObjetivo.subtract(Duration(days: 6 - i)),
    );
    final totales = List<double>.filled(7, 0);
    int cantidadObjetivo = 0;
    int facturas = 0;
    int boletas = 0;
    int notasVenta = 0;

    for (final v in ventas) {
      final diaVenta = _extraerDiaVenta(v);
      if (diaVenta == null) continue;
      final monto = ((v['total'] ?? 0) as num).toDouble();
      final idx = dias.indexOf(diaVenta);
      if (idx == -1) continue;
      totales[idx] += monto;
      if (idx == 6) {
        cantidadObjetivo++;
        final tipo = _clasificarComprobante(v['correlativo']?.toString());
        if (tipo == _TipoResumen.factura) {
          facturas++;
        } else if (tipo == _TipoResumen.notaVenta) {
          notasVenta++;
        } else {
          boletas++;
        }
      }
    }

    return _ResumenFecha(
      total: totales[6],
      cantidad: cantidadObjetivo,
      barras7Dias: totales,
      facturas: facturas,
      boletas: boletas,
      notasVenta: notasVenta,
    );
  }

  DateTime? _extraerDiaVenta(Map<String, dynamic> venta) {
    final rawFecha = venta['creado_at']?.toString();
    if (rawFecha == null || rawFecha.isEmpty) return null;
    final parsed = DateTime.tryParse(rawFecha)?.toLocal();
    return parsed == null ? null : _fechaSoloDia(parsed);
  }

  _TipoResumen _clasificarComprobante(String? correlativo) {
    final corrUpper = (correlativo ?? '').trim().toUpperCase();
    if (corrUpper.startsWith('NV')) return _TipoResumen.notaVenta;
    if (corrUpper.startsWith('F')) return _TipoResumen.factura;
    return _TipoResumen.boleta;
  }

  void _cambiarFecha(int nuevoOffset) {
    if (nuevoOffset > 0 || nuevoOffset == _dayOffset) return;
    setState(() => _dayOffset = nuevoOffset);
    _cargarDatos();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sesion = ServicioSesion();
    final alias = (sesion.perfil?.alias ?? '').trim().isNotEmpty
        ? sesion.perfil!.alias
        : 'Usuario';
    final rol = sesion.rol.isNotEmpty ? sesion.rol : RolesApp.ventas;
    final esAdmin = rol == RolesApp.admin;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: RefreshIndicator(
        onRefresh: _cargarDatos,
        color: scheme.primary,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _EncabezadoSaludo(alias: alias, rol: rol, esAdmin: esAdmin),
            const SizedBox(height: 14),
            SelectorFechaInicio(
              dayOffset: _dayOffset,
              onSelectOffset: _cambiarFecha,
            ),
            const SizedBox(height: 14),
            TarjetaVentasDia(
              totalDia: _stats.totalDia,
              cantidadVentas: _stats.ventasDia,
              barras7Dias: _stats.barras7Dias,
              cargando: _isLoading,
              onRefresh: _cargarDatos,
            ),
            const SizedBox(height: 14),
            _TarjetaComprobantesDia(
              facturas: _stats.facturasDia,
              boletas: _stats.boletasDia,
              notasVenta: _stats.notasVentaDia,
            ),
            if (esAdmin && _stats.pendientesSunat > 0) ...[
              const SizedBox(height: 12),
              _FilaPendientesSunat(
                cantidad: _stats.pendientesSunat,
                onTap: () => context.go('/admin/dashboard'),
              ),
            ],
            const SizedBox(height: 14),
            TarjetaConexionesInicio(
              isOnline: _stats.isOnline,
              pendientesSync: _stats.pendientesSync,
              printerConnected: _stats.printerConnected,
              yapeActivo: _stats.yapeActivo,
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _EncabezadoSaludo extends StatelessWidget {
  final String alias;
  final String rol;
  final bool esAdmin;

  const _EncabezadoSaludo({
    required this.alias,
    required this.rol,
    required this.esAdmin,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Row(
      children: [
        Expanded(
          child: Text(
            'Hola, $alias',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
              letterSpacing: -0.3,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: esAdmin
                ? scheme.primaryContainer
                : (isDark
                    ? scheme.surfaceContainerHighest
                    : TokensColor.doradoContenedor),
            borderRadius: TokensRadio.pildora,
          ),
          child: Text(
            rol,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: esAdmin
                  ? scheme.primary
                  : (isDark ? TokensColor.dorado : TokensColor.doradoTexto),
              letterSpacing: 0.4,
            ),
          ),
        ),
      ],
    );
  }
}

enum _TipoResumen { factura, boleta, notaVenta }

class _TarjetaComprobantesDia extends StatelessWidget {
  final int facturas;
  final int boletas;
  final int notasVenta;

  const _TarjetaComprobantesDia({
    required this.facturas,
    required this.boletas,
    required this.notasVenta,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dividerColor = scheme.outline.withValues(alpha: 0.3);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: TokensRadio.lg,
        border: Border.all(color: dividerColor),
      ),
      child: Row(
        children: [
          _ColumnaComprobante(etiqueta: 'Facturas', cantidad: facturas),
          Container(width: 1, height: 30, color: dividerColor),
          _ColumnaComprobante(etiqueta: 'Boletas', cantidad: boletas),
          Container(width: 1, height: 30, color: dividerColor),
          _ColumnaComprobante(etiqueta: 'Notas de venta', cantidad: notasVenta),
        ],
      ),
    );
  }
}

class _ColumnaComprobante extends StatelessWidget {
  final String etiqueta;
  final int cantidad;

  const _ColumnaComprobante({
    required this.etiqueta,
    required this.cantidad,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$cantidad',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
              height: 1.15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            etiqueta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaPendientesSunat extends StatelessWidget {
  final int cantidad;
  final VoidCallback onTap;

  const _FilaPendientesSunat({
    required this.cantidad,
    required this.onTap,
  });

  String get _textoCantidad {
    final numLabel = cantidad >= 50 ? '50+' : '$cantidad';
    final sufijo = cantidad == 1
        ? 'pendiente de aprobación SUNAT'
        : 'pendientes de aprobación SUNAT';
    return '$numLabel $sufijo';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? TokensColor.advertencia.withValues(alpha: 0.14)
        : TokensColor.advertenciaContenedor;
    final fgColor = isDark ? const Color(0xFFFCD34D) : TokensColor.advertenciaTexto;

    return Material(
      color: bgColor,
      borderRadius: TokensRadio.md,
      child: InkWell(
        onTap: onTap,
        borderRadius: TokensRadio.md,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: TokensRadio.md,
            border: Border.all(
              color: TokensColor.advertencia.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.pending_actions_rounded,
                size: 18,
                color: TokensColor.advertencia,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _textoCantidad,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: fgColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: fgColor),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResumenFecha {
  final double total;
  final int cantidad;
  final List<double> barras7Dias;
  final int facturas;
  final int boletas;
  final int notasVenta;

  const _ResumenFecha({
    required this.total,
    required this.cantidad,
    required this.barras7Dias,
    required this.facturas,
    required this.boletas,
    required this.notasVenta,
  });
}

class _EstadisticasInicio {
  final int ventasDia;
  final double totalDia;
  final List<double> barras7Dias;
  final int facturasDia;
  final int boletasDia;
  final int notasVentaDia;
  final int pendientesSunat;
  final int pendientesSync;
  final int pendientesPrint;
  final bool isOnline;
  final bool printerConnected;
  final bool yapeActivo;

  const _EstadisticasInicio({
    this.ventasDia = 0,
    this.totalDia = 0,
    this.barras7Dias = const [0, 0, 0, 0, 0, 0, 0],
    this.facturasDia = 0,
    this.boletasDia = 0,
    this.notasVentaDia = 0,
    this.pendientesSunat = 0,
    this.pendientesSync = 0,
    this.pendientesPrint = 0,
    this.isOnline = true,
    this.printerConnected = false,
    this.yapeActivo = false,
  });

  _EstadisticasInicio copyWith({
    bool? isOnline,
    bool? printerConnected,
  }) {
    return _EstadisticasInicio(
      ventasDia: ventasDia,
      totalDia: totalDia,
      barras7Dias: barras7Dias,
      facturasDia: facturasDia,
      boletasDia: boletasDia,
      notasVentaDia: notasVentaDia,
      pendientesSunat: pendientesSunat,
      pendientesSync: pendientesSync,
      pendientesPrint: pendientesPrint,
      isOnline: isOnline ?? this.isOnline,
      printerConnected: printerConnected ?? this.printerConnected,
      yapeActivo: yapeActivo,
    );
  }
}
