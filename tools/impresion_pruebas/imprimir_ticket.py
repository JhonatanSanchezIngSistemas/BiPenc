#!/usr/bin/env python3
"""
Script de Impresión Térmica para BUENEX POS E802B (80mm - ESC/POS)
Soporta texto normal, negrita, centrado, alineación y corte automático de papel.
"""

import os
import sys
import argparse

DEVICE_PATH = "/dev/usb/lp0"

# Comandos ESC/POS estándar
ESC_INIT = b'\x1b\x40'          # Inicializar impresora
TXT_BOLD_ON = b'\x1b\x45\x01'   # Activar Negrita
TXT_BOLD_OFF = b'\x1b\x45\x00'  # Desactivar Negrita
ALIGN_LEFT = b'\x1b\x61\x00'    # Alineación Izquierda
ALIGN_CENTER = b'\x1b\x61\x01'  # Alineación Centro
ALIGN_RIGHT = b'\x1b\x61\x02'   # Alineación Derecha
DOUBLE_HEIGHT = b'\x1b\x21\x10'  # Tamaño doble alto
NORMAL_SIZE = b'\x1b\x21\x00'    # Tamaño normal
CUT_PAPER = b'\x1d\x56\x42\x00'  # Corte completo GS V B 0
FEED_LINES = b'\x0a\x0a\x0a\x0a' # Avance de 4 líneas antes de cortar

def print_receipt(text_to_print: str, device_path: str = DEVICE_PATH):
    if not os.path.exists(device_path):
        print(f"Error: Dispositivo {device_path} no encontrado.")
        print("Verifica que la impresora esté encendida y conectada vía USB.")
        sys.exit(1)

    try:
        with open(device_path, 'wb') as printer:
            # 1. Inicializar
            printer.write(ESC_INIT)
            
            # 2. Encabezado centrado
            printer.write(ALIGN_CENTER)
            printer.write(TXT_BOLD_ON)
            printer.write(DOUBLE_HEIGHT)
            printer.write("BIENEX E802U - TICKET\n".encode('latin-1', errors='replace'))
            printer.write(NORMAL_SIZE)
            printer.write(TXT_BOLD_OFF)
            printer.write("------------------------------------------------\n".encode('latin-1'))
            
            # 3. Contenido del mensaje enviado por el usuario
            printer.write(ALIGN_LEFT)
            printer.write(f"{text_to_print}\n".encode('latin-1', errors='replace'))
            
            # 4. Pie de página y corte
            printer.write("------------------------------------------------\n".encode('latin-1'))
            printer.write(ALIGN_CENTER)
            printer.write("Gracias por su preferencia!\n".encode('latin-1'))
            
            # 5. Avance de papel y comando de corte
            printer.write(FEED_LINES)
            printer.write(CUT_PAPER)
            printer.flush()

        print(" Mensaje enviado a la impresora correctamente.")
    except PermissionError:
        print(f" Error de permisos al acceder a {device_path}.")
        print("Ejecuta en tu terminal para obtener permisos sin sudo:")
        print("  sudo usermod -aG lp $USER && sudo chmod 666 /dev/usb/lp0")
        sys.exit(1)
    except Exception as e:
        print(f" Error al imprimir: {e}")
        sys.exit(1)

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description="Imprimir mensaje en BUENEX POS E802B")
    parser.add_argument("mensaje", type=str, nargs='?', default="Hola, esta es una prueba de impresion desde script.", help="Texto a imprimir")
    args = parser.parse_args()

    print_receipt(args.mensaje)
