#!/usr/bin/env python3
"""
Generador de imagen Meme / Bailarín y convertidor a raster ESC/POS para BIENEX E802U
"""

import os
import sys
from PIL import Image, ImageDraw, ImageFont

DEVICE_PATH = "/dev/usb/lp0"

def generate_meme_image(filepath="/tmp/meme_bailarin.png"):
    # Crear imagen en blanco y negro (384 px de ancho, adecuado para papel 80mm)
    width = 384
    height = 280
    img = Image.new('L', (width, height), 255) # L mode (grayscale), 255 = blanco
    draw = ImageDraw.Draw(img)

    # Dibujar un monigote bailarín (Stickman Bailarín / Meme)
    # Cabeza
    draw.ellipse([160, 20, 220, 80], outline=0, width=4)
    # Cara feliz
    draw.arc([175, 45, 205, 65], 0, 180, fill=0, width=3) # Sonrisa
    draw.ellipse([173, 35, 181, 43], fill=0) # Ojo izq
    draw.ellipse([199, 35, 207, 43], fill=0) # Ojo der

    # Cuerpo
    draw.line([190, 80, 190, 160], fill=0, width=5)

    # Brazos bailando (Manos arriba en pose de baile \o/)
    draw.line([190, 100, 140, 50], fill=0, width=5)  # Brazo izq arriba
    draw.line([190, 100, 240, 50], fill=0, width=5)  # Brazo der arriba
    # Notas musicales volando cerca de las manos
    draw.text((115, 30), "♪", fill=0)
    draw.text((250, 30), "♫", fill=0)

    # Piernas bailando
    draw.line([190, 160, 140, 220], fill=0, width=5) # Pierna izq
    draw.line([190, 160, 230, 200], fill=0, width=5) # Pierna der doblada
    draw.line([230, 200, 260, 220], fill=0, width=5)

    # Texto Meme arriba y abajo
    draw.text((80, 230), "¡CUANDO IMPRIMES SIN SUDO!", fill=0)
    draw.text((110, 250), "--- BIENEX E802U ---", fill=0)

    img.save(filepath)
    print(f"Imagen generada en: {filepath}")
    return img

def image_to_escpos_raster(img: Image.Image) -> bytes:
    """ Convierte una imagen Pillow a comandos binarizados GS v 0 (ESC/POS raster bit image) """
    # Convertir a 1-bit blanco y negro con dither
    img = img.convert('1')
    width, height = img.size

    # El ancho debe ser múltiplo de 8 bits (bytes)
    bytes_per_line = (width + 7) // 8

    # Comando ESC/POS GS v 0 (Raster bit image)
    # Sintaxis: GS v 0 m xL xH yL yH d1...dk
    # m = 0 (Normal)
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
                    # En modo 1: 0 = negro, 255 (o 1) = blanco.
                    # En ESC/POS: 1 = punto negro, 0 = punto blanco.
                    if pixel == 0:
                        byte_val |= (1 << (7 - bit))
            raster_data.append(byte_val)

    return raster_header + bytes(raster_data)

def print_image_on_bienex(device_path: str = DEVICE_PATH):
    img = generate_meme_image()
    raster_command = image_to_escpos_raster(img)

    ESC_INIT = b'\x1b\x40'
    ALIGN_CENTER = b'\x1b\x61\x01'
    FEED_LINES = b'\x0a\x0a\x0a\x0a'
    CUT_PAPER = b'\x1d\x56\x42\x00'

    with open(device_path, 'wb') as printer:
        printer.write(ESC_INIT)
        printer.write(ALIGN_CENTER)
        printer.write(b"*** DEMO DE IMPRESION DE IMAGEN ***\n\n")
        printer.write(raster_command)
        printer.write("\n\n!Bailarin impreso correctamente!\n".encode('latin-1', errors='replace'))
        printer.write(FEED_LINES)
        printer.write(CUT_PAPER)
        printer.flush()

    print(" ¡Imagen enviada e impresa exitosamente en la BIENEX E802U!")

if __name__ == '__main__':
    print_image_on_bienex()
