import 'package:flutter/material.dart';

import 'empresa_campos_ui.dart';
import 'empresa_controladores.dart';

/// Sección de campos de identidad corporativa y búsqueda SUNAT por RUC.
class SeccionIdentidadEmpresa extends StatelessWidget {
  /// Crea los campos de RUC, razón social, dirección, contacto y URL de logo.
  const SeccionIdentidadEmpresa({
    super.key,
    required this.ctrl,
    required this.buscandoRuc,
    required this.onCambioCampo,
    required this.onConsultarRuc,
  });

  final EmpresaControladores ctrl;
  final bool buscandoRuc;
  final VoidCallback onCambioCampo;
  final VoidCallback onConsultarRuc;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CampoTextoEmpresa(
          label: 'RUC / Identificación Fiscal',
          controller: ctrl.ruc,
          icon: Icons.badge_outlined,
          keyboardType: TextInputType.number,
          onChanged: (v) {
            onCambioCampo();
            if (v.trim().length == 11) onConsultarRuc();
          },
          suffixIcon: _buildSufijoSunat(context),
          validator: EmpresaControladores.validarRuc,
        ),
        CampoTextoEmpresa(
          label: 'Razón Social / Nombre Legal',
          controller: ctrl.razon,
          icon: Icons.business,
          onChanged: (_) => onCambioCampo(),
          validator: (v) =>
              (v ?? '').trim().isEmpty ? 'Razón Social requerida' : null,
        ),
        CampoTextoEmpresa(
          label: 'Dirección Fiscal',
          controller: ctrl.direccion,
          icon: Icons.location_on_outlined,
          onChanged: (_) => onCambioCampo(),
        ),
        _buildFilaContacto(),
        CampoTextoEmpresa(
          label: 'URL del Logo (Alta Resolución)',
          controller: ctrl.logoUrl,
          icon: Icons.link,
          keyboardType: TextInputType.url,
          helper: 'Ej: https://mi-empresa.com/logo.png',
        ),
      ],
    );
  }

  Widget _buildFilaContacto() {
    return Row(
      children: [
        Expanded(
          child: CampoTextoEmpresa(
            label: 'Teléfono',
            controller: ctrl.telefono,
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            onChanged: (_) => onCambioCampo(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: CampoTextoEmpresa(
            label: 'Email de Contacto',
            controller: ctrl.email,
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: EmpresaControladores.validarEmail,
          ),
        ),
      ],
    );
  }

  Widget _buildSufijoSunat(BuildContext context) {
    if (buscandoRuc) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return IconButton(
      tooltip: 'Buscar en SUNAT',
      icon: Icon(Icons.search, color: Theme.of(context).colorScheme.primary),
      onPressed: onConsultarRuc,
    );
  }
}

/// Sección de moneda y tasa porcentual de IGV.
class SeccionFiscalMonedaEmpresa extends StatelessWidget {
  /// Crea la fila horizontal con moneda y porcentaje de IGV.
  const SeccionFiscalMonedaEmpresa({
    super.key,
    required this.ctrl,
    required this.onCambioMoneda,
    required this.onCambioCampo,
  });

  final EmpresaControladores ctrl;
  final ValueChanged<String> onCambioMoneda;
  final VoidCallback onCambioCampo;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: SelectorMonedaEmpresa(
            moneda: ctrl.moneda,
            onChanged: onCambioMoneda,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: CampoTextoEmpresa(
            label: 'IGV (%)',
            controller: ctrl.igv,
            icon: Icons.percent,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => onCambioCampo(),
            validator: EmpresaControladores.validarIgv,
          ),
        ),
      ],
    );
  }
}

/// Sección de encabezados, pie de ticket y términos de PDF.
class SeccionComprobantesEmpresa extends StatelessWidget {
  /// Crea los campos de texto para comprobantes y documentos PDF.
  const SeccionComprobantesEmpresa({
    super.key,
    required this.ctrl,
    required this.onCambioCampo,
  });

  final EmpresaControladores ctrl;
  final VoidCallback onCambioCampo;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CampoTextoEmpresa(
          label: 'Nombre Comercial / Encabezado Ticket',
          controller: ctrl.ticketHeader,
          icon: Icons.receipt_long_outlined,
          onChanged: (_) => onCambioCampo(),
        ),
        CampoTextoEmpresa(
          label: 'Pie de Ticket',
          controller: ctrl.ticketFooter,
          icon: Icons.short_text,
          maxLines: 2,
          onChanged: (_) => onCambioCampo(),
        ),
        CampoTextoEmpresa(
          label: 'Términos y Condiciones (PDF)',
          controller: ctrl.pdfTerminos,
          icon: Icons.description_outlined,
          maxLines: 4,
        ),
      ],
    );
  }
}

/// Tarjeta de previsualización en fuente monoespaciada del encabezado de ticket.
class PreviewTicketEmpresa extends StatelessWidget {
  /// Crea la vista previa usando los valores actuales de [ctrl].
  const PreviewTicketEmpresa({super.key, required this.ctrl});

  final EmpresaControladores ctrl;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lineas = _construirLineas();
    return Card(
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          lineas.join('\n'),
          style: TextStyle(
            color: cs.onSurface,
            fontFamily: 'monospace',
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  List<String> _construirLineas() {
    final header = ctrl.ticketHeader.text.trim();
    final razon = ctrl.razon.text.trim();
    final dir = ctrl.direccion.text.trim();
    final tel = ctrl.telefono.text.trim();
    final footer = ctrl.ticketFooter.text.trim();
    return <String>[
      if (header.isNotEmpty) header,
      if (razon.isNotEmpty) razon,
      'RUC: ${ctrl.ruc.text.trim()}',
      if (dir.isNotEmpty) dir,
      if (tel.isNotEmpty) 'Tel: $tel',
      'Moneda: ${ctrl.moneda} | IGV: ${ctrl.igv.text.trim()}%',
      if (footer.isNotEmpty) footer,
    ];
  }
}

/// Vista mostrada cuando el usuario actual no posee rol de administrador.
class EstadoAccesoRestringidoEmpresa extends StatelessWidget {
  /// Crea la vista restringida en modo embebido o con `Scaffold` propio.
  const EstadoAccesoRestringidoEmpresa({super.key, required this.embebida});

  final bool embebida;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final contenido = Center(
      child: Text(
        'Solo administradores pueden configurar el negocio.',
        style: TextStyle(color: cs.onSurfaceVariant),
        textAlign: TextAlign.center,
      ),
    );
    if (embebida) return SafeArea(top: false, child: contenido);
    return Scaffold(
      backgroundColor: tema.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text('Acceso restringido', style: TextStyle(color: cs.onSurface)),
        backgroundColor: cs.surface,
        iconTheme: IconThemeData(color: cs.onSurface),
      ),
      body: contenido,
    );
  }
}

/// Vista de carga mostrada mientras se obtiene la configuración de empresa.
class EstadoCargandoEmpresa extends StatelessWidget {
  /// Crea el indicador centrado en modo embebido o pantalla completa.
  const EstadoCargandoEmpresa({super.key, required this.embebida});

  final bool embebida;

  @override
  Widget build(BuildContext context) {
    const indicador = Center(child: CircularProgressIndicator());
    if (embebida) return const SafeArea(top: false, child: indicador);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: indicador,
    );
  }
}
