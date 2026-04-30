extends "res://scenes/fighters/base/base_fighter.gd"

@onready var collision_standard = $collision_standard


func _ready():
	fighter_name = "El taxista"
	speed = 180
	jump_force = -420
	max_health = 120
	current_health = max_health

	print("Taxista cargado")
	print(collision_standard)


	set_collision_standing()

func set_collision_standing():
	print("Taxista parado")
	collision_standard.set_deferred("disabled", false)


func set_collision_crouch():
	print("Taxista agachado")
	collision_standard.set_deferred("disabled", true)
