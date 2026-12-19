import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/modulos/pedidos/componentes/widgets_detalle_pedido.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';

/// Bloque de botones de acción, contacto, documentos, flujo y administración.
class SeccionAccionesPedido extends StatelessWidget {
  /// Pedido sobre el que operan las acciones.
  final Pedido orden;

  /// Indica si el usuario autenticado posee rol administrador.
  final bool isAdmin;

  /// Acción para cargar el pedido en caja e ir a `/pos`.
  final VoidCallback onCargarEnCaja;

  /// Acción para iniciar llamada telefónica al cliente.
  final VoidCallback onLlamar;

  /// Acción para enviar mensaje de WhatsApp al cliente.
  final VoidCallback onWhatsApp;

  /// Acción para imprimir la comanda de alistamiento.
  final VoidCallback onImprimirComanda;

  /// Acción para imprimir la primera foto de la lista.
  final VoidCallback onImprimirLista;

  /// Acción para compartir el enlace de la primera foto.
  final VoidCallback onCompartir;

  /// Acción para capturar y subir una nueva foto de lista.
  final VoidCallback onCapturarFoto;

  /// Acción para marcar el pedido como pendiente por cobrar.
  final VoidCallback onMarcarPorCobrar;

  /// Acción para marcar el pedido como entregado y pagado.
  final VoidCallback onMarcarEntregado;

  /// Acción para abrir el flujo completo de cobro en POS.
  final VoidCallback onProcesarPos;

  /// Acción para registrar un nuevo abono financiero.
  final VoidCallback onRegistrarAbono;

  /// Acción administrativa para editar finanzas y contacto.
  final VoidCallback onEditarFinanzas;

  /// Acción administrativa para cancelar el pedido.
  final VoidCallback onEliminar;

  /// Crea la sección de acciones para el modal de detalle del pedido.
  const SeccionAccionesPedido({
    super.key,
    required this.orden,
    required this.isAdmin,
    required this.onCargarEnCaja,
    required this.onLlamar,
    required this.onWhatsApp,
    required this.onImprimirComanda,
    required this.onImprimirLista,
    required this.onCompartir,
    required this.onCapturarFoto,
    required this.onMarcarPorCobrar,
    required this.onMarcarEntregado,
    required this.onProcesarPos,
    required this.onRegistrarAbono,
    required this.onEditarFinanzas,
    required this.onEliminar,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tieneTelefono = orden.telefonoContacto?.isNotEmpty == true;
    final tieneFotos = orden.fotosUrls.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _construirBotonCargarCaja(scheme),
        const SizedBox(height: 12),
        _construirFilaContacto(tieneTelefono),
        const SizedBox(height: 12),
        _construirFilaDocumentos(tieneFotos),
        const SizedBox(height: 12),
        _construirSelectorFlujo(scheme),
        const SizedBox(height: 12),
        _construirBotonPos(),
        const SizedBox(height: 12),
        _construirFilaAbonoYAdmin(scheme),
      ],
    );
  }

  Widget _construirBotonCargarCaja(ColorScheme scheme) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onCargarEnCaja,
        icon: const Icon(Icons.point_of_sale, size: 20),
        label: const Text('Cargar en Caja / Cobrar'),
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _construirFilaContacto(bool tieneTelefono) {
    final estilo = OutlinedButton.styleFrom(
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );

    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: tieneTelefono ? onLlamar : null,
            icon: const Icon(Icons.call, size: 20),
            label: const Text('Llamar'),
            style: estilo,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: tieneTelefono ? onWhatsApp : null,
            icon: const Icon(Icons.chat_bubble_outline, size: 20),
            label: const Text('WhatsApp'),
            style: estilo,
          ),
        ),
      ],
    );
  }

  Widget _construirFilaDocumentos(bool tieneFotos) {
    return Row(
      children: [
        Expanded(
          child: AccionSecundaria(
            icon: Icons.receipt_long_outlined,
            label: 'Comanda',
            onTap: onImprimirComanda,
          ),
        ),
        const SizedBox(width: 8),
        if (tieneFotos) ...[
          Expanded(
            child: AccionSecundaria(
              icon: Icons.print_outlined,
              label: 'Foto Lista',
              onTap: onImprimirLista,
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: AccionSecundaria(
            icon: Icons.share_outlined,
            label: 'Compartir',
            onTap: tieneFotos ? onCompartir : null,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: AccionSecundaria(
            icon: Icons.camera_alt_outlined,
            label: 'Nueva Foto',
            onTap: onCapturarFoto,
          ),
        ),
      ],
    );
  }

  Widget _construirSelectorFlujo(ColorScheme scheme) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
        children: [
          Expanded(
            child: BotonWflow(
              icon: Icons.pending_actions,
              label: 'Por Cobrar',
              onTap: onMarcarPorCobrar,
              active: orden.estado == 'PENDIENTE',
            ),
          ),
          Expanded(
            child: BotonWflow(
              icon: Icons.check_circle_outline,
              label: 'Entregado',
              onTap: onMarcarEntregado,
              active: orden.estado == 'ENTREGADO',
              isPrimary: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirBotonPos() {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton.icon(
        onPressed: onProcesarPos,
        icon: const Icon(Icons.point_of_sale, size: 24),
        label: const Text(
          'PROCESAR EN CAJA (POS)',
          style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: TokensColor.exito,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _construirFilaAbonoYAdmin(ColorScheme scheme) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: FilledButton.icon(
            onPressed: onRegistrarAbono,
            icon: const Icon(Icons.add_card),
            label: const Text('Registrar Abono'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              backgroundColor: scheme.primaryContainer,
              foregroundColor: scheme.onPrimaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              side: BorderSide(
                color: scheme.primary.withValues(alpha: 0.35),
                width: 0.5,
              ),
            ),
          ),
        ),
        if (isAdmin) ..._construirAccionesAdmin(scheme),
      ],
    );
  }

  List<Widget> _construirAccionesAdmin(ColorScheme scheme) {
    return [
      const SizedBox(width: 8),
      Expanded(
        flex: 1,
        child: OutlinedButton(
          onPressed: onEditarFinanzas,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Icon(Icons.edit_note),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        flex: 1,
        child: OutlinedButton(
          onPressed: onEliminar,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: EdgeInsets.zero,
            foregroundColor: scheme.error,
            side: BorderSide(color: scheme.error, width: 0.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Icon(Icons.delete_forever_outlined),
        ),
      ),
    ];
  }
}
