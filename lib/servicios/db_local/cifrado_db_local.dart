import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../../utilidades/registro_app.dart';
import '../servicio_cifrado.dart';

/// Utilidades de cifrado e índice ciego compartidas por los repositorios locales.
class CifradoDbLocal {
  /// Prefijo aplicado a valores cifrados con AES/GCM por [ServicioCifrado].
  static const String encPrefix = 'enc:';

  /// Crea una instancia sin estado de las utilidades de cifrado local.
  const CifradoDbLocal();

  /// Inicializa (si hace falta) y devuelve [ServicioCifrado], o `null` si falla.
  Future<ServicioCifrado?> obtenerCifrador() async {
    final enc = ServicioCifrado();
    try {
      if (!enc.isInitialized) {
        await enc.init();
      }
      return enc;
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo inicializar ServicioCifrado',
        tag: 'LOCAL_DB',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  /// Devuelve la instancia de [ServicioCifrado] solo si ya está inicializada.
  ServicioCifrado? obtenerCifradorInicializado() {
    final enc = ServicioCifrado();
    return enc.isInitialized ? enc : null;
  }

  /// Cifra [value] agregando el prefijo estándar [encPrefix].
  String cifrarCampo(ServicioCifrado enc, String value) {
    return '$encPrefix${enc.encriptar(value)}';
  }

  /// Descifra [value] si contiene [encPrefix]; de lo contrario lo devuelve tal cual.
  String descifrarCampo(ServicioCifrado enc, String value) {
    if (!value.startsWith(encPrefix)) return value;
    return enc.desencriptar(value.substring(encPrefix.length));
  }

  /// Conserva únicamente los dígitos numéricos de un documento de identidad.
  String normalizarDocumento(String value) {
    return value.replaceAll(RegExp(r'\D'), '');
  }

  /// Calcula un índice ciego determinista para búsquedas sin exponer el documento.
  Future<String?> blindIndexDocumento(String? value) async {
    if (value == null) return null;
    final cleaned = normalizarDocumento(value);
    if (cleaned.isEmpty) return null;
    final enc = await obtenerCifrador();
    if (enc != null) {
      return enc.blindIndex(cleaned);
    }
    return sha256.convert(utf8.encode(cleaned)).toString();
  }
}
