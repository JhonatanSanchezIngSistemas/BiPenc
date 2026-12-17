import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Logger centralizado de BiPenc.
/// Mantiene buffer en memoria y archivo local en debug/pruebas para diagnóstico sin USB.
class RegistroApp {
  RegistroApp._();

  static const int _maxBufferLines = 400;
  static final List<String> _buffer = [];
  static File? _logFile;
  static bool _initFileAttempted = false;

  static List<String> obtenerLogs() => List.unmodifiable(_buffer);
  static String? get rutaArchivoLog => _logFile?.path;

  static Future<void> limpiarLogs() async {
    _buffer.clear();
    try {
      if (_logFile != null && await _logFile!.exists()) {
        await _logFile!.writeAsString('');
      }
    } catch (e, st) {
      debugPrint('[RegistroApp] Error limpiando archivo de log: $e\n$st');
    }
  }

  static void debug(String message, {String? tag}) {
    if (kDebugMode) {
      _log('[DEBUG]', tag, message);
    }
  }

  static void info(String message, {String? tag}) {
    if (kDebugMode) {
      _log('[INFO]', tag, message);
    }
  }

  static void warning(String message, {String? tag}) {
    _log('[WARN]', tag, message);
  }

  static void error(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log('[ERROR]', tag, message);
    if (error != null) _appendLine('   -> Error: $error');
    if (stackTrace != null && kDebugMode) {
      _appendLine('   -> Stack: ${stackTrace.toString().split('\n').take(6).join(' | ')}');
    }
  }

  static void warn(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    warning(message, tag: tag);
    if (error != null) {
      _appendLine('   -> Error: $error');
      if (stackTrace != null && kDebugMode) {
        _appendLine('   -> Stack: ${stackTrace.toString().split('\n').take(4).join(' | ')}');
      }
    }
  }

  /// Nivel CRÍTICO: Para errores no manejados que pueden causar crash
  static void critical(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log('[CRITICAL]', tag, message);
    if (error != null) _appendLine('   -> Error: $error');
    if (stackTrace != null) {
      final lines = stackTrace.toString().split('\n').take(12).join(' | ');
      if (lines.isNotEmpty) _appendLine('   -> Stack: $lines');
    }
  }

  static void _log(String level, String? tag, String message) {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    final tagStr = tag != null ? ' [$tag]' : '';
    _appendLine('$hh:$mm:$ss $level$tagStr $message');
  }

  static void _appendLine(String line) {
    if (kDebugMode) debugPrint(line);
    _buffer.add(line);
    if (_buffer.length > _maxBufferLines) {
      _buffer.removeRange(0, _buffer.length - _maxBufferLines);
    }
    _writeToFileAsync(line);
  }

  static void _writeToFileAsync(String line) {
    if (kIsWeb) return;
    Future<void>(() async {
      try {
        if (!_initFileAttempted) {
          _initFileAttempted = true;
          final dir = await getApplicationDocumentsDirectory();
          _logFile = File('${dir.path}/bipenc_debug.log');
          if (await _logFile!.exists() && await _logFile!.length() > 262144) {
            await _logFile!.writeAsString('');
          }
        }
        await _logFile?.writeAsString('$line\n', mode: FileMode.append);
      } catch (e, st) {
        debugPrint('[RegistroApp] Error escribiendo archivo de log: $e\n$st');
      }
    });
  }
}
