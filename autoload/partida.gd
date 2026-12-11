extends Node
## Lo que se eligió en la pantalla de selección; la pelea lo lee al arrancar.

var player_scene: PackedScene
var enemy_scene: PackedScene
## null = escenario al azar
var stage_scene: PackedScene

enum Modo { CPU, VERSUS, TORRE, PRACTICA, TUTORIAL, SUPERVIVENCIA }
var modo := Modo.CPU
## Dificultad de la IA, de 0 (fácil) a 1 (difícil).
var dificultad := 0.4

# ---------- torre ----------
## Escenario del jefe final de la torre.
const ESCENARIO_FINAL := "malvinas"
const PISOS_TORRE := 11   # 10 pisos y el jefe, como los casilleros del Obelisco (assets/ui/torre_obelisco.png)
## Índices (en fighters()) del luchador del jugador y de los rivales, de abajo hacia arriba.
var torre_jugador := -1
var torre_rivales: Array = []
var torre_escenarios: Array = []   # PackedScene por piso
var torre_piso := 0                # piso que toca pelear (0 = el de abajo)
var torre_recien_ganado := false
## Vidas para la torre y los torneos: se pierde una con cada derrota; sin vidas, se vuelve a empezar.
const VIDAS_TORRE := 3
var torre_vidas := VIDAS_TORRE   # para animar la subida al volver a la torre

const MENU_SCENE := "res://scenes/menu/menu.tscn"
const OPCIONES_SCENE := "res://scenes/opciones/opciones.tscn"
const CONTROLES_SCENE := "res://scenes/opciones/controles.tscn"

# ---------- opciones y progreso (se guardan en user://) ----------
const ARCHIVO := "user://combate_argentino.cfg"
const DIFICULTADES := [["FÁCIL", 0.15], ["NORMAL", 0.4], ["DIFÍCIL", 0.7], ["IMPOSIBLE", 1.0]]
const TIEMPOS := [30, 45, 60, 99, 0]          # 0 = sin límite
const ROUNDS := [1, 2, 3]                    # rounds para ganar
## Cuántas torres hay que ganar (con luchadores distintos) para el escenario secreto.
const TORRES_PARA_SECRETO := 5

# ---------- teclas ----------
const ACCIONES := ["izquierda", "derecha", "saltar", "agacharse", "golpe", "patada", "especial", "lanzar", "super_golpe", "burla"]
const NOMBRE_ACCION := {izquierda = "Izquierda", derecha = "Derecha", saltar = "Saltar", agacharse = "Agacharse / cubrirse",
	golpe = "Golpe", patada = "Patada", especial = "Especial", lanzar = "Lanzar objeto", super_golpe = "Súper", burla = "Burla"}
const ESQUEMAS := ["solo", "p1", "p2"]
const NOMBRE_ESQUEMA := {solo = "UN JUGADOR (PC, TORRE, PRÁCTICA)", p1 = "VERSUS: JUGADOR 1", p2 = "VERSUS: JUGADOR 2"}
const TECLAS_DEFECTO := {
	solo = {izquierda = KEY_LEFT, derecha = KEY_RIGHT, saltar = KEY_SPACE, agacharse = KEY_SHIFT,
		golpe = KEY_J, patada = KEY_L, especial = KEY_K, lanzar = KEY_I, super_golpe = KEY_O, burla = KEY_U},
	p1 = {izquierda = KEY_A, derecha = KEY_D, saltar = KEY_W, agacharse = KEY_S,
		golpe = KEY_F, patada = KEY_H, especial = KEY_G, lanzar = KEY_R, super_golpe = KEY_E, burla = KEY_T},
	p2 = {izquierda = KEY_LEFT, derecha = KEY_RIGHT, saltar = KEY_UP, agacharse = KEY_DOWN,
		golpe = KEY_J, patada = KEY_L, especial = KEY_K, lanzar = KEY_I, super_golpe = KEY_O, burla = KEY_U},
}
var teclas := TECLAS_DEFECTO.duplicate(true)

func nombre_tecla(codigo: int) -> String:
	var n := OS.get_keycode_string(codigo)
	var lindos := {"Left": "←", "Right": "→", "Up": "↑", "Down": "↓", "Space": "Espacio", "Shift": "Shift",
		"Enter": "Enter", "Ctrl": "Ctrl", "Alt": "Alt", "Tab": "Tab"}
	return lindos.get(n, n)

## Cambia una tecla; si ya la usaba otra acción del mismo esquema, las intercambia.
func asignar_tecla(esquema: String, accion: String, codigo: int):
	var t: Dictionary = teclas[esquema]
	for a in t:
		if a != accion and t[a] == codigo:
			t[a] = t[accion]
	t[accion] = codigo
	guardar()

func restaurar_teclas(esquema: String):
	teclas[esquema] = TECLAS_DEFECTO[esquema].duplicate()
	guardar()

## Texto con las teclas de un esquema, para la pausa.
func resumen_teclas(esquema: String) -> String:
	var partes := []
	for a in ACCIONES:
		partes.append("%s %s" % [nombre_tecla(teclas[esquema][a]), NOMBRE_ACCION[a].split(" /")[0].to_lower()])
	return "   ".join(partes)

var opciones := {dificultad = 1, tiempo = 2, rounds = 1, pantalla_completa = false, tactil = "auto", tutorial_visto = false}
var superv_record := 0                      # más rivales vencidos en supervivencia
var torres_ganadas: Array = []               # ids de luchadores que ganaron la torre
## Traje alternativo elegido en la selección (solo si ese luchador ya ganó la torre).
var player_alt := false
var enemy_alt := false
## La pelea es en el escenario secreto (el Obelisco de noche).
var stage_noche := false

func _ready():
	cargar()
	aplicar_pantalla()

func cargar():
	var cf := ConfigFile.new()
	if cf.load(ARCHIVO) != OK:
		return
	for k in opciones:
		opciones[k] = cf.get_value("opciones", k, opciones[k])
	torres_ganadas = cf.get_value("progreso", "torres_ganadas", [])
	copas = cf.get_value("progreso", "copas", {})
	superv_record = cf.get_value("progreso", "superv_record", 0)
	for e in ESQUEMAS:
		var guardadas: Dictionary = cf.get_value("teclas", e, {})
		for a in ACCIONES:
			if guardadas.has(a):
				teclas[e][a] = guardadas[a]

func guardar():
	var cf := ConfigFile.new()
	for k in opciones:
		cf.set_value("opciones", k, opciones[k])
	cf.set_value("progreso", "torres_ganadas", torres_ganadas)
	cf.set_value("progreso", "copas", copas)
	cf.set_value("progreso", "superv_record", superv_record)
	for e in ESQUEMAS:
		cf.set_value("teclas", e, teclas[e])
	cf.save(ARCHIVO)

func aplicar_pantalla():
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if opciones.pantalla_completa else DisplayServer.WINDOW_MODE_WINDOWED)

func dificultad_cpu() -> float:
	return DIFICULTADES[opciones.dificultad][1]

func tiempo_round() -> int:
	return TIEMPOS[opciones.tiempo]

func rounds_para_ganar() -> int:
	return ROUNDS[opciones.rounds]

## El traje alternativo se destraba ganando la torre con ese luchador (o para todos, con la Copa Nacional).
func gano_torre(id: String) -> bool:
	return id in torres_ganadas or traje_dorado()

func secreto_destrabado() -> bool:
	return torres_ganadas.size() >= TORRES_PARA_SECRETO

## Anota la torre ganada. Devuelve lo que se destrabó (textos para mostrar).
func marcar_torre(id: String) -> Array:
	var nuevos := []
	if id in torres_ganadas:
		return nuevos
	var antes := secreto_destrabado()
	torres_ganadas.append(id)
	guardar()
	nuevos.append("TRAJE ALTERNATIVO")
	if secreto_destrabado() and not antes:
		nuevos.append("ESCENARIO SECRETO: OBELISCO DE NOCHE")
	return nuevos

func borrar_progreso():
	torres_ganadas = []
	copas = {}
	guardar()
const TORRE_SCENE := "res://scenes/torre/torre.tscn"
const REGIONES_SCENE := "res://scenes/torneo/regiones.tscn"
const VITRINA_SCENE := "res://scenes/torneo/vitrina.tscn"

# ---------- torneo por región ----------
## Cada región: nombre, copa, escenarios y luchadores "locales" (salen primero como rivales).
const REGIONES := {
	buenos_aires = {nombre = "Buenos Aires", copa = "Copa del Obelisco",
		escenarios = ["obelisco", "caminito", "casa_rosada", "bombonera", "villa_31", "retiro", "cabildo", "congreso",
			"recoleta", "colon", "cedron", "lujan", "la_plata", "mar_del_plata", "playa_bristol"],
		locales = ["hincha", "colectivero", "taxista", "trapito", "kiosquero", "patovica", "politico", "garca", "delivery", "tio_borracho"]},
	noroeste = {nombre = "Noroeste", copa = "Copa de los Cerros de Colores",
		escenarios = ["salta", "polvorilla", "purmamarca", "humahuaca", "tucuman", "catamarca", "santiago"],
		locales = ["bruja", "tarotista", "gaucho", "cumbiera", "maestra"]},
	noreste = {nombre = "Noreste", copa = "Copa de las Cataratas",
		escenarios = ["iguazu", "corrientes", "chaco", "formosa"],
		locales = ["cumbiera", "guardavidas", "bruja", "enfermera"]},
	centro = {nombre = "Centro y Litoral", copa = "Copa de la Pampa Gringa",
		escenarios = ["cordoba", "rosario", "entre_rios", "la_pampa"],
		locales = ["gaucho", "parrillero", "rockero", "mecanico", "cumbiera"]},
	cuyo = {nombre = "Cuyo", copa = "Copa del Aconcagua",
		escenarios = ["mendoza", "san_juan", "san_luis", "talampaya"],
		locales = ["parrillero", "gaucho", "mecanico", "plomero"]},
	patagonia = {nombre = "Patagonia", copa = "Copa del Fin del Mundo",
		escenarios = ["bariloche", "neuquen", "chubut", "perito_moreno", "ushuaia"],
		locales = ["guardavidas", "gendarme", "gordo_compu", "enfermera"]},
}
const ORDEN_REGIONES := ["buenos_aires", "noroeste", "noreste", "centro", "cuyo", "patagonia"]
const PELEAS_TORNEO := 5
const NIVELES := ["", "BRONCE", "PLATA", "ORO"]

## Torneo en curso: "" (es la torre normal), una región o "nacional". Usa el mismo recorrido que la torre.
var torneo := ""
var torneo_derrotas := 0
## Progreso: región -> {nivel 0..3, veces, luchadores[]}. "nacional" -> igual.
var copas := {}

func copa(region: String) -> Dictionary:
	return copas.get(region, {nivel = 0, veces = 0, luchadores = []})

func nacional_destrabada() -> bool:
	for r in ORDEN_REGIONES:
		if copa(r).nivel < 1:
			return false
	return true

func nombre_torneo() -> String:
	if torneo == "nacional":
		return "COPA NACIONAL"
	return REGIONES[torneo].nombre.to_upper() if REGIONES.has(torneo) else ""

## Arma un torneo: 5 rivales (los locales primero) en escenarios de la región. El último es el campeón regional.
## La Copa Nacional: rivales de todo el país, y la final en las Malvinas.
func nuevo_torneo(jugador: int, region: String):
	var todos := fighters()
	var ids := todos.map(func(f): return f.id)
	torneo = region
	torneo_derrotas = 0
	torre_jugador = jugador
	var locales: Array = REGIONES[region].locales.duplicate() if REGIONES.has(region) else []
	locales.shuffle()
	var rivales := []
	for l in locales:
		var i := ids.find(l)
		if i >= 0 and i != jugador and rivales.size() < PELEAS_TORNEO:
			rivales.append(i)
	var otros := range(todos.size()).filter(func(i): return i != jugador and not i in rivales)
	otros.shuffle()
	while rivales.size() < PELEAS_TORNEO and not otros.is_empty():
		rivales.append(otros.pop_back())
	rivales.shuffle()
	torre_rivales = rivales
	# escenarios de la región (repetidos si hay menos de 5)
	var pool: Array = []
	if REGIONES.has(region):
		pool = REGIONES[region].escenarios.duplicate()
	else:
		for r in ORDEN_REGIONES:
			pool.append(REGIONES[r].escenarios.pick_random())
	pool = pool.filter(func(e): return ResourceLoader.exists("res://scenes/fight/stages/stage_%s.tscn" % e))
	pool.shuffle()
	torre_escenarios = []
	for i in rivales.size():
		torre_escenarios.append(load("res://scenes/fight/stages/stage_%s.tscn" % pool[i % pool.size()]))
	if region == "nacional":
		torre_escenarios[-1] = load("res://scenes/fight/stages/stage_%s.tscn" % ESCENARIO_FINAL)
	torre_piso = 0
	torre_vidas = VIDAS_TORRE
	torre_recien_ganado = false

## Anota el torneo ganado y sube la copa de nivel. Devuelve lo nuevo para mostrar.
func marcar_copa(luchador: String) -> Array:
	var c := copa(torneo).duplicate(true)
	var antes: int = c.nivel
	c.veces += 1
	if not luchador in c.luchadores:
		c.luchadores.append(luchador)
	var nivel := 1
	if c.luchadores.size() >= 2:
		nivel = 2
	if torneo_derrotas == 0 and c.veces >= 2 or torneo_derrotas == 0 and antes >= 2:
		nivel = 3   # oro: ganarla sin perder ninguna pelea (ya teniendo la de bronce)
	c.nivel = maxi(antes, nivel)
	var nac_antes := nacional_destrabada()
	copas[torneo] = c
	guardar()
	var nuevos := []
	var nombre: String = "Copa Nacional" if torneo == "nacional" else REGIONES[torneo].copa
	if c.nivel > antes or antes == 0:
		nuevos.append("%s DE %s" % [nombre.to_upper(), NIVELES[c.nivel]])
	if nacional_destrabada() and not nac_antes:
		nuevos.append("COPA NACIONAL")
	if torneo == "nacional" and antes == 0:
		nuevos.append("TRAJES ALTERNATIVOS PARA TODOS")
	return nuevos

func traje_dorado() -> bool:
	return copa("nacional").nivel >= 1

func nueva_torre(jugador: int):
	torneo = ""
	var todos := fighters()
	var otros := range(todos.size()).filter(func(i): return i != jugador)
	otros.shuffle()
	torre_jugador = jugador
	torre_rivales = otros.slice(0, mini(PISOS_TORRE, otros.size()))
	# escenarios al azar para los pisos; el jefe final siempre pelea en las Islas Malvinas
	var escs := stages().filter(func(e): return e.id != ESCENARIO_FINAL and not e.get("noche", false))
	escs.shuffle()
	torre_escenarios = []
	for i in torre_rivales.size():
		torre_escenarios.append(escs[i % escs.size()].scene)
	var final := "res://scenes/fight/stages/stage_%s.tscn" % ESCENARIO_FINAL
	if ResourceLoader.exists(final) and not torre_escenarios.is_empty():
		torre_escenarios[-1] = load(final)
	torre_piso = 0
	torre_vidas = VIDAS_TORRE
	torre_recien_ganado = false

## El tutorial: La Abuela contra El Patovica en el Obelisco.
func preparar_tutorial():
	modo = Modo.TUTORIAL
	var por_id := {}
	for f in fighters():
		por_id[f.id] = f
	player_scene = por_id.get("abuela", fighters()[0]).scene
	enemy_scene = por_id.get("patovica", fighters()[1]).scene
	stage_scene = load("res://scenes/fight/stages/stage_obelisco.tscn")
	stage_noche = false
	player_alt = false
	enemy_alt = false
	dificultad = 0.2

func es_jefe(piso: int) -> bool:
	return piso == torre_rivales.size() - 1

## Prepara la pelea del piso actual de la torre.
func preparar_piso():
	var todos := fighters()
	modo = Modo.TORRE
	player_scene = todos[torre_jugador].scene
	enemy_scene = todos[torre_rivales[torre_piso]].scene
	stage_scene = torre_escenarios[torre_piso]
	stage_noche = false
	enemy_alt = false
	# la IA arranca tranquila y llega al máximo en el jefe
	dificultad = lerpf(0.25, 1.0, torre_piso / float(maxi(1, torre_rivales.size() - 1)))

const SELECT_SCENE := "res://scenes/select/select_screen.tscn"
const FIGHT_SCENE := "res://scenes/fight/fight_scene.tscn"
const FIGHTERS_DIR := "res://scenes/fighters/"
const STAGES_DIR := "res://scenes/fight/stages/"

# Nombres lindos de los escenarios (si falta alguno se arma con el nombre del archivo).
const STAGE_NAMES := {
	"obelisco": "Obelisco", "caminito": "Caminito", "casa_rosada": "Casa Rosada",
	"villa_31": "Villa 31", "bariloche": "Bariloche", "boliche": "El Boliche",
	"iguazu": "Cataratas del Iguazú", "mar_del_plata": "Mar del Plata", "purmamarca": "Purmamarca",
	"perito_moreno": "Glaciar Perito Moreno", "chaco": "Resistencia, Chaco", "la_pampa": "Estancia, La Pampa", "formosa": "Costanera, Formosa", "ushuaia": "Ushuaia, Tierra del Fuego", "malvinas": "Islas Malvinas", "corrientes": "Costanera, Corrientes", "tucuman": "Casa Histórica, Tucumán", "salta": "Catedral, Salta", "san_juan": "Plaza, San Juan", "santiago": "Catedral, Santiago del Estero", "catamarca": "Capilla, Catamarca", "chubut": "Península Valdés, Chubut", "neuquen": "Plaza, Neuquén", "san_luis": "Sierras, San Luis", "lujan": "Basílica de Luján", "congreso": "Congreso de la Nación", "cabildo": "Cabildo de Buenos Aires", "recoleta": "Cementerio de la Recoleta", "polvorilla": "Viaducto La Polvorilla", "humahuaca": "Quebrada de Humahuaca", "cedron": "Bodegón El Cedrón", "colon": "Teatro Colón", "la_plata": "Catedral de La Plata", "playa_bristol": "Playa Bristol, Mar del Plata",
	"retiro": "Terminal de Retiro",
	"hospital": "Hospital Público",
	"estacion": "Estación de Servicio",
	"cordoba": "Sierras de Córdoba",
	"bombonera": "La Bombonera",
	"mendoza": "Mendoza",
	"rosario": "Rosario",
	"talampaya": "Talampaya, La Rioja",
	"entre_rios": "Entre Ríos",
}

## [{id, scene, name, frames}] de todos los luchadores (cada carpeta con <id>/<id>.tscn, menos base).
var _especiales := {}
func especiales() -> Dictionary:
	if _especiales.is_empty():
		var f := FileAccess.open("res://data/especiales.json", FileAccess.READ)
		if f:
			_especiales = JSON.parse_string(f.get_as_text())
	return _especiales

var _fighters_cache: Array = []
var _nombres := {}
## Nombre de pila de cada luchador (data/nombres.json); el apodo es su fighter_name.
func nombres() -> Dictionary:
	if _nombres.is_empty():
		var a := FileAccess.open("res://data/nombres.json", FileAccess.READ)
		if a:
			_nombres = JSON.parse_string(a.get_as_text())
	return _nombres

func fighters() -> Array:
	if not _fighters_cache.is_empty():
		return _fighters_cache
	var out := []
	for d in ResourceLoader.list_directory(FIGHTERS_DIR):
		if not d.ends_with("/"):
			continue
		var id: String = d.trim_suffix("/")
		var path := FIGHTERS_DIR + id + "/" + id + ".tscn"
		if id == "base" or not ResourceLoader.exists(path):
			continue
		var scene: PackedScene = load(path)
		var inst = scene.instantiate()
		var spr: AnimatedSprite2D = inst.get_node("AnimatedSprite2D")
		var ret := "res://assets/ui/retratos/%s.png" % id
		var pila: String = nombres().get(id, "")
		out.append({id = id, scene = scene, name = inst.fighter_name, nombre = pila,
			completo = ("%s, %s" % [pila, inst.fighter_name]) if pila != "" else inst.fighter_name,
			frames = spr.sprite_frames, scale = spr.scale, offset = spr.offset,
			retrato = load(ret) if ResourceLoader.exists(ret) else null,
			# números para las barras de la selección
			vida = inst.max_health, velocidad = inst.speed,
			poder = (inst.attack_damage + inst.kick_damage + inst.special_damage) / 3.0,
			alcance = (inst.attack_reach + inst.kick_reach + inst.special_reach) / 3.0,
			especial = especiales().get(id, {}).get("nombre", "")})
		inst.free()
	# cada número pasado a una escala de 1 a 6 rayitas, según el más bajo y el más alto del plantel
	for k in ["vida", "velocidad", "poder", "alcance"]:
		var lo := INF
		var hi := -INF
		for f in out:
			lo = minf(lo, f[k]); hi = maxf(hi, f[k])
		for f in out:
			f["barra_" + k] = 1 + roundi(5.0 * (f[k] - lo) / maxf(0.001, hi - lo))
	_fighters_cache = out
	return out

## [{id, scene, name, texture}] de todos los escenarios.
func stages() -> Array:
	var out := []
	for f in ResourceLoader.list_directory(STAGES_DIR):
		if not (f.begins_with("stage_") and f.ends_with(".tscn")) or f == "stage_base.tscn":
			continue
		var id: String = f.trim_prefix("stage_").trim_suffix(".tscn")
		var scene: PackedScene = load(STAGES_DIR + f)
		var inst = scene.instantiate()
		var tex: Texture2D = inst.get_node("background").texture
		inst.free()
		out.append({id = id, scene = scene, texture = tex, noche = false,
			name = STAGE_NAMES.get(id, id.replace("_", " ").capitalize())})
		if id == "obelisco" and secreto_destrabado():
			out.append({id = "obelisco_noche", scene = scene, texture = tex, noche = true,
				name = "Obelisco de noche ★"})
	return out


# ---------- supervivencia ----------
# Una sola barra de vida para toda la racha: entre pelea y pelea se recupera un poco.
const SUPERV_RECUPERA := 0.3      # fracción de la vida máxima que vuelve al ganar
var superv_jugador := -1
var superv_vencidos := 0
var superv_vida := -1             # vida con la que arranca la próxima pelea (-1 = completa)
var superv_ultimo_rival := -1

func nueva_supervivencia(jugador: int):
	superv_jugador = jugador
	superv_vencidos = 0
	superv_vida = -1
	superv_ultimo_rival = -1
	preparar_supervivencia()

func preparar_supervivencia():
	var todos := fighters()
	var opciones_rival := []
	for i in todos.size():
		if i != superv_jugador and i != superv_ultimo_rival:
			opciones_rival.append(i)
	var r: int = opciones_rival[randi() % opciones_rival.size()]
	superv_ultimo_rival = r
	modo = Modo.SUPERVIVENCIA
	torneo = ""
	player_scene = todos[superv_jugador].scene
	enemy_scene = todos[r].scene
	var esc := stages().filter(func(e): return not e.get("noche", false))
	stage_scene = esc[randi() % esc.size()].scene
	stage_noche = false
	enemy_alt = false
	# cada rival un poco más difícil
	dificultad = minf(1.0, 0.25 + superv_vencidos * 0.06)

## Ganó una pelea: suma, recupera algo de vida y prepara la próxima.
func superv_gano(vida_actual: int, vida_max: int):
	superv_vencidos += 1
	superv_vida = mini(vida_max, vida_actual + roundi(vida_max * SUPERV_RECUPERA))
	preparar_supervivencia()

## Perdió: devuelve true si es récord nuevo.
func superv_perdio() -> bool:
	if superv_vencidos > superv_record:
		superv_record = superv_vencidos
		guardar()
		return true
	return false


# ---------- clima elegido (Contra la PC y Versus) ----------
const CLIMAS := ["auto", "sol", "lluvia", "tormenta", "nieve", "granizo", "viento", "azar"]
const NOMBRE_CLIMA := {auto = "AUTOMÁTICO", sol = "DESPEJADO", lluvia = "LLUVIA", tormenta = "TORMENTA",
	nieve = "NIEVE", granizo = "GRANIZO", viento = "VIENTO", azar = "AL AZAR"}
var clima_elegido := "auto"

## El clima que pide la pelea: "" = el automático del escenario.
func clima_forzado() -> String:
	if not modo in [Modo.CPU, Modo.VERSUS] or clima_elegido == "auto":
		return ""
	if clima_elegido == "azar":
		return ["sol", "lluvia", "tormenta", "nieve", "granizo", "viento"][randi() % 6]
	return clima_elegido
