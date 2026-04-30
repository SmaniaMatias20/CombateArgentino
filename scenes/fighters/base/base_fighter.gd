extends CharacterBody2D

@export var fighter_name: String = "Base"
@export var speed: int = 250
@export var jump_force: int = -500
@export var max_health: int = 100

var current_health: int = 100
var gravity_force: float = 980.0
var is_attacking: bool = false
var is_crouching: bool = false

func _ready():
	current_health = max_health

func _physics_process(delta):
	if not is_on_floor():
		velocity.y += gravity_force * delta

	var direction = Input.get_axis("ui_left", "ui_right")

	# Ataque
	if Input.is_key_pressed(KEY_J) and not is_attacking and not is_crouching:
		attack()

	# Agacharse
	is_crouching = Input.is_key_pressed(KEY_SHIFT) and not is_attacking 

	if is_crouching:
		velocity.x = 0
		$AnimatedSprite2D.play("crouch")
		set_collision_crouch()

	elif not is_attacking:
		set_collision_standing()

		velocity.x = direction * speed

		# Salto
		if Input.is_action_just_pressed("ui_accept") and is_on_floor():
			velocity.y = jump_force
			$AnimatedSprite2D.play("jump")

		# Animaciones
		if not is_on_floor():
			$AnimatedSprite2D.play("jump")
		elif direction != 0:
			$AnimatedSprite2D.play("walk")
			$AnimatedSprite2D.flip_h = direction < 0
		else:
			$AnimatedSprite2D.play("idle")
	else:
		velocity.x = 0

	move_and_slide()

func attack():
	is_attacking = true
	velocity.x = 0
	$AnimatedSprite2D.play("attack")

	await $AnimatedSprite2D.animation_finished

	is_attacking = false

func update_facing(enemy_position):
	if is_attacking or is_crouching:
		return

	if enemy_position.x < global_position.x:
		$AnimatedSprite2D.flip_h = true
	else:
		$AnimatedSprite2D.flip_h = false

# Funciones vacías para que el personaje base no tire error
func set_collision_standing():
	pass

func set_collision_crouch():
	pass
