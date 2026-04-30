extends "res://scenes/fighters/base/base_fighter.gd"

func _ready():
	fighter_name = "La Abuela"
	speed = 180
	jump_force = -420
	max_health = 120
	
	current_health = max_health
