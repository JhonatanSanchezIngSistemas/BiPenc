import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Pantalla inicial de arranque de BiPenc POS.
///
/// Muestra la identidad corporativa y redirige a `/login` tras 900ms.
class PantallaArranque extends StatefulWidget {
  const PantallaArranque({super.key});

  @override
  State<PantallaArranque> createState() => _PantallaArranqueState();
}

class _PantallaArranqueState extends State<PantallaArranque> {
  String _version = 'v1.1.0';

  @override
  void initState() {
    super.initState();
    _cargarVersion();
    _programarRedireccion();
  }

  Future<void> _cargarVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted || info.version.isEmpty) return;
      setState(() => _version = 'v${info.version}');
    } catch (e) {
      // Mantiene el fallback v1.1.0 si la plataforma no expone PackageInfo.
      RegistroApp.debug(
        'PackageInfo no disponible en arranque: $e',
        tag: 'ARRANQUE',
      );
    }
  }

  void _programarRedireccion() {
    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      context.go('/login');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TokensColor.superficie,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: Center(child: _construirContenidoCentral())),
            _construirPillVersion(),
          ],
        ),
      ),
    );
  }

  Widget _construirContenidoCentral() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'OMNIRETAIL SUITE',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: TokensColor.doradoTexto,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        _construirLogo(),
        const SizedBox(height: 20),
        const Text(
          'BiPenc POS',
          style: TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.w700,
            color: TokensColor.primario,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Exclusividades Jean Claudio',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: TokensColor.textoSecundario,
          ),
        ),
        const SizedBox(height: 24),
        _construirBarraProgreso(),
      ],
    );
  }

  Widget _construirLogo() {
    return Container(
      width: 96,
      height: 96,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: TokensColor.superficie,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: TokensColor.borde),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.asset('assets/logo/logo.png', fit: BoxFit.contain),
      ),
    );
  }

  Widget _construirBarraProgreso() {
    return SizedBox(
      width: 120,
      height: 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: const LinearProgressIndicator(
          backgroundColor: TokensColor.primarioContenedor,
          valueColor: AlwaysStoppedAnimation<Color>(TokensColor.dorado),
        ),
      ),
    );
  }

  Widget _construirPillVersion() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: TokensColor.fondo,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          _version,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: TokensColor.textoSecundario,
          ),
        ),
      ),
    );
  }
}
