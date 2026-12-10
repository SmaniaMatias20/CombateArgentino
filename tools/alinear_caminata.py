#!/usr/bin/env python3
"""Combate Argentino · Alinea los cuadros de caminar para que el cuerpo no "baile" de costado.

El importador centra cada cuadro por la mitad del cuerpo entero, y al caminar las piernas abiertas lo corren.
Acá se alinea por la parte de arriba (cabeza y torso) contra el primer cuadro de "quieto".

Uso: python3 tools/alinear_caminata.py   (correr después de tools/importar_hoja.py)
"""
import glob, os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def centro_arriba(im):
    a = im.getchannel('A')
    bb = a.getbbox()
    alto = bb[3] - bb[1]
    px = a.load()
    xs = []
    for y in range(bb[1], bb[1] + int(alto * 0.4)):
        fila = [x for x in range(im.width) if px[x, y] > 20]
        if fila:
            xs.append((fila[0] + fila[-1]) / 2)
    xs.sort()
    return xs[len(xs) // 2]

for d in sorted(glob.glob(os.path.join(ROOT, 'assets/sprites/fighters/*/walk'))):
    idle = Image.open(os.path.join(os.path.dirname(d), 'idle', '1.png')).convert('RGBA')
    ref = centro_arriba(idle)
    movs = []
    for f in sorted(glob.glob(os.path.join(d, '*.png'))):
        im = Image.open(f).convert('RGBA')
        dx = round(ref - centro_arriba(im))
        if dx:
            nuevo = Image.new('RGBA', im.size)
            nuevo.alpha_composite(im, (dx, 0)) if dx > 0 else nuevo.alpha_composite(im.crop((-dx, 0, im.width, im.height)), (0, 0))
            nuevo.save(f)
        movs.append(dx)
    print(os.path.basename(os.path.dirname(d)), movs)
