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


## Animaciones nuevas desde hojas por filas (`tools/importar_filas.py`)

Para sumar o reemplazar animaciones de un luchador con hojas de una fila por movimiento (fondo verde liso, mirando a la derecha):

```
python3 tools/importar_filas.py delivery hoja.png 1:idle 2:victoria 3:jump 4:walk
python3 tools/importar_filas.py delivery hoja2.png 4:retroceder 5:agarre --escala=1.30
```

Recorta cada figura, saca el verde, la escala al tamaño del luchador y la apoya en el piso con el casco/cabeza en la misma columna que su `idle`. Después hay que sumar los cuadros a la escena del luchador (SpriteFrames) y correr `godot --headless --import`.

Animaciones opcionales que el juego usa si existen: `retroceder` (caminar hacia atrás), `victoria` (al ganar), `agarre` (al agarrar). Con una caminata de 8 o más cuadros no se hace la ida y vuelta automática.

Opciones: `fila:animación:cuadros` fuerza la cantidad de una fila; `--ropa-verde` para personajes con ropa verde o amarillo flúo (solo saca el verde puro y no corrige tonos verdosos). Las figuras se separan por manchas conectadas: un puño que invade el casillero de al lado sigue siendo de su dueño.

**Pedido ideal de hojas:** personaje de 220–250 px de alto, cuadros de 256×256, 8–12 cuadros por fila, fondo #00FF00. Mandar como archivo (el chat achica las imágenes a unos 2000 px de ancho).

## Remates (`data/remates.json`)

Nombre, frase y tipo de efecto de cada luchador. Hoja propia opcional en `assets/sprites/remates/<id>.png` (cuadros cuadrados en fila).

## Nombres de los luchadores (`data/nombres.json`)

Cada luchador tiene nombre de pila y apodo (su oficio, el `fighter_name` de la escena): «Damián, El Tío Borracho». La selección muestra el nombre grande y el apodo abajo; la presentación «DAMIÁN VS DOÑA EULALIA» con los apodos; el HUD de la pelea solo el apodo; carteles de victoria, torre, vitrina y finales usan el nombre. En el código: `Partida.nombres()`, y en el luchador `nombre_pila`, `nombre_corto()`, `nombre_completo()`.

## Copas (`assets/ui/copas/<region>.png`, `nacional.png`)

Una imagen a todo color por copa (512 × 512, fondo transparente), recortadas de `assets/sprites/source/copas/copas.png`. El nivel no tiñe la copa: se muestra con un brillo de fondo y un pedestal de bronce, plata u oro (`Estilo.copa`). Sin ganar, la copa se ve como silueta oscura.
