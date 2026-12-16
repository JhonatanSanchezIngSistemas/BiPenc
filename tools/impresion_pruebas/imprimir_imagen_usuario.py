#!/usr/bin/env python3
"""
Impresor genérico de imágenes (PNG, JPG, WEBP) para BIENEX E802U (80mm ESC/POS)
Conviértela a escala de grises / dither binarizado y la imprime a tamaño adecuado.
"""

import os
import sys
import argparse
from PIL import Image, ImageOps

DEVICE_PATH = "/dev/usb/lp0"

def image_to_escpos_raster(img: Image.Image) -> bytes:
    """Convierte una imagen de PIL a comandos binarios ESC/POS GS v 0 (Raster bit image)"""
    # 1. Ajustar ancho máximo a 384 píxeles (ancho imprimible estándar de 80mm a 203 DPI)
    max_width = 384
    if img.width > max_width:
        ratio = max_width / float(img.width)
        new_height = int(float(img.height) * ratio)
        img = img.resize((max_width, new_height), Image.Resampling.LANCZOS)
    
    # 2. Convertir a escala de grises y luego binarizar con Dithering para mejor calidad
    img = img.convert('L')
    # Opcional: ajustar contraste si se requiere
    img = ImageOps.autocontrast(img)
    img = img.convert('1') # Binarizado (1-bit por píxel con entramado/dither)

    width, height = img.size
    bytes_per_line = (width + 7) // 8

    # Cabecera de comando ESC/POS: GS v 0 m xL xH yL yH
    xl = bytes_per_line % 256
    xh = bytes_per_line // 256
    yl = height % 256
    yh = height // 256

    raster_header = bytes([0x1d, 0x76, 0x30, 0x00, xl, xh, yl, yh])
    raster_data = bytearray()

    for y in range(height):
        for x_byte in range(bytes_per_line):
            byte_val = 0
            for bit in range(8):
                x = x_byte * 8 + bit
                if x < width:
                    pixel = img.getpixel((x, y))
                    if pixel == 0: # 0 es negro en PIL, 1 en ESC/POS imprime punto negro
                        byte_val |= (1 << (7 - bit))
            raster_data.append(byte_val)

    return raster_header + bytes(raster_data)

def print_custom_image(image_path: str, device_path: str = DEVICE_PATH):
    if not os.path.exists(image_path):
        print(f"Error: La imagen '{image_path}' no existe.")
        sys.exit(1)

    try:
        img = Image.open(image_path)
        raster_data = image_to_escpos_raster(img)

        ESC_INIT = b'\x1b\x40'
        ALIGN_CENTER = b'\x1b\x61\x01'
        FEED_LINES = b'\x0a\x0a\x0a\x0a'
        CUT_PAPER = b'\x1d\x56\x42\x00'

        with open(device_path, 'wb') as printer:
            printer.write(ESC_INIT)
            printer.write(ALIGN_CENTER)
            printer.write(raster_data)
            printer.write(FEED_LINES)
            printer.write(CUT_PAPER)
            printer.flush()

        print(f" ¡La imagen '{image_path}' fue impresa y cortada con éxito en la BIENEX E802U!")

    except Exception as e:
        print(f" Error al procesar o imprimir la imagen: {e}")
        sys.exit(1)

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description="Imprimir cualquier imagen en BIENEX E802U")
    parser.add_argument("imagen_path", type=str, help="Ruta de la imagen (PNG, JPG, WEBP, etc.)")
    args = parser.parse_args()

    print_custom_image(args.imagen_path)
