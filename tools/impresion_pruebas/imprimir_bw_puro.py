#!/usr/bin/env python3
"""
Impresor de Alto Contraste Puro (Binarización estricta por umbral sin entramado de grises)
Ideal para ilusiones ópticas, cuadrículas, patrones geométricos y texto/dibujos vectoriales.
"""

import os
import sys
import argparse
from PIL import Image, ImageOps

DEVICE_PATH = "/dev/usb/lp0"

def process_stark_bw(img: Image.Image, width: int = 512, threshold: int = 140) -> bytes:
    # 1. Ajustar a 512px (ancho total de 80mm)
    ratio = width / float(img.width)
    height = int(float(img.height) * ratio)
    img = img.resize((width, height), Image.Resampling.LANCZOS)
    
    # 2. Escala de grises + Auto-contraste extremo
    img = img.convert('L')
    img = ImageOps.autocontrast(img, cutoff=0)
    
    # 3. Binarización pura por umbral (Thresholding estricto sin entramado dither)
    # Píxeles más oscuros que el umbral se vuelven NEGRO PURO (0), y los más claros BLANCO PURO (255)
    img = img.point(lambda p: 255 if p > threshold else 0, mode='1')

    # 4. Generar bytes ESC/POS GS v 0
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
                    if pixel == 0: # 0 = Negro puro impreso
                        byte_val |= (1 << (7 - bit))
            raster_data.append(byte_val)

    return raster_header + bytes(raster_data)

def print_stark_bw(image_path: str, device_path: str = DEVICE_PATH):
    if not os.path.exists(image_path):
        print(f"Error: La imagen '{image_path}' no existe.")
        sys.exit(1)

    img = Image.open(image_path)
    # Se usa umbral estricto para diferenciar completamente blanco puro de negro puro
    raster_bytes = process_stark_bw(img, width=512, threshold=140)

    ESC_INIT = b'\x1b\x40'
    ALIGN_CENTER = b'\x1b\x61\x01'
    FEED_LINES = b'\x0a\x0a\x0a\x0a'
    CUT_PAPER = b'\x1d\x56\x42\x00'

    with open(device_path, 'wb') as printer:
        printer.write(ESC_INIT)
        printer.write(ALIGN_CENTER)
        printer.write(raster_bytes)
        printer.write(FEED_LINES)
        printer.write(CUT_PAPER)
        printer.flush()

    print(f" Imagen impresa en Blanco y Negro Puro (Contraste 100% Estricto).")

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description="Imprimir imagen con contraste puro B/N sin entramado")
    parser.add_argument("imagen_path", type=str, help="Ruta de la imagen")
    args = parser.parse_args()

    print_stark_bw(args.imagen_path)
