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
    ('playa_bristol', 'PlayaBristol', 'escenario_playa_bristol.png', None),
    ('la_plata', 'LaPlata', 'escenario_la_plata.png', None),
    ('colon', 'Colon', 'escenario_colon.png', None),
    ('cedron', 'Cedron', 'escenario_cedron.png', None),
    ('humahuaca', 'Humahuaca', 'escenario_humahuaca.png', None),
    ('polvorilla', 'Polvorilla', 'escenario_polvorilla.png', None),
    ('recoleta', 'Recoleta', 'escenario_recoleta.png', None),
    ('cabildo', 'Cabildo', 'escenario_cabildo.png', None),
    ('congreso', 'Congreso', 'escenario_congreso.png', None),
    ('lujan', 'Lujan', 'escenario_lujan.png', None),
    ('san_luis', 'SanLuis', 'escenario_san_luis.png', None),
    ('neuquen', 'Neuquen', 'escenario_neuquen.png', None),
    ('chubut', 'Chubut', 'escenario_chubut.png', None),
    ('catamarca', 'Catamarca', 'escenario_catamarca.png', None),
    ('santiago', 'Santiago', 'escenario_santiago.png', None),
    ('san_juan', 'SanJuan', 'escenario_san_juan.png', None),
    ('salta', 'Salta', 'escenario_salta.png', None),
    ('tucuman', 'Tucuman', 'escenario_tucuman.png', None),
    ('corrientes', 'Corrientes', 'escenario_corrientes.png', None),
    ('malvinas', 'Malvinas', 'escenario_malvinas.png', None),
    ('ushuaia', 'Ushuaia', 'escenario_ushuaia.png', None),
    ('formosa', 'Formosa', 'escenario_formosa.png', None),
    ('la_pampa', 'LaPampa', 'escenario_la_pampa.png', None),
    ('chaco', 'Chaco', 'escenario_chaco.png', None),
    ('obelisco', 'Obelisco', 'escenario_obelisco.png', None),
    ('caminito', 'Caminito', 'escenario_caminito.png', None),
    ('casa_rosada', 'CasaRosada', 'escenario_casa_rosada.png', None),
    ('villa_31', 'Villa31', 'escenario_villa_31.png', None),
    ('bariloche', 'Bariloche', 'escenario_bariloche.png', None),
    ('boliche', 'Boliche', 'escenario_boliche.png', None),
    ('iguazu', 'Iguazu', 'escenario_iguazu.png', None),
    ('mar_del_plata', 'MarDelPlata', 'escenario_mar_del_plata.png', None),
    ('purmamarca', 'Purmamarca', 'escenario_purmamarca.png', None),
    ('perito_moreno', 'PeritoMoreno', 'escenario_perito_moreno.png', None),
    ('retiro', 'Retiro', 'escenario_retiro.png', None),
    ('hospital', 'Hospital', 'escenario_hospital.png', None),
    ('estacion', 'Estacion', 'escenario_estacion.png', None),
    ('cordoba', 'Cordoba', 'escenario_cordoba.png', None),
    ('bombonera', 'Bombonera', 'escenario_bombonera.png', None),
    ('mendoza', 'Mendoza', 'escenario_mendoza.png', None),
    ('rosario', 'Rosario', 'escenario_rosario.png', None),
    ('talampaya', 'Talampaya', 'escenario_talampaya.png', None),
    ('entre_rios', 'EntreRios', 'escenario_entre_rios.png', None),
]

# Collages con el nombre del lugar escrito arriba a la izquierda de cada casillero: (ancho, alto) del cartel.
# Se tapa copiando encima lo que hay justo a la derecha (cielo, árboles).
CARTELES = {}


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
