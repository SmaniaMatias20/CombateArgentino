# Combate Argentino

Juego de pelea 2D hecho en **Godot 4.6**, con luchadores, escenarios y humor bien argentinos: La Abuela contra El Patovica en la puerta del boliche, El Tachero contra El Gaucho en Talampaya, con granizo en Córdoba y nieve en Bariloche.

![Plantel](tools/plantel_preview.png)

## Cómo abrirlo y jugarlo

1. Instalá [Godot 4.6](https://godotengine.org/download) (la versión estándar alcanza).
2. Abrí Godot, elegí **Importar** y seleccioná el archivo `project.godot` de esta carpeta.
3. Apretá **F5** (o el botón ▶). El juego arranca en el menú principal.

Para generar las versiones para compartir (web para itch.io y Windows) mirá [docs/EXPORTAR.md](docs/EXPORTAR.md).

## Qué tiene

- **30 luchadores** con tamaño, vida, velocidad, objeto lanzable, frases y final propios.
- **19 escenarios** de todo el país, más uno secreto, con **clima según la región**: lluvia, tormenta, llovizna, nieve, ventisca, granizo y viento.
- **Modos:** La Torre (8 pisos con jefe final y dificultad creciente), Contra la PC, Versus para 2 jugadores (mismo teclado o dos joysticks) y Práctica.
- **Pelea:** golpe, patada, especial, bloqueo, salto, objeto lanzable, **combos** encadenados y **barra de súper**.
- **IA** con estilos (agresivo, tanque, tirador, equilibrado) que castiga errores, salta objetos y usa combos y súper.
- **Efectos:** chispas por tipo de golpe, congelado al impactar, sacudida de cámara, polvo al saltar y caer.
- **Frases** en globos de historieta antes de pelear y al ganar.
- **Progreso guardado:** torres ganadas, trajes alternativos y escenario secreto. **Opciones** guardadas y **teclas configurables**.
- **Pausa** con reintentar, ver controles y salir.

## Controles (de fábrica; se cambian en Opciones > Controles)

| Acción | Un jugador | Versus J1 | Versus J2 | Joystick |
|---|---|---|---|---|
| Moverse | ← → | A D | ← → | Cruceta / palanca |
| Saltar | Espacio | W | ↑ | A |
| Agacharse / cubrirse | Shift | S | ↓ | Abajo |
| Golpe | J | F | J | X |
| Patada | L | H | L | B |
| Especial | K | G | K | Y |
| Lanzar objeto | I | R | I | RB |
| Súper | O | E | O | LB |
| Pausa | ESC | ESC | ESC | Start |

Para cubrirse: agacharse o caminar hacia atrás. Combo: si el golpe conecta, seguí con patada y después especial.

## Documentación

| Documento | Qué cuenta |
|---|---|
| [docs/JUGABILIDAD.md](docs/JUGABILIDAD.md) | Reglas y números: daño, combos, súper, lanzables, IA, torre, desbloqueos, clima, tamaños |
| [docs/LUCHADORES.md](docs/LUCHADORES.md) | Los 30 luchadores con sus números, estilo de IA y objeto |
| [docs/CODIGO.md](docs/CODIGO.md) | Cómo está armado el código: escenas, scripts, señales y flujo de una pelea |
| [docs/CONTENIDO.md](docs/CONTENIDO.md) | Cómo agregar o cambiar luchadores, escenarios, lanzables, frases, finales y efectos |
| [docs/EXPORTAR.md](docs/EXPORTAR.md) | Cómo generar la versión web (itch.io) y la de Windows |
| [docs/PENDIENTES.md](docs/PENDIENTES.md) | Lo que falta y las ideas para después |

## Estructura de carpetas

```
autoload/partida.gd        estado global: modo, selección, torre, opciones, progreso, teclas
scenes/menu/               menú principal
scenes/select/             selección de luchadores y escenario
scenes/torre/              pantalla de la torre (pisos, rival que sigue, campeón y final)
scenes/opciones/           opciones y configuración de teclas
scenes/fight/              la pelea: fight_scene, HUD, pausa, clima, globos, objetos lanzados, escenarios
scenes/fighters/           un .tscn por luchador; base/ tiene el luchador genérico (base_fighter.gd)
assets/sprites/fighters/   cuadros de animación de cada luchador
assets/sprites/source/     hojas originales de donde salen los sprites (no se exportan)
assets/stages/             fondos de los escenarios
assets/lanzables/          objetos lanzables (8 cuadros: 4 de vuelo, 4 de impacto)
assets/fx/                 efectos de golpe (9 cuadros cada uno)
assets/ui/hud/             barra de vida, reloj y retratos
assets/fonts/              tipografía DejaVu Sans Bold (licencia libre, ver DejaVu-LICENCIA.txt)
data/frases.json           frases de presentación y victoria
data/finales.json          finales de la torre
tools/                     scripts de Python para importar y procesar gráficos
```

## Créditos

Gráficos de luchadores, escenarios, efectos y objetos: generados a pedido para el juego.
Tipografía: DejaVu Sans (licencia libre Bitstream Vera / DejaVu).
