#!/usr/bin/env python3
"""Combate Argentino · Importa los fondos de los escenarios.

Cada escenario sale de una imagen sola o de un casillero de un collage (assets/sprites/source/).
El fondo se escala para cubrir la pantalla (1152x648) y se escribe la escena del escenario,
que hereda de stage_base.tscn (piso, límites, cámara y puntos de aparición).

Uso:  python3 tools/importar_escenarios.py
"""
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'assets', 'sprites', 'source')
OUT = os.path.join(ROOT, 'assets', 'stages')
STAGES = os.path.join(ROOT, 'scenes', 'fight', 'stages')
PANTALLA = (1152, 648)
BASE = '[ext_resource type="PackedScene" uid="uid://ds4jn8ipxxwwa" path="res://scenes/fight/stages/stage_base.tscn" id="1_base"]'

# Collages de 2 columnas x 3 filas separadas por líneas blancas: los casilleros se detectan solos.
# id, nombre del nodo, archivo de origen, casillero (columna, fila) o None si la imagen es un solo escenario
ESCENARIOS = [
    ('la_boca', 'LaBoca', 'escenario_la_boca.png', None),
    ('obelisco', 'Obelisco', 'escenarios_collage.png', (1, 0)),
    ('estadio', 'Estadio', 'escenarios_collage.png', (0, 1)),
    ('plaza_de_mayo', 'PlazaDeMayo', 'escenarios_collage.png', (1, 1)),
    ('puerto_madero', 'PuertoMadero', 'escenarios_collage.png', (0, 2)),
    ('barrio', 'Barrio', 'escenarios_collage.png', (1, 2)),
    ('bombonera', 'Bombonera', 'escenarios_collage_2.png', (0, 0)),
    ('estancia', 'Estancia', 'escenarios_collage_2.png', (1, 0)),
    ('caminito', 'Caminito', 'escenarios_collage_2.png', (0, 1)),
    ('gruas', 'Gruas', 'escenarios_collage_2.png', (1, 1)),
    ('congreso', 'Congreso', 'escenarios_collage_2.png', (0, 2)),
    ('chalten', 'Chalten', 'escenarios_collage_3.png', (0, 0)),
    ('santa_fe', 'SantaFe', 'escenarios_collage_3.png', (1, 0)),
    ('independiente', 'Independiente', 'escenarios_collage_3.png', (0, 1)),
    ('san_telmo', 'SanTelmo', 'escenarios_collage_3.png', (1, 1)),
    ('dique', 'Dique', 'escenarios_collage_3.png', (0, 2)),
    ('retiro', 'Retiro', 'escenarios_collage_3.png', (1, 2)),
    ('lugano', 'Lugano', 'escenarios_collage_4.png', (0, 0)),
    ('mataderos', 'Mataderos', 'escenarios_collage_4.png', (1, 0)),
    ('palermo', 'Palermo', 'escenarios_collage_4.png', (0, 1)),
    ('caballito', 'Caballito', 'escenarios_collage_4.png', (1, 1)),
    ('villa_crespo', 'VillaCrespo', 'escenarios_collage_4.png', (0, 2)),
    ('recoleta', 'Recoleta', 'escenarios_collage_4.png', (1, 2)),
]

# Collages con el nombre del lugar escrito arriba a la izquierda de cada casillero: (ancho, alto) del cartel.
# Se tapa copiando encima lo que hay justo a la derecha (cielo, árboles).
CARTELES = {'escenarios_collage_4.png': (245, 72)}


def casilleros(img):
    """Detecta las líneas blancas del collage y devuelve {(col, fila): (x0, y0, x1, y1)}."""
    W, H = img.size
    px = img.load()
    claro = lambda c: sum(c) / 3 > 215
    cols = [x for x in range(W) if sum(1 for y in range(0, H, 3) if claro(px[x, y])) > 0.9 * len(range(0, H, 3))]
    rows = [y for y in range(H) if sum(1 for x in range(0, W, 3) if claro(px[x, y])) > 0.9 * len(range(0, W, 3))]

    def tramos(lineas, total):
        cortes, out, ini = [], [], 0
        for v in lineas:   # agrupar líneas pegadas
            if cortes and v - cortes[-1][1] <= 1:
                cortes[-1][1] = v
            else:
                cortes.append([v, v])
        for a, b in cortes:
            out.append((ini, a))
            ini = b + 1
        out.append((ini, total))
        return out
    xs, ys = tramos(cols, W), tramos(rows, H)
    return {(c, r): (xs[c][0], ys[r][0], xs[c][1], ys[r][1]) for c in range(len(xs)) for r in range(len(ys))}


def main():
    os.makedirs(OUT, exist_ok=True)
    grillas = {}
    for sid, nodo, archivo, celda in ESCENARIOS:
        img = Image.open(os.path.join(SRC, archivo)).convert('RGB')
        if celda:
            if archivo not in grillas:
                grillas[archivo] = casilleros(img)
            x0, y0, x1, y1 = grillas[archivo][celda]
            img = img.crop((x0 + 2, y0 + 2, x1 - 2, y1 - 2))   # 2 px de margen para no arrastrar la línea blanca
        if archivo in CARTELES:
            cw, ch = CARTELES[archivo]
            img.paste(img.crop((cw, 0, 2 * cw, ch)), (0, 0))
        img.save(os.path.join(OUT, f'{sid}.png'))
        escala = round(max(PANTALLA[0] / img.width, PANTALLA[1] / img.height) + 0.005, 3)

        path = os.path.join(STAGES, f'stage_{sid}.tscn')
        uid = ''
        if os.path.exists(path):   # conservar el uid
            head = open(path, encoding='utf-8').readline()
            if 'uid="' in head:
                uid = head.split('uid="')[1].split('"')[0]
        txt = '\n'.join([
            '[gd_scene format=3 uid="%s"]' % uid if uid else '[gd_scene format=3]', '',
            BASE,
            f'[ext_resource type="Texture2D" path="res://assets/stages/{sid}.png" id="2_fondo"]', '',
            f'[node name="{nodo}" instance=ExtResource("1_base")]', '',
            '[node name="background" parent="."]',
            'texture_filter = 2',
            'texture = ExtResource("2_fondo")',
            f'scale = Vector2({escala:g}, {escala:g})', '',
        ])
        open(path, 'w', encoding='utf-8').write(txt)
        print(f'{sid}: {img.width}x{img.height} -> escala {escala:g}' + ('  (poca resolución)' if escala > 1.2 else ''))


if __name__ == '__main__':
    main()
