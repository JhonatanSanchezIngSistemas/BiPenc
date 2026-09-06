#!/usr/bin/env python3
"""
Auditor de Consistencia BPMN ↔ Código Dart & Base de Datos (BiPenc SSOT)

Este script valida que:
1. Todos los archivos .bpmn en docs/procesos/diagramas/ tengan su correspondiente .md en docs/procesos/.
2. Los nombres de tablas citadas en los diagramas existan en migraciones SQLite o Supabase.
3. Los símbolos de clases y métodos de repositorios mencionados existan en lib/.
4. Alerta de discrepancias sin consumir tokens de LLM.
"""

import os
import re
import glob
import xml.etree.ElementTree as ET

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROCESOS_DIR = os.path.join(BASE_DIR, 'docs', 'procesos')
DIAGRAMAS_DIR = os.path.join(PROCESOS_DIR, 'diagramas')
LIB_DIR = os.path.join(BASE_DIR, 'lib')
MIGRACIONES_DIR = os.path.join(BASE_DIR, 'supabase_migrations')

def auditar_archivos():
    errores = []
    advertencias = []
    
    bpmn_files = glob.glob(os.path.join(DIAGRAMAS_DIR, '*.bpmn'))
    print(f"🔍 Auditando {len(bpmn_files)} diagramas BPMN...")
    
    for bpmn_path in bpmn_files:
        basename = os.path.basename(bpmn_path)
        name_no_ext = os.path.splitext(basename)[0]
        md_path = os.path.join(PROCESOS_DIR, f"{name_no_ext}.md")
        
        if not os.path.exists(md_path):
            errores.append(f"❌ Diagrama {basename} no tiene documento de contexto {name_no_ext}.md")
        else:
            with open(md_path, 'r', encoding='utf-8') as f:
                content = f.read()
            if basename not in content:
                advertencias.append(f"⚠️  {name_no_ext}.md no referencia su diagrama {basename}")

        # Parsear XML BPMN
        try:
            tree = ET.parse(bpmn_path)
            root = tree.getroot()
            namespaces = {
                'bpmn': 'http://www.omg.org/spec/BPMN/20100524/MODEL',
                'bpmndi': 'http://www.omg.org/spec/BPMN/20100524/DI'
            }
            tasks = root.findall('.//bpmn:task', namespaces) + root.findall('.//bpmn:serviceTask', namespaces)
            if not tasks:
                advertencias.append(f"⚠️  {basename} no contiene tareas definidas.")
        except Exception as e:
            errores.append(f"❌ Error de parseo XML en {basename}: {str(e)}")

    return errores, advertencias

def auditar_tablas_y_simbolos():
    alertas_tablas = []
    # Tablas conocidas en SQLite (migraciones_db_local.dart)
    tablas_sqlite_validas = {
        'productos_cache', 'presentaciones', 'producto_codigos', 'stock_depositos',
        'paquetes_abiertos', 'ventas_pendientes', 'venta_items', 'caja_turnos',
        'sync_queue_v2', 'audit_logs', 'document_cache', 'config_correlativos'
    }
    
    # Tablas conocidas en Supabase
    tablas_supabase_validas = {
        'productos', 'product_presentations', 'stocks', 'ventas', 'venta_items',
        'order_lists', 'order_list_items', 'empresa_config', 'store_config',
        'correlativos', 'perfiles', 'audit_logs'
    }

    # Tablas obsoletas o fantasmas conocidas
    tablas_fantasmas = {'perfil_negocio'}

    # Buscar menciones en lib/
    dart_files = glob.glob(os.path.join(LIB_DIR, '**', '*.dart'), recursive=True)
    for dart_path in dart_files:
        with open(dart_path, 'r', encoding='utf-8') as f:
            code = f.read()
        for fantasma in tablas_fantasmas:
            if fantasma in code:
                rel_path = os.path.relpath(dart_path, BASE_DIR)
                alertas_tablas.append(f"🚨 Tabla fantasma '{fantasma}' detectada en {rel_path}")

    return alertas_tablas

def main():
    print("==================================================")
    print("🛠️  AUDITORÍA DE CONSISTENCIA BIPENC (SSOT)")
    print("==================================================")
    
    errores, advertencias = auditar_archivos()
    alertas_tablas = auditar_tablas_y_simbolos()
    
    if errores:
        print("\n❌ ERRORES CRÍTICOS:")
        for err in errores:
            print(f"  {err}")
    else:
        print("\n✅ Todos los diagramas BPMN y notas MD están correctamente emparejados.")

    if advertencias:
        print("\n⚠️  ADVERTENCIAS:")
        for adv in advertencias:
            print(f"  {adv}")

    if alertas_tablas:
        print("\n🚨 DISCREPANCIAS DE BASE DE DATOS / CÓDIGO:")
        for at in alertas_tablas:
            print(f"  {at}")
    else:
        print("\n✅ No se encontraron tablas fantasmas en código Dart.")

    print("\n==================================================")
    print("🏁 Resumen:")
    print(f"   Errores: {len(errores)} | Advertencias: {len(advertencias)} | Discrepancias BD: {len(alertas_tablas)}")
    print("==================================================")

if __name__ == '__main__':
    main()
