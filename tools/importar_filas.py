#!/usr/bin/env python3
"""Combate Argentino · Importa animaciones nuevas de un luchador desde hojas con una fila por movimiento.

La hoja: fondo verde liso, filas separadas por una línea oscura (o no), figuras mirando a la derecha.
Cada figura se recorta por columnas vacías, se le saca el verde (y el reflejo verdoso del borde),
se escala para que mida lo mismo que el luchador en el juego y se apoya con los pies en la misma
línea y el casco en la misma columna que su cuadro "idle" actual (así no baila al cambiar de animación).

Uso:  python3 tools/importar_filas.py <luchador> <hoja.png> <fila>:<animación> [<fila>:<animación> ...]
      [--escala=1.3] [--cuadros=10 (si las figuras se tocan, corta en casilleros parejos)]  (filas desde 1; fila:animación:cuadros fuerza la cantidad de esa fila; la escala se calcula sola si no se da). Ej.: importar_filas.py delivery hoja.png 1:idle 2:victoria 3:jump 4:walk
Escribe assets/sprites/fighters/<luchador>/<animación>/1.png, 2.png... y las suma a la escena del luchador.
La referencia de tamaño es la fila de caminata o quieto de la misma hoja (la primera que aparezca de
idle/walk/retroceder), comparada con el idle actual del luchador.
"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def mascara(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    fondo = (g > 140) & (g > r + 50) & (g > b + 50)
    linea = (r < 60) & (g < 60) & (b < 60)
    return fondo, linea


def filas(rgb):
    fondo, _ = mascara(rgb)
    ys = np.where((~fondo).mean(1) > 0.8)[0]   # línea separadora: casi toda la fila sin verde claro
    cortes = [0]
    for y in ys:
        if y - cortes[-1] > 20:
            cortes.append(int(y))
    if rgb.shape[0] - cortes[-1] > 20:
        cortes.append(rgb.shape[0])
    # se saltean 3 px a cada lado de la línea separadora
    return [(cortes[i] + (3 if i else 0), cortes[i + 1] - 3) for i in range(len(cortes) - 1)]


def figuras(rgb, y0, y1, cuadros=0):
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
    cuenta = op.sum(0)
    while cuadros and len(segs) < cuadros:
        # figuras que se tocan (pelo, capa): parte la más ancha por la columna con menos dibujo del medio
        k = max(range(len(segs)), key=lambda i: segs[i][1] - segs[i][0])
        a_, b_ = segs[k]
        m0, m1 = a_ + (b_ - a_) // 4, b_ - (b_ - a_) // 4
        corte = m0 + int(np.argmin(cuenta[m0:m1]))
        segs[k:k + 1] = [(a_, corte), (corte, b_)]
    out = []
    for a, b in segs:
        a, b = max(0, a - 3), min(rgb.shape[1], b + 3)
        sub = rgb[y0:y1, a:b].copy()
        f, _ = mascara(sub)
        alfa = (~f).astype(np.uint8) * 255   # lo oscuro (pantalón, casco) es figura: solo se saca el verde
        # saca el reflejo verde de los bordes
        r, g, bb = sub[..., 0], sub[..., 1], sub[..., 2]
        # partes teñidas de verde por el fondo (guantes, puños, zapatillas): piel vuelve a piel, lo claro a gris
        tenido = (g > np.maximum(r, bb) + 15) & (g > 90)
        piel = tenido & (r > bb + 25)
        gris = tenido & ~piel
        claro = (np.maximum(r, bb) * 0.3 + g * 0.7).astype(int)
        sub[..., 1] = np.where(piel, (r * 0.72).astype(int), sub[..., 1])
        sub[..., 2] = np.where(piel, (r * 0.5).astype(int), sub[..., 2])
        for c in range(3):
            sub[..., c] = np.where(gris, np.minimum(255, claro + 10), sub[..., c])
        g = sub[..., 1]
        g2 = np.minimum(g, np.maximum(sub[..., 0], sub[..., 2]) + 3)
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
    cuadros = [int(p.split('=')[1]) for p in sys.argv[3:] if p.startswith('--cuadros=')]
    pedidos = [p for p in pedidos if not p[0].startswith('--cuadros=')]
    rgb = np.array(Image.open(hoja).convert('RGB')).astype(int)
    fs = filas(rgb)
    base = os.path.join(ROOT, 'assets', 'sprites', 'fighters', luchador)
    ref = Image.open(os.path.join(base, 'idle', '1.png'))
    rb = ref.getbbox()
    alto_ref = rb[3] - rb[1]
    casco_ref = rb[0] + casco_x(ref.crop(rb))
    figs = {}
    for ped in pedidos:   # fila:animación o fila:animación:cuadros
        n, anim = ped[0], ped[1]
        cant = int(ped[2]) if len(ped) > 2 else (cuadros[0] if cuadros else 0)
        figs[anim] = figuras(rgb, *fs[int(n) - 1], cant)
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
            lienzo = Image.new('RGBA', ref.size)   # mismo lienzo y piso que sus otros cuadros
            x = round(casco_ref - casco_x(f))
            lienzo.alpha_composite(f, (max(0, min(ref.width - f.width, x)), max(0, rb[3] - f.height)))
            lienzo.save(os.path.join(carpeta, f'{i}.png'))
        print(f'  {anim}: {len(lista)} cuadros')
    sumar_a_escena(luchador, {a: VELOCIDADES.get(a, (10, False)) for a in figs})


def sumar_a_escena(luchador, anims):
    """Reemplaza/agrega en scenes/fighters/<luchador>/<luchador>.tscn las animaciones dadas
    ({nombre: (fps, loop)}) con los cuadros de sus carpetas."""
    import re
    p = os.path.join(ROOT, 'scenes', 'fighters', luchador, luchador + '.tscn')
    s = open(p).read()
    base = f'assets/sprites/fighters/{luchador}/'
    nombres = '|'.join(anims)
    s = re.sub(r'\[ext_resource type="Texture2D" path="res://%s(%s)/\d+\.png" id="[^"]+"\]\n' % (re.escape(base), nombres), '', s)
    ext, bloques = '', {}
    for a, (fps, loop) in anims.items():
        n = len([f for f in os.listdir(os.path.join(ROOT, base, a)) if f.endswith('.png')])
        frames = []
        for i in range(1, n + 1):
            rid = f'n_{a}{i}'
            ext += f'[ext_resource type="Texture2D" path="res://{base}{a}/{i}.png" id="{rid}"]\n'
            frames.append('{\n"duration": 1.0,\n"texture": ExtResource("%s")\n}' % rid)
        bloques[a] = '{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %s\n}' % (
            ', '.join(frames), 'true' if loop else 'false', a, float(fps))
    i = s.index('[sub_resource')
    s = s[:i] + ext + '\n' + s[i:]
    a0 = s.index('animations = [') + len('animations = [')
    partes, d, ini, k = [], 0, None, a0
    while True:   # separa las animaciones contando llaves
        c = s[k]
        if c == '{':
            if d == 0:
                ini = k
            d += 1
        elif c == '}':
            d -= 1
            if d == 0:
                partes.append(s[ini:k + 1])
        elif c == ']' and d == 0:
            break
        k += 1
    out, vistos = [], set()
    for pt in partes:
        nm = re.search(r'"name": &"([^"]+)"', pt).group(1)
        out.append(bloques.get(nm, pt))
        vistos.add(nm)
    out += [b for a, b in bloques.items() if a not in vistos]
    s = s[:a0] + ', '.join(out) + s[k:]
    open(p, 'w').write(s)
    print('escena actualizada:', ', '.join(anims))


# fps y loop de cada animación al sumarla a la escena
VELOCIDADES = {'idle': (8, True), 'walk': (12, True), 'retroceder': (10, True), 'jump': (14, False),
               'victoria': (10, False), 'agarre': (24, False)}


if __name__ == '__main__':
    main()
