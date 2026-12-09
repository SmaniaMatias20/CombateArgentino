extends CharacterBody2D

@export var fighter_name: String = "Base"
@export var speed: int = 250
@export var jump_force: int = -500
@export var max_health: int = 100
## Si es false, el luchador no lee el teclado (por ahora el rival se queda quieto).
@export var is_player: bool = true

var current_health: int = 100
var gravity_force: float = 980.0
var is_attacking: bool = false
var is_crouching: bool = false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_standard: CollisionShape2D = get_node_or_null("collision_standard")
@onready var collision_crouch: CollisionShape2D = get_node_or_null("collision_crouch")

func _ready():
	current_health = max_health
	set_collision_standing()

func _physics_process(delta):
	if not is_on_floor():
		velocity.y += gravity_force * delta

	var direction := 0.0
	var want_attack := false
	var want_special := false
	var want_crouch := false
	var want_jump := false
	if is_player:
		direction = Input.get_axis("ui_left", "ui_right")
		want_attack = Input.is_key_pressed(KEY_J)
		want_special = Input.is_key_pressed(KEY_K)
		want_crouch = Input.is_key_pressed(KEY_SHIFT)
		want_jump = Input.is_action_just_pressed("ui_accept")

	# Ataque
	if want_attack and not is_attacking and not is_crouching:
		attack()
	elif want_special and not is_attacking and not is_crouching and is_on_floor():
		attack("special")

	# Agacharse
	var was_crouching := is_crouching
	is_crouching = want_crouch and not is_attacking and is_on_floor()
	if is_crouching != was_crouching:
		if is_crouching:
			set_collision_crouch()
		else:
			set_collision_standing()

	if is_crouching:
		velocity.x = 0
		sprite.play("crouch")
	elif not is_attacking:
		velocity.x = direction * speed

		# Salto
		if want_jump and is_on_floor():
			velocity.y = jump_force

		# Animaciones
		if not is_on_floor():
			sprite.play("jump")
		elif direction != 0:
			sprite.play("walk")
		else:
			sprite.play("idle")
	else:
		velocity.x = 0

	move_and_slide()

func attack(anim := "attack"):
	if not sprite.sprite_frames.has_animation(anim):
		anim = "attack"
	is_attacking = true
	velocity.x = 0
	sprite.play(anim)

	await sprite.animation_finished

	is_attacking = false

func update_facing(enemy_position):
	if is_attacking or is_crouching:
		return

	sprite.flip_h = enemy_position.x < global_position.x

# Cambia entre la colisión de parado y la de agachado (si el luchador las tiene).
func set_collision_standing():
	if collision_standard:
		collision_standard.set_deferred("disabled", false)
	if collision_crouch:
		collision_crouch.set_deferred("disabled", true)

func set_collision_crouch():
	if collision_crouch == null:
		return
	collision_crouch.set_deferred("disabled", false)
	if collision_standard:
		collision_standard.set_deferred("disabled", true)
