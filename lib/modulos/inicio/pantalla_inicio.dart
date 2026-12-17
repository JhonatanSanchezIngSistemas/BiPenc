import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import '../../servicios/cola_impresion.dart';
import '../../servicios/servicio_db_local.dart';
import '../../servicios/servicio_impresion.dart';
import '../../servicios/servicio_sesion.dart';
import '../../servicios/servicio_yape.dart';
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
      ]);

      final ventas = results[0] as List<Map<String, dynamic>>;
      final pendientesSync = results[1] as List<Map<String, dynamic>>;
      final printStats = results[2] as Map<String, dynamic>;
      final conn = results[3] as List<ConnectivityResult>;
      final yapeOk = results[4] as bool;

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
          pendientesSync: pendientesSync.length,
          pendientesPrint: (printStats['pendientes'] ?? 0) as int,
          isOnline: !conn.contains(ConnectivityResult.none),
          printerConnected: ServicioImpresion().estaConectado,
          yapeActivo: yapeOk,
        );
      });
    } catch (e) {
      debugPrint('Error cargando inicio: $e');
      if (mounted) setState(() => _isLoading = false);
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

    for (final v in ventas) {
      final rawFecha = v['creado_at']?.toString();
      if (rawFecha == null || rawFecha.isEmpty) continue;
      final parsed = DateTime.tryParse(rawFecha)?.toLocal();
      if (parsed == null) continue;
      final diaVenta = _fechaSoloDia(parsed);
      final monto = ((v['total'] ?? 0) as num).toDouble();

      for (int i = 0; i < 7; i++) {
        if (diaVenta == dias[i]) {
          totales[i] += monto;
          if (i == 6) cantidadObjetivo++;
          break;
        }
      }
    }

    return _ResumenFecha(
      total: totales[6],
      cantidad: cantidadObjetivo,
      barras7Dias: totales,
    );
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

class _ResumenFecha {
  final double total;
  final int cantidad;
  final List<double> barras7Dias;

  const _ResumenFecha({
    required this.total,
    required this.cantidad,
    required this.barras7Dias,
  });
}

class _EstadisticasInicio {
  final int ventasDia;
  final double totalDia;
  final List<double> barras7Dias;
  final int pendientesSync;
  final int pendientesPrint;
  final bool isOnline;
  final bool printerConnected;
  final bool yapeActivo;

  const _EstadisticasInicio({
    this.ventasDia = 0,
    this.totalDia = 0,
    this.barras7Dias = const [0, 0, 0, 0, 0, 0, 0],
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
      pendientesSync: pendientesSync,
      pendientesPrint: pendientesPrint,
      isOnline: isOnline ?? this.isOnline,
      printerConnected: printerConnected ?? this.printerConnected,
      yapeActivo: yapeActivo,
    );
  }
}
