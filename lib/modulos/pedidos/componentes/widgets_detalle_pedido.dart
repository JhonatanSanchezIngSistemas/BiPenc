import 'package:flutter/material.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

/// Botón para acciones secundarias (Llamar, WhatsApp, Imprimir, etc.) en el detalle del pedido.
class AccionSecundaria extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const AccionSecundaria({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Opacity(
        opacity: onTap == null ? 0.3 : 1.0,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: TokensColor.borde),
            color: TokensColor.superficieElevada,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: TokensColor.textoPrimario),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(
                    color: TokensColor.textoSecundario, fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Botón con estilo de flujo de trabajo para cambio de estados del pedido.
class BotonWflow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool isPrimary;

  const BotonWflow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.isPrimary = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isPrimary ? TokensColor.primario : TokensColor.advertencia;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: active ? color.withValues(alpha: 0.12) : Colors.transparent,
          border: Border.all(
            color: active ? color.withValues(alpha: 0.45) : TokensColor.borde,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              active ? Icons.check_circle : icon,
              size: 18,
              color: active ? color : TokensColor.textoMuted,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: active ? color : TokensColor.textoMuted,
                fontSize: 13,
                fontWeight: active ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fila informativa compacta con icono, etiqueta y valor.
class FilaInfo extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const FilaInfo({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: TokensColor.primario),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                  color: TokensColor.textoMuted, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                  color: TokensColor.textoPrimario, fontSize: 14),
            ),
          ],
        ),
      ],
    );
  }
}
