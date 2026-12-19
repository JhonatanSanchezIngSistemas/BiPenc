import 'dart:io';

import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_identidad.dart';
import 'package:bipenc/servicios/servicio_pdf.dart';
import 'package:bipenc/servicios/servicio_seguridad.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sqflite/sqflite.dart';

/// Operaciones de E/S, seguridad y utilidades usadas por la pantalla de ajustes.
class AccionesAjustes {
  const AccionesAjustes._();

  /// Valida el PIN de administrador contra el backend con respaldo local.
  static Future<bool> validarPinAdmin(
    String pin,
    ServicioSeguridad servicioSeguridad,
  ) async {
    final remoto = await ServicioBackend.verificarPinAdmin(pin);
    if (remoto == true) {
      await servicioSeguridad.cambiarClaveAdministrador(pin);
      return true;
    }
    if (remoto == false) return false;
    return servicioSeguridad.validarAccesoAdministrador(pin);
  }

  /// Crea una copia de respaldo en frío de la base de datos SQLite local.
  ///
  /// Retorna la ruta del archivo generado, o `null` si la base local no existe.
  static Future<String?> generarBackupLocal() async {
    await _solicitarPermisosAlmacenamiento();
    final dbPath = await getDatabasesPath();
    final currentDB = File(p.join(dbPath, 'bipenc_local.db'));
    if (!await currentDB.exists()) return null;

    final dir = await _resolverDirectorioRespaldo();
    final backupPath = p.join(
      dir!.path,
      'Respaldo_BiPenc_${DateTime.now().millisecondsSinceEpoch}.db',
    );
    await currentDB.copy(backupPath);
    return backupPath;
  }

  /// Abre la galería para elegir un logo opcional para la plantilla PDF.
  static Future<String?> seleccionarLogoPdf() async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, maxWidth: 800);
    return picked?.path;
  }

  /// Genera y comparte un comprobante PDF A4 de demostración.
  static Future<void> previsualizarPdfDemo() async {
    final items = _crearItemsDemo();
    final file = await ServicioPdf.generateVentaPdf(
      items: items,
      total: items.fold<double>(0, (s, i) => s + i.subtotal),
      vendedor: 'PREVIEW',
      correlativo: 'B001-TEST',
      cliente: 'CLIENTE DEMO',
      metodoPago: 'efectivo',
      pageFormat: PdfPageFormat.a4,
    );
    await ServicioPdf.shareVentaPdf(file);
  }

  /// Ejecuta una consulta de prueba al servicio de identidad con DNI ficticio.
  ///
  /// Retorna el nombre completo si hubo respuesta, o `null` en caso contrario.
  static Future<String?> probarConsultaDni() async {
    final res = await ServicioIdentidad.consultarDni('12345678');
    return res?.nombreCompleto;
  }

  static Future<void> _solicitarPermisosAlmacenamiento() async {
    final status = await Permission.storage.request();
    // En Android 11+ (API 30+) puede requerir manageExternalStorage.
    if (!status.isGranted) {
      await Permission.manageExternalStorage.request();
    }
  }

  static Future<Directory?> _resolverDirectorioRespaldo() async {
    if (Platform.isAndroid) {
      final downloads = Directory('/storage/emulated/0/Download');
      if (await downloads.exists()) return downloads;
      return getExternalStorageDirectory();
    }
    return getDownloadsDirectory();
  }

  static List<ItemCarrito> _crearItemsDemo() {
    final pres = Presentacion(
      id: 'p1',
      skuCode: 'SKU001',
      name: 'Unidad',
      conversionFactor: 1,
      prices: [
        PuntoPrecio(type: 'NORMAL', amount: 5.5),
        PuntoPrecio(type: 'WHOLESALE', amount: 5.0),
        PuntoPrecio(type: 'SPECIAL', amount: 4.5),
      ],
    );
    final prod = Producto(
      id: 'prod1',
      skuCode: 'SKU001',
      nombre: 'Producto Demo',
      presentaciones: [pres],
      marca: 'Marca X',
      categoria: 'Categoría',
    );
    return [
      ItemCarrito(producto: prod, presentacion: pres, cantidad: 2),
      ItemCarrito(
        producto: prod.copyWith(
          id: 'prod2',
          skuCode: 'SKU002',
          nombre: 'Producto B',
        ),
        presentacion: pres.copyWith(id: 'p2', skuCode: 'SKU002'),
        cantidad: 1,
        manualPriceOverride: 7.0,
      ),
    ];
  }
}
