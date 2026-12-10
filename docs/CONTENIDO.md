# Agregar o cambiar contenido

## Frases y finales

- **Frases:** `data/frases.json`. Por luchador (`id` = nombre de su carpeta): `intro` (antes de pelear) y `victoria`. Se elige una al azar. Si falta un luchador, simplemente no habla.
- **Finales de la torre:** `data/finales.json`, un texto por luchador.

## Un luchador nuevo

1. Conseguí su hoja de sprites y ponela en `assets/sprites/source/`.
2. Agregalo en `tools/plantel.py` (de qué fila y qué cuadro sale cada animación) y corré `python3 tools/importar_hoja.py <id>`.
3. Corré `python3 tools/aplicar_tamanos.py` (y si tiene que ser petiso, alto o grandote, agregalo a la tabla `ALTURA`).
4. En su `scenes/fighters/<id>/<id>.tscn`, ajustá `fighter_name`, `max_health`, `speed`, daños, alcances y cuadros de golpe.
5. Agregá su objeto en `assets/lanzables/<id>.png`, sus frases y su final.

El juego lo encuentra solo: la selección, la torre y la IA leen la carpeta `scenes/fighters/`.

## Un objeto lanzable

Hoja con fondo **verde plano (#00FF00)**, una fila por luchador, 8 columnas: 4 cuadros de vuelo (girando) y 4 de impacto (rompiéndose). Sin líneas ni nombres.

```
python3 tools/procesar_lanzables.py hoja.png assets/lanzables id1 id2 id3 id4 id5
```

Sale una tira de 8 cuadros de 192×192 por luchador. Si el objeto tiene partes verdes, pedí la hoja con fondo magenta (el script se adapta cambiando la detección de color).

## Un escenario

1. Poné la imagen en `assets/sprites/source/` y agregala a la lista `ESCENARIOS` de `tools/importar_escenarios.py`; corré el script. Genera `assets/stages/<id>.png` y `scenes/fight/stages/stage_<id>.tscn`.
2. Nombre lindo: `STAGE_NAMES` en `autoload/partida.gd`.
3. Clima: `POR_ESCENARIO` en `scenes/fight/clima.gd`.

## Efectos de golpe

Los golpes usan los efectos en pixel art `px_*` (10 cuadros de 160×160): `px_debil` (golpe), `px_medio` y `px_corte` (patada, objeto), `px_fuerte` (especial, agarre, súper), `px_onda` (bloqueo), `px_explosion` (súper y K.O.), `px_polvo` (saltos, caídas, agarre) y `px_mareo` (K.O.). Los pintados de antes siguen en la carpeta y algunos se usan (la grieta del K.O. y el anillo de la súper).

Tiras de cuadros cuadrados en `assets/fx/`. Cuáles se usan para cada golpe se define en `on_golpe()` de `scenes/fight/fight_scene.gd`. Los que brillan (`FX_BRILLO`) se dibujan sumando luz, así el fondo negro desaparece. Disponibles: fuego, corte_azul, salpicadura, polvo, lineas, estrella_azul, anillo_violeta, piedras, estrellas_mareo, grieta (salpicadura y piedras todavía no se usan).

## HUD

Gráficos en `assets/ui/hud/` (marco y rellenos de la barra, marco del retrato, marco del reloj, dígitos normales y urgentes). `hud.gd` documenta las medidas de cada uno.
