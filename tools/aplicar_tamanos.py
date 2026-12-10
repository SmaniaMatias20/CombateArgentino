#!/usr/bin/env python3
"""Combate Argentino · Le da a cada luchador su altura en pantalla y una colisión acorde.

Se puede correr las veces que haga falta: mide el primer cuadro de "idle" de cada luchador y ajusta
la escala del sprite para llegar a la altura de la tabla. También ajusta las colisiones de parado y de
agachado. OJO: tools/importar_hoja.py reescribe las escenas, así que después de importar hay que volver
a correr este script (y revisar la vida en VIDA).

Uso:  python3 tools/aplicar_tamanos.py
"""
import glob
import os
import re

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

NORMAL = 218   # altura en píxeles de los que no figuran en ALTURA
ALTURA = {
    # petisos
    'abuela': 180, 'trapito': 188, 'maestra': 190, 'tio_borracho': 190,
    # altos
    'rockero': 236, 'gendarme': 238, 'gaucho': 240, 'guardavidas': 240, 'drag': 245,
    # grandotes
    'plomero': 250, 'colectivero': 250, 'gordo_compu': 252, 'parrillero': 255, 'patovica': 262,
}
ANCHO_EXTRA = {'gordo_compu': 1.25, 'parrillero': 1.1, 'plomero': 1.1, 'patovica': 1.1}
# vida ajustada por tamaño (los chicos son más difíciles de golpear)
VIDA = {'abuela': 105, 'tio_borracho': 115, 'maestra': 108, 'colectivero': 121}   # ajustadas con tools/balance.gd

for f in sorted(glob.glob(os.path.join(ROOT, 'scenes', 'fighters', '*', '*.tscn'))):
    id = os.path.basename(os.path.dirname(f))
    if id == 'base':
        continue
    t = open(f, encoding='utf-8').read()
    m = re.search(r'(\[node name="AnimatedSprite2D"[^\[]*?scale = Vector2\()([\d.]+), ([\d.]+)(\))', t, re.S)
    sc = float(m.group(3))
    bb = Image.open(os.path.join(ROOT, 'assets', 'sprites', 'fighters', id, 'idle', '1.png')).getbbox()
    alto_actual = (bb[3] - bb[1]) * sc
    objetivo = ALTURA.get(id, NORMAL)
    nueva = round(sc * objetivo / alto_actual, 3)
    t = t[:m.start(2)] + f'{nueva}, {nueva}' + t[m.end(3):]
    k = objetivo / 216 * ANCHO_EXTRA.get(id, 1.0)
    alto_parado, alto_agachado = round(objetivo * 0.98), round(objetivo * 0.7)
    t = re.sub(r'(id="Shape_standard"\]\nsize = Vector2\()[\d.]+, [\d.]+', rf'\g<1>{round(56 * k)}, {alto_parado}', t)
    t = re.sub(r'(id="Shape_crouch"\]\nsize = Vector2\()[\d.]+, [\d.]+', rf'\g<1>{round(72 * k)}, {alto_agachado}', t)
    t = re.sub(r'(\[node name="collision_standard"[^\n]*\nposition = Vector2\(0, )[-\d.]+', rf'\g<1>{-alto_parado / 2}', t)
    t = re.sub(r'(\[node name="collision_crouch"[^\n]*\nposition = Vector2\(0, )[-\d.]+', rf'\g<1>{-alto_agachado / 2}', t)
    if id in VIDA:
        t = re.sub(r'\nmax_health = \d+', f'\nmax_health = {VIDA[id]}', t)
    open(f, 'w', encoding='utf-8').write(t)
    print(f'{id:14s} {round(alto_actual):4d} -> {objetivo} px   escala {sc} -> {nueva}')
