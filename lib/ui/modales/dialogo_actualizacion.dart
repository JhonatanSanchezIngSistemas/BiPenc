import 'dart:io';

import 'package:flutter/material.dart';

import '../../servicios/servicio_actualizacion.dart';
import '../../utilidades/registro_app.dart';

/// Diálogo modal de actualización OTA con progreso real, verificación SHA-256
/// y bloqueo estricto cuando la versión es obligatoria.
class DialogoActualizacion extends StatefulWidget {
  final InfoActualizacion info;
  final ServicioActualizacion? servicio;

  /// Crea el diálogo de actualización para [info].
  const DialogoActualizacion({
    super.key,
    required this.info,
    this.servicio,
  });

  @override
  State<DialogoActualizacion> createState() => _DialogoActualizacionState();
}

class _DialogoActualizacionState extends State<DialogoActualizacion> {
  late final ServicioActualizacion _updateService;
  late final ValidacionActualizacion _validation;

  double _progress = 0;
  String _status = '';
  bool _isDownloading = false;
  bool _hasError = false;
  File? _verifiedApk;

  @override
  void initState() {
    super.initState();
    _updateService = widget.servicio ?? ServicioActualizacion();
    _validation = _updateService.validateUpdate(widget.info);
  }

  Future<void> _startDownloadAndInstall() async {
    if (!_canStartUpdate()) return;

    setState(() {
      _isDownloading = true;
      _hasError = false;
      _progress = 0;
      _status = 'Descargando actualización...';
    });

    try {
      final apkFile = await _obtainVerifiedApk();
      if (!mounted) return;
      setState(() {
        _progress = 1.0;
        _status = 'Abriendo instalador de Android...';
      });
      await _launchNativeInstaller(apkFile);
    } on OtaIntegrityException catch (e, st) {
      RegistroApp.error(
        'Fallo de integridad OTA en diálogo de actualización',
        tag: 'OTA_UI',
        error: e,
        stackTrace: st,
      );
      _verifiedApk = null;
      _setErrorState(e.message);
    } on OtaDownloadException catch (e, st) {
      RegistroApp.error(
        'Fallo de descarga OTA en diálogo de actualización',
        tag: 'OTA_UI',
        error: e,
        stackTrace: st,
      );
      _setErrorState(e.message);
    } on OtaInstallException catch (e, st) {
      RegistroApp.error(
        'Fallo de instalación OTA en diálogo de actualización',
        tag: 'OTA_UI',
        error: e,
        stackTrace: st,
      );
      _setErrorState(e.message);
    } catch (e, st) {
      RegistroApp.error(
        'Error inesperado durante actualización OTA',
        tag: 'OTA_UI',
        error: e,
        stackTrace: st,
      );
      _setErrorState('Error inesperado durante la actualización: $e');
    }
  }

  bool _canStartUpdate() {
    if (!_updateService.otaEnabled) {
      _setErrorState('Actualizaciones OTA deshabilitadas.');
      return false;
    }
    if (_updateService.strictVerification && !_validation.isValid) {
      _setErrorState(_validation.errors.join(' | '));
      return false;
    }
    if (_validation.uri == null) {
      _setErrorState('URL de actualización no válida.');
      return false;
    }
    return true;
  }

  Future<File> _obtainVerifiedApk() async {
    final cached = _verifiedApk;
    if (cached != null && await cached.exists()) {
      if (_validation.sha256 != null) {
        if (mounted) setState(() => _status = 'Verificando integridad SHA-256...');
        await _updateService.verifyApkSha256(
          file: cached,
          expectedSha256: _validation.sha256!,
        );
      }
      return cached;
    }

    final apk = await _updateService.downloadAndVerifyApk(
      uri: _validation.uri!,
      expectedSha256: _validation.sha256,
      onProgress: (value) {
        if (!mounted) return;
        setState(() {
          _progress = value;
          _status = value >= 1.0
              ? 'Verificando integridad SHA-256...'
              : 'Descargando actualización...';
        });
      },
    );
    _verifiedApk = apk;
    return apk;
  }

  Future<void> _launchNativeInstaller(File apkFile) async {
    final resultado = await _updateService.installVerifiedApk(apkFile);
    if (!mounted) return;
    setState(() {
      _isDownloading = false;
      if (resultado == ResultadoInstalacionOta.permisoRequerido) {
        _hasError = true;
        _status =
            'Habilita "Instalar apps desconocidas" para BiPenc y vuelve a tocar Instalar.';
      } else {
        _hasError = false;
        _status = 'Instalador abierto. Confirma la actualización en Android.';
      }
    });
  }

  void _setErrorState(String message) {
    if (!mounted) return;
    setState(() {
      _isDownloading = false;
      _hasError = true;
      _status = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isObligatory = widget.info.obligatoria;
    final hasValidationErrors = !_validation.isValid;
    final canInstall = !(hasValidationErrors && _updateService.strictVerification);

    return PopScope(
      canPop: !isObligatory && !_isDownloading,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: _buildTitle(isObligatory),
        content: _buildContent(isObligatory, hasValidationErrors),
        actions: _buildActions(isObligatory, canInstall),
      ),
    );
  }

  Widget _buildTitle(bool isObligatory) {
    return Row(
      children: [
        Icon(
          isObligatory ? Icons.security_update_warning : Icons.system_update,
          color: isObligatory ? Colors.redAccent : Colors.blueAccent,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            isObligatory ? 'Actualización obligatoria' : 'Nueva actualización',
          ),
        ),
      ],
    );
  }

  Widget _buildContent(bool isObligatory, bool hasValidationErrors) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Versión: ${widget.info.etiquetaVersion}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        if (isObligatory) ...[
          const SizedBox(height: 8),
          const Text(
            'Debes completar esta actualización para continuar usando el POS.',
            style: TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 10),
        Text(widget.info.changelog),
        if (hasValidationErrors) ...[
          const SizedBox(height: 10),
          Text(
            'Verificación OTA fallida: ${_validation.errors.join(' | ')}',
            style: const TextStyle(color: Colors.redAccent, fontSize: 12),
          ),
        ],
        if (_isDownloading) ...[
          const SizedBox(height: 20),
          LinearProgressIndicator(
            value: _progress > 0 ? _progress : null,
            backgroundColor: Colors.grey[200],
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.green),
          ),
          const SizedBox(height: 10),
          Center(child: Text('$_status (${(_progress * 100).round()}%)')),
        ] else if (_status.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            _status,
            style: TextStyle(
              color: _hasError ? Colors.redAccent : Colors.green,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _buildActions(bool isObligatory, bool canInstall) {
    if (_isDownloading) return const [];
    return [
      if (!isObligatory)
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('MÁS TARDE'),
        ),
      ElevatedButton(
        onPressed: canInstall ? _startDownloadAndInstall : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: isObligatory ? Colors.redAccent : Colors.blueAccent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: Text(_verifiedApk != null ? 'Abrir instalador' : 'Instalar'),
      ),
    ];
  }
}
