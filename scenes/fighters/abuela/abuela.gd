extends "res://scenes/fighters/base/base_fighter.gd"

@onready var collision_standard = $collision_standard
@onready var collision_crouch = $collision_crouch

func _ready():
	fighter_name = "La Abuela"
	speed = 180
	jump_force = -420
	max_health = 120
	
	current_health = max_health
	
	set_collision_standing()

func set_collision_standing():
	collision_standard.set_deferred("disabled", false)
	collision_crouch.set_deferred("disabled", true)

func set_collision_crouch():
	collision_standard.set_deferred("disabled", true)
	collision_crouch.set_deferred("disabled", false)
