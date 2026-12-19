import 'package:supabase_flutter/supabase_flutter.dart';

/// Acceso remoto aislado para los pagos recibidos de VozPay.
abstract interface class PaymentEventsRepository {
  String? get organizationId;

  Future<List<Map<String, dynamic>>> obtenerPendientes(DateTime diaPeru);

  Stream<List<Map<String, dynamic>>> streamPendientes(DateTime diaPeru);

  Future<List<Map<String, dynamic>>> obtenerVentasYapePlin(DateTime diaPeru);

  Future<bool> conciliar({
    required String paymentEventId,
    required String ventaId,
  });
}

class SupabasePaymentEventsRepository implements PaymentEventsRepository {
  SupabasePaymentEventsRepository({
    SupabaseClient? client,
    SupabaseClient Function()? clientProvider,
  }) : _clientProvider = clientProvider ??
            (client != null ? () => client : () => Supabase.instance.client);

  final SupabaseClient Function() _clientProvider;

  SupabaseClient get _client => _clientProvider();

  @override
  String? get organizationId {
    final value = _client.auth.currentUser?.appMetadata['org_id']?.toString();
    final normalized = value?.trim();
    return normalized != null &&
            RegExp(
              r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
              caseSensitive: false,
            ).hasMatch(normalized)
        ? normalized
        : null;
  }

  @override
  Future<List<Map<String, dynamic>>> obtenerPendientes(DateTime diaPeru) async {
    final orgId = organizationId;
    if (orgId == null) {
      throw StateError(
          'La sesión no tiene un org_id válido para payment_events');
    }
    final rows = await _client
        .from('payment_events')
        .select(
          'id, org_id, wallet, monto, remitente, codigo_operacion, '
          'fecha_recibido, dia_peru, estado, venta_id, conciliado_at',
        )
        .eq('org_id', orgId)
        .eq('dia_peru', _fecha(diaPeru))
        .eq('estado', 'pendiente')
        .order('fecha_recibido', ascending: false)
        .limit(200);
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Stream<List<Map<String, dynamic>>> streamPendientes(DateTime diaPeru) {
    final orgId = organizationId;
    if (orgId == null) {
      return Stream.error(
        StateError('La sesión no tiene un org_id válido para payment_events'),
      );
    }
    return _client
        .from('payment_events')
        .stream(primaryKey: ['id'])
        .eq('dia_peru', _fecha(diaPeru))
        .order('fecha_recibido', ascending: false)
        .limit(100)
        .map(
          (rows) => rows
              .where(
                (row) => row['org_id'] == orgId && row['estado'] == 'pendiente',
              )
              .toList(),
        );
  }

  @override
  Future<List<Map<String, dynamic>>> obtenerVentasYapePlin(
    DateTime diaPeru,
  ) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Se requiere una sesión para cargar ventas Yape/Plin');
    }
    final rows = await _client
        .from('v_ventas_detallado')
        .select(
            'id, emisor_id, dia_peru, correlativo, metodo_pago, total, anulado, created_at')
        .eq('dia_peru', _fecha(diaPeru))
        .eq('emisor_id', userId)
        .eq('anulado', false)
        .or('metodo_pago.ilike.%yape%,metodo_pago.ilike.%plin%')
        .order('created_at', ascending: false)
        .limit(500);
    return List<Map<String, dynamic>>.from(rows)
        .where(esVentaYapePlin)
        .toList();
  }

  @override
  Future<bool> conciliar({
    required String paymentEventId,
    required String ventaId,
  }) async {
    final result = await _client.rpc(
      'conciliar_payment_event',
      params: {
        'p_payment_id': paymentEventId,
        'p_venta_id': ventaId,
      },
    );
    return result == true;
  }

  static bool esVentaYapePlin(Map<String, dynamic> venta) {
    final metodo = (venta['metodo_pago'] ?? '').toString().toLowerCase();
    return venta['anulado'] != true &&
        (metodo.contains('yape') || metodo.contains('plin'));
  }

  static bool montosCoinciden(Object? recibido, Object? venta) {
    final recibidoCentimos = _centimos(recibido);
    final ventaCentimos = _centimos(venta);
    return recibidoCentimos != null &&
        ventaCentimos != null &&
        recibidoCentimos == ventaCentimos;
  }

  static int? _centimos(Object? value) {
    final monto = value is num ? value.toDouble() : double.tryParse('$value');
    return monto == null || !monto.isFinite ? null : (monto * 100).round();
  }

  static String _fecha(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}
