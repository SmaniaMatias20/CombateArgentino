# Cómo está armado el código

Godot 4.6, GDScript, renderizador **Compatibility** (para que ande en la web). Pantalla base de 1152×648.

## Flujo de pantallas

```
intro ──► menu ──► select ──► fight
            │        │  │        ▲
            │        │  └(Torre/Torneo)─► torre ──┘  (vuelve a la torre al ganar cada pelea)
            │        └(Supervivencia)──► fight ──► fight ... (una pelea tras otra)
            ├──► regiones (Torneo) ──► select
            ├──► vitrina
            └──► opciones ──► controles
```

- `scenes/menu/menu.gd` elige el modo (`Partida.modo`) y va a la selección, a Regiones, a la Vitrina o a Opciones. Importante: marca el input como manejado **antes** de cambiar de escena (después `get_viewport()` es null).
- `scenes/select/select_screen.gd`: luchador → rival → escenario. En Torre, Torneo y Supervivencia solo el luchador.
- `scenes/torre/torre.gd`: casilleros sobre el Obelisco, vidas, prepara cada pelea con `Partida.preparar_piso()` y al final campeón, copa, desbloqueos y final.
- `scenes/torneo/regiones.gd` / `vitrina.gd`: elegir región del torneo / ver copas y desbloqueos.
- `scenes/fight/fight_scene.gd`: la pelea. Lee de `Partida` qué cargar.

## `autoload/partida.gd` (singleton `Partida`)

Estado que pasa de una escena a otra y lo que se guarda en disco:

- **Selección:** `player_scene`, `enemy_scene`, `stage_scene`, `stage_noche`, `player_alt`, `enemy_alt`.
- **Modo:** `Modo { CPU, VERSUS, TORRE, PRACTICA, TUTORIAL, SUPERVIVENCIA }` y `dificultad` de la IA.
- **Torre:** `nueva_torre()`, `preparar_piso()`, `es_jefe()`, `torre_piso`, `torre_rivales`, `torre_vidas` (`VIDAS_TORRE = 3`), `PISOS_TORRE = 11`.
- **Torneo:** `REGIONES`, `ORDEN_REGIONES`, `PELEAS_TORNEO = 5`, `nuevo_torneo()`, `marcar_copa()` (bronce/plata/oro según `torneo_derrotas`), `nacional_destrabada()`, `traje_dorado()`. Usa la misma pantalla de torre.
- **Supervivencia:** `nueva_supervivencia()`, `preparar_supervivencia()` (rival y escenario al azar, dificultad `0,25 + 0,06 × vencidos`), `superv_gano()` (recupera `SUPERV_RECUPERA` = 30 %), `superv_perdio()` (guarda el récord), `superv_vida`, `superv_vencidos`, `superv_record`.
- **Catálogo:** `fighters()` (lee `scenes/fighters/*/`) y `stages()` (lee `scenes/fight/stages/stage_*.tscn`, más el secreto si está destrabado); nombres en `STAGE_NAMES`.
- **Guardado** (`user://combate_argentino.cfg`): `opciones` (incluye `tactil`, `tutorial_visto`), `torres_ganadas`, `copas`, `superv_record`, `teclas`. Funciones `cargar()`, `guardar()`, `marcar_torre()`, `asignar_tecla()`.

## La pelea (`scenes/fight/`)

| Archivo | Qué hace |
|---|---|
| `fight_scene.gd` | Carga escenario y luchadores, rounds, reloj, K.O. y doble K.O., fin de pelea según el modo (torre con vidas, supervivencia), efectos de golpe, súper, frases, práctica, empuje entre luchadores y estadísticas (`stats`, `anotar_golpe`, `mostrar_estadisticas`) |
| `hud.gd` | Barras de vida (con la franja de daño), súper, guardia (`set_guardia`), reloj, retratos, rounds ganados, carteles, contador de combo, cartel de súper |
| `pausa.gd` | Menú de pausa (congela el árbol con `get_tree().paused`) |
| `clima.gd` | Partículas de clima según el escenario |
| `globo.gd` | Globo de diálogo que escribe letra por letra |
| `lanzable.gd` | Objeto lanzado: vuela, choca, se rompe |
| `tutorial.gd` | Pasos del tutorial |
| `stages/stage_base.tscn` | Piso, paredes, cámara y puntos de aparición; cada escenario hereda de esta |

### Una pelea paso a paso

1. `_ready`: aplica opciones (tiempo, rounds), carga escenario, instancia luchadores, arma HUD, pausa, clima y trajes, y conecta señales.
2. `start_round`: en el round 1, las frases (`presentacion()`); carteles "ROUND N" y "¡PELEEN!"; activa a los luchadores.
3. `_process`: orientación de los luchadores, reloj, congelado y sacudida.
4. K.O. o tiempo → `end_round` → cámara lenta, carteles, frase de victoria → siguiente round o `end_match`.
5. `end_match`: según el modo, revancha, siguiente piso de la torre, siguiente rival de supervivencia o volver; después muestra el cuadro de estadísticas.

### Señales del luchador que usa la pelea

| Señal | Para qué |
|---|---|
| `health_changed(actual, máximo)` | Barra de vida |
| `knocked_out` | Termina el round |
| `golpeado(punto, golpe, bloqueado, ko)` | Chispas, congelado, sacudida y contador de combo |
| `super_cambio(valor)` / `super_inicio` | Barra de súper / presentación de la súper |
| `salto(pos)` / `aterrizo(pos)` | Polvito en el piso (también lo usan barrida y pique) |
| `guardia_cambio(valor)` | Rayita de guardia |
| `especial_usado(nombre, tipo)` | Cartel con el nombre sobre la cabeza; también «¡CONTRA!» (`contragolpe`) y «¡GUARDIA ROTA!» (`guardia_rota`) |

## El luchador (`scenes/fighters/base/base_fighter.gd`)

`CharacterBody2D` genérico; cada luchador es una escena con este script, su `AnimatedSprite2D` (animaciones `idle`, `walk`, `jump`, `crouch`, `attack`, `kick`, `special`, `block`, `hurt`, `ko`) y dos colisiones (`collision_standard`, `collision_crouch`).

- **Entrada:** `read_input()` devuelve un diccionario (`direction`, `jump`, `crouch`, `attack`, `kick`, `special`, `throw`, `super_golpe`) que sale de las teclas del esquema (`controls`: `solo`, `p1`, `p2`), del joystick (`joy`) o de la IA (`ai_input()`).
- **Golpes:** `attack(anim)` arranca la animación; `_on_frame_changed()` aplica el daño en el cuadro configurado.
- **Combos:** `puede_golpear()`, `puede_cancelar()`, `CADENA`, `combo_recibido`.
- **Súper:** `cargar_super()`, `puede_super()`, `hacer_super()`, `soltar_super()`.
- **Lanzables:** `puede_lanzar()`, `lanzar()`, `soltar_objeto()`. El objeto se busca en `assets/lanzables/<id>.png`.
- **Salto:** `efectos_de_salto()`, `deformar()`.
- **Especiales propios:** `tiene_especial()`, `hacer_especial()`, `golpe_especial()` (datos en `data/especiales.json`).
- **Agarre y derribos:** `puede_agarrar()`, `agarrar()`, `derribar()`, `invencible`.
- **Barrida:** `barrida()`, `seguir_barrida()` (golpe `"barrida"`: solo se bloquea agachado y derriba).
- **Contragolpe:** `aplicar_contra()` (×`CONTRA_FACTOR` si el rival está arrancando su golpe).
- **Pique:** `detectar_doble_toque()`, `pique()` (adelante corre; atrás saltito con invencibilidad).
- **Guardia:** `guardia`, `GUARDIA_MAX`, `romper_guardia()`; se gasta en `take_hit()` al bloquear.
- **Escape del rincón:** `arrinconado()`, `ESCAPE_EMPUJE`.
- **Estadísticas:** `golpes_tirados` (se suma en `usar()`).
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
