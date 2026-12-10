# Cómo está armado el código

Godot 4.6, GDScript, renderizador **Compatibility** (para que ande en la web). Pantalla base de 1152×648.

## Flujo de pantallas

```
menu  ──►  select  ──►  fight
  │          │            ▲
  │          └─(Torre)─► torre ──┘   (y vuelve a la torre al ganar cada piso)
  └──► opciones ──► controles
```

- `scenes/menu/menu.gd` elige el modo (`Partida.modo`) y va a la selección (u Opciones).
- `scenes/select/select_screen.gd`: luchador → rival → escenario (en la Torre solo el luchador). Deja todo en `Partida`.
- `scenes/torre/torre.gd`: muestra los pisos, prepara cada pelea con `Partida.preparar_piso()` y al final muestra campeón, desbloqueos y final.
- `scenes/fight/fight_scene.gd`: la pelea. Lee de `Partida` qué cargar.

## `autoload/partida.gd` (singleton `Partida`)

Estado que pasa de una escena a otra y lo que se guarda en disco:

- **Selección:** `player_scene`, `enemy_scene`, `stage_scene`, `stage_noche`, `player_alt`, `enemy_alt`.
- **Modo:** `Modo { CPU, VERSUS, TORRE, PRACTICA }` y `dificultad` de la IA.
- **Torre:** `nueva_torre()`, `preparar_piso()`, `es_jefe()`, `torre_piso`, `torre_rivales`.
- **Catálogo:** `fighters()` (lee `scenes/fighters/*/`) y `stages()` (lee `scenes/fight/stages/stage_*.tscn`, más el secreto si está destrabado).
- **Guardado** (`user://combate_argentino.cfg`): `opciones`, `torres_ganadas`, `teclas`. Funciones `cargar()`, `guardar()`, `marcar_torre()`, `asignar_tecla()`.

## La pelea (`scenes/fight/`)

| Archivo | Qué hace |
|---|---|
| `fight_scene.gd` | Carga escenario y luchadores, rounds, reloj, K.O., fin de pelea según el modo, efectos de golpe, súper, frases, práctica |
| `hud.gd` | Barras de vida (con la franja de daño), súper, reloj, retratos, rounds ganados, carteles, contador de combo, cartel de súper |
| `pausa.gd` | Menú de pausa (congela el árbol con `get_tree().paused`) |
| `clima.gd` | Partículas de clima según el escenario |
| `globo.gd` | Globo de diálogo que escribe letra por letra |
| `lanzable.gd` | Objeto lanzado: vuela, choca, se rompe |
| `stages/stage_base.tscn` | Piso, paredes, cámara y puntos de aparición; cada escenario hereda de esta |

### Una pelea paso a paso

1. `_ready`: aplica opciones (tiempo, rounds), carga escenario, instancia luchadores, arma HUD, pausa, clima y trajes, y conecta señales.
2. `start_round`: en el round 1, las frases (`presentacion()`); carteles "ROUND N" y "¡PELEEN!"; activa a los luchadores.
3. `_process`: orientación de los luchadores, reloj, congelado y sacudida.
4. K.O. o tiempo → `end_round` → cámara lenta, carteles, frase de victoria → siguiente round o `end_match`.
5. `end_match`: según el modo, revancha, siguiente piso de la torre o volver.

### Señales del luchador que usa la pelea

| Señal | Para qué |
|---|---|
| `health_changed(actual, máximo)` | Barra de vida |
| `knocked_out` | Termina el round |
| `golpeado(punto, golpe, bloqueado, ko)` | Chispas, congelado, sacudida y contador de combo |
| `super_cambio(valor)` / `super_inicio` | Barra de súper / presentación de la súper |
| `salto(pos)` / `aterrizo(pos)` | Polvito en el piso |

## El luchador (`scenes/fighters/base/base_fighter.gd`)

`CharacterBody2D` genérico; cada luchador es una escena con este script, su `AnimatedSprite2D` (animaciones `idle`, `walk`, `jump`, `crouch`, `attack`, `kick`, `special`, `block`, `hurt`, `ko`) y dos colisiones (`collision_standard`, `collision_crouch`).

- **Entrada:** `read_input()` devuelve un diccionario (`direction`, `jump`, `crouch`, `attack`, `kick`, `special`, `throw`, `super_golpe`) que sale de las teclas del esquema (`controls`: `solo`, `p1`, `p2`), del joystick (`joy`) o de la IA (`ai_input()`).
- **Golpes:** `attack(anim)` arranca la animación; `_on_frame_changed()` aplica el daño en el cuadro configurado.
- **Combos:** `puede_golpear()`, `puede_cancelar()`, `CADENA`, `combo_recibido`.
- **Súper:** `cargar_super()`, `puede_super()`, `hacer_super()`, `soltar_super()`.
- **Lanzables:** `puede_lanzar()`, `lanzar()`, `soltar_objeto()`. El objeto se busca en `assets/lanzables/<id>.png`.
- **Salto:** `efectos_de_salto()`, `deformar()`.
- **Práctica:** `modo_practica`, `practica_vida`.
- `altura`: alto del cuerpo (de la colisión), para ubicar efectos.

## Herramientas (`tools/`, Python 3 + Pillow)

| Script | Para qué |
|---|---|
| `importar_hoja.py` + `plantel.py` | Recorta las hojas de `assets/sprites/source/` y genera los cuadros y escenas de los luchadores. **Reescribe las escenas**: después correr `aplicar_tamanos.py` |
| `aplicar_tamanos.py` | Altura, colisión y vida por tamaño (se puede correr las veces que haga falta) |
| `importar_escenarios.py` | Genera fondos y escenas de escenarios |
| `procesar_lanzables.py` | Recorta hojas de objetos lanzables con fondo verde |
| `generar_sprites.py` | Sprites provisorios dibujados por código (ya no se usan) |

## Prueba de resistencia (`tools/prueba_resistencia.gd`)

```
godot --headless --fixed-fps 60 -s tools/prueba_resistencia.gd -- 120 1
```

La computadora pelea contra sí misma (Contra la PC, Torre y Práctica, con tiempos y escenarios al azar) y en cada cuadro se revisa que no pase nada raro: vida fuera de rango, luchador fuera de la pantalla o cayendo sin piso, un luchador trabado (atacando, en el piso o en la súper sin que la animación avance), cámara lenta que no se va, luchadores superpuestos, peleas que no terminan. Al final lista cada problema con los luchadores, el escenario y el segundo. Conviene correrla después de cada cambio en la pelea.
