extends Node
## Lo que se eligió en la pantalla de selección; la pelea lo lee al arrancar.

var player_scene: PackedScene
var enemy_scene: PackedScene
## null = escenario al azar
var stage_scene: PackedScene

const SELECT_SCENE := "res://scenes/select/select_screen.tscn"
const FIGHT_SCENE := "res://scenes/fight/fight_scene.tscn"
const FIGHTERS_DIR := "res://scenes/fighters/"
const STAGES_DIR := "res://scenes/fight/stages/"

# Nombres lindos de los escenarios (si falta alguno se arma con el nombre del archivo).
const STAGE_NAMES := {
	"la_boca": "La Boca", "obelisco": "Obelisco", "estadio": "El Estadio",
	"plaza_de_mayo": "Plaza de Mayo", "puerto_madero": "Puerto Madero", "barrio": "El Barrio",
	"bombonera": "La Bombonera", "estancia": "La Estancia", "caminito": "Caminito",
	"gruas": "Las Grúas", "congreso": "Congreso", "chalten": "El Chaltén",
	"santa_fe": "Av. Santa Fe", "independiente": "Avellaneda", "san_telmo": "San Telmo",
	"dique": "El Dique", "retiro": "Retiro",
	"lugano": "Lugano", "mataderos": "Mataderos", "palermo": "Palermo",
	"caballito": "Caballito", "villa_crespo": "Villa Crespo", "recoleta": "Recoleta",
}

## [{id, scene, name, frames}] de todos los luchadores (cada carpeta con <id>/<id>.tscn, menos base).
func fighters() -> Array:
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
		out.append({id = id, scene = scene, name = inst.fighter_name,
			frames = spr.sprite_frames, scale = spr.scale, offset = spr.offset})
		inst.free()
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
		out.append({id = id, scene = scene, texture = tex,
			name = STAGE_NAMES.get(id, id.replace("_", " ").capitalize())})
	return out
