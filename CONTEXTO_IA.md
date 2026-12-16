# Contexto IA — `bipenc/` (POS Flutter)

- **Rol:** Punto de Venta (POS), facturación, caja, inventario offline-first (SQLite AES-256 + sincronización Supabase) e impresión térmica ESC/POS.
- **Repo Git propio:** `JhonatanSanchezIngSistemas/BiPenc.git`
- **Base de datos compartida:** Supabase `jazokfxovhefkclpiwnm`.

## Reglas de Comunicación y Registro
- **Instrucciones generales:** [`../INSTRUCCIONES_IA.md`](file:///home/jhonataningesis/Documentos/Proyectos/OmniRetail_Suite/INSTRUCCIONES_IA.md)
- **Único archivo de logs, hallazgos y comunicación:** [`../BITACORA_IA.md`](file:///home/jhonataningesis/Documentos/Proyectos/OmniRetail_Suite/BITACORA_IA.md)
- **Checklist maestro único:** [`../task.md`](file:///home/jhonataningesis/Documentos/Proyectos/OmniRetail_Suite/task.md)

## Comandos de Verificación
```bash
cd bipenc
flutter analyze
flutter test
```

## Rutas Clave
- Código fuente: `bipenc/lib/`
- Migraciones históricas locales: `bipenc/supabase_migrations/`
- Documentación técnica del POS: `bipenc/docs/`
- Herramientas de impresión: `bipenc/tools/impresion_pruebas/`
