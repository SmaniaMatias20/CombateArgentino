extends Node2D

@export var stage_scene: PackedScene
## Cada pelea elige uno de estos al azar. Si la lista está vacía, usa todos los de scenes/fight/stages/.
@export var stage_scenes: Array[PackedScene] = []
@export var player_scene: PackedScene
@export var enemy_scene: PackedScene

var stage
var player
var enemy

func _ready():
	# Lo elegido en la pantalla de selección pisa lo que esté puesto en el Inspector.
	if Partida.player_scene:
		player_scene = Partida.player_scene
		enemy_scene = Partida.enemy_scene
		stage_scene = Partida.stage_scene
		if stage_scene:
			stage_scenes = [stage_scene]
	load_stage()
	spawn_fighters()

func _process(delta):
	if player != null and enemy != null:
		player.update_facing(enemy.global_position)
		enemy.update_facing(player.global_position)

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file(Partida.SELECT_SCENE)

func load_stage():
	var scene := stage_scene
	if stage_scenes.is_empty():
		stage_scenes = all_stages()
	if not stage_scenes.is_empty():
		scene = stage_scenes.pick_random()
	if scene == null:
		push_error("❌ No asignaste stage_scene en el Inspector")
		return

	stage = scene.instantiate()
	add_child(stage)

func spawn_fighters():
	if stage == null:
		push_error("❌ Stage no cargado")
		return

	if player_scene == null:
		push_error("❌ No asignaste player_scene")
		return

	if enemy_scene == null:
		push_error("❌ No asignaste enemy_scene")
		return

	# 🔥 usar get_node_or_null para evitar crash
	var player_spawn = stage.get_node_or_null("player_spawn")
	var enemy_spawn = stage.get_node_or_null("enemy_spawn")

	if player_spawn == null:
		push_error("❌ Falta player_spawn en stage_base")
		return

	if enemy_spawn == null:
		push_error("❌ Falta enemy_spawn en stage_base")
		return

	player = player_scene.instantiate()
	enemy = enemy_scene.instantiate()
	enemy.is_player = false

	player.global_position = player_spawn.global_position
	enemy.global_position = enemy_spawn.global_position

	add_child(player)
	add_child(enemy)

const STAGES_DIR := "res://scenes/fight/stages/"

# Todos los escenarios de la carpeta (menos la base).
func all_stages() -> Array[PackedScene]:
	var out: Array[PackedScene] = []
	for f in ResourceLoader.list_directory(STAGES_DIR):
		if f.begins_with("stage_") and f.ends_with(".tscn") and f != "stage_base.tscn":
			out.append(load(STAGES_DIR + f))
	return out
