#!/usr/bin/env python3
"""
Impresor de imágenes HD con mejora de contraste y dithering Floyd-Steinberg para BIENEX E802U
"""

import os
import sys
import argparse
from PIL import Image, ImageEnhance, ImageOps

DEVICE_PATH = "/dev/usb/lp0"

def optimize_image_for_thermal(img: Image.Image) -> Image.Image:
    # 1. Ancho completo de impresión térmica (512 puntos o 384 según densidad, 384 px es ultra nítido)
    target_width = 384
    ratio = target_width / float(img.width)
    target_height = int(float(img.height) * ratio)
    
    # Redimensionar usando LANCZOS de alta calidad
    img = img.resize((target_width, target_height), Image.Resampling.LANCZOS)
    
    # 2. Convertir a escala de grises
    img = img.convert('L')
    
    # 3. Ecualización y contraste optimizado para papel térmico
    img = ImageOps.autocontrast(img, cutoff=2)
    
    enhancer_contrast = ImageEnhance.Contrast(img)
    img = enhancer_contrast.enhance(1.4)  # Aumentar contraste 40%
    
    enhancer_sharpness = ImageEnhance.Sharpness(img)
    img = enhancer_sharpness.enhance(1.6) # Enfocar bordes y rasgos faciales

    # 4. Dithering Floyd-Steinberg para generar tonos de gris continuos en papel térmico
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
                    if pixel == 0: # 0 = punto negro impreso
                        byte_val |= (1 << (7 - bit))
            raster_data.append(byte_val)

    return raster_header + bytes(raster_data)

def print_hd_image(image_path: str, device_path: str = DEVICE_PATH):
    if not os.path.exists(image_path):
        print(f"Error: La imagen '{image_path}' no existe.")
        sys.exit(1)

    img = Image.open(image_path)
    optimized_img = optimize_image_for_thermal(img)
    raster_data = image_to_escpos_raster(optimized_img)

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

    print(f" ¡Imagen HD optimizada e impresa correctamente!")

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description="Imprimir imagen HD en BIENEX E802U")
    parser.add_argument("imagen_path", type=str, help="Ruta de la imagen")
    args = parser.parse_args()

    print_hd_image(args.imagen_path)
