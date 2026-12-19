import 'package:flutter/material.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import '../datos/repositorio_asistente_ia.dart';
import '../dominio/modelos_asistente_ia.dart';

/// Abre la bandeja ADMIN para aprobar o rechazar solicitudes de `solicitudes_ia`.
Future<void> mostrarModalSolicitudesAdminIa(
  BuildContext context, {
  RepositorioAsistenteIa? repositorio,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: TokensColor.superficie,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.8,
      child: _ContenidoSolicitudesAdminIa(
        repositorio: repositorio ?? RepositorioAsistenteIa(),
      ),
    ),
  );
}

class _ContenidoSolicitudesAdminIa extends StatefulWidget {
  const _ContenidoSolicitudesAdminIa({required this.repositorio});

  final RepositorioAsistenteIa repositorio;

  @override
  State<_ContenidoSolicitudesAdminIa> createState() =>
      _ContenidoSolicitudesAdminIaState();
}

class _ContenidoSolicitudesAdminIaState
    extends State<_ContenidoSolicitudesAdminIa> {
  List<SolicitudIa> _items = const [];
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final data = await widget.repositorio.listarPendientes();
      if (!mounted) return;
      setState(() {
        _items = data;
        _cargando = false;
      });
    } catch (e, st) {
      RegistroApp.error(
        'Error cargando solicitudes IA pendientes',
        tag: 'IA',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      setState(() {
        _error = 'No se pudieron cargar las solicitudes pendientes.';
        _cargando = false;
      });
    }
  }

  Future<void> _resolver(SolicitudIa s, bool aprobar) async {
    try {
      await widget.repositorio.resolverSolicitud(
        solicitudId: s.id,
        aprobar: aprobar,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            aprobar ? 'Solicitud aprobada y aplicada.' : 'Solicitud rechazada.',
          ),
        ),
      );
      await _cargar();
    } catch (e, st) {
      RegistroApp.error(
        'Error resolviendo solicitud IA ${s.id}',
        tag: 'IA',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo procesar la solicitud.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              const Icon(Icons.fact_check_outlined, color: TokensColor.primario),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Solicitudes IA pendientes',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                onPressed: _cargar,
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _construirCuerpo()),
      ],
    );
  }

  Widget _construirCuerpo() {
    if (_cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(child: Text(_error!));
    }
    if (_items.isEmpty) {
      return const Center(child: Text('No hay solicitudes pendientes.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _items.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _TarjetaSolicitudAdmin(
        solicitud: _items[i],
        onAprobar: () => _resolver(_items[i], true),
        onRechazar: () => _resolver(_items[i], false),
      ),
    );
  }
}

class _TarjetaSolicitudAdmin extends StatelessWidget {
  const _TarjetaSolicitudAdmin({
    required this.solicitud,
    required this.onAprobar,
    required this.onRechazar,
  });

  final SolicitudIa solicitud;
  final VoidCallback onAprobar;
  final VoidCallback onRechazar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TokensColor.superficieElevada,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TokensColor.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            solicitud.usuarioNombre ?? 'Usuario',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(solicitud.mensajeUsuario, style: const TextStyle(fontSize: 13)),
          if (solicitud.datosPropuestos.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Propuesto: ${solicitud.datosPropuestos}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: onRechazar, child: const Text('Rechazar')),
              const SizedBox(width: 8),
              FilledButton(onPressed: onAprobar, child: const Text('Aprobar')),
            ],
          ),
        ],
      ),
    );
  }
}
