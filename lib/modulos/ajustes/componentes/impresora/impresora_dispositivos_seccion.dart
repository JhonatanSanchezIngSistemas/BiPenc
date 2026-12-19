import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import 'package:bipenc/servicios/cola_impresion.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

/// Tarjeta que muestra las estadísticas de la cola de impresión y acciones
/// para reprocesar o vaciar los trabajos en espera.
class SeccionColaImpresion extends StatelessWidget {
  /// Crea la sección de estado y control de [ColaImpresion].
  const SeccionColaImpresion({
    super.key,
    required this.onReprocesar,
    required this.onVaciar,
  });

  final VoidCallback onReprocesar;
  final VoidCallback onVaciar;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Cola de impresión',
              style: TextStyle(
                color: cs.primary,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            _EstadisticasCola(),
            const SizedBox(height: 12),
            _AccionesCola(onReprocesar: onReprocesar, onVaciar: onVaciar),
          ],
        ),
      ),
    );
  }
}

class _EstadisticasCola extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return FutureBuilder<Map<String, dynamic>>(
      future: ColaImpresion.obtenerEstadisticas(),
      builder: (context, snap) {
        final data =
            snap.data ?? const {'pendientes': 0, 'impresos': 0, 'fallidos': 0};
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _BadgeCola(
              label: 'Pendientes',
              value: data['pendientes'],
              color: TokensColor.advertencia,
            ),
            _BadgeCola(
              label: 'Impresos',
              value: data['impresos'],
              color: TokensColor.exito,
            ),
            _BadgeCola(
              label: 'Fallidos',
              value: data['fallidos'],
              color: cs.error,
            ),
          ],
        );
      },
    );
  }
}

class _BadgeCola extends StatelessWidget {
  const _BadgeCola({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(label, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Text(
            '$value',
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

class _AccionesCola extends StatelessWidget {
  const _AccionesCola({required this.onReprocesar, required this.onVaciar});

  final VoidCallback onReprocesar;
  final VoidCallback onVaciar;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onReprocesar,
            icon: const Icon(Icons.playlist_play),
            label: const Text('Reprocesar ahora'),
            style: OutlinedButton.styleFrom(
              foregroundColor: cs.primary,
              side: BorderSide(color: cs.primary),
              minimumSize: const Size(48, 48),
              shape: forma,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onVaciar,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Vaciar cola'),
            style: OutlinedButton.styleFrom(
              foregroundColor: cs.error,
              side: BorderSide(color: cs.error),
              minimumSize: const Size(48, 48),
              shape: forma,
            ),
          ),
        ),
      ],
    );
  }
}

/// Lista de dispositivos Bluetooth vinculados con selección de impresora activa.
class SeccionDispositivosImpresora extends StatelessWidget {
  /// Crea la sección de dispositivos Bluetooth detectados.
  const SeccionDispositivosImpresora({
    super.key,
    required this.devices,
    required this.savedMac,
    required this.onSelect,
  });

  final List<BluetoothInfo> devices;
  final String? savedMac;
  final ValueChanged<BluetoothInfo> onSelect;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'DISPOSITIVOS VINCULADOS',
          style: TextStyle(
            color: cs.onSurfaceVariant,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        ...devices.map((d) => _TarjetaDispositivo(
              device: d,
              isSelected: d.macAdress == savedMac,
              onTap: () => onSelect(d),
            )),
      ],
    );
  }
}

class _TarjetaDispositivo extends StatelessWidget {
  const _TarjetaDispositivo({
    required this.device,
    required this.isSelected,
    required this.onTap,
  });

  final BluetoothInfo device;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: isSelected ? cs.primaryContainer : cs.surface,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: isSelected ? cs.primary : cs.outline),
      ),
      child: ListTile(
        leading: Icon(
          Icons.print,
          color: isSelected ? cs.primary : cs.onSurfaceVariant,
        ),
        title: Text(
          device.name,
          style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          device.macAdress,
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
        ),
        trailing: Icon(
          isSelected ? Icons.check_circle : Icons.circle_outlined,
          color: isSelected ? cs.primary : cs.onSurfaceVariant,
        ),
        onTap: onTap,
      ),
    );
  }
}

/// Estado vacío cuando no se detectan impresoras Bluetooth vinculadas.
class EstadoVacioImpresoras extends StatelessWidget {
  /// Crea la guía de vinculación Bluetooth con acciones de reescaneo y atajo E802B.
  const EstadoVacioImpresoras({
    super.key,
    required this.onBuscar,
    required this.onConectarE802B,
  });

  final VoidCallback onBuscar;
  final VoidCallback onConectarE802B;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.bluetooth_searching,
              size: 64,
              color: cs.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'No se detectaron impresoras',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Text(
              'En Android vincula primero "BlueTooth Printer" (PIN: 1234)\n'
              'en Ajustes Bluetooth. Desconecta la PC si está en uso.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(220, 48),
                shape: forma,
              ),
              onPressed: onBuscar,
              icon: const Icon(Icons.bluetooth_connected),
              label: const Text('Activar Bluetooth y buscar'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(220, 48),
                shape: forma,
              ),
              onPressed: onConectarE802B,
              icon: const Icon(Icons.print_rounded),
              label: const Text('Conectar E802B (04:7F:0E:4D:18:0F)'),
            ),
          ],
        ),
      ),
    );
  }
}
