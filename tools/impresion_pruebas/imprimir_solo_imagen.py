#!/usr/bin/env python3
"""
Impresor de Solo Imagen (Sin textos ni encabezados) para BIENEX E802U (80mm)
"""

import os
import sys
import argparse
from PIL import Image, ImageEnhance, ImageOps

DEVICE_PATH = "/dev/usb/lp0"

def process_image_only(img: Image.Image, width: int = 512) -> bytes:
    # 1. Ajustar a 512px de ancho (100% del papel de 80mm)
    ratio = width / float(img.width)
    height = int(float(img.height) * ratio)
    img = img.resize((width, height), Image.Resampling.LANCZOS)
    
    # 2. Escala de grises + contraste y nitidez
    img = img.convert('L')
    img = ImageOps.autocontrast(img, cutoff=(1, 1))
    
    sharpener = ImageEnhance.Sharpness(img)
    img = sharpener.enhance(1.8)
    
    contraster = ImageEnhance.Contrast(img)
    img = contraster.enhance(1.5)
    
    # 3. Dithering Floyd-Steinberg
    img = img.convert('1', dither=Image.Dither.FLOYDSTEINBERG)

    # 4. Convertir a binario ESC/POS GS v 0
    w, h = img.size
    bytes_per_line = (w + 7) // 8

    xl = bytes_per_line % 256
    xh = bytes_per_line // 256
    yl = h % 256
    yh = h // 256

    raster_header = bytes([0x1d, 0x76, 0x30, 0x00, xl, xh, yl, yh])
    raster_data = bytearray()

    for y in range(h):
        for x_byte in range(bytes_per_line):
            byte_val = 0
            for bit in range(8):
                x = x_byte * 8 + bit
                if x < w:
                    pixel = img.getpixel((x, y))
                    if pixel == 0: # Negro
                        byte_val |= (1 << (7 - bit))
            raster_data.append(byte_val)

    return raster_header + bytes(raster_data)

def print_only_image(image_path: str, device_path: str = DEVICE_PATH):
    if not os.path.exists(image_path):
        print(f"Error: La imagen '{image_path}' no existe.")
        sys.exit(1)

    img = Image.open(image_path)
    raster_bytes = process_image_only(img, width=512)

    ESC_INIT = b'\x1b\x40'
    ALIGN_CENTER = b'\x1b\x61\x01'
    FEED_LINES = b'\x0a\x0a\x0a\x0a'
    CUT_PAPER = b'\x1d\x56\x42\x00'

    with open(device_path, 'wb') as printer:
        printer.write(ESC_INIT)
        printer.write(ALIGN_CENTER)
        printer.write(raster_bytes) # SOLO LA IMAGEN
        printer.write(FEED_LINES)
        printer.write(CUT_PAPER)
        printer.flush()

    print(f" Imagen sola impresa y cortada correctamente sin ningún texto.")

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description="Imprimir solo la imagen en BIENEX E802U")
    parser.add_argument("imagen_path", type=str, help="Ruta de la imagen")
    args = parser.parse_args()

    print_only_image(args.imagen_path)
