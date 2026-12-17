import 'package:bipenc/base/tema.dart';
import 'package:bipenc/ui/diseno/componentes_figma.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TokensColor y TokensRadio (Figma 2:152)', () {
    test('define colores corporativos Light Mode exactos del Figma', () {
      expect(TokensColor.fondo, const Color(0xFFF5F7FB));
      expect(TokensColor.superficie, const Color(0xFFFFFFFF));
      expect(TokensColor.superficieElevada, const Color(0xFFF8FAFC));
      expect(TokensColor.borde, const Color(0xFFE2E8F0));
      expect(TokensColor.bordeFoco, const Color(0xFF001F5B));
      expect(TokensColor.primario, const Color(0xFF001F5B));
      expect(TokensColor.primarioPresionado, const Color(0xFF001540));
      expect(TokensColor.primarioContenedor, const Color(0xFFEAF0FA));
      expect(TokensColor.dorado, const Color(0xFFC89B3C));
      expect(TokensColor.doradoTexto, const Color(0xFF74541B));
      expect(TokensColor.doradoContenedor, const Color(0xFFFBF6EA));
      expect(TokensColor.exito, const Color(0xFF16A34A));
      expect(TokensColor.exitoTexto, const Color(0xFF166534));
      expect(TokensColor.exitoContenedor, const Color(0xFFDCFCE7));
      expect(TokensColor.advertencia, const Color(0xFFD97706));
      expect(TokensColor.advertenciaTexto, const Color(0xFF854D0E));
      expect(TokensColor.advertenciaContenedor, const Color(0xFFFEF3C7));
      expect(TokensColor.error, const Color(0xFFDC2626));
      expect(TokensColor.errorTexto, const Color(0xFF991B1B));
      expect(TokensColor.errorContenedor, const Color(0xFFFEE2E2));
      expect(TokensColor.info, const Color(0xFF075985));
      expect(TokensColor.infoContenedor, const Color(0xFFE0F2FE));
      expect(TokensColor.textoPrimario, const Color(0xFF0F172A));
      expect(TokensColor.textoSecundario, const Color(0xFF475569));
      expect(TokensColor.textoMuted, const Color(0xFF64748B));
    });

    test('define radios exactos xs..pildora', () {
      expect(TokensRadio.xs, const BorderRadius.all(Radius.circular(8.0)));
      expect(TokensRadio.sm, const BorderRadius.all(Radius.circular(10.0)));
      expect(TokensRadio.md, const BorderRadius.all(Radius.circular(12.0)));
      expect(TokensRadio.lg, const BorderRadius.all(Radius.circular(16.0)));
      expect(TokensRadio.xl, const BorderRadius.all(Radius.circular(24.0)));
      expect(TokensRadio.pildora, const BorderRadius.all(Radius.circular(999.0)));
    });
  });

  group('TemaApp Light Mode y compatibilidad', () {
    test('mantiene todos los alias legados apuntando a TokensColor', () {
      expect(TemaApp.primaryTeal, TokensColor.primario);
      expect(TemaApp.backgroundDark, TokensColor.fondo);
      expect(TemaApp.surfaceDark, TokensColor.superficie);
      expect(TemaApp.cardDark, TokensColor.superficieElevada);
      expect(TemaApp.errorRed, TokensColor.error);
      expect(TemaApp.darkTheme.brightness, Brightness.dark);
      expect(TemaApp.darkTheme.scaffoldBackgroundColor, const Color(0xFF0B1120));
    });

    test('configura lightTheme Material 3 corporativo completo', () {
      final tema = TemaApp.lightTheme;
      expect(tema.useMaterial3, isTrue);
      expect(tema.brightness, Brightness.light);
      expect(tema.scaffoldBackgroundColor, TokensColor.fondo);
      expect(tema.colorScheme.primary, TokensColor.primario);
      expect(tema.colorScheme.secondary, TokensColor.dorado);
      expect(tema.appBarTheme.backgroundColor, TokensColor.superficie);
      expect(tema.appBarTheme.foregroundColor, TokensColor.textoPrimario);
      expect(tema.appBarTheme.surfaceTintColor, Colors.transparent);
      expect(tema.cardTheme.color, TokensColor.superficie);
      expect(tema.navigationBarTheme.backgroundColor, TokensColor.superficie);
      expect(tema.navigationBarTheme.indicatorColor, TokensColor.primarioContenedor);
      expect(tema.inputDecorationTheme.fillColor, TokensColor.superficie);
      expect(tema.dialogTheme.backgroundColor, TokensColor.superficie);
      expect(tema.bottomSheetTheme.backgroundColor, TokensColor.superficie);
      expect(tema.dividerTheme.color, TokensColor.borde);
      expect(tema.tabBarTheme.labelColor, TokensColor.primario);
      expect(tema.floatingActionButtonTheme.backgroundColor, TokensColor.primario);
      expect(tema.floatingActionButtonTheme.foregroundColor, Colors.white);
    });
  });

  group('Componentes Figma', () {
    testWidgets('BotonFigma renderiza estilos, ejecuta tap y soporta carga', (tester) async {
      var pulsado = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                BotonFigma(
                  texto: 'Guardar',
                  estilo: EstiloBotonFigma.primario,
                  onPressed: () => pulsado = true,
                ),
                BotonFigma(
                  texto: 'Cancelar',
                  estilo: EstiloBotonFigma.secundario,
                  onPressed: () {},
                ),
                BotonFigma(
                  texto: 'Cobrar',
                  estilo: EstiloBotonFigma.cobro,
                  icono: Icons.payments_outlined,
                  onPressed: () {},
                ),
                BotonFigma(
                  texto: 'Anular',
                  estilo: EstiloBotonFigma.peligro,
                  cargando: true,
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Guardar'), findsOneWidget);
      expect(find.text('Cancelar'), findsOneWidget);
      expect(find.text('Cobrar'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.tap(find.text('Guardar'));
      expect(pulsado, isTrue);
    });

    testWidgets('EtiquetaFigma renderiza todos los tonos', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.lightTheme,
          home: Scaffold(
            body: Wrap(
              children: TonoEtiquetaFigma.values
                  .map((t) => EtiquetaFigma(texto: t.name, tono: t))
                  .toList(),
            ),
          ),
        ),
      );

      for (final tono in TonoEtiquetaFigma.values) {
        expect(find.text(tono.name), findsOneWidget);
      }
    });

    testWidgets('BadgeEstadoSunat muestra aceptado, pendiente y anulado', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.lightTheme,
          home: const Scaffold(
            body: Column(
              children: [
                BadgeEstadoSunat(estado: EstadoSunatBadge.aceptado),
                BadgeEstadoSunat(estado: EstadoSunatBadge.pendiente),
                BadgeEstadoSunat(estado: EstadoSunatBadge.anulado),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Aceptado'), findsOneWidget);
      expect(find.text('Pendiente'), findsOneWidget);
      expect(find.text('Anulado'), findsOneWidget);
    });

    testWidgets('EncabezadoHojaInferior muestra título y dispara onCerrar', (tester) async {
      var cerrado = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.lightTheme,
          home: Scaffold(
            body: EncabezadoHojaInferior(
              titulo: 'Detalle de Venta',
              onCerrar: () => cerrado = true,
            ),
          ),
        ),
      );

      expect(find.text('Detalle de Venta'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      expect(cerrado, isTrue);
    });
  });
}
