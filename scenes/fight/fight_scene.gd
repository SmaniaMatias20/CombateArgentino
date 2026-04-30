extends Node2D

@export var stage_scene: PackedScene
@export var player_scene: PackedScene
@export var enemy_scene: PackedScene

var stage
var player
var enemy

func _ready():
	load_stage()
	spawn_fighters()

func _process(delta):
	if player != null and enemy != null:
		player.update_facing(enemy.global_position)
		enemy.update_facing(player.global_position)

func load_stage():
	if stage_scene == null:
		push_error("❌ No asignaste stage_scene en el Inspector")
		return

	stage = stage_scene.instantiate()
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
	var player_spawn = stage.get_node_or_null("PlayerSpawn")
	var enemy_spawn = stage.get_node_or_null("EnemySpawn")

	if player_spawn == null:
		push_error("❌ Falta PlayerSpawn en stage_base")
		return

	if enemy_spawn == null:
		push_error("❌ Falta EnemySpawn en stage_base")
		return

	player = player_scene.instantiate()
	enemy = enemy_scene.instantiate()

	player.global_position = player_spawn.global_position
	enemy.global_position = enemy_spawn.global_position

	add_child(player)
	add_child(enemy)
