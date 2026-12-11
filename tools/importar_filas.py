#!/usr/bin/env python3
"""Combate Argentino · Importa animaciones nuevas de un luchador desde hojas con una fila por movimiento.

La hoja: fondo verde liso, filas separadas por una línea oscura (o no), figuras mirando a la derecha.
Cada figura se recorta por columnas vacías, se le saca el verde (y el reflejo verdoso del borde),
se escala para que mida lo mismo que el luchador en el juego y se apoya con los pies en la misma
línea y el casco en la misma columna que su cuadro "idle" actual (así no baila al cambiar de animación).

Uso:  python3 tools/importar_filas.py <luchador> <hoja.png> <fila>:<animación> [<fila>:<animación> ...]
      [--ropa-verde (personaje con ropa verde/amarillo flúo)] [--escala=1.3] [--cuadros=10 (si las figuras se tocan, corta en casilleros parejos)]  (filas desde 1; fila:animación:cuadros fuerza la cantidad de esa fila; la escala se calcula sola si no se da). Ej.: importar_filas.py delivery hoja.png 1:idle 2:victoria 3:jump 4:walk
Escribe assets/sprites/fighters/<luchador>/<animación>/1.png, 2.png... y las suma a la escena del luchador.
La referencia de tamaño es la fila de caminata o quieto de la misma hoja (la primera que aparezca de
idle/walk/retroceder), comparada con el idle actual del luchador.
"""
import os
import sys

import numpy as np
from PIL import Image

SOLO_CROMA = False       # --croma-estricto: solo verde puro es fondo
SIN_TENIDO = False       # --sin-tenido: no corregir partes verdosas (ropa verde)
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def mascara(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    # verde de croma (casi puro): no se come los verdes amarillentos de la ropa (chaleco del trapito)
    fondo = (g > 140) & (g > r + 50) & (g > b + 50) & (((r < 110) & (b < 110)) | (not SOLO_CROMA))
    linea = (r < 60) & (g < 60) & (b < 60)
    return fondo, linea


def filas(rgb):
    fondo, _ = mascara(rgb)
    oscuro = ~fondo & (rgb.sum(2) < 260)
    ys = np.where(oscuro.mean(1) > 0.8)[0]   # línea separadora: casi toda la fila oscura (negra o verde oscuro)
    if len(ys) == 0:
        # sin líneas separadoras: se corta por las franjas horizontales vacías
        vacio = np.where((~fondo).mean(1) < 0.002)[0]
        huecos = [(vacio[i], vacio[i + 1]) for i in range(len(vacio) - 1) if vacio[i + 1] - vacio[i] > 40]
        return [(int(a) + 1, int(b)) for a, b in huecos]
    cortes = [0]
    for y in ys:
        if y - cortes[-1] > 20:
            cortes.append(int(y))
    if rgb.shape[0] - cortes[-1] > 20:
        cortes.append(rgb.shape[0])
    # se saltean 3 px a cada lado de la línea separadora
    return [(cortes[i] + (3 if i else 0), cortes[i + 1] - 3) for i in range(len(cortes) - 1)]


def figuras(rgb, y0, y1, cuadros=0):
    """Figuras de una fila. Separa por manchas conectadas (no por columnas), así un puño estirado
    que se mete en el casillero de al lado sigue siendo de su dueño."""
    from scipy import ndimage
    banda = rgb[y0:y1]
    fondo, _ = mascara(banda)
    op = ~fondo
    op[:3] = False
    op[-3:] = False
    etiquetas, n = ndimage.label(op, structure=np.ones((3, 3)))
    if n == 0:
        return []
    areas = ndimage.sum(op, etiquetas, range(1, n + 1))
    cajas = ndimage.find_objects(etiquetas)
    grandes = sorted([i for i in range(n) if areas[i] > areas.max() * 0.12], key=lambda i: cajas[i][1].start)
    grupos = [[i] for i in grandes]

    def rango(g):
        return min(cajas[i][1].start for i in g), max(cajas[i][1].stop for i in g)

    # si hay más cuerpos que cuadros (una figura partida en dos), se juntan los más cercanos
    while cuadros and len(grupos) > cuadros:
        dist = [rango(grupos[k + 1])[0] - rango(grupos[k])[1] for k in range(len(grupos) - 1)]
        k = int(np.argmin(dist))
        grupos[k:k + 2] = [grupos[k] + grupos[k + 1]]
    # los pedacitos (puños, pelo, polvo) van con la figura más cercana
    for i in range(n):
        if i in grandes or areas[i] < 6:
            continue
        cx = (cajas[i][1].start + cajas[i][1].stop) / 2
        dist = lambda k: max(0, rango(grupos[k])[0] - cx, cx - rango(grupos[k])[1])
        mejor = min(range(len(grupos)), key=dist)
        if dist(mejor) < 80:   # lejos de todo (una firma, una marca de agua): se descarta
            grupos[mejor].append(i)
    # menos cuerpos que cuadros: dos figuras pegadas; se parte la más ancha por la columna con menos dibujo
    cortes = [(None, None)] * len(grupos)
    cuenta = op.sum(0)
    def efectivo(i):
        a_, b_ = rango(grupos[i])
        lo, hi = cortes[i]
        return (a_ if lo is None else max(a_, lo)), (b_ if hi is None else min(b_, hi))

    while cuadros and len(grupos) < cuadros:
        k = max(range(len(grupos)), key=lambda i: efectivo(i)[1] - efectivo(i)[0])
        a_, b_ = efectivo(k)
        m0, m1 = a_ + (b_ - a_) // 4, b_ - (b_ - a_) // 4
        c = m0 + int(np.argmin(cuenta[m0:m1]))
        lo, hi = cortes[k]
        grupos[k:k + 1] = [grupos[k], list(grupos[k])]
        cortes[k:k + 1] = [(lo, c), (c, hi)]
    out = []
    for g, (clo, chi) in zip(grupos, cortes):
        x0, x1 = rango(g)
        if clo is not None:
            x0 = max(x0, clo)
        if chi is not None:
            x1 = min(x1, chi)
        ys0 = min(cajas[i][0].start for i in g)
        ys1 = max(cajas[i][0].stop for i in g)
        sub = banda[ys0:ys1, x0:x1].copy()
        mio = np.isin(etiquetas[ys0:ys1, x0:x1], [i + 1 for i in g])
        r, gg, bb = sub[..., 0], sub[..., 1], sub[..., 2]
        # partes teñidas de verde por el fondo (guantes, puños, zapatillas): piel vuelve a piel, lo claro a gris
        tenido = (gg > np.maximum(r, bb) + 15) & (gg > 90) & (not SIN_TENIDO)
        piel = tenido & (r > bb + 25)
        gris = tenido & ~piel
        claro = (np.maximum(r, bb) * 0.3 + gg * 0.7).astype(int)
        sub[..., 1] = np.where(piel, (r * 0.72).astype(int), sub[..., 1])
        sub[..., 2] = np.where(piel, (r * 0.5).astype(int), sub[..., 2])
        for c in range(3):
            sub[..., c] = np.where(gris, np.minimum(255, claro + 10), sub[..., c])
        if not SIN_TENIDO:
            sub[..., 1] = np.minimum(sub[..., 1], np.maximum(sub[..., 0], sub[..., 2]) + 3)
        alfa = mio.astype(np.uint8) * 255
        im = Image.fromarray(np.dstack([sub.astype(np.uint8), alfa]), 'RGBA')
        out.append(im.crop(im.getbbox()))
    return out


def casco_x(im):
    """Centro horizontal de la parte de arriba de la figura (casco/cabeza)."""
    a = np.array(im)[..., 3] > 0
    ys = np.where(a.any(1))[0]
    top = a[ys[0]:ys[0] + max(8, im.height // 8)]
    xs = np.where(top.any(0))[0]
    return (xs[0] + xs[-1]) / 2


def main():
    global SOLO_CROMA, SIN_TENIDO
    if '--ropa-verde' in sys.argv:
        SOLO_CROMA = SIN_TENIDO = True
        sys.argv.remove('--ropa-verde')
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
