import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:bipenc/utilidades/registro_app.dart';
import '../../servicios/servicio_configuracion.dart';
import '../../servicios/servicio_db_local.dart';
import '../../servicios/servicio_sesion.dart';
import '../../servicios/servicio_supabase.dart';
import '../../servicios/supabase/servicio_monitoreo.dart';
import '../../servicios/supabase/servicio_usuarios.dart';
import 'componentes/tab_aprobaciones_sunat.dart';
import 'componentes/tab_carritos.dart';
import 'componentes/tab_usuarios.dart';

/// Tablero principal de administración con métricas, aprobaciones SUNAT,
/// gestión de usuarios y monitoreo de carritos en vivo.
class PantallaTableroAdmin extends StatefulWidget {
  /// Crea la pantalla del tablero de administración.
  const PantallaTableroAdmin({super.key});

  @override
  State<PantallaTableroAdmin> createState() => _PantallaTableroAdminState();
}

class _PantallaTableroAdminState extends State<PantallaTableroAdmin>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final client = Supabase.instance.client;
  late final bool _isAdmin;
  Timer? _metricsDebounce;
  bool _metricsInFlight = false;
  DateTime _lastMetricsFetch = DateTime.fromMillisecondsSinceEpoch(0);
  static const Duration _metricsMinInterval = Duration(seconds: 15);
  bool _liveCartsEnabled = false;
  int _pendientesSunatCount = 0;

  // ── Métricas Globales Nube ──
  double _ventasNubeTotalHoy = 0;
  double _ventasNubeEfectivo = 0;
  double _ventasNubeYape = 0;
  bool _isLoadingMetricas = true;

  // ── Logs / Auditoría / Usuarios / Carritos ──
  List<Map<String, dynamic>> _audits = [];
  List<Map<String, dynamic>> _usuariosGlobales = [];
  List<Map<String, dynamic>> _carritosLive = [];

  StreamSubscription? _usuariosSub;
  StreamSubscription? _carritosSub;

  @override
  void initState() {
    super.initState();
    _isAdmin = ServicioSesion().rol == RolesApp.admin;
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_handleTabChange);

    if (_isAdmin) {
      _loadInitialData();
      _startSmartSubscription(0);
    }
  }

  void _handleTabChange() {
    if (!_tabController.indexIsChanging) {
      _startSmartSubscription(_tabController.index);
    }
  }

  void _startSmartSubscription(int index) {
    _cancelAllSubscriptions();
    switch (index) {
      case 0:
        _cargarMetricasNube(limitFrecuencia: true);
        break;
      case 1:
        _cargarConteoPendientesSunat();
        break;
      case 2:
        _subscribeUsuarios();
        break;
      case 3:
        _subscribeCarritos();
        break;
    }
  }

  void _cancelAllSubscriptions() {
    _usuariosSub?.cancel();
    _carritosSub?.cancel();
  }

  @override
  void dispose() {
    _tabController.dispose();
    if (_isAdmin) {
      _usuariosSub?.cancel();
      _carritosSub?.cancel();
      _metricsDebounce?.cancel();
    }
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoadingMetricas = true);
    await Future.wait([
      _cargarMetricasNube(),
      _cargarLiveCartsSetting(),
      _cargarAuditoria(),
      _cargarConteoPendientesSunat(),
    ]);
    if (mounted) setState(() => _isLoadingMetricas = false);
  }

  Future<void> _loadAll() async {
    await Future.wait([
      _cargarMetricasNube(),
      _cargarAuditoria(),
      _cargarLiveCartsSetting(),
      _cargarConteoPendientesSunat(),
    ]);
  }

  Future<void> _cargarConteoPendientesSunat() async {
    try {
      final res = await client
          .from('ventas')
          .select('id')
          .eq('estado_sunat', 'pendiente_aprobacion')
          .eq('anulado', false)
          .limit(50);
      if (mounted) {
        setState(() => _pendientesSunatCount = (res as List).length);
      }
    } catch (e) {
      debugPrint('Error cargando conteo pendientes SUNAT: $e');
    }
  }

  Future<void> _cargarLiveCartsSetting() async {
    try {
      final enabled = await ServicioConfiguracion.getLiveCartsEnabled();
      if (mounted) setState(() => _liveCartsEnabled = enabled);
    } catch (e, st) {
      RegistroApp.warn(
        'Error cargando configuración de live carts en tablero admin',
        tag: 'ADMIN',
        error: e,
        stackTrace: st,
      );
    }
  }

  void _subscribeUsuarios() {
    _usuariosSub = ServicioUsuariosSupabase.streamUsuarios().listen((data) {
      if (!mounted) return;
      setState(() => _usuariosGlobales = data);
    });
  }

  void _subscribeCarritos() {
    if (!_liveCartsEnabled) {
      if (mounted) setState(() => _carritosLive = []);
      return;
    }
    _carritosSub = ServicioMonitoreoSupabase.streamCarritosEnVivo().listen((data) {
      if (!mounted) return;
      setState(() => _carritosLive = data);
    });
  }

  Future<void> _cargarMetricasNube({bool limitFrecuencia = false}) async {
    if (_metricsInFlight) return;
    if (limitFrecuencia) {
      final elapsed = DateTime.now().difference(_lastMetricsFetch);
      if (elapsed < _metricsMinInterval) {
        _metricsDebounce?.cancel();
        _metricsDebounce = Timer(_metricsMinInterval - elapsed, () {
          if (mounted) _cargarMetricasNube();
        });
        return;
      }
    }
    _metricsInFlight = true;
    _lastMetricsFetch = DateTime.now();
    final now = DateTime.now();
    final inicioDia = DateTime(now.year, now.month, now.day).toIso8601String();

    try {
      final res = await client
          .from('ventas')
          .select('total, metodo_pago, anulado, alias_vendedor, created_at')
          .gte('created_at', inicioDia);

      double total = 0, efe = 0, yap = 0;
      for (final r in (res as List)) {
        if (r['anulado'] == true) continue;
        final t = (r['total'] as num?)?.toDouble() ?? 0;
        final m = (r['metodo_pago'] ?? '').toString().toLowerCase();
        total += t;
        if (m.contains('efect')) {
          efe += t;
        } else if (m.contains('yape') || m.contains('plin')) {
          yap += t;
        }
      }
      if (mounted) {
        setState(() {
          _ventasNubeTotalHoy = total;
          _ventasNubeEfectivo = efe;
          _ventasNubeYape = yap;
        });
      }
    } catch (e) {
      debugPrint('Error cargando metricas nube: $e');
    } finally {
      _metricsInFlight = false;
    }
  }

  Future<void> _cargarAuditoria() async {
    _audits = await ServicioDbLocal.obtenerAuditLogs(limit: 50);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (!_isAdmin) {
      return Scaffold(
        backgroundColor: cs.surface,
        appBar: AppBar(
          title: Text('Acceso restringido',
              style: TextStyle(color: cs.onSurface)),
          backgroundColor: cs.surfaceContainerLow,
          iconTheme: IconThemeData(color: cs.onSurface),
        ),
        body: Center(
          child: Text(
            'Solo administradores pueden acceder a este panel.',
            style: TextStyle(color: cs.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        title: Text('Comando Súper-Admin',
            style: TextStyle(fontWeight: FontWeight.bold, color: cs.primary)),
        backgroundColor: cs.surfaceContainerLow,
        iconTheme: IconThemeData(color: cs.primary),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: cs.primary,
          labelColor: cs.primary,
          unselectedLabelColor: cs.onSurfaceVariant,
          tabs: [
            const Tab(icon: Icon(Icons.bar_chart), text: 'Métricas'),
            Tab(
              icon: Badge(
                isLabelVisible: _pendientesSunatCount > 0,
                label: Text('$_pendientesSunatCount'),
                backgroundColor: cs.error,
                child: const Icon(Icons.verified_outlined),
              ),
              text: 'Aprobaciones SUNAT',
            ),
            const Tab(icon: Icon(Icons.manage_accounts), text: 'Usuarios'),
            const Tab(icon: Icon(Icons.shopping_cart_outlined), text: 'Carritos'),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildMetricasTab(cs),
          TabAprobacionesSunat(
            onCountChanged: (count) {
              if (mounted && _pendientesSunatCount != count) {
                setState(() => _pendientesSunatCount = count);
              }
            },
          ),
          _buildTabUsuarios(cs),
          TabCarritos(
            carritos: _carritosLive,
            enabled: _liveCartsEnabled,
            onToggle: (value) async {
              await ServicioConfiguracion.setLiveCartsEnabled(value);
              if (!mounted) return;
              setState(() => _liveCartsEnabled = value);
              if (value) {
                _subscribeCarritos();
              } else {
                _carritosSub?.cancel();
                _carritosSub = null;
                _carritosLive = [];
              }
            },
          ),
        ],
      ),
    );
  }

  TabUsuarios _buildTabUsuarios(ColorScheme cs) {
    return TabUsuarios(
      usuarios: _usuariosGlobales,
      onUpdate: (id, field, value) async {
        final messenger = ScaffoldMessenger.of(context);
        await ServicioUsuariosSupabase.actualizarCampoPerfil(id, field, value);
        if (!mounted) return;
        messenger.showSnackBar(
            SnackBar(content: Text('Actualizado: $field a $value')));
      },
      onEdit: (id, data) async {
        final messenger = ScaffoldMessenger.of(context);
        await ServicioUsuariosSupabase.actualizarDatosPerfil(id, data);
        if (!mounted) return;
        messenger
            .showSnackBar(const SnackBar(content: Text('Usuario actualizado')));
      },
      onInvite: (email, nombre, apellido, rol, {dni, password}) async {
        final messenger = ScaffoldMessenger.of(context);
        try {
          await ServicioUsuariosSupabase.invitarUsuario(
            email: email,
            nombre: nombre,
            apellido: apellido,
            rol: rol,
            dni: dni,
            password: password,
          );
          if (!mounted) return;
          messenger.showSnackBar(
              const SnackBar(content: Text('Usuario creado correctamente')));
        } catch (e) {
          if (!mounted) return;
          messenger.showSnackBar(
              SnackBar(content: Text('Error: $e'), backgroundColor: cs.error));
        }
      },
      onEstado: (id, estado) async {
        final messenger = ScaffoldMessenger.of(context);
        try {
          await ServicioUsuariosSupabase.actualizarEstado(id, estado);
          if (!mounted) return;
          messenger.showSnackBar(
              SnackBar(content: Text('Estado actualizado a $estado')));
        } catch (e) {
          if (!mounted) return;
          messenger.showSnackBar(
              SnackBar(content: Text('Error: $e'), backgroundColor: cs.error));
        }
      },
      onDelete: (id) async {
        final messenger = ScaffoldMessenger.of(context);
        try {
          await ServicioUsuariosSupabase.eliminarUsuario(id);
          if (!mounted) return;
          messenger
              .showSnackBar(const SnackBar(content: Text('Usuario eliminado')));
        } catch (e) {
          if (!mounted) return;
          messenger.showSnackBar(
              SnackBar(content: Text('Error: $e'), backgroundColor: cs.error));
        }
      },
      onResetPassword: (id, nuevaClave) async {
        final messenger = ScaffoldMessenger.of(context);
        try {
          await ServicioUsuariosSupabase.restablecerPassword(id, nuevaClave);
          if (!mounted) return;
          messenger.showSnackBar(
              const SnackBar(content: Text('Contraseña actualizada')));
        } catch (e) {
          if (!mounted) return;
          messenger.showSnackBar(
              SnackBar(content: Text('Error: $e'), backgroundColor: cs.error));
        }
      },
    );
  }

  Widget _buildMetricasTab(ColorScheme cs) {
    if (_isLoadingMetricas) {
      return Center(child: CircularProgressIndicator(color: cs.primary));
    }
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'INGRESOS GLOBALES DE HOY (TODAS LAS CAJAS)',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _metricCard(
                  'TOTAL',
                  _ventasNubeTotalHoy,
                  color: cs.tertiary,
                  icon: Icons.attach_money,
                  cs: cs,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _metricCard(
                  'EFECTIVO',
                  _ventasNubeEfectivo,
                  color: cs.secondary,
                  icon: Icons.money,
                  cs: cs,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _metricCard(
                  'YAPE/PLIN',
                  _ventasNubeYape,
                  color: cs.primary,
                  icon: Icons.phone_android,
                  cs: cs,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => context.push('/inventario'),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: cs.primary.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.inventory_2, color: cs.primary, size: 32),
                        const SizedBox(height: 8),
                        Text('Editar Precios',
                            style: TextStyle(
                                color: cs.onPrimaryContainer,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'MANTENIMIENTO DE DATOS',
            style: TextStyle(
              color: cs.error,
              fontWeight: FontWeight.bold,
              fontSize: 11,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          _buildCriticalAction(
            title: 'Sincronizar Catálogo con la Nube',
            subtitle: 'Sube productos locales a Supabase.',
            icon: Icons.cloud_upload_outlined,
            color: cs.primary,
            cs: cs,
            onTap: () => _sincronizarCatalogoDialog(cs),
          ),
          const SizedBox(height: 24),
          Text(
            'AUDITORÍA Y SEGURIDAD (LOCAL)',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          _card(
            cs: cs,
            child: _audits.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('No hay registros aún',
                        style: TextStyle(color: cs.onSurfaceVariant)),
                  )
                : Column(
                    children: _audits
                        .map((e) => ListTile(
                              dense: true,
                              leading: Icon(Icons.security,
                                  color: cs.outline, size: 18),
                              title: Text(e['accion'] ?? '',
                                  style: TextStyle(color: cs.onSurface)),
                              subtitle: Text(
                                '${e['usuario'] ?? '—'} • ${e['detalle'] ?? ''}',
                                style: TextStyle(color: cs.onSurfaceVariant),
                              ),
                              trailing: Text(
                                DateFormat('dd/MM HH:mm').format(
                                  DateTime.fromMillisecondsSinceEpoch(
                                      e['created_at'] as int),
                                ),
                                style:
                                    TextStyle(color: cs.outline, fontSize: 11),
                              ),
                            ))
                        .toList(),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _sincronizarCatalogoDialog(ColorScheme cs) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar Sincronización'),
        content: const Text(
            'Esto subirá todo tu catálogo local a la nube. ¿Continuar?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('CANCELAR')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('SUBIR')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Sincronizando...')));
    try {
      final count = await ServicioSupabase.subirCatalogoLocal();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Sincronizados: $count')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: cs.error),
        );
      }
    }
  }

  Widget _buildCriticalAction({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required ColorScheme cs,
    required VoidCallback onTap,
  }) {
    return ListTile(
      tileColor: cs.surfaceContainerLow,
      leading: Icon(icon, color: color),
      title: Text(title,
          style: TextStyle(
              color: cs.onSurface, fontSize: 13, fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle,
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)),
      trailing: Icon(Icons.chevron_right, color: cs.outline),
      onTap: onTap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outlineVariant),
      ),
    );
  }

  Widget _card({required Widget child, required ColorScheme cs}) {
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: child,
    );
  }

  Widget _metricCard(
    String title,
    double value, {
    required Color color,
    required IconData icon,
    required ColorScheme cs,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              Text(title,
                  style: TextStyle(
                      color: color.withValues(alpha: 0.9),
                      fontWeight: FontWeight.w600,
                      fontSize: 11)),
            ],
          ),
          const SizedBox(height: 12),
          Text('S/. ${value.toStringAsFixed(2)}',
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 22)),
        ],
      ),
    );
  }
}
