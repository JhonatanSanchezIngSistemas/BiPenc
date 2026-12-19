import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../servicios/cola_impresion.dart';
import '../../servicios/servicio_db_local.dart';
import '../../servicios/servicio_impresion.dart';
import '../../servicios/servicio_sesion.dart';
import '../../servicios/servicio_yape.dart';
import '../../servicios/supabase/servicio_ventas.dart';
import '../../utilidades/registro_app.dart';
import 'componentes/grid_acciones_inicio.dart';
import 'componentes/inicio_estadisticas_helper.dart';
import 'componentes/inicio_resumen_comprobantes.dart';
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
  EstadisticasInicio _stats = const EstadisticasInicio();
  StreamSubscription<bool>? _btSub;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  String? _appVersion;

  @override
  void initState() {
    super.initState();
    _cargarVersion();
    _suscribirStreams();
    _cargarDatos();
  }

  Future<void> _cargarVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _appVersion = '${info.version}+${info.buildNumber}';
      });
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo cargar la versión de la aplicación',
        tag: 'INICIO',
        error: e,
        stackTrace: st,
      );
    }
  }

  void _suscribirStreams() {
    _btSub = ServicioImpresion().connectionStream.listen((connected) {
      if (mounted) {
        setState(() => _stats = _stats.copyWith(printerConnected: connected));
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
      if (!mounted) return;
      _aplicarResultadosCarga(results);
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

  void _aplicarResultadosCarga(List<Object> results) {
    final ventas = results[0] as List<Map<String, dynamic>>;
    final pendientesSync = results[1] as List<Map<String, dynamic>>;
    final printStats = results[2] as Map<String, dynamic>;
    final conn = results[3] as List<ConnectivityResult>;
    final yapeOk = results[4] as bool;
    final pendientesSunat = results[5] as int;

    final fechaBase = InicioEstadisticasHelper.fechaSoloDia(
      DateTime.now().add(Duration(days: _dayOffset)),
    );
    final resumen = InicioEstadisticasHelper.calcularResumenPorFecha(
      ventas,
      fechaBase,
    );

    setState(() {
      _isLoading = false;
      _stats = EstadisticasInicio(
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
  }

  Future<int> _cargarPendientesSunat() async {
    if (ServicioSesion().rol != RolesApp.admin) return 0;
    try {
      return await ServicioVentasSupabase.contarPendientesSunat(limit: 50);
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

  void _cambiarFecha(int nuevoOffset) {
    if (nuevoOffset > 0 || nuevoOffset == _dayOffset) return;
    setState(() => _dayOffset = nuevoOffset);
    _cargarDatos();
  }

  String _resolverAlias(ServicioSesion sesion) {
    final alias = (sesion.perfil?.alias ?? '').trim();
    return alias.isNotEmpty ? alias : 'Usuario';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sesion = ServicioSesion();
    final alias = _resolverAlias(sesion);
    final rol = sesion.rol.isNotEmpty ? sesion.rol : RolesApp.ventas;
    final esAdmin = rol == RolesApp.admin;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: RefreshIndicator(
        onRefresh: _cargarDatos,
        color: theme.colorScheme.primary,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            EncabezadoSaludoInicio(
              alias: alias,
              rol: rol,
              esAdmin: esAdmin,
              version: _appVersion,
            ),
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
            TarjetaComprobantesDia(
              facturas: _stats.facturasDia,
              boletas: _stats.boletasDia,
              notasVenta: _stats.notasVentaDia,
            ),
            if (esAdmin && _stats.pendientesSunat > 0) ...[
              const SizedBox(height: 12),
              FilaPendientesSunat(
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
