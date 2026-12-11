# Jugabilidad: reglas y números

Todos los números están en el código y se pueden ajustar. Al lado de cada sección figura el archivo y la constante.

## Golpes básicos (`scenes/fighters/base/base_fighter.gd`)

| Golpe | Daño | Alcance | Notas |
|---|---|---|---|
| Golpe (J) | 8 | 125 px | El más rápido |
| Patada (L) | 11 | 145 px | |
| Especial (K) | 15 | 165 px | Solo desde el piso |

Esos son los valores por defecto. Cada luchador puede cambiarlos en su `.tscn` (`attack_damage`, `kick_reach`, etc.) y define en qué cuadro de la animación conecta el golpe (`attack_hit_frame`, `kick_hit_frame`, `special_hit_frame`).

- **Aturdido al recibir un golpe:** 0,35 s (`HITSTUN`).
- **Bloqueo:** agachado, o caminando hacia atrás estando de pie. Pasa el 20 % del daño (`BLOCK_FACTOR`), pero lo que entra cubriéndose nunca te deja K.O.: como mínimo queda 1 de vida.
- **Empate** (por tiempo o doble K.O.): suma un round cada uno, como en Street Fighter. Si así ganarían los dos, se juega un round de desempate.
- **Golpes desde un salto:** no se pueden bloquear agachado; hay que cubrirse parado (caminando hacia atrás). Así el salto rompe la defensa del que se queda agachado.
- **Margen de entrada:** cada tecla se recuerda 0,15 s (`MARGEN_MS`): si la apretás un poquito antes de tiempo, el golpe sale igual. Hace mucho más fáciles los combos.

## Barrida, contragolpe y pique

- **Barrida** (agachado + patada): se desliza hacia adelante ~0,3 s, pega 9 (`BARRIDA_DANO`) a un rival en el piso a menos de 140 px y lo derriba. Solo se bloquea agachado. La IA la usa contra el que se cubre parado.
- **Contragolpe**: si el golpe entra mientras el rival arranca el suyo (atacando y sin haber conectado), hace ×1,3 (`CONTRA_FACTOR`) y aparece «¡CONTRA!».
- **Pique**: doble toque (menos de 260 ms, `DOBLE_TOQUE_MS`) hacia el rival = corrida corta rápida; hacia atrás = saltito con 0,2 s de invencibilidad. La IA pica para acortar distancia.

## Burla

Botón propio (U; Versus J1: T; J2: U; joystick: Select; se cambia en Controles). El luchador hace su pose de victoria y dice una burla en globo (`data/burlas.json`: 3 propias por luchador y 10 generales bien argentinas, 70 % propias). Carga 12 de súper (`BURLA_SUPER`) pero durante 0,9 s (`BURLA_DURA`) no se puede cubrir ni moverse, y si le pegan entra ×1,25 (`BURLA_CASTIGO`). Una cada 4 s. La IA se burla a veces cuando el rival está lejos o en el piso.

## Guardia

Cada golpe parado gasta guardia (`daño × 1,8 + 5` sobre 100, `GUARDIA_MAX`). Tras 1 s sin parar golpes se recarga a 14/s. Si llega a 0: «¡GUARDIA ROTA!», 1,3 s mareado (`GUARDIA_ROTA_STUN`). Se ve como una rayita celeste (roja si queda poca) debajo de la súper.

## Supervivencia

Modo del menú. Elegís luchador y peleás contra rivales al azar, un round cada uno, con una sola barra de vida: al ganar recuperás el 30 % (`SUPERV_RECUPERA`) y la IA sube 0,06 de dificultad por rival. El récord se guarda (`superv_record`).

## Estadísticas

Al terminar cada combate (menos práctica y tutorial) aparece un cuadro con golpes que entraron, parados, mejor combo, contragolpes, guardias rotas y puntería (golpes que tocaron / golpes tirados).

## Remates

Si el golpe que define el combate (el K.O. del round que da la victoria) es un **especial o la súper**, el ganador hace su **remate**: cámara lenta, zoom, pantalla oscura, cartel «¡REMATE!» con el nombre, un efecto propio y su frase. No hay remates en Práctica ni en Tutorial.

Los datos están en `data/remates.json` (`nombre`, `frase`, `tipo`). Tipos: `aplastar` (le cae su objeto gigante), `lluvia` (le llueven objetos), `volar` (sale volando hasta el cielo), `fuego`, `explosion`, `mareo` y `rayo`. Si existe `assets/sprites/remates/<id>.png` (cuadros cuadrados en fila), el ganador hace esa animación; si no, usa su especial.

## Agarre

**Solo lo tienen los luchadores con animación de agarre** (`agarre` en su escena): hoy El Delivery, El Kiosquero, El Plomero, El Hincha y El Rockero. Los demás no pueden agarrar (golpe + patada juntos hace un golpe normal) y la IA tampoco lo intenta. Se suma solo al importar su hoja.

**Zafarse:** el agarre tarda 0,25 s en cerrarse (`AGARRE_DEMORA`). Si el agarrado aprieta golpe + patada juntos en ese momento (o hasta 120 ms antes, `ZAFAR_ANTES_MS`), se suelta: «¡SE ZAFÓ!», los dos se separan y el que agarró queda 0,3 s sin poder actuar. Cualquier luchador puede zafarse, tenga o no agarre propio. La IA se zafa entre un 5 % y un 45 % de las veces según la dificultad.

**Golpe + patada juntos** (apretados con menos de 0,13 s de diferencia), pegado al rival (100 px). **No se puede bloquear**: saca 14 y lo derriba. Si el rival no está cerca, es un manotazo al aire que te deja expuesto. La IA lo usa contra quien se encierra cubriéndose. En pantalla táctil: apretar GOLPE y PATADA a la vez.

## Derribos

Tiran al rival al piso: el agarre, la súper, el especial que cierra un combo y el tercer golpe seguido de un combo. El caído queda 0,6 s en el piso y se levanta con 0,4 s de protección (`DERRIBO_PISO`, `LEVANTARSE_PROTEGIDO`): mientras tanto no le entran golpes ni objetos, y la IA espera.
- **Empujón:** 320 px/s al recibir (`KNOCKBACK`); menos si estaba bloqueando o si está en pleno combo.
- **Contra la PC**, la IA pega entre 0,85 y 1,25 veces su daño según la dificultad.

## Combos

Si un golpe **conecta** (aunque el rival se cubra), se puede **cancelar** en uno de más arriba en la cadena:

**golpe → patada → especial → súper** (la súper solo si la barra está llena)

- Al cancelar, el luchador da un pasito hacia el rival y el rival sigue aturdido hasta que llegue el golpe, así el combo no se corta solo.
- Cada golpe del combo pega un 12 % menos que el anterior, con un mínimo del 40 % (`COMBO_BAJA`, `COMBO_MIN`).
- En pantalla aparece "2 GOLPES", "3 GOLPES"… del lado del que pega.
- La IA también encadena combos, más seguido cuanto más difícil.

## Barra de súper

- **Carga:** pegar suma 1,2 por punto de daño + 1; recibir suma 0,5 por punto de daño (+1 si se cubrió). Máximo 100.
- La carga se mantiene entre rounds.
- **Usarla (O):** con la barra llena, desde el piso. Se congela la pelea, se oscurece el escenario y aparece el cartel con el retrato.
- **Golpe:** 30 de daño, alcance 260 px. Bloqueada igual saca el 35 % (`SUPER_DANO`, `SUPER_ALCANCE`, `SUPER_BLOQUEO`).

## Objetos lanzables (`scenes/fight/lanzable.gd`)

- Cada luchador tira el suyo (I). 10 de daño, 560 px/s, sale a la altura del pecho.
- Uno por vez en pantalla y uno cada 2,2 s (`LANZAR_ESPERA` en el luchador base).
- Se bloquea como un golpe, se esquiva saltando, y dos objetos que se cruzan se rompen.
- Pegar con el objeto también carga la súper.

## IA (`ai_input` en `base_fighter.gd`)

Cada luchador tiene un estilo, que sale de sus números o se fuerza en el Inspector con `estilo_ia`:

| Estilo | Quiénes (automático) | Cómo pelea |
|---|---|---|
| Agresivo | velocidad ≥ 250 | Siempre encima, casi no retrocede |
| Tanque | vida ≥ 125 | Se cubre más y castiga |
| Tirador | Mago, Tarotista, Bruja, Influencer, Kiosquero | Mantiene distancia y tira su objeto seguido |
| Equilibrado | el resto | Un poco de todo |

Todos: castigan golpes errados, pegan patada si les caés de un salto, saltan objetos, no repiten siempre el mismo golpe, no sueltan al rival contra la pared y usan la súper cerca. La **dificultad** (0 a 1) acelera las reacciones y sube todas esas probabilidades.

## Dificultad, tiempo y rounds (Opciones)

| Opción | Valores | De fábrica |
|---|---|---|
| Dificultad contra la PC | Fácil (0,15), Normal (0,4), Difícil (0,7), Imposible (1,0) | Normal |
| Tiempo por round | 30, 45, 60, 99 s o sin límite (∞) | 60 |
| Rounds para ganar | 1, 2 o 3 | 2 |
| Pantalla completa | Sí / No | No |

Se guardan en `user://combate_argentino.cfg` (en Windows: `%APPDATA%\Godot\app_userdata\CombateArgentino`).

## La Torre

- 11 rivales al azar sin repetir (10 pisos y el jefe), cada uno con su escenario. La pantalla de la torre es el Obelisco con un casillero por piso (`assets/ui/torre_obelisco.png`).
- La dificultad sube de 0,25 (piso 1) a 1,0 (jefe).
- El último piso es el **jefe final**: un luchador con 50 % más de vida (falta un sprite propio). Siempre se pelea en las **Islas Malvinas** (`ESCENARIO_FINAL` en `autoload/partida.gd`).
- **3 vidas** por torre (y por torneo): cada derrota cuesta una y se reintenta el mismo piso; sin vidas, se vuelve al menú y hay que empezar de nuevo.
- Al ganar se muestra el **final** de tu luchador (`data/finales.json`).

## Progreso y desbloqueos

| Logro | Destraba |
|---|---|
| Ganar la torre con un luchador | Su **traje alternativo** (tecla C en la selección) y una ★ en su casilla |
| Ganar la torre con 5 luchadores distintos | El escenario secreto **Obelisco de noche** |

El traje alternativo es un cambio de color automático (`traje_alt.gdshader`): rota el tono de la ropa y deja igual piel, pelo y cuero.

## Práctica

Sin reloj ni K.O.: la vida se rellena si no recibís golpes por 1,2 s. La súper está siempre llena. Con **1** el rival se queda quieto, con **2** se cubre siempre y con **3** pelea.

## Clima por escenario (`scenes/fight/clima.gd`)

Es solo visual. Cada pelea sortea según la tabla `POR_ESCENARIO`:

| Escenario | Clima |
|---|---|
| Iguazú | Tormenta (60 %) o lluvia (40 %) |
| Bariloche | Nieve siempre |
| Perito Moreno | Ventisca o nieve |
| Mar del Plata | Llovizna (50 %), lluvia (15 %) |
| Purmamarca, Talampaya | Viento con polvo (70–80 %) |
| Mendoza | Viento zonda (30 %) |
| Córdoba | Granizo (35 %), tormenta (15 %) |
| Rosario, Entre Ríos | Lluvia (30 %), tormenta (10–15 %) |
| Obelisco, Caminito, Casa Rosada, Bombonera, Villa 31 | A veces lluvia, tormenta o llovizna |
| Boliche, Hospital, Estación, Retiro | Siempre seco |

## Tamaños

Petisos (180–190 px): Abuela, Trapito, Maestra, Tío Borracho. Normales: 218 px. Altos (236–245): Rockero, Gendarme, Gaucho, Guardavidas, Drag. Grandotes (250–262): Plomero, Colectivero, Gordo Compu, Parrillero, Patovica. La colisión de cada uno acompaña su tamaño, y las chispas, objetos y globos se ubican según su altura. La tabla está en `tools/aplicar_tamanos.py`.

## Balance (`tools/balance.gd`)

La computadora pelea contra sí misma, todos contra todos, sin ventana y a toda velocidad (unas 870 peleas en 4 minutos por proceso):

```
godot --headless --fixed-fps 60 -s tools/balance.gd -- 0 435 resultados.csv
```

Cada par pelea dos veces (cambiando de lado), a 1 round, con la IA a 0,6 de los dos lados. El CSV tiene ganador, vida que le quedó y duración. En la simulación se apaga el congelado de los golpes, que se mide en tiempo real.

**Primera medición (diciembre 2026, 1740 peleas):** el que más ganaba llegaba al 61 % y el que menos al 40 %. Se ajustó la vida de los extremos (unos 4 puntos de vida por cada 5 % lejos del 50 %): bajaron Boxeadora, Árbitro, Gendarme, Tachero, Político, Hincha, Parrillero y Colectivero; subieron Maestra, Rockero, Mecánico, Tarotista, Dealer, Enfermera, Trapito y Guardavidas. Con 116 peleas por luchador, la medición tiene un margen de unos ±9 puntos: para afinar más hacen falta más peleas.

## Especiales propios (`data/especiales.json`)

Cada luchador tiene su especial (botón de especial, K). Mientras se recarga (`espera`, en segundos), el botón hace el especial común. Al usarlo, el nombre aparece arriba de la cabeza. La IA los usa igual que el especial común.

| Tipo | Qué hace (números que se pueden cambiar) |
|---|---|
| `cura` | Se cura (cura, espera) |
| `aturde` | Golpe que deja aturdido (dano, alcance, aturde) |
| `rafaga` | Varios golpes seguidos (dano, golpes) |
| `maldicion` | El rival va más lento (alcance, dura, espera) |
| `embestida` | Cruza la pantalla y derriba (dano, velocidad, dura) |
| `potenciar` | Más daño o más velocidad por un rato (efecto, dura, espera) |
| `teletransporte` | Aparece detrás y pega por la espalda (dano, espera) |
| `robo_vida` | Pega y se cura (dano, cura, alcance) |
| `antiaereo` | Salta pegando hacia arriba y derriba (dano) |
| `escudo` | No le entran golpes por un rato (dura, espera) |
| `llamarada` | Fuego a distancia, varios golpes (dano, golpes, alcance) |
| `empujon` | Empujón fuerte que derriba (dano) |
| `atrae` | Atrae al rival desde lejos y lo aturde (dano, alcance) |
| `robo_super` | Le roba barra de súper (dano, roba, alcance) |
| `contra` | Espera: si le pegan, esquiva y devuelve (dano, dura, espera) |

| Luchador | Especial | Tipo |
|---|---|---|
| La Abuela | ¡UN MATECITO! | cura |
| El Árbitro | ¡TARJETA ROJA! | aturde |
| La Boxeadora | ¡RÁFAGA DE JABS! | rafaga |
| La Bruja | ¡MAL DE OJO! | maldicion |
| El Colectivero | ¡FRENA EL 60! | embestida |
| La Cumbiera | ¡SUBILE EL VOLUMEN! | potenciar |
| El Dealer | ¡ME ESFUMO! | teletransporte |
| El Delivery | ¡LLEGÓ TU PEDIDO! | embestida |
| La Drag | ¡DESLUMBRANTE! | aturde |
| La Enfermera | ¡VACUNA! | cura |
| El Garca | ¡TE COBRO INTERESES! | robo_vida |
| El Gaucho | ¡PATADA DE POTRO! | antiaereo |
| El Gendarme | ¡ESCUDO! | escudo |
| El Gordo Compu | ¡LAG! | maldicion |
| El Guardavidas | ¡AL RESCATE! | embestida |
| El Hincha | ¡ALIENTO! | potenciar |
| El Influencer | ¡DAME LIKE! | robo_super |
| El Kiosquero | ¡UN ALFAJOR! | cura |
| La Maestra | ¡AL RINCÓN! | aturde |
| El Mago | ¡TACHÁN! | teletransporte |
| El Mecánico | ¡SERVICE COMPLETO! | rafaga |
| El Parrillero | ¡FUEGO A LA PARRILLA! | llamarada |
| El Patovica | ¡VOS NO PASÁS! | empujon |
| El Plomero | ¡SOPAPA! | atrae |
| El Político | ¡PROMESAS! | robo_super |
| El Rockero | ¡SOLO DE GUITARRA! | potenciar |
| La Tarotista | ¡SALIÓ LA MUERTE! | maldicion |
| El Tachero | ¡BAJADA DE BANDERA! | embestida |
| El Tío Borracho | ¡NO ME TOQUES! | contra |
| El Trapito | ¡TE LO CUIDO! | robo_vida |

Estados visibles: violeta = lento (maldición), dorado = potenciado, celeste = escudo, rosado = esperando para contraatacar.

**Balance con especiales:** dos rondas de simulación (3480 peleas). Se bajaron el escudo, las curas y los robos de vida, se reforzaron la embestida, la patada del Gaucho y la maldición, y "aparecer detrás" ahora pega por la espalda. Quedó entre 25 % y 65 % de victorias (con un margen de ±9 por azar); el Delivery es el más flojo y se le subió la vida.

**Balance con animaciones nuevas, burla y zafarse (dic. 2026):** 870 peleas, todos contra todos. Quedó entre 33 % y 60 % (margen ±6,5 por azar). El único bajo era El Tachero (33 %): se le subió velocidad (180 → 200), salto (-420 → -470) y vida (112 → 118) y pasó a 40 %. Con un cuarto argumento `balance.gd` simula solo los pares de un luchador.

## Clima elegible y sus efectos

En Contra la PC y Versus, en el paso de elegir escenario, la tecla **C** cambia el clima: Automático (el del escenario, por defecto), Despejado, Lluvia, Tormenta, Nieve, Granizo, Viento o Al azar (`Partida.clima_elegido`). Torre, Torneo y Supervivencia siempre usan el automático. Efectos (valen también con el clima automático):

- **Lluvia, tormenta y llovizna:** piso mojado. Al frenar o cambiar de dirección se patina (desaceleración 1100 px/s²) y los empujones de los golpes llegan un 25 % más lejos.
- **Nieve y ventisca:** todos caminan un 15 % más lento.
- **Viento y ventisca:** los objetos lanzados se desvían hacia arriba o hacia abajo (`Lanzable.viento`).
- **Granizo:** cada 3 a 6 s una piedra le pega a uno de los dos al azar: 1 de daño, nunca deja K.O.

## Consejos antes de pelear

Antes de cada combate (menos Práctica y Tutorial) aparece un consejo al azar de `data/consejos.json` durante 3 s o hasta ENTER. Sin ventana (pruebas automáticas) no se muestra.

## Torneo por región y trofeos

Desde el menú, **TORNEO**: se elige una región y un luchador, y se pelean **5 peleas** en escenarios de esa región (`REGIONES` en `autoload/partida.gd`). Los rivales son primero los "locales" de la región; el último es el campeón regional (50 % más de vida). Usa la misma pantalla del Obelisco que la torre, con el campeón en el casillero rojo.

| Región | Copa |
|---|---|
| Buenos Aires | Copa del Obelisco |
| Noroeste | Copa de los Cerros de Colores |
| Noreste | Copa de las Cataratas |
| Centro y Litoral | Copa de la Pampa Gringa |
| Cuyo | Copa del Aconcagua |
| Patagonia | Copa del Fin del Mundo |

Cada copa se acumula y sube de nivel: **bronce** al ganarla, **plata** al ganarla con un segundo luchador distinto, **oro** al ganarla sin perder ninguna pelea (después de tener la de bronce). Con las 6 regionales se destraba la **Copa Nacional**: rivales de todo el país y la final en las Islas Malvinas; ganarla destraba los trajes alternativos para todos los luchadores.

**VITRINA** (menú) muestra las copas con su nivel, cuántas veces se ganó cada una y con qué luchadores, más las torres ganadas y los desbloqueos. Todo se guarda con el progreso.

Las copas se dibujan por código hasta que haya imágenes: poniendo `assets/ui/copas/<region>.png` (en dorado, con `nacional.png` para la Nacional) se usan solas y se tiñen de bronce, plata o gris según el nivel.

## Salir del rincón

- **Saltar por encima:** los luchadores no chocan en el aire, así que se puede pasar por arriba del rival y caer del otro lado (los dos se dan vuelta solos). En el piso se empujan para no superponerse (`_physics_process` de `fight_scene.gd`). La IA también lo usa cuando la acorralan.
- **Escape:** cubrirse contra la pared empuja al atacante hacia atrás (`ESCAPE_EMPUJE`, una vez cada 1,5 s).
