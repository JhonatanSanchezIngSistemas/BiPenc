import 'package:flutter/material.dart';

import 'componentes/barra_filtros_boletas.dart';
import 'componentes/coordinador_acciones_boleta.dart';
import 'componentes/lista_bajas_sunat.dart';
import 'componentes/tarjeta_boleta.dart';
import 'logica/boleta_acciones_servicio.dart';
import 'logica/boletas_consulta_helper.dart';

/// Pantalla de historial, impresión, PDF, envío y baja SUNAT de boletas y facturas.
class PantallaBoletas extends StatefulWidget {
  /// Crea la pantalla de gestión de comprobantes emitidos.
  const PantallaBoletas({super.key});

  @override
  State<PantallaBoletas> createState() => _PantallaBoletasState();
}

class _PantallaBoletasState extends State<PantallaBoletas> {
  final TextEditingController _search = TextEditingController();
  final Set<String> _consultandoBajaIds = {};
  List<Map<String, dynamic>> _ventas = [];
  Map<String, Map<String, dynamic>> _sunatEstadoPorCorr = {};
  List<Map<String, dynamic>> _bajasSunat = [];
  bool _loading = true;
  bool _loadingBajas = false;
  bool _bajasCargadas = false;
  FiltroBoleta _filter = FiltroBoleta.todas;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _cargar({String? query}) async {
    setState(() => _loading = true);
    final res = await BoletasConsultaHelper.cargarHistorial(
      query: query ?? _search.text,
    );
    if (!mounted) return;
    setState(() {
      _ventas = res.ventas;
      _sunatEstadoPorCorr = res.sunatMap;
      _loading = false;
    });
  }

  Future<void> _cargarBajasSunat() async {
    if (mounted) setState(() => _loadingBajas = true);
    final bajas = await BoletasConsultaHelper.cargarBajasSunat();
    if (!mounted) return;
    setState(() {
      _bajasSunat = bajas;
      _bajasCargadas = true;
      _loadingBajas = false;
    });
  }

  Future<void> _consultarTicketBaja(Map<String, dynamic> baja) async {
    final bajaId = (baja['id'] ?? '').toString().trim();
    if (bajaId.isEmpty) return;
    setState(() => _consultandoBajaIds.add(bajaId));
    final res = await BoletaAccionesServicio.consultarTicketBaja(bajaId);
    if (!mounted) return;
    setState(() => _consultandoBajaIds.remove(bajaId));
    await Future.wait([_cargarBajasSunat(), _cargar()]);
    if (!mounted) return;
    final desc = res.descripcion != null && res.descripcion!.isNotEmpty
        ? ' — ${res.descripcion}'
        : '';
    final msg = res.ok
        ? '${res.identificadorRa ?? baja['identificador_ra'] ?? 'RA'}: '
            '${res.estadoSunat.toUpperCase()}$desc'
        : (res.error ?? 'No se pudo consultar el ticket SUNAT.');
    final tipo = res.ok
        ? (res.estadoSunat == 'aceptado'
            ? TipoAvisoBoleta.exito
            : TipoAvisoBoleta.advertencia)
        : TipoAvisoBoleta.error;
    CoordinadorAccionesBoleta.mostrarAviso(context, msg, tipo: tipo);
  }

  @override
  Widget build(BuildContext context) {
    final esVistaBajas = _filter == FiltroBoleta.bajasSunat;
    final visibles = BoletasConsultaHelper.filtrarVentas(_ventas, _filter);
    final bajasVisibles =
        BoletasConsultaHelper.filtrarBajas(_bajasSunat, _search.text);
    final anuladasCount = _ventas.where((v) => (v['anulado'] ?? 0) == 1).length;
    final pendientesSync =
        _ventas.where((v) => (v['sincronizado'] ?? 0) != 1).length;
    final totalVisible = BoletasConsultaHelper.calcularTotalVisible(visibles);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Boletas'),
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
      ),
      body: Column(
        children: [
          BarraFiltrosBoletas(
            searchController: _search,
            filtro: _filter,
            visiblesCount:
                esVistaBajas ? bajasVisibles.length : visibles.length,
            anuladasCount: anuladasCount,
            pendientesSyncCount: pendientesSync,
            onSearchChanged: (_) => esVistaBajas ? setState(() {}) : _cargar(),
            onClearSearch: () {
              _search.clear();
              esVistaBajas ? setState(() {}) : _cargar(query: '');
            },
            onFilterChanged: (f) {
              setState(() => _filter = f);
              if (f == FiltroBoleta.bajasSunat && !_bajasCargadas) {
                _cargarBajasSunat();
              }
            },
          ),
          Expanded(
            child: _construirContenido(esVistaBajas, visibles, bajasVisibles),
          ),
          if (!(esVistaBajas ? _loadingBajas : _loading))
            _construirPieTotal(
              cs,
              esVistaBajas,
              bajasVisibles.length,
              totalVisible,
            ),
        ],
      ),
    );
  }

  Widget _construirContenido(
    bool esVistaBajas,
    List<Map<String, dynamic>> visibles,
    List<Map<String, dynamic>> bajasVisibles,
  ) {
    if (esVistaBajas) {
      return ListaBajasSunat(
        bajas: bajasVisibles,
        cargando: _loadingBajas,
        consultandoIds: _consultandoBajaIds,
        onRefresh: _cargarBajasSunat,
        onConsultarTicket: _consultarTicketBaja,
      );
    }
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (visibles.isEmpty) {
      return const Center(child: Text('No hay boletas para mostrar'));
    }
    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView.builder(
        itemCount: visibles.length,
        itemBuilder: (_, i) => _construirTarjeta(visibles[i]),
      ),
    );
  }

  Widget _construirTarjeta(Map<String, dynamic> v) {
    final corrStr = (v['correlativo'] ?? '').toString().trim();
    return TarjetaBoleta(
      venta: v,
      sunatRow: _sunatEstadoPorCorr[corrStr],
      onPreview: () => CoordinadorAccionesBoleta.previsualizarTicket(
        context,
        row: v,
        sunatMap: _sunatEstadoPorCorr,
      ),
      onReimprimir: () => CoordinadorAccionesBoleta.reimprimir(
        context,
        row: v,
        sunatMap: _sunatEstadoPorCorr,
      ),
      onPdf: () => CoordinadorAccionesBoleta.abrirOpcionesPdf(
        context,
        row: v,
        sunatMap: _sunatEstadoPorCorr,
      ),
      onSunat: () => CoordinadorAccionesBoleta.enviarASunat(
        context,
        row: v,
        onEstadoActualizado: (corr, estado) {
          setState(() => _sunatEstadoPorCorr[corr] = estado);
        },
      ),
      onAnular: () => CoordinadorAccionesBoleta.anularBoleta(
        context,
        row: v,
        sunatMap: _sunatEstadoPorCorr,
        onRecargarHistorial: _cargar,
        onRecargarBajas: _cargarBajasSunat,
      ),
      onEditarEnCaja: () => CoordinadorAccionesBoleta.editarNotaVentaEnCaja(
        context,
        row: v,
      ),
    );
  }

  Widget _construirPieTotal(
    ColorScheme cs,
    bool esVistaBajas,
    int bajasCount,
    double totalVisible,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Align(
        alignment: Alignment.centerRight,
        child: Text(
          esVistaBajas
              ? 'Bajas SUNAT visibles: $bajasCount'
              : 'Total visible: S/.${totalVisible.toStringAsFixed(2)}',
          style: TextStyle(
            color: cs.onSurfaceVariant,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
