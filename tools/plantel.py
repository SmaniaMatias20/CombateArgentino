"""Combate Argentino · Plantel de luchadores y de dónde sale cada cuadro.

Cada luchador sale de una fila de una hoja de sprites (assets/sprites/source/).
`cuadros` dice qué figura de la fila va en cada animación (numeradas desde 1, de izquierda a derecha).
Un cuadro puede ser un número o una tupla (número, efecto, ...) para inventar poses que no están en la hoja:
  'respira'      la parte de arriba se achica 2 px (segundo cuadro de "quieto")
  'agacha'       piernas comprimidas (agachado improvisado)
  ('sube', n)    levanta la figura n px (balanceo al caminar)
"""

# Animaciones del juego: nombre -> (velocidad en cuadros por segundo, se repite)
ANIMS = {
    'idle': (3, True),
    'walk': (8, True),
    'crouch': (5, True),
    'jump': (5, True),
    'attack': (12, False),
    'special': (8, False),
}

HOJAS = {
    # 11 casilleros iguales por fila, fondo liso
    'barrio': dict(archivo='hoja_luchadores.png', tipo='grilla', columnas=11, filas=6),
    # figuras sueltas sobre fondo con degradé; los nombres ocupan los primeros 150 px
    'conceptos': dict(archivo='hoja_conceptos.png', tipo='figuras', filas=6, margen_izq=150),
}

# hoja "barrio": idle 1-2, walk 3-6, crouch 7, jump 8, attack 9-11
_BARRIO = dict(idle=[1, 2], walk=[3, 4, 5, 6], crouch=[7], jump=[8], attack=[9, 10, 11], special=[9, 10, 11])

PLANTEL = [
    dict(id='abuela', nombre='La Abuela', hoja='barrio', fila=1, cuadros=_BARRIO,
         stats=dict(speed=180, jump_force=-420, max_health=120)),
    dict(id='taxista', nombre='El Tachero', hoja='barrio', fila=2, cuadros=_BARRIO,
         stats=dict(speed=180, jump_force=-420, max_health=120)),
    dict(id='puma_porteno', nombre='El Puma Porteño', hoja='barrio', fila=3, cuadros=_BARRIO,
         stats=dict(speed=260, jump_force=-560, max_health=95)),
    dict(id='hincha', nombre='El Hincha', hoja='barrio', fila=6, cuadros=_BARRIO,
         stats=dict(speed=250, jump_force=-560, max_health=95)),

    dict(id='gaucho', nombre='El Gaucho', hoja='conceptos', fila=1,
         cuadros=dict(idle=[1, (1, 'respira')], walk=[2, 3, 4, 3], crouch=[6], jump=[7],
                      attack=[2, 9, 1], special=[1, 5, 5]),
         stats=dict(speed=220, jump_force=-520, max_health=110)),
    dict(id='cumbiera', nombre='La Cumbiera', hoja='conceptos', fila=2,
         cuadros=dict(idle=[1, (1, 'respira')], walk=[2, 3, 4, 3], crouch=[6], jump=[5],
                      attack=[9, 8, 1], special=[1, 7, 7]),
         stats=dict(speed=260, jump_force=-580, max_health=90)),
    dict(id='arbitro', nombre='El Árbitro', hoja='conceptos', fila=3,
         cuadros=dict(idle=[1, 2], walk=[1, (4, 'sube', 3), 2, (4, 'sube', 3)], crouch=[(4, 'agacha')], jump=[7],
                      attack=[4, 3, 1], special=[5, 6, 6]),
         stats=dict(speed=240, jump_force=-540, max_health=100)),
    dict(id='parrillero', nombre='El Parrillero', hoja='conceptos', fila=4,
         cuadros=dict(idle=[1, (1, 'respira')], walk=[1, (2, 'sube', 3), 1, (5, 'sube', 3)], crouch=[7], jump=[9],
                      attack=[4, 3, 2], special=[2, 6, 6]),
         stats=dict(speed=190, jump_force=-460, max_health=125)),
    dict(id='delivery', nombre='El Delivery', hoja='conceptos', fila=5, sin_logo=True,
         cuadros=dict(idle=[1, (1, 'respira')], walk=[2, 3, 4, 5], crouch=[6], jump=[8],
                      attack=[1, 9, 1], special=[6, 7, 7]),
         stats=dict(speed=290, jump_force=-560, max_health=90)),
    dict(id='garca', nombre='El Garca', hoja='conceptos', fila=6,
         cuadros=dict(idle=[1, (1, 'respira')], walk=[2, 3, 4, 5], crouch=[7], jump=[9],
                      attack=[1, 8, 1], special=[1, 6, 6]),
         stats=dict(speed=210, jump_force=-500, max_health=100)),
]
