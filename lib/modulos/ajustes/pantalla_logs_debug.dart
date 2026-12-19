import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Visor de logs en vivo dentro de la app para pruebas en dispositivo sin USB.
class PantallaLogsDebug extends StatefulWidget {
  const PantallaLogsDebug({super.key});

  @override
  State<PantallaLogsDebug> createState() => _PantallaLogsDebugState();
}

class _PantallaLogsDebugState extends State<PantallaLogsDebug> {
  bool _soloErrores = false;

  List<String> get _logsFiltrados {
    final all = RegistroApp.obtenerLogs().reversed.toList();
    if (!_soloErrores) return all;
    return all
        .where((l) =>
            l.contains('[ERROR]') ||
            l.contains('[WARN]') ||
            l.contains('[CRITICAL]') ||
            l.contains('Error:'))
        .toList();
  }

  Future<void> _copiarLogs() async {
    final texto = RegistroApp.obtenerLogs().join('\n');
    await Clipboard.setData(ClipboardData(text: texto));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Logs copiados al portapapeles')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final logs = _logsFiltrados;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: cs.surface,
        title: Text('Logs (${logs.length})'),
        actions: [
          FilterChip(
            label: const Text('Solo errores'),
            selected: _soloErrores,
            onSelected: (v) => setState(() => _soloErrores = v),
          ),
          IconButton(
            tooltip: 'Copiar todo',
            icon: const Icon(Icons.copy_all),
            onPressed: _copiarLogs,
          ),
          IconButton(
            tooltip: 'Limpiar',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () async {
              await RegistroApp.limpiarLogs();
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
      body: logs.isEmpty
          ? Center(
              child: Text(
                'Sin registros aún',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: logs.length,
              itemBuilder: (_, i) {
                final line = logs[i];
                final isErr = line.contains('[ERROR]') ||
                    line.contains('[CRITICAL]') ||
                    line.contains('Error:');
                final isWarn = line.contains('[WARN]');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: SelectableText(
                    line,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: isErr
                          ? TokensColor.errorPara(isDark)
                          : (isWarn
                              ? TokensColor.advertenciaPara(isDark)
                              : cs.onSurface),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.small(
        onPressed: () => setState(() {}),
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        child: const Icon(Icons.refresh),
      ),
    );
  }
}
