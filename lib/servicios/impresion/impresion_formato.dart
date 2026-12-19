import 'dart:convert';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:intl/intl.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';

/// Utilidades puras de formato, normalizacion ESC/POS y maquetacion de tickets.
class ImpresionFormato {
  ImpresionFormato._();

  /// Ancho estandar de linea en caracteres para papel de 58 mm.
  static const int lineChars58 = 32;

  /// Ancho estandar de linea en caracteres para papel de 80 mm.
  static const int lineChars80 = 48;

  /// Pagina de codigos por defecto para impresoras termicas compatibles.
  static const String forcedCodePage = 'CP1252';

  /// Controla si se deshabilita la impresion de QR en papel termico.
  static const bool disableQrOnThermal = false;

  /// Divide [text] en lineas de hasta [maxLength] caracteres respetando palabras.
  static List<String> wrapText(String text, int maxLength) {
    final lines = <String>[];
    var currentLine = '';

    for (final word in text.split(' ')) {
      if (word.isEmpty) continue;
      if (word.length > maxLength) {
        if (currentLine.isNotEmpty) {
          lines.add(currentLine);
          currentLine = '';
        }
        for (int i = 0; i < word.length; i += maxLength) {
          final end =
              (i + maxLength < word.length) ? i + maxLength : word.length;
          lines.add(word.substring(i, end));
        }
        continue;
      }
      final candidateLen =
          currentLine.length + word.length + (currentLine.isEmpty ? 0 : 1);
      if (candidateLen <= maxLength) {
        currentLine += (currentLine.isEmpty ? '' : ' ') + word;
      } else {
        if (currentLine.isNotEmpty) lines.add(currentLine);
        currentLine = word;
      }
    }
    if (currentLine.isNotEmpty) lines.add(currentLine);
    return lines;
  }

  /// Normaliza texto UTF-8 a ASCII imprimible compatible con ESC/POS.
  static String normalizeForEscPos(String input) {
    return input
        .replaceAll('\n', ' ')
        .replaceAll('💳', ' TARJETA ')
        .replaceAll('📱', ' YAPE/PLIN ')
        .replaceAll('💵', ' EFECTIVO ')
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('‘', "'")
        .replaceAll('’', "'")
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('Á', 'A')
        .replaceAll('É', 'E')
        .replaceAll('Í', 'I')
        .replaceAll('Ó', 'O')
        .replaceAll('Ú', 'U')
        .replaceAll('ñ', 'n')
        .replaceAll('Ñ', 'N')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('\t', ' ')
        .trimRight()
        .replaceAll(RegExp(r'[^\x20-\x7E]'), '');
  }

  /// Formatea [fecha] con el patron `dd/MM/yyyy HH:mm` usado en tickets.
  static String formatFechaTicket(DateTime fecha) =>
      DateFormat('dd/MM/yyyy HH:mm').format(fecha);

  /// Valida y devuelve una pagina de codigos soportada por la termica.
  static String sanitizeCodePage(String cp) {
    final upper = cp.trim().toUpperCase();
    if (upper == 'CP1252' || upper == 'CP850' || upper == 'CP437') {
      return upper;
    }
    return forcedCodePage;
  }

  /// Retorna el correlativo normalizado de una [venta] para impresion.
  static String formatCorrelativo(Venta venta) {
    final raw = (venta.correlativo?.trim().isNotEmpty == true)
        ? venta.correlativo!.trim()
        : venta.id.trim();
    if (raw.contains('-')) return raw;
    return raw.length >= 8
        ? raw.substring(raw.length - 8)
        : raw.padLeft(8, '0');
  }

  /// Etiqueta fiscal segun la longitud numerica del documento del cliente.
  static String labelDocumento(String value) {
    final doc = value.replaceAll(RegExp(r'\D'), '');
    if (doc.length == 11) return 'RUC';
    if (doc.length == 8) return 'DNI';
    return 'DOC';
  }

  /// Normaliza el nombre visible del metodo de pago para el ticket.
  static String labelMetodoPago(String metodo) {
    final m = metodo.trim().toLowerCase();
    if (m == 'yapeplin' || m == 'yape_plin') return 'YAPE/PLIN';
    if (m == 'tarjeta') return 'TARJETA';
    if (m == 'efectivo') return 'EFECTIVO';
    return metodo.toUpperCase();
  }

  /// Rellena o recorta [value] a exactamente [width] caracteres a la derecha.
  static String safePadRight(String value, int width) {
    if (value.length >= width) return value.substring(0, width);
    return value.padRight(width);
  }

  /// Alinea [left] y [right] en una sola linea de ancho [width].
  static String lineJoin(String left, String right, int width) {
    final l = left.trim();
    final r = right.trim();
    final spaces = width - l.length - r.length;
    if (spaces >= 2) return '$l${' ' * spaces}$r';
    final maxLeft = (width - r.length - 1).clamp(0, l.length);
    final shortLeft = l.length > maxLeft ? l.substring(0, maxLeft) : l;
    return '$shortLeft $r';
  }

  /// Formatea una fila de total con etiqueta a la izquierda y monto en soles.
  static String lineTotal(String label, num amount, {int width = 32}) {
    final left = '$label:';
    final right = 'S/. ${amount.toStringAsFixed(2)}';
    final spaces = width - left.length - right.length;
    if (spaces <= 1) return '$left $right';
    return '$left${' ' * spaces}$right';
  }

  /// Codifica una linea ESC/POS cruda emitiendo solo los comandos necesarios
  /// (evita inundar el buffer Bluetooth con bytes de escape redundantes).
  static List<int> rawLine(
    String text, {
    bool bold = false,
    bool doubleHeight = false,
    bool fontB = false,
    bool center = false,
  }) {
    final mode = (bold ? 0x08 : 0x00) | (doubleHeight ? 0x10 : 0x00);
    final encoded = const Latin1Codec(allowInvalid: true)
        .encode('${normalizeForEscPos(text)}\n');
    final out = <int>[];
    if (center) out.addAll(const <int>[0x1B, 0x61, 0x01]);
    if (fontB) out.addAll(const <int>[0x1B, 0x4D, 0x01]);
    if (mode != 0) out.addAll(<int>[0x1B, 0x21, mode]);
    out.addAll(encoded);
    if (mode != 0) out.addAll(const <int>[0x1B, 0x21, 0x00]);
    if (fontB) out.addAll(const <int>[0x1B, 0x4D, 0x00]);
    if (center) out.addAll(const <int>[0x1B, 0x61, 0x00]);
    return out;
  }

  /// Emite [text] dividido en lineas centradas mediante comandos ESC/POS crudos.
  static List<int> rawCentered(
    String text, {
    bool bold = false,
    bool fontB = false,
    int width = 31,
  }) {
    final out = <int>[];
    for (final line in wrapText(normalizeForEscPos(text), width)) {
      out.addAll(rawLine(line, bold: bold, fontB: fontB, center: true));
    }
    return out;
  }

  /// Imprime [text] centrado usando el [generator] de `esc_pos_utils_plus`.
  static List<int> printCentered(
    Generator generator,
    String text, {
    bool bold = false,
    int width = lineChars58,
  }) {
    final out = <int>[];
    for (final line in wrapText(normalizeForEscPos(text), width)) {
      out.addAll(
        generator.text(
          line,
          styles: PosStyles(bold: bold, align: PosAlign.center),
        ),
      );
    }
    return out;
  }

  /// Construye las lineas de 4 columnas (46 caracteres seguros) para papel de 80 mm.
  static List<String> buildItemLines4Col(ItemCarrito item) {
    final name = normalizeForEscPos(item.producto.nombre.trim().toUpperCase());
    final wrapped = wrapText(name.isEmpty ? 'PRODUCTO' : name, 23);
    final qty = '${item.cantidad}'.padRight(4);
    final pUnit = item.precioActual.toStringAsFixed(2).padLeft(9);
    final imp = item.subtotal.toStringAsFixed(2).padLeft(9);
    final firstDesc =
        (wrapped.isEmpty ? 'PRODUCTO' : wrapped.first).padRight(24);
    final out = <String>['$qty$firstDesc$pUnit$imp'];
    for (int i = 1; i < wrapped.length; i++) {
      out.add('${''.padRight(4)}${wrapped[i].padRight(24)}');
    }
    return out;
  }

  /// Construye las lineas de un [item] en formato compacto de 3 columnas.
  static List<String> buildItemLines({
    required ItemCarrito item,
    required int qtyCol,
    required int productCol,
    required int amountCol,
    required int lineWidth,
  }) {
    return buildItemLinesCore(
      nombre: item.producto.nombre,
      cantidad: item.cantidad,
      precioUnitario: item.precioActual,
      subtotal: item.subtotal,
      qtyCol: qtyCol,
      productCol: productCol,
      amountCol: amountCol,
      lineWidth: lineWidth,
    );
  }

  /// Nucleo reutilizable para formatear lineas de item en preview y ticket.
  static List<String> buildItemLinesCore({
    required String nombre,
    required int cantidad,
    required double precioUnitario,
    required double subtotal,
    required int qtyCol,
    required int productCol,
    required int amountCol,
    required int lineWidth,
  }) {
    final normalizedName = normalizeForEscPos(
      (nombre.trim().isEmpty ? 'PRODUCTO' : nombre).toUpperCase(),
    );
    final nameLines = wrapText(normalizedName, productCol);
    final out = <String>[];
    final qtyText = '${cantidad}x';
    final amountText = 'S/.${subtotal.toStringAsFixed(2)}';
    final firstLabel = nameLines.isEmpty ? 'PRODUCTO' : nameLines.first;

    out.add(
      '${qtyText.padRight(qtyCol)} ${safePadRight(firstLabel, productCol)} ${amountText.padLeft(amountCol)}',
    );
    for (int i = 1; i < nameLines.length; i++) {
      out.add(
        '${''.padRight(qtyCol)} ${safePadRight(nameLines[i], productCol)} ${''.padLeft(amountCol)}',
      );
    }

    final detailLeft = 'P.U.: ${precioUnitario.toStringAsFixed(2)}';
    final detailRight = 'Sub: ${subtotal.toStringAsFixed(2)}';
    out.add(lineJoin(detailLeft, detailRight, lineWidth));
    return out;
  }

  /// Construye lineas de vista previa de un item para pruebas de desbordamiento.
  static List<String> buildItemPreviewLines({
    required String nombre,
    required int cantidad,
    required double precioUnitario,
    required double subtotal,
    required int lineWidth,
    required bool is80mm,
  }) {
    final qtyCol = is80mm ? 6 : 4;
    final amountCol = is80mm ? 14 : 12;
    final productCol = (lineWidth - qtyCol - amountCol - 2).clamp(10, 40);
    return buildItemLinesCore(
      nombre: nombre,
      cantidad: cantidad,
      precioUnitario: precioUnitario,
      subtotal: subtotal,
      qtyCol: qtyCol,
      productCol: productCol,
      amountCol: amountCol,
      lineWidth: lineWidth,
    );
  }
}
