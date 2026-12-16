import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bipenc/ui/comun/adaptabilidad.dart';

void main() {
  group('Adaptabilidad y Puntos de Quiebre', () {
    testWidgets('LayoutAdaptativo renderiza móvil cuando ancho < 600',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayoutAdaptativo(
              movil: (_) => const Text('VISTA_MOVIL'),
              tablet: (_) => const Text('VISTA_TABLET'),
              escritorio: (_) => const Text('VISTA_ESCRITORIO'),
            ),
          ),
        ),
      );

      expect(find.text('VISTA_MOVIL'), findsOneWidget);
      expect(find.text('VISTA_TABLET'), findsNothing);
      expect(find.text('VISTA_ESCRITORIO'), findsNothing);
    });

    testWidgets('LayoutAdaptativo renderiza tablet cuando 600 <= ancho < 900',
        (tester) async {
      tester.view.physicalSize = const Size(768, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayoutAdaptativo(
              movil: (_) => const Text('VISTA_MOVIL'),
              tablet: (_) => const Text('VISTA_TABLET'),
              escritorio: (_) => const Text('VISTA_ESCRITORIO'),
            ),
          ),
        ),
      );

      expect(find.text('VISTA_TABLET'), findsOneWidget);
      expect(find.text('VISTA_MOVIL'), findsNothing);
    });

    testWidgets('LayoutAdaptativo renderiza escritorio cuando ancho >= 900',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayoutAdaptativo(
              movil: (_) => const Text('VISTA_MOVIL'),
              tablet: (_) => const Text('VISTA_TABLET'),
              escritorio: (_) => const Text('VISTA_ESCRITORIO'),
            ),
          ),
        ),
      );

      expect(find.text('VISTA_ESCRITORIO'), findsOneWidget);
      expect(find.text('VISTA_MOVIL'), findsNothing);
    });
  });
}
