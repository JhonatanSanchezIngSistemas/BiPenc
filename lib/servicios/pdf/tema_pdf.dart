import 'package:pdf/pdf.dart';

/// Paleta de colores y constantes corporativas para documentos PDF de BiPenc.
class TemaPdf {
  TemaPdf._();

  /// Color institucional azul marino.
  static const PdfColor navy = PdfColor.fromInt(0xFF001F5B);

  /// Color institucional dorado.
  static const PdfColor gold = PdfColor.fromInt(0xFFC89B3C);

  /// Fondo dorado suave para resaltados fiscales y correlativo.
  static const PdfColor goldSoft = PdfColor.fromInt(0xFFFDF8EC);

  /// Fondo gris claro para bloques secundarios y filas alternas.
  static const PdfColor bgLight = PdfColor.fromInt(0xFFF8FAFC);

  /// Color de borde estándar para tablas y recuadros.
  static const PdfColor border = PdfColor.fromInt(0xFFCBD5E1);

  /// Color principal de texto oscuro.
  static const PdfColor ink = PdfColor.fromInt(0xFF0F172A);

  /// Color secundario de texto atenuado.
  static const PdfColor muted = PdfColor.fromInt(0xFF475569);

  /// Color de texto para estado SUNAT aceptado.
  static const PdfColor badgeAceptadoText = PdfColor.fromInt(0xFF15803D);

  /// Color de fondo para estado SUNAT aceptado.
  static const PdfColor badgeAceptadoBg = PdfColor.fromInt(0xFFDCFCE7);

  /// Color de texto para estado SUNAT pendiente o rechazado.
  static const PdfColor badgePendienteText = PdfColor.fromInt(0xFFB45309);

  /// Color de fondo para estado SUNAT pendiente o rechazado.
  static const PdfColor badgePendienteBg = PdfColor.fromInt(0xFFFEF3C7);

  /// Color de texto para comprobante anulado o de baja.
  static const PdfColor badgeAnuladoText = PdfColor.fromInt(0xFFB91C1C);

  /// Color de fondo para comprobante anulado o de baja.
  static const PdfColor badgeAnuladoBg = PdfColor.fromInt(0xFFFEE2E2);

  /// Color de texto para nota de venta de control interno.
  static const PdfColor badgeInternoText = PdfColor.fromInt(0xFF334155);

  /// Color de fondo para nota de venta de control interno.
  static const PdfColor badgeInternoBg = PdfColor.fromInt(0xFFE2E8F0);

  /// Razón social usada cuando la configuración local no define una.
  static const String defaultRazonSocial =
      'EXCLUSIVIDADES JEAN CLAUDIO E.I.R.L.';

  /// Ruta del isotipo corporativo empaquetado como asset.
  static const String defaultLogoAsset = 'assets/logo/isotipo-leon.png';
}
