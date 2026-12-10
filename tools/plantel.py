"""Combate Argentino · Plantel de luchadores y de dónde sale cada cuadro.

Cada luchador sale de una fila de una hoja de sprites (assets/sprites/source/).
`cuadros` dice qué figura de la fila va en cada animación (numeradas desde 1, de izquierda a derecha).
Un cuadro puede ser un número o una tupla (número, efecto, ...) para inventar poses que no están en la hoja:
  'respira'      la parte de arriba se achica 2 px (segundo cuadro de "quieto")
  'agacha'       piernas comprimidas (agachado improvisado)
  ('sube', n)    levanta la figura n px (balanceo al caminar)
En las hojas de un solo personaje (tipo 'croma') el número es fila * 100 + cuadro: 203 = fila 2, cuadro 3.
`golpe` dice en qué cuadro (desde 0) de cada golpe se conecta; si no está, es el segundo.
"""

# Animaciones del juego: nombre -> (velocidad en cuadros por segundo, se repite)
ANIMS = {
    'idle': (3, True),
    'walk': (8, True),
    'crouch': (12, False),
    'jump': (8, False),
    'attack': (12, False),
    'kick': (12, False),
    'special': (10, False),
    'hurt': (10, False),
    'block': (10, False),
    'ko': (9, False),
}

HOJAS = {
    # 11 casilleros iguales por fila, fondo liso
    'barrio': dict(archivo='hoja_luchadores.png', tipo='grilla', columnas=11, filas=6),
    # figuras sueltas sobre fondo con degradé; los nombres ocupan los primeros 150 px
    'conceptos': dict(archivo='hoja_conceptos.png', tipo='figuras', filas=6, margen_izq=150),
    # una hoja por personaje, fondo verde, 4 filas
    **{n: dict(archivo=f'hoja_{n}.png', tipo='croma', filas=4)
       for n in ('gaucho', 'cumbiera', 'arbitro', 'delivery', 'parrillero', 'garca', 'abuela', 'taxista', 'hincha', 'colectivero', 'rockero', 'kiosquero', 'patovica', 'gendarme')},
}

# Las hojas de 10 cuadros por fila (Árbitro, Delivery, Parrillero, Garca, Abuela, Tachero, Hincha, Colectivero, Rockero, Kiosquero, Patovica, Gendarme) vienen todas igual:
#   fila 1: quieto, caminar 2-5, agacharse 6-10      fila 2: guardia, piña 3, patada 6-8
#   fila 3: especial                                  fila 4: golpeado 1-4, caída 5-7, tirado 8-9
_GOLPES = dict(attack=[202, 203, 203, 204], kick=[206, 207, 208, 208, 209])
_CAIDA = dict(hurt=[402, 403, 402], ko=[404, 405, 406, 407, 408, 409])

PLANTEL = [
    dict(id='gaucho', nombre='El Gaucho', hoja='gaucho',
         cuadros=dict(idle=[101, 102, 103, 104, 105], walk=[106, 107, 108, 109, 110, 111], crouch=[202, 203],
                      jump=[206, 207, 208, 209], attack=[301, 302, 302, 301], kick=[310, 311, 312, 313, 314],
                      special=[303, 304, 305, 306, 307, 308], hurt=[402, 403, 402], block=[211, 212],
                      ko=[404, 405, 406, 407, 408, 409]),
         golpe=dict(attack=1, kick=3, special=3),
         stats=dict(speed=220, jump_force=-520, max_health=110)),
    dict(id='cumbiera', nombre='La Cumbiera', hoja='cumbiera', alto=205,
         cuadros=dict(idle=[101, 102, 103, 104, 105], walk=[106, 107, 108, 109, 110, 111, 112], crouch=[202, 203],
                      jump=[206, 207, 208, 209], attack=[301, 302, 303, 304], kick=[306, 307, 308, 309, 311],
                      special=[312, 313, 314, 315, 316], hurt=[402, 403, 402], block=[211, 212],
                      ko=[404, 405, 406, 407, 408, 409]),
         golpe=dict(attack=1, kick=2, special=3),
         stats=dict(speed=260, jump_force=-580, max_health=90)),
    dict(id='arbitro', nombre='El Árbitro', hoja='arbitro',
         cuadros=dict(idle=[201, (201, 'respira')], walk=[102, 103, 104, 105], crouch=[106, 107],
                      jump=[108, 109, 110], attack=[203, 204, 204, 205], kick=[207, 208, 209, 209, 210],
                      special=[302, 303, 304, 305, 306, 306], hurt=[402, 403, 402], block=[310, 311],
                      ko=[405, 406, 407, 408, 409, 410]),
         golpe=dict(attack=1, kick=2, special=4),
         stats=dict(speed=240, jump_force=-540, max_health=100)),
    dict(id='parrillero', nombre='El Parrillero', hoja='parrillero', alto=232,
         cuadros=dict(idle=[101, (101, 'respira')], walk=[102, 103, 104, 105], crouch=[106, 107], jump=[206],
                      special=[301, 302, 303, 304, 305, 306, 307, 307, 308], block=[202], **_GOLPES, **_CAIDA),
         golpe=dict(attack=1, kick=2, special=5),
         stats=dict(speed=190, jump_force=-460, max_health=125)),
    dict(id='delivery', nombre='El Delivery', hoja='delivery',
         cuadros=dict(idle=[101, (101, 'respira')], walk=[102, 103, 104, 105], crouch=[106, 107], jump=[206],
                      special=[302, 303, 304, 305, 306, 307, 307, 309], block=[202], **_GOLPES, **_CAIDA),
         golpe=dict(attack=1, kick=2, special=6),
         stats=dict(speed=290, jump_force=-560, max_health=90)),
    dict(id='garca', nombre='El Garca', hoja='garca',
         cuadros=dict(idle=[109, (109, 'respira')], walk=[102, 103, 104, 105], crouch=[106, 107], jump=[206],
                      special=[304, 305, 306, 307, 308, 308, 309], block=[202], **_GOLPES, **_CAIDA),
         golpe=dict(attack=1, kick=2, special=4),
         stats=dict(speed=210, jump_force=-500, max_health=100)),
    dict(id='abuela', nombre='La Abuela', hoja='abuela', alto=195,
         cuadros=dict(idle=[101, (101, 'respira')], walk=[102, 103, 104, 105], crouch=[106, 107], jump=[206],
                      special=[306, 307, 308, 308, 309], block=[202], **_GOLPES, **_CAIDA),
         golpe=dict(attack=1, kick=2, special=2),
         stats=dict(speed=180, jump_force=-420, max_health=120)),
    dict(id='taxista', nombre='El Tachero', hoja='taxista', alto=228,
         cuadros=dict(idle=[101, (101, 'respira')], walk=[102, 103, 104, 105], crouch=[106, 107], jump=[206],
                      special=[302, 303, 304, 305, 306, 307, 309], block=[202], **_GOLPES, **_CAIDA),
         golpe=dict(attack=1, kick=2, special=4),
         stats=dict(speed=180, jump_force=-420, max_health=120)),
    dict(id='hincha', nombre='El Hincha', hoja='hincha', alto=228,
         cuadros=dict(idle=[101, (101, 'respira')], walk=[102, 103, 104, 105], crouch=[106, 107], jump=[206],
                      special=[301, 302, 303, 304, 305, 305, 307], block=[202], **_GOLPES, **_CAIDA),
         golpe=dict(attack=1, kick=2, special=4),
         stats=dict(speed=250, jump_force=-560, max_health=95)),
    dict(id='colectivero', nombre='El Colectivero', hoja='colectivero', alto=228,
         cuadros=dict(idle=[101, (101, 'respira')], walk=[102, 103, 104, 105], crouch=[106, 107], jump=[206],
                      special=[302, 303, 304, 305, 306, 307, 307, 308], block=[202], **_GOLPES, **_CAIDA),
         golpe=dict(attack=1, kick=2, special=5),
         stats=dict(speed=200, jump_force=-470, max_health=115)),
    dict(id='rockero', nombre='El Rockero', hoja='rockero',
         cuadros=dict(idle=[101, (101, 'respira')], walk=[102, 103, 104, 105], crouch=[106, 107], jump=[206],
                      special=[301, 303, 304, 305, 306, 307, 307, 308], block=[202], **_GOLPES, **_CAIDA),
         golpe=dict(attack=1, kick=2, special=5),
         stats=dict(speed=240, jump_force=-540, max_health=100)),
    dict(id='kiosquero', nombre='El Kiosquero', hoja='kiosquero', alto=228,
         cuadros=dict(idle=[101, (101, 'respira')], walk=[102, 103, 104, 105], crouch=[106, 107], jump=[206],
                      special=[302, 303, 304, 305, 306, 307, 307, 308], block=[202], **_GOLPES, **_CAIDA),
         golpe=dict(attack=1, kick=2, special=5),
         stats=dict(speed=200, jump_force=-470, max_health=115)),
    dict(id='patovica', nombre='El Patovica', hoja='patovica', alto=232,
         cuadros=dict(idle=[101, (101, 'respira')], walk=[102, 103, 104, 105], crouch=[106, 107], jump=[206],
                      special=[301, 302, 304, 305, 306, 307, 307, 308], block=[202], **_GOLPES, **_CAIDA),
         golpe=dict(attack=1, kick=2, special=5),
         stats=dict(speed=190, jump_force=-450, max_health=130)),
    dict(id='gendarme', nombre='El Gendarme', hoja='gendarme',
         cuadros=dict(idle=[101, (101, 'respira')], walk=[102, 103, 104, 105], crouch=[106, 107], jump=[206],
                      special=[301, 302, 303, 304, 305, 305, 308], block=[301], **_GOLPES, **_CAIDA),
         golpe=dict(attack=1, kick=2, special=4),
         stats=dict(speed=230, jump_force=-520, max_health=110)),
]
