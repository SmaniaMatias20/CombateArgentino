#!/usr/bin/env python3
"""Combate Argentino · Importa los luchadores de tools/plantel.py desde sus hojas de sprites.

Para cada luchador: recorta las figuras de su fila, borra el fondo, arma las animaciones
(inventando las poses que falten), alinea los cuadros (pies sobre la misma línea, cuerpo centrado
para que no "bailen" ni se corran al darse vuelta) y escribe la escena de Godot.

Uso:  python3 tools/importar_hoja.py            todos los luchadores
      python3 tools/importar_hoja.py gaucho     solo algunos
      python3 tools/importar_hoja.py --hoja     además arma tools/plantel_preview.png con todos los cuadros
"""
import os
import sys
from collections import deque

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from plantel import ANIMS, HOJAS, PLANTEL  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'assets', 'sprites', 'source')
OUT = os.path.join(ROOT, 'assets', 'sprites', 'fighters')
PAD = 25                 # margen extra al cortar casilleros, para no perder objetos que se salen
ALTO_PANTALLA = 220      # alto aproximado de un luchador parado en el juego, en píxeles
BASE_SCRIPT = '[ext_resource type="Script" uid="uid://oblh4hmuf6vy" path="res://scenes/fighters/base/base_fighter.gd" id="1_base"]'


# ---------------------------------------------------------------- recorte

def _manchas(img):
    """Grupos de píxeles opacos conectados: lista de listas de (x, y)."""
    w, h = img.size
    px = img.load()
    comp = bytearray(w * h)
    out = []
    for sy in range(h):
        for sx in range(w):
            if px[sx, sy][3] == 0 or comp[sy * w + sx]:
                continue
            pts, q = [], deque([(sx, sy)])
            comp[sy * w + sx] = 1
            while q:
                x, y = q.popleft()
                pts.append((x, y))
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] and not comp[ny * w + nx]:
                        comp[ny * w + nx] = 1
                        q.append((nx, ny))
            out.append(pts)
    return out


def _parecido_fondo(c, bg):
    """Fondo liso o su sombra: mismo tono que el fondo, entre 48% y 115% de su brillo."""
    r = [c[i] / max(1, bg[i]) for i in range(3)]
    return max(r) - min(r) < 0.09 and 0.48 < sum(r) / 3 < 1.15


def figuras_grilla(img, fila, columnas, filas):
    """Hoja de casilleros iguales con fondo liso."""
    W, H = img.size
    bg = img.getpixel((3, 3))
    cw, ch = W / columnas, H / filas
    lienzo = Image.new('RGB', (W + 2 * PAD, H + 2 * PAD), bg)
    lienzo.paste(img, (PAD, PAD))
    r = fila - 1
    figs = []
    for c in range(columnas):
        cell = lienzo.crop((round(c * cw), round(r * ch), round((c + 1) * cw) + 2 * PAD, round((r + 1) * ch) + 2 * PAD)).convert('RGBA')
        w, h = cell.size
        px = cell.load()
        seen = bytearray(w * h)
        q = deque([(x, y) for x in range(w) for y in (0, h - 1)] + [(x, y) for y in range(h) for x in (0, w - 1)])
        while q:
            x, y = q.popleft()
            if not (0 <= x < w and 0 <= y < h) or seen[y * w + x]:
                continue
            seen[y * w + x] = 1
            if _parecido_fondo(px[x, y], bg):
                px[x, y] = (0, 0, 0, 0)
                q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
        # la figura: la mancha más grande y las que caen dentro del casillero (no las de los vecinos)
        grupos = _manchas(cell)
        big = max(range(len(grupos)), key=lambda i: len(grupos[i]))
        for i, pts in enumerate(grupos):
            cx = sum(p[0] for p in pts) / len(pts)
            cy = sum(p[1] for p in pts) / len(pts)
            if i != big and (len(pts) < 6 or not (PAD <= cx < w - PAD and PAD <= cy < h - PAD)):
                for x, y in pts:
                    px[x, y] = (0, 0, 0, 0)
        figs.append(cell.crop(cell.getbbox()))
    return figs


def _huecos(px, bg, w, h, bloque=16, tol=26):
    """Borra el fondo encerrado (adentro de un lazo, entre brazo y cuerpo) que el borrado desde el borde no alcanza.
    Estima el color del fondo por zonas y marca como fondo las manchas que lo copian casi exacto."""
    bw, bh = (w + bloque - 1) // bloque, (h + bloque - 1) // bloque
    est = [[None] * bw for _ in range(bh)]
    for j in range(bh):
        for i in range(bw):
            acc, n = [0, 0, 0], 0
            for y in range(j * bloque, min(h, (j + 1) * bloque), 2):
                for x in range(i * bloque, min(w, (i + 1) * bloque), 2):
                    if bg[y * w + x]:
                        c = px[x, y]
                        acc[0] += c[0]; acc[1] += c[1]; acc[2] += c[2]; n += 1
            if n:
                est[j][i] = [a / n for a in acc]
    for _ in range(max(bw, bh)):   # zonas sin fondo visible: copiar de las vecinas
        falta = False
        for j in range(bh):
            for i in range(bw):
                if est[j][i] is None:
                    vec = [est[b][a] for a, b in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)) if 0 <= a < bw and 0 <= b < bh and est[b][a]]
                    if vec:
                        est[j][i] = [sum(v[k] for v in vec) / len(vec) for k in range(3)]
                    else:
                        falta = True
        if not falta:
            break

    def cerca(x, y):
        e, c = est[y // bloque][x // bloque], px[x, y]
        return e is not None and abs(c[0] - e[0]) + abs(c[1] - e[1]) + abs(c[2] - e[2]) < tol

    vis = bytearray(w * h)
    for sy in range(h):
        for sx in range(w):
            if bg[sy * w + sx] or vis[sy * w + sx] or not cerca(sx, sy):
                continue
            pts, q = [], deque([(sx, sy)])
            vis[sy * w + sx] = 1
            while q:
                x, y = q.popleft()
                pts.append((x, y))
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= nx < w and 0 <= ny < h and not bg[ny * w + nx] and not vis[ny * w + nx] and cerca(nx, ny):
                        vis[ny * w + nx] = 1
                        q.append((nx, ny))
            if len(pts) >= 400:
                for x, y in pts:
                    bg[y * w + x] = 1


_LIMPIAS = {}


def _sin_fondo(img, margen_izq, tol):
    """Borra el fondo de la hoja entera (una sola vez por hoja) y devuelve (imagen, manchas)."""
    clave = (id(img), margen_izq, tol)
    if clave in _LIMPIAS:
        return _LIMPIAS[clave]
    W, H = img.size
    band = img.crop((margen_izq, 0, W, H)).convert('RGBA')
    w, h = band.size
    px = band.load()
    bg = bytearray(w * h)
    q = deque([(x, y) for x in range(w) for y in (0, h - 1)] + [(x, y) for y in range(h) for x in (0, w - 1)])
    for x, y in q:
        bg[y * w + x] = 1
    while q:
        x, y = q.popleft()
        c = px[x, y]
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and not bg[ny * w + nx]:
                n = px[nx, ny]
                if abs(n[0] - c[0]) + abs(n[1] - c[1]) + abs(n[2] - c[2]) < tol:
                    bg[ny * w + nx] = 1
                    q.append((nx, ny))
    _huecos(px, bg, w, h)
    for y in range(h):
        for x in range(w):
            if bg[y * w + x]:
                px[x, y] = (0, 0, 0, 0)
    _LIMPIAS[clave] = (band, _manchas(band))
    return _LIMPIAS[clave]


def figuras_sueltas(img, fila, filas, margen_izq, tol=14):
    """Figuras sueltas sobre un fondo con degradé: el fondo se borra avanzando entre píxeles vecinos parecidos.
    Cada figura va a la fila donde cae su centro, así no se cortan los pies que bajan a la fila de abajo."""
    band, grupos = _sin_fondo(img, margen_izq, tol)
    px = band.load()
    rh = img.height / filas
    y0, y1 = (fila - 1) * rh, fila * rh
    en_fila = lambda g: y0 <= (min(p[1] for p in g) + max(p[1] for p in g)) / 2 < y1
    # figuras = manchas grandes; las chicas (lazo, chispas) se suman a la figura más cercana si están a su altura
    # (las que no, como los pies de la fila de arriba, se tiran)
    grandes = sorted([g for g in grupos if len(g) > 1500 and en_fila(g)], key=lambda g: min(p[0] for p in g))
    cajas = [(min(p[0] for p in g), max(p[0] for p in g)) for g in grandes]
    altos = [(min(p[1] for p in g), max(p[1] for p in g)) for g in grandes]
    sueltas = [[] for _ in grandes]
    for g in grupos:
        if len(g) > 1500 or len(g) < 12:
            continue
        cx = sum(p[0] for p in g) / len(g)
        cy = sum(p[1] for p in g) / len(g)
        dist = [0 if a <= cx <= b else min(abs(cx - a), abs(cx - b)) for a, b in cajas]
        k = dist.index(min(dist))
        if altos[k][0] - 4 <= cy <= altos[k][1] + 4:
            sueltas[k].extend(g)
    figs = []
    for g, extra in zip(grandes, sueltas):
        pts = g + extra
        x0, x1 = min(p[0] for p in pts), max(p[0] for p in pts)
        yy0, yy1 = min(p[1] for p in pts), max(p[1] for p in pts)
        fig = Image.new('RGBA', (x1 - x0 + 1, yy1 - yy0 + 1), (0, 0, 0, 0))
        fp = fig.load()
        for x, y in pts:
            fp[x - x0, y - yy0] = px[x, y]
        figs.append(fig)
    return figs


def _sin_verde(img):
    """Fondo verde de croma: lo vuelve transparente, suaviza los bordes y les saca el reflejo verde."""
    img = img.convert('RGBA')
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            d = g - max(r, b)
            if d > 90:
                px[x, y] = (0, 0, 0, 0)
            elif d > 25:
                px[x, y] = (r, max(r, b), b, int(255 * (90 - d) / 65))
            elif d > 0:
                px[x, y] = (r, max(r, b), b, a)
    # líneas finitas que tocan los pies: renglón casi lleno con renglones bastante más vacíos 4 px arriba y abajo
    lleno = [sum(1 for x in range(0, w, 2) if px[x, y][3] > 40) / (w / 2) for y in range(h)]
    for y in range(4, h - 4):
        if lleno[y] > 0.6 and lleno[y - 4] < lleno[y] / 2 and lleno[y + 4] < lleno[y] / 2:
            for yy in (y - 1, y, y + 1):
                for x in range(w):
                    px[x, yy] = (0, 0, 0, 0)
    # líneas que separan las filas: renglones opacos de punta a punta
    for y in range(h):
        if sum(1 for x in range(0, w, 4) if px[x, y][3] > 40) > w / 4 * 0.95:
            for x in range(w):
                px[x, y] = (0, 0, 0, 0)
    # líneas de recuadros con huecos o algo transparentes: tramos opacos larguísimos (ninguna figura es tan ancha)
    for y in range(h):
        x = 0
        while x < w:
            if px[x, y][3] <= 40:
                x += 1
                continue
            fin, hueco = x, 0
            while fin + 1 < w and hueco <= 3:
                fin += 1
                hueco = 0 if px[fin, y][3] > 40 else hueco + 1
            if fin - x > w * 0.4:
                for i in range(x, fin + 1):
                    px[i, y] = (0, 0, 0, 0)
            x = fin + 1
    # restos de línea pegados a los pies: tramos largos y finitos (nada opaco 3 px arriba ni abajo)
    def opaco(x, y, a=40):
        return 0 <= y < h and px[x, y][3] > a
    def fino(x, y):
        return opaco(x, y, 10) and not opaco(x, y - 3) and not opaco(x, y + 3)
    borrar = []
    for y in range(h):
        x = 0
        while x < w:
            if not fino(x, y):
                x += 1
                continue
            fin, ultimo = x, x
            while fin + 1 < w and fin - ultimo <= 3:
                fin += 1
                if fino(fin, y):
                    ultimo = fin
            if ultimo - x >= 60:
                borrar += [(i, y) for i in range(x, ultimo + 1) if fino(i, y)]
            x = ultimo + 1
    for x, y in borrar:
        px[x, y] = (0, 0, 0, 0)
    return img


def figuras_croma(img, filas):
    """Hoja de un solo personaje sobre verde: {fila * 100 + n: figura}, n contado de izquierda a derecha.
    Las manchas chicas (chispas, billetes, el lazo) se pegan a la figura más cercana de su fila."""
    img = _sin_verde(img)
    px = img.load()
    grupos = _manchas_alfa(img, 40)
    rh = img.height / filas
    out = {}
    for f in range(filas):
        y0, y1 = f * rh, (f + 1) * rh
        def centro_y(g):
            return (min(p[1] for p in g) + max(p[1] for p in g)) / 2
        grandes = sorted([g for g in grupos if len(g) > 1500 and y0 <= centro_y(g) < y1], key=lambda g: min(p[0] for p in g))
        cajas = [(min(p[0] for p in g), max(p[0] for p in g), min(p[1] for p in g), max(p[1] for p in g)) for g in grandes]
        extra = [[] for _ in grandes]
        for g in grupos:
            if len(g) > 1500 or len(g) < 12:
                continue
            gy = [p[1] for p in g]
            gx = [p[0] for p in g]
            if max(gy) - min(gy) <= 4 and max(gx) - min(gx) >= 20:
                continue   # pedazo de línea separadora

            cx = sum(p[0] for p in g) / len(g)
            cy = sum(p[1] for p in g) / len(g)
            if not y0 <= cy < y1:
                continue
            dist = [max(a - cx, 0, cx - b) + max(c - cy, 0, cy - d) for a, b, c, d in cajas]
            k = dist.index(min(dist))
            if dist[k] < 120:
                extra[k].extend(g)
        for n, (g, e) in enumerate(zip(grandes, extra), 1):
            pts = g + e
            x0, x1 = min(p[0] for p in pts), max(p[0] for p in pts)
            yy0, yy1 = min(p[1] for p in pts), max(p[1] for p in pts)
            fig = Image.new('RGBA', (x1 - x0 + 1, yy1 - yy0 + 1), (0, 0, 0, 0))
            fp = fig.load()
            for x, y in pts:
                fp[x - x0, y - yy0] = px[x, y]
            out[(f + 1) * 100 + n] = fig
    return out


def _manchas_alfa(img, umbral):
    """Como _manchas, pero cuenta como figura solo lo que tiene alfa >= umbral (los bordes suaves no unen figuras)."""
    w, h = img.size
    px = img.load()
    vis = bytearray(w * h)
    out = []
    for sy in range(h):
        for sx in range(w):
            if px[sx, sy][3] < umbral or vis[sy * w + sx]:
                continue
            pts, q = [], deque([(sx, sy)])
            vis[sy * w + sx] = 1
            while q:
                x, y = q.popleft()
                pts.append((x, y))
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] >= umbral and not vis[ny * w + nx]:
                        vis[ny * w + nx] = 1
                        q.append((nx, ny))
            out.append(pts)
    return out


# ---------------------------------------------------------------- poses inventadas

def respira(fig):
    """Achica 2 px la mitad de arriba: la respiración del segundo cuadro de 'quieto'."""
    w, h = fig.size
    corte = int(h * 0.6)
    out = Image.new('RGBA', (w, h - 2), (0, 0, 0, 0))
    out.alpha_composite(fig.crop((0, 0, w, corte)).resize((w, corte - 2), Image.LANCZOS), (0, 0))
    out.alpha_composite(fig.crop((0, corte, w, h)), (0, corte - 2))
    return out


def agacha(fig):
    """Agachado improvisado: el torso queda igual y las piernas se comprimen a la mitad."""
    w, h = fig.size
    corte = int(h * 0.5)
    piernas = h - corte
    nuevo = int(piernas * 0.5)
    out = Image.new('RGBA', (w, corte + nuevo), (0, 0, 0, 0))
    out.alpha_composite(fig.crop((0, 0, w, corte)), (0, 0))
    out.alpha_composite(fig.crop((0, corte, w, h)).resize((w, nuevo), Image.LANCZOS), (0, corte))
    return out


def sin_logo(fig):
    """Borra las letras claras de la mochila (mitad de arriba) pintándolas del color de alrededor."""
    w, h = fig.size
    px = fig.load()
    claros = [(x, y) for y in range(int(h * 0.55)) for x in range(w)
              if px[x, y][3] and min(px[x, y][:3]) > 150]
    for _ in range(6):   # rellenar de afuera hacia adentro
        pend = []
        for x, y in claros:
            vec = [px[nx, ny] for nx, ny in ((x + dx, y + dy) for dx in (-2, -1, 0, 1, 2) for dy in (-2, -1, 0, 1, 2))
                   if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] and min(px[nx, ny][:3]) <= 150 and px[nx, ny][0] > 120]
            if len(vec) >= 4:
                px[x, y] = tuple(sum(c[i] for c in vec) // len(vec) for i in range(3)) + (255,)
            else:
                pend.append((x, y))
        claros = pend
    return fig


def centro_x(fig):
    """Centro del cuerpo: mediana de las medianas de cada fila (no se deja llevar por brazos, lazos ni objetos)."""
    px = fig.load()
    meds = []
    for y in range(fig.height):
        xs = [x for x in range(fig.width) if px[x, y][3]]
        if xs:
            meds.append(xs[len(xs) // 2])
    meds.sort()
    return meds[len(meds) // 2]


# ---------------------------------------------------------------- escena de Godot

def escena(L, anims, frame_h, ground, scale):
    path = os.path.join(ROOT, 'scenes', 'fighters', L['id'], f"{L['id']}.tscn")
    uid = ''
    if os.path.exists(path):   # conservar el uid para no romper referencias
        head = open(path, encoding='utf-8').readline()
        if 'uid="' in head:
            uid = head.split('uid="')[1].split('"')[0]
    ext, bloques, n = [BASE_SCRIPT], [], 1
    for anim, cant in anims.items():
        fr = []
        for i in range(1, cant + 1):
            n += 1
            rid = f'{n}_{anim}{i}'
            ext.append(f'[ext_resource type="Texture2D" path="res://assets/sprites/fighters/{L["id"]}/{anim}/{i}.png" id="{rid}"]')
            fr.append('{\n"duration": 1.0,\n"texture": ExtResource("%s")\n}' % rid)
        fps, loop = ANIMS[anim]
        bloques.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.1f\n}' % (', '.join(fr), 'true' if loop else 'false', anim, fps))
    s = L['stats']
    # cuadro (desde 0) en el que conecta cada golpe
    golpes = [f'{a}_hit_frame = {i}' for a, i in L.get('golpe', {}).items()]
    return '\n'.join([
        '[gd_scene format=3 uid="%s"]' % uid if uid else '[gd_scene format=3]', '',
        *ext, '',
        '[sub_resource type="SpriteFrames" id="SpriteFrames_1"]',
        'animations = [' + ', '.join(bloques) + ']', '',
        '[sub_resource type="RectangleShape2D" id="Shape_standard"]', 'size = Vector2(56, 216)', '',
        '[sub_resource type="RectangleShape2D" id="Shape_crouch"]', 'size = Vector2(72, 152)', '',
        f'[node name="{L["id"]}" type="CharacterBody2D"]',
        'script = ExtResource("1_base")',
        f'fighter_name = "{L["nombre"]}"',
        f'speed = {s["speed"]}', f'jump_force = {s["jump_force"]}', f'max_health = {s["max_health"]}', *golpes, '',
        '[node name="AnimatedSprite2D" type="AnimatedSprite2D" parent="."]',
        'texture_filter = 2',
        f'scale = Vector2({scale:g}, {scale:g})',
        'sprite_frames = SubResource("SpriteFrames_1")',
        'animation = &"idle"',
        f'offset = Vector2(0, -{ground - frame_h // 2})', '',
        '[node name="collision_standard" type="CollisionShape2D" parent="."]',
        'position = Vector2(0, -108)', 'shape = SubResource("Shape_standard")', '',
        '[node name="collision_crouch" type="CollisionShape2D" parent="."]',
        'position = Vector2(0, -76)', 'shape = SubResource("Shape_crouch")', 'disabled = true', '',
    ])


# ---------------------------------------------------------------- armado

def armar(L, figs):
    """Devuelve {anim: [(figura, subir_px), ...]} según el plantel."""
    out = {}
    for anim, lista in L['cuadros'].items():
        out[anim] = []
        for c in lista:
            num, ef = (c, ()) if isinstance(c, int) else (c[0], c[1:])
            fig, sube = (figs[num] if isinstance(figs, dict) else figs[num - 1]).copy(), 0
            if L.get('sin_logo'):
                fig = sin_logo(fig)
            if ef and ef[0] == 'respira':
                fig = respira(fig)
            elif ef and ef[0] == 'agacha':
                fig = agacha(fig)
            elif ef and ef[0] == 'sube':
                sube = ef[1]
            out[anim].append((fig, sube))
    return out


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    plantel = [L for L in PLANTEL if not args or L['id'] in args]
    cache, altos = {}, {}
    res = {}
    for L in plantel:
        hoja = HOJAS[L['hoja']]
        if L['hoja'] not in cache:
            cache[L['hoja']] = Image.open(os.path.join(SRC, hoja['archivo'])).convert('RGB')
        img = cache[L['hoja']]
        if hoja['tipo'] == 'grilla':
            figs = figuras_grilla(img, L['fila'], hoja['columnas'], hoja['filas'])
        elif hoja['tipo'] == 'croma':
            figs = figuras_croma(img, hoja['filas'])
        else:
            figs = figuras_sueltas(img, L['fila'], hoja['filas'], hoja['margen_izq'])
        res[L['id']] = armar(L, figs)
        if hoja['tipo'] == 'croma':
            # hoja propia: la escala sale del alto de su primer cuadro de "quieto" y del alto que pida el plantel
            altos[L['hoja']] = [res[L['id']]['idle'][0][0].height * ALTO_PANTALLA / L.get('alto', ALTO_PANTALLA)]
        else:
            altos.setdefault(L['hoja'], []).append(figs[0].height)
        print(f"{L['id']}: {len(figs)} figuras en {hoja['archivo']}")

    # escala por hoja: el luchador parado mide ALTO_PANTALLA en promedio (y se respetan las diferencias de altura)
    escala = {h: round(ALTO_PANTALLA / (sum(v) / len(v)), 2) for h, v in altos.items()}
    preview = []
    for L in plantel:
        anims = res[L['id']]
        izq = der = alto = 0
        for cuadros in anims.values():
            for fig, sube in cuadros:
                cx = centro_x(fig)
                izq, der, alto = max(izq, cx), max(der, fig.width - cx), max(alto, fig.height + sube)
        half = int(max(izq, der)) + 2
        CW, CH = half * 2, alto + 2
        base = CH - 1
        fila = []
        for anim, cuadros in anims.items():
            folder = os.path.join(OUT, L['id'], anim)
            os.makedirs(folder, exist_ok=True)
            for f in os.listdir(folder):   # borrar cuadros viejos que sobren
                if f.endswith('.png') and int(f.split('.')[0]) > len(cuadros):
                    os.remove(os.path.join(folder, f))
            for i, (fig, sube) in enumerate(cuadros, 1):
                frame = Image.new('RGBA', (CW, CH), (0, 0, 0, 0))
                frame.alpha_composite(fig, (round(half - centro_x(fig)), base - fig.height - sube))
                frame.save(os.path.join(folder, f'{i}.png'))
                fila.append(frame)
        txt = escena(L, {a: len(c) for a, c in anims.items()}, CH, base, escala[L['hoja']])
        p = os.path.join(ROOT, 'scenes', 'fighters', L['id'], f"{L['id']}.tscn")
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, 'w', encoding='utf-8').write(txt)
        preview.append((fila, escala[L['hoja']]))
    print('escalas:', escala)

    if '--hoja' in sys.argv:
        z = 0.5
        cols = max(len(f) for f, _ in preview)
        cw = max(int(fr.width * e * z) for f, e in preview for fr in f) + 4
        ch = max(int(fr.height * e * z) for f, e in preview for fr in f) + 4
        sheet = Image.new('RGBA', (cols * cw, len(preview) * ch), (70, 80, 100, 255))
        for r, (fila, e) in enumerate(preview):
            for c, fr in enumerate(fila):
                im = fr.resize((max(1, int(fr.width * e * z)), max(1, int(fr.height * e * z))), Image.LANCZOS)
                sheet.alpha_composite(im, (c * cw + (cw - im.width) // 2, r * ch + ch - im.height - 2))
        sheet.save(os.path.join(ROOT, 'tools', 'plantel_preview.png'))
        print('vista previa: tools/plantel_preview.png')


if __name__ == '__main__':
    main()
