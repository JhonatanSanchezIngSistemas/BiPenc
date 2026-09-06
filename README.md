# 💎 BiPenc Diamond Edition — Enterprise POS, OCR & Offline-First Ecosystem

<div align="center">
  <img src="https://raw.githubusercontent.com/username/bipenc/main/assets/readme_hero.png" alt="BiPenc Hero" width="800"/>
  <br/>
  <p align="center">
    <b>Sistema Integral de Punto de Venta (POS), Facturación Comercial, Digitalización OCR y Sincronización Híbrida Offline-First</b>
    <br/>
    <i>"La evolución definitiva en control de inventarios, fraccionamiento de empaques y automatización comercial para comercios minoristas y librerías."</i>
  </p>
</div>

---

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.22+-blue.svg?style=for-the-badge&logo=flutter" alt="Flutter"/>
  <img src="https://img.shields.io/badge/Dart-3.4+-0175C2.svg?style=for-the-badge&logo=dart" alt="Dart"/>
  <img src="https://img.shields.io/badge/Supabase-PostgreSQL_15-3ECF8E.svg?style=for-the-badge&logo=supabase" alt="Supabase"/>
  <img src="https://img.shields.io/badge/SQLite-AES--256_Encrypted-003B57.svg?style=for-the-badge&logo=sqlite" alt="SQLite"/>
  <img src="https://img.shields.io/badge/ML_Kit-On--Device_OCR-4285F4.svg?style=for-the-badge&logo=google" alt="MLKit"/>
  <img src="https://img.shields.io/badge/Security-RBAC_%26_Blind_Index-FFD700.svg?style=for-the-badge" alt="Security"/>
</p>

---

## 📑 Tabla de Contenidos

1. [Visión General y Propósito del Sistema](#-visión-general-y-propósito-del-sistema)
2. [Pilares de Ingeniería y Arquitectura](#-pilares-de-ingeniería-y-arquitectura)
3. [Mapa de Arquitectura y Flujos End-to-End](#-mapa-de-arquitectura-y-flujos-end-to-end)
4. [Catálogo de Módulos y Esqueleto del Proyecto](#-catálogo-de-módulos-y-esqueleto-del-proyecto)
5. [Motor Offline-First y Patrón Waterfall](#-motor-offline-first-y-patrón-waterfall)
6. [Fraccionamiento de Inventario y Lógica Fiscal](#-fraccionamiento-de-inventario-y-lógica-fiscal)
7. [Digitalización de Pedidos por Imagen y OCR (Google ML Kit)](#-digitalización-de-pedidos-por-imagen-y-ocr-google-ml-kit)
8. [Criptoseguridad, Privacidad y Gobernanza RBAC](#-criptoseguridad-privacidad-y-gobernanza-rbac)
9. [Soporte de Hardware, Periféricos y Multidispositivo](#-soporte-de-hardware-periféricos-y-multidispositivo)
10. [Integración de Pasarelas de Pago y Medios Digitales](#-integración-de-pasarelas-de-pago-y-medios-digitales)
11. [Guía de Instalación, Configuración y Despliegue](#-guía-de-instalación-configuración-y-despliegue)
12. [Infraestructura, Capacidad de Carga y Costos Operativos](#-infraestructura-capacidad-de-carga-y-costos-operativos)
13. [Calidad de Código, Pruebas y Certificación](#-calidad-de-código-pruebas-y-certificación)
14. [Licencia y Autoría](#-licencia-y-autoría)

---

## 🚀 Visión General y Propósito del Sistema

**BiPenc Diamond Edition** es una solución de Punto de Venta (POS) empresarial creada para resolver la brecha entre el comercio físico tradicional y la gestión digitalizada en tiempo real. 

Diseñado específicamente para negocios con alta rotación de inventario, presentaciones compuestas (unidades, cajas, paquetes) y recepción de pedidos manuscritos en papel, BiPenc garantiza operatividad **100% ininterrumpida** incluso ante caídas totales de conectividad a internet, sincronizando automáticamente todas las transacciones tan pronto se restablece la red.

### Capacidades Clave:
* **Caja Rápida POS Atómica:** Procesa cobros en menos de 3 segundos con teclado físico, pantalla táctil o lectores de códigos de barra USB/Bluetooth.
* **Inteligencia Visual (OCR On-Device):** Captura listas manuscritas de compras mediante la cámara, ejecuta filtros de visión por computador y empareja ítems con el catálogo automáticamente.
* **Inventario con Fraccionamiento Dinámico:** Si se vende una unidad de un producto sin stock suelto pero con stock en caja (ej. 1 caja = 12 unidades), el sistema desempaca automáticamente 1 caja y actualiza los saldos.
* **Comprobantes Tributarios y Fiscales:** Cálculo estricto de IGV (18%), operaciones gravadas, exoneradas e inafectas, con emisión de tickets en formato térmico ESC/POS (58mm / 80mm) y PDF vectorial.
* **Criptografía de Grado Financiero:** Almacenamiento local SQLite protegido con cifrado AES-256-CBC, hashes PBKDF2/BCrypt para autenticación y blind indexes HMAC para búsquedas seguras de PII (DNI/RUC).

---

## 🏛️ Pilares de Ingeniería y Arquitectura

El sistema está construido siguiendo los principios de **Clean Architecture**, **SOLID** y el estándar de calidad de software **ISO/IEC 25010**:

1. **Desacoplamiento Estricto (Separación de Capas):** La capa de presentación (UI) jamás interactúa directamente con la base de datos; se comunica exclusivamente a través de Proveedores (`ChangeNotifier`) y Repositorios tipados.
2. **Offline-First Nativo:** Todas las operaciones transaccionales (ventas, arqueos, descuentos de inventario) se confirman primero en la base de datos local SQLite (`ACID`). Posteriormente, el trabajador de sincronización en segundo plano reconcilia el estado con Supabase.
3. **Idempotencia y Atomicidad Remota:** Las ventas en la nube se persisten mediante funciones RPC de PostgreSQL (`insert_venta_with_items`) con bloqueo transaccional (`FOR UPDATE`), evitando duplicidades de correlativos o ventas incompletas.
4. **Resiliencia ante Fallas (Patrón Waterfall):** Reintentos automáticos con retroceso exponencial (*exponential backoff*), degradación elegante y colas de sincronización persistentes (`sync_queue_v2`).

---

## 🗺️ Mapa de Arquitectura y Flujos End-to-End

```
┌────────────────────────────────────────────────────────────────────────┐
│                          CAPA DE PRESENTACIÓN (UI)                     │
│   PantallaCaja │ PantallaInventario │ PantallaPedidos │ AdminDashboard │
│   (Diseño Adaptativo Móvil <850px / Split-View Desktop >=850px)        │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   │ Eventos de Usuario
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│                       GESTORES DE ESTADO (Providers)                   │
│       ProveedorCaja       │       GestorSesion      │   ServicioSesion │
└─────────────────┬───────────────────────────────────┬──────────────────┘
                  │                                   │
      (Transacción Inmediata ACID)            (Consultas / Sincronización)
                  ▼                                   ▼
┌──────────────────────────────────┐ ┌───────────────────────────────────┐
│     CAPA LOCAL (Offline-First)   │ │    CAPA SERVICIOS & BACKEND       │
│  ServicioDbLocal                 │ │  ServicioBackend / ServicioSupabase│
│  ├─ RepositorioVentasLocal       │ │  ├─ SupabaseVentas (RPCs)         │
│  ├─ RepositorioProductosLocal    │ │  ├─ SupabaseProductos            │
│  ├─ RepositorioConfigLocal       │ │  ├─ SupabaseSincronizacion        │
│  ├─ RepositorioCajaLocal         │ │  ├─ ServicioPedidos (OCR / Foto)  │
│  ├─ RepositorioSyncLocal (Queue) │ │  └─ ServicioActualizacion (OTA)   │
│  └─ SQLite (AES-256 / HMAC)      │ │                                   │
└─────────────────┬────────────────┘ └─────────────────┬─────────────────┘
                  │                                    │
                  └────────────► SYNC WORKER ◄─────────┘
                       (supabase_sincronizacion)
                                   │
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│                        BACKEND EN LA NUBE (Supabase)                   │
│  • PostgreSQL 15 + RLS (ventas, venta_items, productos, perfiles)      │
│  • Funciones RPC atómicas (insert_venta_with_items, reset_ventas)      │
│  • Storage Buckets ('pedidos', 'productos', 'avatars')                 │
│  • Edge Functions ('admin_invitar_usuario')                            │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 📦 Catálogo de Módulos y Esqueleto del Proyecto

```text
BiPenc/
├── android/                         # Configuración nativa Android y permisos de hardware
├── assets/                          # Logotipos vectoriales, imágenes y tipografías
├── docs/                            # Documentación técnica, directivas y análisis
│   ├── analisis_2026_09_01.md       # Auditoría integral de arquitectura y estado
│   ├── auditoria_arquitectura_modulos.md # Desglose por módulos y normativas ISO
│   ├── glosario.md                  # Diccionario de datos y términos fiscales
│   └── tareas_por_hacer.md          # Backlog de desarrollo
├── lib/                             # Código fuente en Flutter / Dart 3
│   ├── base/                        # Tokens visuales y configuración fundamental
│   │   ├── tema.dart                # Sistema de diseño Obsidian Dark & Glassmorphism
│   │   ├── llaves.dart              # Claves globales de navegación desacoplada
│   │   └── constantes/              # Enums maestros (Categorías, Estados, Empaques)
│   ├── datos/                       # Dominio y Lógica Pura
│   │   ├── logica/                  # Calculador fiscal SUNAT (IGV 18%) y lógica carrito
│   │   └── modelos/                 # Entidades inmutables (Producto, Venta, Pedido, Perfil)
│   ├── modulos/                     # Vistas y pantallas agrupadas por dominio
│   │   ├── administracion/          # Tablero de control, balance, usuarios y RBAC
│   │   ├── ajustes/                 # Configuración de impresoras térmicas y perfil
│   │   ├── arranque/                # Splash screen y chequeo de entorno
│   │   ├── autenticacion/           # Inicio de sesión y validación de PIN
│   │   ├── caja/                    # Punto de Venta POS (Escáner, Carrito, Cobro)
│   │   ├── configuracion/           # Parámetros fiscales de empresa (RUC, Razón Social)
│   │   ├── inicio/                  # Dashboard con métricas comerciales rápidas
│   │   ├── inventario/              # Catálogo, fraccionamiento y códigos de barra
│   │   └── pedidos/                 # Gestión de listas manuscritas y OCR
│   ├── servicios/                   # Capa de Infraestructura, Red y Hardware
│   │   ├── db_local/                # SQLite local, migraciones y repositorios
│   │   ├── impresion/               # Drivers térmicos ESC/POS (58mm / 80mm)
│   │   ├── supabase/                # Clientes API Supabase (Ventas, Sync, Auth)
│   │   ├── servicio_cifrado.dart    # Motor criptográfico AES-256-CBC y HMAC
│   │   ├── servicio_mlkit.dart      # OCR y extracción de texto local con Google ML Kit
│   │   ├── servicio_pdf.dart        # Generador vectorial de comprobantes y reportes
│   │   └── servicio_procesamiento_imagen.dart # Binarización adaptativa y realce
│   ├── ui/                          # Componentes reutilizables, Layout y Modales
│   └── utilidades/                  # Utilidades transversales y logger estructurado
├── supabase_migrations/             # 26 Migraciones SQL versionadas (DDL, RLS, Triggers)
│   ├── 001_rls_and_policies.sql     # Políticas RLS base
│   ├── 021_insert_venta_with_items_rpc.sql # Inserción atómica y descuento de stock
│   ├── 025_security_hardening.sql   # Prevención de escalamiento de rol y protección RPC
│   ├── 026_missing_schema_objects.sql # Tablas OTA (app_versions), correlativos y buckets
│   ├── apply_all.sql                # Script maestro de despliegue
│   └── rollback_all.sql             # Script de reversión integral
└── test/                            # Batería completa de 94 tests unitarios y de integración
```

---

## ⚡ Motor Offline-First y Patrón Waterfall

BiPenc garantiza disponibilidad continua mediante un flujo en cascada:

```
[ Usuario Presiona COBRAR ]
             │
             ▼
[ 1. Transacción SQLite Local (ACID) ]
  • Descuenta stock local con fraccionamiento
  • Asigna número correlativo atómico
  • Guarda comprobante y encola en sync_queue_v2
             │
             ▼
[ 2. Emisión Inmediata de Comprobante ]
  • Impresión térmica física (ESC/POS) o PDF
             │
             ▼
[ 3. Intento en Cascada hacia Supabase (Waterfall) ]
  ├──► ¿Hay Internet? ──► SÍ ──► Ejecuta RPC `insert_venta_with_items`
  │                              • Marca venta como SINCRONIZADA
  │
  └──► NO / Error de Red ──────► Permanece en cola local SQLite
                                 • Sync Worker reintenta automáticamente en segundo plano
```

---

## 📦 Fraccionamiento de Inventario y Lógica Fiscal

### Fraccionamiento Automático de Empaques
Si un comercio vende lápices en cajas de 12 unidades y por unidad suelta:
* El producto principal contiene su `stock` en unidades mínimas.
* Las presentaciones definen el factor multiplicador (ej. `Caja = 12 unidades`).
* Al vender 1 unidad suelta cuando el stock suelto es 0 pero hay cajas disponibles, el sistema ejecuta una transacción atómica local que descuenta las unidades correspondientes sin bloquear la venta.

### Lógica Fiscal Oficial (SUNAT Perú)
El módulo `CalculadorFiscal` centraliza todas las fórmulas tributarias:
* **Base Imponible (Operación Gravada):** $\text{Subtotal} = \frac{\text{Total}}{1 + \text{IGV}} = \frac{\text{Total}}{1.18}$
* **Impuesto General a las Ventas:** $\text{IGV} = \text{Total} - \text{Subtotal}$
* **Redondeo Bancario:** Redondeo aritmético estricto a 2 decimales según directivas tributarias.

---

## 📷 Digitalización de Pedidos por Imagen y OCR (Google ML Kit)

El módulo de pedidos elimina el cuello de botella de transcribir listas escolares o cotizaciones en papel:

1. **Captura y Preprocesamiento:** La cámara captura la lista física; el pipeline gráfico aplica filtros de escala de grises, contraste adaptativo y binarización Otsu para resaltar trazos tenues de lápiz o lapicero.
2. **Extracción Textual On-Device:** Google ML Kit procesa la imagen directamente en el procesador del dispositivo (cero consumo de APIs externas pagadas, latencia < 300 ms).
3. **Emparejamiento Inteligente:** Algoritmo de similitud de cadenas (*fuzzy search*) que compara cada renglón extraído contra el catálogo local SQLite y precarga los productos en el carrito de compras.

---

## 🛡️ Criptoseguridad, Privacidad y Gobernanza RBAC

* **Cifrado de Datos Personales (PII):** Los números de documento (DNI/RUC) y nombres de clientes se cifran en reposo con **AES-256-CBC** utilizando llaves derivadas con PBKDF2 almacenadas en el hardware seguro del dispositivo (`KeyStore` en Android / `Secret Service` en Linux).
* **Búsquedas Indexadas Ciegas (Blind Index):** Para buscar comprobantes por DNI sin descifrar toda la base de datos, se almacena un hash criptográfico **HMAC-SHA256** determinista.
* **Control de Acceso Basado en Roles (RBAC):**
  * `ADMIN`: Acceso total a precios, margen mínimo, reset de ventas, métricas financieras y gestión de usuarios.
  * `CAJERO` / `VENTAS`: Operación de caja, cobros, anulación con motivo y emisión de comprobantes.
  * `OPERARIO`: Registro de pedidos, escaneo y consulta de catálogo.
* **Protección RLS en Base de Datos:** Políticas en PostgreSQL que impiden que cualquier usuario modifique su propio rol o consulte información de otros comercios.

---

## 💻 Soporte de Hardware, Periféricos y Multidispositivo

BiPenc se adapta automáticamente a cualquier factor de forma:

| Dispositivo | Resolución | Layout BiPenc | Periféricos Típicos |
|---|---|---|---|
| **Laptop / Desktop (Linux / Windows)** | $\ge 900\text{ px}$ | **Split-View POS:** Barra lateral permanente, Catálogo a la izquierda y Carrito/Cobro a la derecha. | Lector de código de barras USB (modo HID), Impresora térmica USB/Red 80mm. |
| **Tablet Android (10" a 12")** | $800 - 1200\text{ px}$ | **Layout Táctil Optimizado:** Botones de cobro ampliados, teclado numérico táctil en pantalla. | Impresora térmica Bluetooth 58/80mm, Lector Bluetooth 2D. |
| **Smartphone Android** | $< 800\text{ px}$ | **Modo Compacto con Drawer:** Escaneo por cámara integrada (modo ráfaga) y menú deslizante. | Impresora térmica Bluetooth de cinturón (58mm). |

---

## 💳 Integración de Pasarelas de Pago y Medios Digitales

BiPenc soporta métodos de cobro híbridos:

1. **Efectivo con Cálculo de Cambio:** Validación automática de monto recibido y cálculo de vuelto.
2. **Yape / Plin con Código QR Dinámico:** Generación de estándar EMVCo con el monto exacto y correlativo de la venta para confirmación rápida.
3. **Tarjetas de Débito / Crédito (Smart POS):** Integración app-to-app mediante intents nativos para terminales Android Izipay, Niubiz o Sunmi.
4. **Pasarelas en Línea (E-commerce / Links de Pago):** Soporte de webhooks para Culqi, Niubiz PagoWeb y Stripe mediante Supabase Edge Functions.

---

## 🔧 Guía de Instalación, Configuración y Despliegue

### Requisitos Previos:
* Flutter SDK $\ge 3.22.0$ y Dart $\ge 3.4.0$
* Proyecto en Supabase (PostgreSQL 15) o instancia local Supabase CLI

### 1. Clonar y Configurar Entorno:
```bash
git clone https://github.com/tu-usuario/bipenc.git
cd bipenc
```

Crear el archivo `.env` en la raíz del proyecto:
```env
SUPABASE_URL=https://tu-proyecto.supabase.co
SUPABASE_ANON_KEY=tu_clave_anonima_publica
OTA_ENABLED=true
OTA_STRICT=false
```

### 2. Desplegar Migraciones en Supabase:
Ejecutar el script maestro en el SQL Editor de Supabase:
```bash
# Aplicar todas las migraciones (001 a 026)
\i supabase_migrations/apply_all.sql
```

### 3. Instalar Dependencias y Ejecutar:
```bash
flutter pub get

# Ejecutar en Linux Desktop
flutter run -d linux

# Ejecutar en Android (dispositivo físico o emulador)
flutter run -d [device_id]
```

### 4. Compilación para Producción:
```bash
# Para Linux Desktop
flutter build linux --release

# Para Android (APK universal o App Bundle)
flutter build apk --release
flutter build appbundle --release
```

---

## 💰 Infraestructura, Capacidad de Carga y Costos Operativos

| Concepto | Nivel Gratuito (1 Caja) | Producción Estándar (1-3 Cajas) | Cadena Multi-Tienda |
|---|---|---|---|
| **Base de Datos (Supabase)** | **$0 / mes** (500 MB DB, 50k usuarios) | **$25 USD / mes** (Pro Plan: 8 GB DB, backups diarios) | **$25 - $60 USD / mes** |
| **OCR & Visión (ML Kit)** | **$0 / mes** (Ejecución local en chip del dispositivo) | **$0 / mes** | **$0 / mes** |
| **Almacenamiento de Fotos** | **$0 / mes** (1 GB incluido) | Incluido en Pro ($0.021/GB extra) | ~$5 USD / mes |
| **Actualizaciones OTA / Web** | **$0 / mes** (Vercel / GitHub Releases) | **$0 / mes** | ~$10 USD / mes |
| **Total Mensual Estimado** | **$0 USD / mes** | **~$25 USD / mes** | **~$40 - $75 USD / mes** |

---

## 🧪 Calidad de Código, Pruebas y Certificación

El proyecto cuenta con un pipeline de calidad automatizado y cobertura de pruebas:

* **Análisis Estático:** `flutter analyze` $\rightarrow$ **0 errores, 0 advertencias**.
* **Suite de Pruebas Unitarias e Integración:** `flutter test` $\rightarrow$ **94 / 94 tests aprobados (100% de éxito)**.
* **Cobertura de Pruebas:**
  * Motor criptográfico (`servicio_cifrado_test.dart`)
  * Persistencia local y transacciones ACID (`db_local_integracion_test.dart`)
  * Calculador fiscal SUNAT (`calculador_fiscal_test.dart`)
  * Drivers de formato e impresión ESC/POS (`servicio_impresion_texto_test.dart`)
  * Resiliencia y worker de sincronización (`servicio_sincronizacion_test.dart`)
  * Renderizado de interfaz táctil y adaptativa (`pantalla_caja_widget_test.dart`)

---

## 📜 Licencia y Autoría

Desarrollado con estándares de ingeniería de software por **Jhonatan Sanchez**  
*Ingeniero de Sistemas & Arquitecto de Software*  
**BiPenc Diamond Edition** © 2026. Todos los derechos reservados.
