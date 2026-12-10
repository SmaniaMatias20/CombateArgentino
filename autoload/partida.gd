extends Node
## Lo que se eligió en la pantalla de selección; la pelea lo lee al arrancar.

var player_scene: PackedScene
var enemy_scene: PackedScene
## null = escenario al azar
var stage_scene: PackedScene

enum Modo { CPU, VERSUS, TORRE, PRACTICA, TUTORIAL }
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
var torre_recien_ganado := false   # para animar la subida al volver a la torre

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
const ACCIONES := ["izquierda", "derecha", "saltar", "agacharse", "golpe", "patada", "especial", "lanzar", "super_golpe"]
const NOMBRE_ACCION := {izquierda = "Izquierda", derecha = "Derecha", saltar = "Saltar", agacharse = "Agacharse / cubrirse",
	golpe = "Golpe", patada = "Patada", especial = "Especial", lanzar = "Lanzar objeto", super_golpe = "Súper"}
const ESQUEMAS := ["solo", "p1", "p2"]
const NOMBRE_ESQUEMA := {solo = "UN JUGADOR (PC, TORRE, PRÁCTICA)", p1 = "VERSUS: JUGADOR 1", p2 = "VERSUS: JUGADOR 2"}
const TECLAS_DEFECTO := {
	solo = {izquierda = KEY_LEFT, derecha = KEY_RIGHT, saltar = KEY_SPACE, agacharse = KEY_SHIFT,
		golpe = KEY_J, patada = KEY_L, especial = KEY_K, lanzar = KEY_I, super_golpe = KEY_O},
	p1 = {izquierda = KEY_A, derecha = KEY_D, saltar = KEY_W, agacharse = KEY_S,
		golpe = KEY_F, patada = KEY_H, especial = KEY_G, lanzar = KEY_R, super_golpe = KEY_E},
	p2 = {izquierda = KEY_LEFT, derecha = KEY_RIGHT, saltar = KEY_UP, agacharse = KEY_DOWN,
		golpe = KEY_J, patada = KEY_L, especial = KEY_K, lanzar = KEY_I, super_golpe = KEY_O},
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

func gano_torre(id: String) -> bool:
	return id in torres_ganadas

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
	guardar()
const TORRE_SCENE := "res://scenes/torre/torre.tscn"

func nueva_torre(jugador: int):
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
		out.append({id = id, scene = scene, name = inst.fighter_name,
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
