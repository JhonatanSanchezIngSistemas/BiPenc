import 'package:flutter/material.dart';
import '../../../ui/diseno/tokens.dart';

/// Selector horizontal de fecha con botones `<` / `>` y píldoras rápidas
/// (`Anteayer`, `Ayer`, `Hoy`).
class SelectorFechaInicio extends StatelessWidget {
  final int dayOffset;
  final ValueChanged<int> onSelectOffset;

  const SelectorFechaInicio({
    super.key,
    required this.dayOffset,
    required this.onSelectOffset,
  });

  String _labelForOffset(int offset) {
    if (offset == 0) return 'Hoy';
    if (offset == -1) return 'Ayer';
    if (offset == -2) return 'Anteayer';
    final d = DateTime.now().add(Duration(days: offset));
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm';
  }

  @override
  Widget build(BuildContext context) {
    final offsets = dayOffset < -2
        ? [dayOffset, -1, 0]
        : [-2, -1, 0];

    return Row(
      children: [
        _BotonFlechaFecha(
          icon: Icons.chevron_left_rounded,
          enabled: true,
          onTap: () => onSelectOffset(dayOffset - 1),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Row(
            children: [
              for (int i = 0; i < offsets.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _ChipFecha(
                    label: _labelForOffset(offsets[i]),
                    isSelected: dayOffset == offsets[i],
                    onTap: () => onSelectOffset(offsets[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        _BotonFlechaFecha(
          icon: Icons.chevron_right_rounded,
          enabled: dayOffset < 0,
          onTap: dayOffset < 0 ? () => onSelectOffset(dayOffset + 1) : null,
        ),
      ],
    );
  }
}

class _BotonFlechaFecha extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback? onTap;

  const _BotonFlechaFecha({
    required this.icon,
    required this.enabled,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: TokensRadio.sm,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: TokensRadio.sm,
          border: Border.all(color: scheme.outline.withValues(alpha: 0.3)),
        ),
        child: Icon(
          icon,
          size: 20,
          color: enabled
              ? scheme.onSurface
              : scheme.onSurfaceVariant.withValues(alpha: 0.45),
        ),
      ),
    );
  }
}

class _ChipFecha extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _ChipFecha({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: TokensRadio.sm,
      child: Container(
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? scheme.primary : scheme.surface,
          borderRadius: TokensRadio.sm,
          border: Border.all(
            color: isSelected
                ? scheme.primary
                : scheme.outline.withValues(alpha: 0.3),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? scheme.onPrimary : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
