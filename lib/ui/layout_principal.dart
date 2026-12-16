import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../servicios/servicio_backend.dart';
import '../servicios/servicio_actualizacion.dart';
import 'modales/dialogo_actualizacion.dart';
import 'componentes/menu_lateral.dart';
import 'comun/adaptabilidad.dart';
import 'diseno/tokens.dart';
import 'diseno/componentes_base.dart';

class LayoutPrincipal extends StatefulWidget {
  final Widget child;
  const LayoutPrincipal({super.key, required this.child});

  @override
  State<LayoutPrincipal> createState() => _LayoutPrincipalState();
}

class _LayoutPrincipalState extends State<LayoutPrincipal> {
  static bool _otaCheckedThisRun = false;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForUpdates();
    });
  }

  Future<void> _checkForUpdates() async {
    try {
      if (!_otaCheckedThisRun) {
        _otaCheckedThisRun = true;
        final otaData = await ServicioActualizacion().checkForUpdate();
        if (otaData != null && mounted) {
          await showDialog<void>(
            context: context,
            barrierDismissible:
                !(otaData['es_critica'] ?? otaData['es_obligatoria'] ?? false),
            builder: (_) => DialogoActualizacion(versionData: otaData),
          );
          return;
        }
      }

      final minVersion = await ServicioBackend.obtenerVersionMinima();
      if (minVersion == null) return;

      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;

      if (_isVersionLower(currentVersion, minVersion)) {
        if (mounted) {
          _showUpdateBanner();
        }
      }
    } catch (e) {
      debugPrint('Error en update checker: $e');
    }
  }

  bool _isVersionLower(String current, String min) {
    try {
      List<int> c = current.split('.').map(int.parse).toList();
      List<int> m = min.split('.').map(int.parse).toList();
      for (int i = 0; i < m.length; i++) {
        if (i >= c.length) return true;
        if (c[i] < m[i]) return true;
        if (c[i] > m[i]) false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  void _showUpdateBanner() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.system_update_alt, color: Colors.white),
            SizedBox(width: 12),
            Expanded(
                child: Text('Actualización crítica disponible.',
                    style: TextStyle(fontWeight: FontWeight.bold))),
          ],
        ),
        backgroundColor: Colors.indigo,
        duration: Duration(days: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();
    
    final isDesktop = context.esEscritorio;

    // Títulos dinámicos según ruta
    String title = 'BiPenc';
    if (location == '/') {
      title = 'Inicio';
    } else if (location.startsWith('/pos')) {
      title = 'Caja (POS)';
    } else if (location.startsWith('/pedidos')) {
      title = 'Pedidos';
    } else if (location.startsWith('/inventario')) {
      title = 'Inventario';
    } else if (location.startsWith('/admin')) {
      title = 'Administración';
    } else if (location.startsWith('/boletas')) {
      title = 'Reportes';
    }

    if (isDesktop) {
      return Scaffold(
        backgroundColor: TokensColor.fondo,
        body: Row(
          children: [
            const MenuLateral(isPermanent: true),
            Expanded(
              child: Column(
                children: [
                  Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(
                      horizontal: TokensEspacio.lg,
                    ),
                    decoration: const BoxDecoration(
                      color: TokensColor.superficie,
                      border: Border(
                        bottom: BorderSide(color: TokensColor.borde),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          title,
                          style: TokensTipografia.titulo,
                        ),
                        Row(
                          children: [
                            const InsigniaBiPenc(
                              texto: 'Online / Local DB',
                              icono: Icons.circle,
                              color: TokensColor.exito,
                            ),
                            const SizedBox(width: TokensEspacio.md),
                            IconButton(
                              icon: const Icon(
                                Icons.notifications_none_rounded,
                                color: TokensColor.textoSecundario,
                                size: TokensIcono.md,
                              ),
                              onPressed: () {},
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: widget.child),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        toolbarHeight: 44,
        title: Text(title, style: TokensTipografia.titulo),
        centerTitle: true,
        backgroundColor: TokensColor.fondo,
        leading: IconButton(
          icon: const Icon(
            Icons.menu_rounded,
            color: TokensColor.textoPrimario,
            size: TokensIcono.lg,
          ),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: TokensColor.textoSecundario,
              size: TokensIcono.lg,
            ),
            onPressed: () {}, // Futuro: Notificaciones
          ),
        ],
      ),
      drawer: const MenuLateral(),
      body: widget.child,
    );
  }
}

