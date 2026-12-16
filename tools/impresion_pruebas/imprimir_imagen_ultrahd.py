#!/usr/bin/env python3
"""
Impresor de imágenes Térmicas Ultra HD con soporte de contraste ajustable,
borde de seguridad y densidad de puntos optimizada.
"""

import os
import sys
import argparse
from PIL import Image, ImageEnhance, ImageOps

DEVICE_PATH = "/dev/usb/lp0"

def process_thermal_hd(img: Image.Image, width: int = 512, contrast_factor: float = 1.6, sharpness_factor: float = 2.0) -> Image.Image:
    # 1. Redimensionar a la máxima resolución imprimible del cabezal 80mm (512 puntos)
    ratio = width / float(img.width)
    height = int(float(img.height) * ratio)
    img = img.resize((width, height), Image.Resampling.LANCZOS)
    
    # 2. Escala de grises
    img = img.convert('L')
    
    # 3. Ecualización de histograma y recorte de blancos/negros extremos
    img = ImageOps.autocontrast(img, cutoff=(1, 1))
    
    # 4. Aumento de nitidez / bordes
    sharpener = ImageEnhance.Sharpness(img)
    img = sharpener.enhance(sharpness_factor)
    
    # 5. Aumento de contraste
    contraster = ImageEnhance.Contrast(img)
    img = contraster.enhance(contrast_factor)
    
    # 6. Dithering Floyd-Steinberg (Difusión de error óptima)
    img = img.convert('1', dither=Image.Dither.FLOYDSTEINBERG)
    
    return img

def image_to_escpos_raster(img: Image.Image) -> bytes:
    width, height = img.size
    bytes_per_line = (width + 7) // 8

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
                    if pixel == 0:
                        byte_val |= (1 << (7 - bit))
            raster_data.append(byte_val)

    return raster_header + bytes(raster_data)

def print_hd_full(image_path: str, device_path: str = DEVICE_PATH):
    if not os.path.exists(image_path):
        print(f"Error: La imagen '{image_path}' no existe.")
        sys.exit(1)

    img = Image.open(image_path)
    # Procesar usando 512 puntos de ancho (ancho completo real de 80mm)
    hd_img = process_thermal_hd(img, width=512, contrast_factor=1.6, sharpness_factor=2.0)
    raster_bytes = image_to_escpos_raster(hd_img)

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

    print(f" ¡Imagen impresa al 100% del ancho del papel a 512px (Ultra HD)!")

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description="Imprimir imagen completa Ultra HD")
    parser.add_argument("imagen_path", type=str, help="Ruta de la imagen")
    args = parser.parse_args()

    print_hd_full(args.imagen_path)
