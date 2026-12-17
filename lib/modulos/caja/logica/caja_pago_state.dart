import 'package:bipenc/datos/logica/calculador_fiscal.dart';
import 'package:bipenc/datos/modelos/metodo_pago.dart';
import 'package:bipenc/datos/modelos/producto.dart';

/// Encapsula el estado financiero y cálculos de pago/impuestos del carrito activo.
class CajaPagoState {
  double ivaRate = 0.18;
  MetodoPago metodoPago = MetodoPago.efectivo;
  double montoRecibido = 0.0;

  double totalCobrar(List<ItemCarrito> items) =>
      items.fold(0, (s, i) => s + i.subtotal);

  ({double operacionGravada, double igv, double total}) desglose(
    List<ItemCarrito> items,
  ) =>
      CalculadorFiscal.desglosar(totalCobrar(items), tasa: ivaRate);

  int cantidadArticulos(List<ItemCarrito> items) =>
      items.fold(0, (s, i) => s + i.unidadesTotales);

  double vuelto(List<ItemCarrito> items) => montoRecibido - totalCobrar(items);

  double? vueltoCalculado(List<ItemCarrito> items) {
    final total = totalCobrar(items);
    if (metodoPago != MetodoPago.efectivo) return null;
    return montoRecibido >= total ? montoRecibido - total : null;
  }

  bool canCheckout(List<ItemCarrito> items, {required bool cobroHabilitado}) {
    if (items.isEmpty || !cobroHabilitado) return false;
    if (metodoPago == MetodoPago.efectivo &&
        montoRecibido < totalCobrar(items)) {
      return false;
    }
    return true;
  }

  void setMetodoPago(MetodoPago metodo, List<ItemCarrito> items) {
    metodoPago = metodo;
    if (metodo != MetodoPago.efectivo) montoRecibido = totalCobrar(items);
  }

  void reset() {
    metodoPago = MetodoPago.efectivo;
    montoRecibido = 0.0;
  }
}
