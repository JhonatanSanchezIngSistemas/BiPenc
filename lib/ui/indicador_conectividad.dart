import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Indicador de conexión discreto para el AppBar.
/// Constitución BiPenc — Artículo 1.3: "Un indicador discreto siempre visible en la barra superior."
class ConectividadIndicador extends StatefulWidget {
  const ConectividadIndicador({super.key});

  @override
  State<ConectividadIndicador> createState() => _ConectividadIndicadorState();
}

class _ConectividadIndicadorState extends State<ConectividadIndicador> {
  bool _isSupabaseReachable = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _checkStatus();
    // Verificamos cada 15 segundos para no saturar pero mantener info fresca
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _checkStatus());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _checkStatus() async {
    bool reachable = false;
    try {
      // Intento de ping ligero a Supabase
      await Supabase.instance.client
          .from('productos')
          .select('sku')
          .limit(1)
          .timeout(const Duration(seconds: 5));
      reachable = true;
    } on PostgrestException {
      // El servidor respondió (aunque RLS niegue consulta).
      reachable = true;
    } catch (e) {
      RegistroApp.debug(
        'Ping a Supabase falló (offline o no inicializado): $e',
        tag: 'CONECTIVIDAD',
      );
      reachable = false;
    }
    if (mounted) {
      setState(() => _isSupabaseReachable = reachable);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: _isSupabaseReachable
          ? 'Conectado a la Nube (Supabase)'
          : 'Modo Offline — Sin conexión a la Nube',
      child: Padding(
        padding: const EdgeInsets.only(right: 14),
        child: Icon(
          _isSupabaseReachable
              ? Icons.cloud_done_rounded
              : Icons.cloud_off_rounded,
          size: 18,
          color: _isSupabaseReachable ? Colors.greenAccent : Colors.redAccent,
        ),
      ),
    );
  }
}
