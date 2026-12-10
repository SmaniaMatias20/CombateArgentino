#!/usr/bin/env python3
"""Combate Argentino · Importa animaciones nuevas de un luchador desde hojas con una fila por movimiento.

La hoja: fondo verde liso, filas separadas por una línea oscura (o no), figuras mirando a la derecha.
Cada figura se recorta por columnas vacías, se le saca el verde (y el reflejo verdoso del borde),
se escala para que mida lo mismo que el luchador en el juego y se apoya con los pies en la misma
línea y el casco en la misma columna que su cuadro "idle" actual (así no baila al cambiar de animación).

Uso:  python3 tools/importar_filas.py <luchador> <hoja.png> <fila>:<animación> [<fila>:<animación> ...]
      [--escala=1.3]  (filas desde 1; la escala se calcula sola si no se da). Ej.: importar_filas.py delivery hoja.png 1:idle 2:victoria 3:jump 4:walk
Escribe assets/sprites/fighters/<luchador>/<animación>/1.png, 2.png...
La referencia de tamaño es la fila de caminata o quieto de la misma hoja (la primera que aparezca de
idle/walk/retroceder), comparada con el idle actual del luchador.
"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIENZO = (520, 220)
PISO = 219


def mascara(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    fondo = (g > 140) & (g > r + 50) & (g > b + 50)
    linea = (r < 60) & (g < 60) & (b < 60)
    return fondo, linea


def filas(rgb):
    _, linea = mascara(rgb)
    ys = np.where(linea.mean(1) > 0.8)[0]
    cortes = [0]
    for y in ys:
        if y - cortes[-1] > 20:
            cortes.append(int(y))
    if rgb.shape[0] - cortes[-1] > 20:
        cortes.append(rgb.shape[0])
    # se saltean 3 px a cada lado de la línea separadora
    return [(cortes[i] + (3 if i else 0), cortes[i + 1] - 3) for i in range(len(cortes) - 1)]


def figuras(rgb, y0, y1):
    fondo, _ = mascara(rgb[y0:y1])
    op = ~fondo
    col = op.sum(0) > 2
    segs, ini = [], None
    for x, v in enumerate(col):
        if v and ini is None:
            ini = x
        if not v and ini is not None:
            segs.append((ini, x))
            ini = None
    if ini is not None:
        segs.append((ini, len(col)))
    segs = [s for s in segs if s[1] - s[0] > 15]
    out = []
    for a, b in segs:
        a, b = max(0, a - 3), min(rgb.shape[1], b + 3)
        sub = rgb[y0:y1, a:b].copy()
        f, _ = mascara(sub)
        alfa = (~f).astype(np.uint8) * 255   # lo oscuro (pantalón, casco) es figura: solo se saca el verde
        # saca el reflejo verde de los bordes
        r, g, bb = sub[..., 0], sub[..., 1], sub[..., 2]
        g2 = np.minimum(g, np.maximum(r, bb) + 10)
        sub[..., 1] = g2
        img = np.dstack([sub.astype(np.uint8), alfa])
        im = Image.fromarray(img, 'RGBA')
        im = im.crop(im.getbbox())
        out.append(im)
    return out


def casco_x(im):
    """Centro horizontal de la parte de arriba de la figura (casco/cabeza)."""
    a = np.array(im)[..., 3] > 0
    ys = np.where(a.any(1))[0]
    top = a[ys[0]:ys[0] + max(8, im.height // 8)]
    xs = np.where(top.any(0))[0]
    return (xs[0] + xs[-1]) / 2


def main():
    luchador, hoja = sys.argv[1], sys.argv[2]
    pedidos = [p.split(':') for p in sys.argv[3:] if not p.startswith('--escala=')]
    forzada = [float(p.split('=')[1]) for p in sys.argv[3:] if p.startswith('--escala=')]
    rgb = np.array(Image.open(hoja).convert('RGB')).astype(int)
    fs = filas(rgb)
    base = os.path.join(ROOT, 'assets', 'sprites', 'fighters', luchador)
    ref = Image.open(os.path.join(base, 'idle', '1.png'))
    rb = ref.getbbox()
    alto_ref = rb[3] - rb[1]
    casco_ref = rb[0] + casco_x(ref.crop(rb))
    figs = {anim: figuras(rgb, *fs[int(n) - 1]) for n, anim in pedidos}
    medida = next(a for a in ['idle', 'walk', 'retroceder', 'victoria'] if a in figs)
    escala = forzada[0] if forzada else alto_ref / np.median([f.height for f in figs[medida]])
    print(f'{len(fs)} filas; escala {escala:.2f} (referencia {medida})')
    for anim, lista in figs.items():
        carpeta = os.path.join(base, anim)
        os.makedirs(carpeta, exist_ok=True)
        for f in os.listdir(carpeta):
            if f.endswith('.png') or f.endswith('.import'):
                os.remove(os.path.join(carpeta, f))
        for i, f in enumerate(lista, 1):
            f = f.resize((round(f.width * escala), round(f.height * escala)), Image.LANCZOS)
            lienzo = Image.new('RGBA', LIENZO)
            x = round(casco_ref - casco_x(f))
            lienzo.alpha_composite(f, (max(0, min(LIENZO[0] - f.width, x)), PISO + 1 - f.height))
            lienzo.save(os.path.join(carpeta, f'{i}.png'))
        print(f'  {anim}: {len(lista)} cuadros')


if __name__ == '__main__':
    main()
