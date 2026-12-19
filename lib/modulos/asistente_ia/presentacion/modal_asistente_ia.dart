import 'package:flutter/material.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import '../datos/repositorio_asistente_ia.dart';
import '../dominio/modelos_asistente_ia.dart';

/// Abre el modal conversacional del Asistente IA de productos en BiPenc.
Future<void> mostrarModalAsistenteIa(
  BuildContext context, {
  required String usuarioNombre,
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
      heightFactor: 0.86,
      child: _ContenidoModalAsistenteIa(
        usuarioNombre: usuarioNombre,
        repositorio: repositorio ?? RepositorioAsistenteIa(),
      ),
    ),
  );
}

class _EntradaChat {
  const _EntradaChat({
    required this.esUsuario,
    required this.texto,
    this.preguntaOrigen = '',
    this.proveedor,
    this.productos = const [],
    this.propuesta,
    this.solicitudEnviada = false,
  });

  final bool esUsuario;
  final String texto;
  final String preguntaOrigen;
  final String? proveedor;
  final List<ProductoIa> productos;
  final PropuestaCambioIa? propuesta;
  final bool solicitudEnviada;

  _EntradaChat copyWith({bool? solicitudEnviada}) => _EntradaChat(
    esUsuario: esUsuario,
    texto: texto,
    preguntaOrigen: preguntaOrigen,
    proveedor: proveedor,
    productos: productos,
    propuesta: propuesta,
    solicitudEnviada: solicitudEnviada ?? this.solicitudEnviada,
  );
}

class _ContenidoModalAsistenteIa extends StatefulWidget {
  const _ContenidoModalAsistenteIa({
    required this.usuarioNombre,
    required this.repositorio,
  });

  final String usuarioNombre;
  final RepositorioAsistenteIa repositorio;

  @override
  State<_ContenidoModalAsistenteIa> createState() =>
      _ContenidoModalAsistenteIaState();
}

class _ContenidoModalAsistenteIaState extends State<_ContenidoModalAsistenteIa> {
  static const _sugerencias = [
    'Vinchas color rojo',
    '¿Cuánto sale por docena?',
    'Productos con poco stock',
    '¿Cómo reporto un precio mal?',
  ];

  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_EntradaChat> _mensajes = [];
  bool _cargando = false;

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _enviar(String texto) async {
    final limpio = texto.trim();
    if (limpio.isEmpty || _cargando) return;
    _ctrl.clear();
    setState(() {
      _cargando = true;
      _mensajes.add(_EntradaChat(esUsuario: true, texto: limpio));
    });
    _bajarAlFinal();

    try {
      final res = await widget.repositorio.consultar(limpio);
      if (!mounted) return;
      setState(() {
        _mensajes.add(
          _EntradaChat(
            esUsuario: false,
            texto: res.respuesta,
            preguntaOrigen: limpio,
            proveedor: res.proveedor,
            productos: res.productos,
            propuesta: res.propuestaCambio,
          ),
        );
      });
    } on ExcepcionAsistenteIa catch (e) {
      _agregarError(e.mensaje);
    } catch (e, st) {
      RegistroApp.error(
        'Error consultando asistente IA',
        tag: 'IA',
        error: e,
        stackTrace: st,
      );
      _agregarError('Ocurrió un error al consultar el asistente IA.');
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
        _bajarAlFinal();
      }
    }
  }

  void _agregarError(String mensaje) {
    if (!mounted) return;
    setState(() {
      _mensajes.add(_EntradaChat(esUsuario: false, texto: mensaje));
    });
  }

  Future<void> _enviarSolicitudAdmin(int index) async {
    final item = _mensajes[index];
    final propuesta = item.propuesta;
    if (propuesta == null || item.solicitudEnviada) return;

    ProductoIa? prodActual;
    if (propuesta.productoId != null) {
      for (final p in item.productos) {
        if (p.id == propuesta.productoId) {
          prodActual = p;
          break;
        }
      }
    }

    try {
      await widget.repositorio.enviarSolicitud(
        mensajeUsuario: item.preguntaOrigen,
        propuesta: propuesta,
        usuarioNombre: widget.usuarioNombre,
        productoActual: prodActual,
      );
      if (!mounted) return;
      setState(() {
        _mensajes[index] = item.copyWith(solicitudEnviada: true);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solicitud enviada a Jhonatan para aprobación.'),
        ),
      );
    } on ExcepcionAsistenteIa catch (e) {
      _mostrarSnack(e.mensaje);
    } catch (e, st) {
      RegistroApp.error(
        'Error enviando solicitud al asistente IA',
        tag: 'IA',
        error: e,
        stackTrace: st,
      );
      _mostrarSnack('No se pudo enviar la solicitud.');
    }
  }

  void _mostrarSnack(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  void _bajarAlFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        children: [
          _EncabezadoModal(onClose: () => Navigator.of(context).pop()),
          if (_mensajes.isEmpty) _SugerenciasIniciales(onTap: _enviar),
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: _mensajes.length,
              itemBuilder: (_, i) => _BurbujaChat(
                entrada: _mensajes[i],
                onEnviarSolicitud: () => _enviarSolicitudAdmin(i),
              ),
            ),
          ),
          if (_cargando)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          _BarraEntrada(ctrl: _ctrl, cargando: _cargando, onEnviar: _enviar),
        ],
      ),
    );
  }
}

class _EncabezadoModal extends StatelessWidget {
  const _EncabezadoModal({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: TokensColor.borde)),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome, color: TokensColor.primario),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Asistente IA de productos',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(onPressed: onClose, icon: const Icon(Icons.close)),
        ],
      ),
    );
  }
}

class _SugerenciasIniciales extends StatelessWidget {
  const _SugerenciasIniciales({required this.onTap});

  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: _ContenidoModalAsistenteIaState._sugerencias
            .map(
              (s) => ActionChip(
                label: Text(s, style: const TextStyle(fontSize: 12)),
                onPressed: () => onTap(s),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _BurbujaChat extends StatelessWidget {
  const _BurbujaChat({
    required this.entrada,
    required this.onEnviarSolicitud,
  });

  final _EntradaChat entrada;
  final VoidCallback onEnviarSolicitud;

  @override
  Widget build(BuildContext context) {
    final align = entrada.esUsuario
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start;
    final bg = entrada.esUsuario
        ? TokensColor.primario
        : TokensColor.superficieElevada;
    final fg = entrada.esUsuario ? Colors.white : Colors.black87;

    return Column(
      crossAxisAlignment: align,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: entrada.esUsuario
                ? null
                : Border.all(color: TokensColor.borde),
          ),
          child: Text(entrada.texto, style: TextStyle(color: fg, fontSize: 14)),
        ),
        if (entrada.productos.isNotEmpty)
          ...entrada.productos.take(4).map((p) => _TarjetaProductoIa(p: p)),
        if (entrada.propuesta != null)
          _TarjetaPropuestaIa(
            propuesta: entrada.propuesta!,
            enviada: entrada.solicitudEnviada,
            onEnviar: onEnviarSolicitud,
          ),
        if (entrada.proveedor != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Vía ${entrada.proveedor}',
              style: const TextStyle(fontSize: 11, color: Colors.black45),
            ),
          ),
      ],
    );
  }
}

class _TarjetaProductoIa extends StatelessWidget {
  const _TarjetaProductoIa({required this.p});

  final ProductoIa p;

  @override
  Widget build(BuildContext context) {
    final docenaTxt = p.precioDocena != null
        ? 'Docena: S/ ${p.precioDocena!.toStringAsFixed(2)}'
        : '12 und: S/ ${(p.precio * 12).toStringAsFixed(2)}';
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: TokensColor.superficie,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: TokensColor.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(p.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(
            'S/ ${p.precio.toStringAsFixed(2)} · $docenaTxt · Stock: ${p.stockActual}',
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

class _TarjetaPropuestaIa extends StatelessWidget {
  const _TarjetaPropuestaIa({
    required this.propuesta,
    required this.enviada,
    required this.onEnviar,
  });

  final PropuestaCambioIa propuesta;
  final bool enviada;
  final VoidCallback onEnviar;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: TokensColor.doradoContenedor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: TokensColor.dorado),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            propuesta.motivo,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: TokensColor.doradoTexto,
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: enviada ? null : onEnviar,
              icon: Icon(enviada ? Icons.check : Icons.send, size: 16),
              label: Text(
                enviada ? 'Enviado a Jhonatan' : 'Enviar solicitud a Jhonatan',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarraEntrada extends StatelessWidget {
  const _BarraEntrada({
    required this.ctrl,
    required this.cargando,
    required this.onEnviar,
  });

  final TextEditingController ctrl;
  final bool cargando;
  final ValueChanged<String> onEnviar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: TokensColor.borde)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: ctrl,
              maxLength: 500,
              textInputAction: TextInputAction.send,
              onSubmitted: onEnviar,
              decoration: const InputDecoration(
                hintText: 'Ej: vinchas rojas por docena...',
                counterText: '',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: cargando ? null : () => onEnviar(ctrl.text),
            icon: const Icon(Icons.send),
          ),
        ],
      ),
    );
  }
}
