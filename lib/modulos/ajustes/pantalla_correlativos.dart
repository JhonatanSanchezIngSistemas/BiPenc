import 'package:flutter/material.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_configuracion.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Gestión de series y correlativos por tipo de comprobante (boleta/factura).
/// Sincroniza con Supabase y persiste en SQLite.
class PantallaCorrelativos extends StatefulWidget {
  const PantallaCorrelativos({super.key, this.embebida = false});

  /// Indica si la vista está embebida dentro de un `TabBarView` / `Scaffold` padre.
  final bool embebida;

  @override
  State<PantallaCorrelativos> createState() => _PantallaCorrelativosState();
}

class _PantallaCorrelativosState extends State<PantallaCorrelativos> {
  final _formKey = GlobalKey<FormState>();
  final _serieBoletaCtrl = TextEditingController(text: 'B001');
  final _serieFacturaCtrl = TextEditingController(text: 'F001');
  final _serieNotaCtrl = TextEditingController(text: 'NV01');
  final _numeroBoletaCtrl = TextEditingController(text: '0');
  final _numeroFacturaCtrl = TextEditingController(text: '0');
  final _numeroNotaCtrl = TextEditingController(text: '0');
  bool _modoPrueba = false;
  bool _loading = true;
  String? _msg;

  List<({String tipo, TextEditingController serie, TextEditingController numero})>
      get _campos => [
            (tipo: '03', serie: _serieBoletaCtrl, numero: _numeroBoletaCtrl),
            (tipo: '01', serie: _serieFacturaCtrl, numero: _numeroFacturaCtrl),
            (tipo: '00', serie: _serieNotaCtrl, numero: _numeroNotaCtrl),
          ];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _loading = true);
    await _cargarConfiguraciones(await ServicioDbLocal.getAllCorrelativos());
    _modoPrueba = await ServicioConfiguracion.getModoPrueba();

    // Pull Supabase y merge (server gana)
    final remotos = await ServicioBackend.obtenerConfigCorrelativos();
    if (remotos.isNotEmpty) {
      await ServicioDbLocal.syncCorrelativosDesdeSupabase(remotos);
      await _cargarConfiguraciones(remotos);
    }

    setState(() => _loading = false);
  }

  Future<void> _cargarConfiguraciones(
    List<Map<String, dynamic>> configuraciones,
  ) async {
    for (final campo in _campos) {
      final row = _buscarConfiguracion(configuraciones, campo.tipo);
      if (row == null) continue;
      campo.serie.text = row['serie']?.toString() ?? campo.serie.text;
      campo.numero.text = (row['ultimo_numero'] ?? 0).toString();
    }
  }

  Map<String, dynamic>? _buscarConfiguracion(
    List<Map<String, dynamic>> configuraciones,
    String tipo,
  ) {
    for (final row in configuraciones) {
      final tipoRemoto = row['tipo_documento']?.toString();
      if (tipoRemoto == tipo || (tipo == '00' && tipoRemoto == 'NV')) {
        return row;
      }
    }
    return null;
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      for (final campo in _campos) {
        await _guardarCampo(campo);
      }
      await ServicioConfiguracion.setModoPrueba(_modoPrueba);
      if (mounted) {
        setState(() => _msg = 'Guardado y sincronizado correctamente');
      }
    } catch (e, st) {
      RegistroApp.error(
        'No se pudo completar la sincronización de correlativos',
        tag: 'CORRELATIVO',
        error: e,
        stackTrace: st,
      );
      if (mounted) {
        setState(() => _msg = 'No se pudieron sincronizar las series: $e');
      }
    }
  }

  Future<void> _guardarCampo(
    ({
      String tipo,
      TextEditingController serie,
      TextEditingController numero
    }) campo,
  ) async {
    final serie = campo.serie.text.trim().toUpperCase();
    final numero = int.parse(campo.numero.text.trim());
    await ServicioDbLocal.setCorrelativoManual(
      tipoDoc: campo.tipo,
      serie: serie,
      ultimoNumero: numero,
    );
    await ServicioBackend.upsertConfigCorrelativo(
      tipoDocumento: campo.tipo == '00' ? 'NV' : campo.tipo,
      serie: serie,
      ultimoNumero: numero,
    );
  }

  Future<void> _asistenteCierre2027() async {
    if (!await _verificarPinAdmin()) return;
    if (!mounted || !await _confirmarCierre2027()) return;
    _cambiarSerieSiEsNueva(_serieBoletaCtrl, _numeroBoletaCtrl, 'B002');
    _cambiarSerieSiEsNueva(_serieFacturaCtrl, _numeroFacturaCtrl, 'F002');
    _cambiarSerieSiEsNueva(_serieNotaCtrl, _numeroNotaCtrl, 'NV02');
    await _guardar();
  }

  void _cambiarSerieSiEsNueva(
    TextEditingController serie,
    TextEditingController numero,
    String nuevaSerie,
  ) {
    if (serie.text.trim().toUpperCase() == nuevaSerie) return;
    serie.text = nuevaSerie;
    numero.text = '0';
  }

  Future<bool> _verificarPinAdmin() async {
    final pin = await _pedirPinAdmin();
    if (pin == null || !mounted) return false;
    final valido = await ServicioBackend.verificarPinAdmin(pin);
    if (valido == true) return true;
    if (mounted) setState(() => _msg = 'PIN de administrador inválido');
    return false;
  }

  Future<String?> _pedirPinAdmin() async {
    final controller = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => _dialogoPinAdmin(ctx, controller),
    );
    controller.dispose();
    return pin;
  }

  Widget _dialogoPinAdmin(
    BuildContext context,
    TextEditingController controller,
  ) =>
      AlertDialog(
        title: const Text('PIN de administrador'),
        content: TextField(
          controller: controller,
          obscureText: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'PIN'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Verificar'),
          ),
        ],
      );

  Future<bool> _confirmarCierre2027() async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Preparar series para 2027'),
          content: const Text(
            'Se cambiarán las series activas a NV02, B002 y F002 con contador 0. '
            'Las series y comprobantes anteriores no se eliminan. ¿Continuar?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Preparar 2027'),
            ),
          ],
        ),
      ) ??
      false;

  String _nombreCampo(String tipo) => switch (tipo) {
        '03' => 'Boletas (03)',
        '01' => 'Facturas (01)',
        '00' => 'Notas de Venta (NV)',
        _ => 'Serie $tipo',
      };

  Widget _serieReferencia(String serie, String tipo) => Card(
        child: ListTile(
          title: Text(tipo),
          subtitle: Text('$serie · referencia; emisión fiscal no habilitada'),
          leading: const Icon(Icons.info_outline),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final contenido = _loading
        ? const Center(child: CircularProgressIndicator())
        : Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: ListView(
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Regla fiscal: no reiniciar ni reutilizar números emitidos al cambiar de año. '
                              'Para una serie nueva, asigne una serie nueva (por ejemplo B002) y conserve el historial.',
                              style: TextStyle(
                                color: tema.colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._campos.map((campo) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _card(
                          title: _nombreCampo(campo.tipo),
                          serieCtrl: campo.serie,
                          numeroCtrl: campo.numero,
                        ),
                      )),
                  _serieReferencia('BC01', 'Nota de crédito de boleta'),
                  _serieReferencia('FC01', 'Nota de crédito de factura'),
                  const SizedBox(height: 12),
                  SwitchListTile.adaptive(
                    title: const Text('Modo Prueba'),
                    subtitle: const Text(
                        'Muestra "DOCUMENTO NO VÁLIDO / PRUEBA" en tickets'),
                    value: _modoPrueba,
                    onChanged: (v) => setState(() => _modoPrueba = v),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.save),
                    label: const Text('Guardar'),
                    onPressed: _guardar,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _asistenteCierre2027,
                    icon: const Icon(Icons.event_repeat_outlined),
                    label: const Text('Asistente de cierre de año 2027'),
                  ),
                  if (_msg != null) ...[
                    const SizedBox(height: 8),
                    Text(_msg!,
                        style: const TextStyle(
                            color: TokensColor.exito,
                            fontWeight: FontWeight.bold)),
                  ],
                ],
              ),
            ),
          );

    if (widget.embebida) {
      return SafeArea(top: false, child: contenido);
    }

    return Scaffold(
      backgroundColor: tema.scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Series y Correlativos')),
      body: contenido,
    );
  }

  Widget _card({
    required String title,
    required TextEditingController serieCtrl,
    required TextEditingController numeroCtrl,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            TextFormField(
              controller: serieCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Serie (ej. B001)'),
              validator: (v) => v != null &&
                      RegExp(r'^[A-Z0-9]{2,4}$')
                          .hasMatch(v.trim().toUpperCase())
                  ? null
                  : 'Usa 2 a 4 letras o números',
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: numeroCtrl,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Último número emitido'),
              validator: (v) {
                final n = int.tryParse(v ?? '');
                return n != null && n >= 0 ? null : 'Ingresa un número válido';
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _serieBoletaCtrl.dispose();
    _serieFacturaCtrl.dispose();
    _serieNotaCtrl.dispose();
    _numeroBoletaCtrl.dispose();
    _numeroFacturaCtrl.dispose();
    _numeroNotaCtrl.dispose();
    super.dispose();
  }
}
