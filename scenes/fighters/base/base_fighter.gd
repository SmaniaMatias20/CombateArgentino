extends CharacterBody2D

@export var fighter_name: String = "Base"
@export var speed: int = 250
@export var jump_force: int = -500
@export var max_health: int = 100

var current_health: int = 100
var gravity_force: float = 980.0

func _ready():
	current_health = max_health

func _physics_process(delta):
	if not is_on_floor():
		velocity.y += gravity_force * delta

	var direction = Input.get_axis("ui_left", "ui_right")
	velocity.x = direction * speed

	# Animaciones
	if direction != 0:
		$AnimatedSprite2D.play("walk")
		$AnimatedSprite2D.flip_h = direction < 0
	else:
		$AnimatedSprite2D.play("idle")

	# salto
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = jump_force
		$AnimatedSprite2D.play("jump")

	move_and_slide()
	
func update_facing(enemy_position):
	if enemy_position.x < global_position.x:
		$AnimatedSprite2D.flip_h = true
	else:
		$AnimatedSprite2D.flip_h = false
