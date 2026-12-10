extends CharacterBody2D
## Luchador genérico: movimiento, golpes, daño, defensa, K.O. y una IA simple para el rival.

signal health_changed(current: int, maximum: int)
signal knocked_out
## Recibió un golpe: dónde conectó, con qué ("attack", "kick", "special"), si se cubrió y si lo dejó K.O.
## Despegó o aterrizó (para el polvito en el piso).
signal salto(pos: Vector2)
signal aterrizo(pos: Vector2)
signal golpeado(punto: Vector2, golpe: String, bloqueado: bool, ko: bool)

@export var fighter_name: String = "Base"
@export var speed: int = 250
@export var jump_force: int = -500
@export var max_health: int = 100
## true: lo maneja una persona. false: lo maneja la IA.
@export var is_player: bool = true
## Qué controles usa una persona: "solo" (flechas, J/K/L, Shift, Enter), "p1" (WASD + F/G/H) o "p2" (flechas + J/K/L).
var controls := "solo"
## Joystick que maneja a este luchador (-1 = ninguno).
var joy := -1
## Dificultad de la IA, de 0 a 1: qué tan rápido reacciona, cuánto se cubre y cuánto pega.
var dificultad := 0.4

@export_group("Golpes")
@export var attack_damage: int = 8
@export var attack_reach: float = 125.0
@export var special_damage: int = 15
@export var special_reach: float = 165.0
@export var kick_damage: int = 11
@export var kick_reach: float = 145.0
## Cuadro (desde 0) de cada animación en el que el golpe conecta.
@export var attack_hit_frame: int = 1
@export var kick_hit_frame: int = 1
@export var special_hit_frame: int = 1

const HITSTUN := 0.35          # segundos sin poder actuar después de recibir un golpe
const KNOCKBACK := 320.0
const BLOCK_FACTOR := 0.2      # daño que pasa cuando te cubrís
const BLOCKSTUN := 0.18
const GOLPES := ["attack", "kick", "special"]
const LANZABLE := preload("res://scenes/fight/lanzable.gd")
const LANZAR_ESPERA := 2.2     # segundos entre un lanzamiento y otro

var current_health: int = 100
var gravity_force: float = 980.0
var is_attacking: bool = false
var is_crouching: bool = false
var is_ko: bool = false
## La pelea lo apaga durante la presentación y entre rounds.
var can_act: bool = false
var opponent: CharacterBody2D

var stun := 0.0
var hit_done := false          # el golpe actual ya conectó
var holding_back := false
var lanzando := false          # el golpe actual es tirar el objeto, no un golpe cuerpo a cuerpo
var lanzar_espera := 0.0
var lanzable_frames: SpriteFrames
var escala_base := Vector2.ONE
var estaba_en_piso := true
var tween_escala: Tween
## Inclinación en el aire: solo para los que tienen un único cuadro de salto (los demás ya se mueven).
var inclinar_en_aire := false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_standard: CollisionShape2D = get_node_or_null("collision_standard")
@onready var collision_crouch: CollisionShape2D = get_node_or_null("collision_crouch")

func _ready():
	current_health = max_health
	set_collision_standing()
	sprite.frame_changed.connect(_on_frame_changed)
	sprite.animation_finished.connect(_on_animation_finished)
	escala_base = sprite.scale
	inclinar_en_aire = sprite.sprite_frames.has_animation("jump") and sprite.sprite_frames.get_frame_count("jump") <= 1
	# objeto lanzable propio: assets/lanzables/<carpeta del luchador>.png
	var id := scene_file_path.get_file().get_basename()
	var ruta := "res://assets/lanzables/%s.png" % id
	if ResourceLoader.exists(ruta):
		lanzable_frames = LANZABLE.armar(load(ruta))

func _physics_process(delta):
	if not is_on_floor():
		velocity.y += gravity_force * delta
	lanzar_espera = maxf(0, lanzar_espera - delta)
	efectos_de_salto()

	if is_ko:
		velocity.x = move_toward(velocity.x, 0, 900 * delta)
		move_and_slide()
		return

	# Aturdido: se lo lleva el empujón y no puede hacer nada
	if stun > 0:
		stun -= delta
		velocity.x = move_toward(velocity.x, 0, 1400 * delta)
		move_and_slide()
		return

	var input := read_input(delta) if can_act else {}
	var direction: float = input.get("direction", 0.0)
	holding_back = direction != 0 and opponent != null and sign(direction) != sign(opponent.global_position.x - global_position.x)

	# Ataque
	if input.get("attack", false) and not is_attacking and not is_crouching:
		attack()
	elif input.get("kick", false) and not is_attacking and not is_crouching:
		attack("kick")
	elif input.get("special", false) and not is_attacking and not is_crouching and is_on_floor():
		attack("special")
	elif input.get("throw", false) and puede_lanzar():
		lanzar()

	# Agacharse
	var was_crouching := is_crouching
	is_crouching = input.get("crouch", false) and not is_attacking and is_on_floor()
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

		if input.get("jump", false) and is_on_floor():
			velocity.y = jump_force
			deformar(Vector2(0.86, 1.14), 0.18)   # se estira al despegar
			salto.emit(global_position)

		if not is_on_floor():
			sprite.play("jump")
		elif direction != 0:
			sprite.play("walk")
		else:
			sprite.play("idle")
	elif is_on_floor():
		velocity.x = 0

	move_and_slide()

# ---------- salto: estirón, aplastado e inclinación ----------

func efectos_de_salto():
	var en_piso := is_on_floor()
	if en_piso and not estaba_en_piso and not is_ko:
		deformar(Vector2(1.16, 0.84), 0.16)   # se aplasta al caer
		aterrizo.emit(global_position)
	estaba_en_piso = en_piso
	if is_ko:
		return
	# en el aire se inclina: hacia atrás subiendo, hacia adelante bajando
	var objetivo := 0.0
	if not en_piso and inclinar_en_aire and not is_attacking:
		var frente := -1.0 if sprite.flip_h else 1.0
		objetivo = clampf(velocity.y / absf(jump_force), -1, 1) * 0.14 * frente
	sprite.rotation = lerpf(sprite.rotation, objetivo, 0.25)

## Estira o aplasta el sprite (desde los pies) y lo devuelve a su tamaño.
func deformar(factor: Vector2, tiempo: float):
	if tween_escala and tween_escala.is_valid():
		tween_escala.kill()
	sprite.scale = escala_base * factor
	tween_escala = create_tween()
	tween_escala.tween_property(sprite, "scale", escala_base, tiempo).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------- entrada ----------

# Teclas de cada esquema: izquierda, derecha, saltar, agacharse, golpe, especial, patada, lanzar.
const TECLAS := {
	"p1": [KEY_A, KEY_D, KEY_W, KEY_S, KEY_F, KEY_G, KEY_H, KEY_R],
	"p2": [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_J, KEY_K, KEY_L, KEY_I],
}
var jump_prev := false

func read_input(delta: float) -> Dictionary:
	if not is_player:
		return ai_input(delta)
	var inp: Dictionary
	var jump_held := false
	if controls == "solo":
		inp = {
			direction = Input.get_axis("ui_left", "ui_right"),
			attack = Input.is_key_pressed(KEY_J),
			kick = Input.is_key_pressed(KEY_L),
			special = Input.is_key_pressed(KEY_K),
			crouch = Input.is_key_pressed(KEY_SHIFT),
			throw = Input.is_key_pressed(KEY_I),
		}
		jump_held = Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_SPACE)
	else:
		var k: Array = TECLAS[controls]
		inp = {
			direction = float(Input.is_key_pressed(k[1])) - float(Input.is_key_pressed(k[0])),
			crouch = Input.is_key_pressed(k[3]),
			attack = Input.is_key_pressed(k[4]),
			special = Input.is_key_pressed(k[5]),
			kick = Input.is_key_pressed(k[6]),
			throw = Input.is_key_pressed(k[7]),
		}
		jump_held = Input.is_key_pressed(k[2])
	# joystick: cruceta o palanca izquierda, A salta, X golpe, Y especial, B patada, RB lanzar
	if joy >= 0 and joy in Input.get_connected_joypads():
		var ax := Input.get_joy_axis(joy, JOY_AXIS_LEFT_X)
		var ay := Input.get_joy_axis(joy, JOY_AXIS_LEFT_Y)
		var jd := float(Input.is_joy_button_pressed(joy, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(joy, JOY_BUTTON_DPAD_LEFT))
		if jd == 0 and absf(ax) > 0.4:
			jd = signf(ax)
		if jd != 0:
			inp.direction = jd
		inp.crouch = inp.crouch or Input.is_joy_button_pressed(joy, JOY_BUTTON_DPAD_DOWN) or ay > 0.6
		inp.attack = inp.attack or Input.is_joy_button_pressed(joy, JOY_BUTTON_X)
		inp.special = inp.special or Input.is_joy_button_pressed(joy, JOY_BUTTON_Y)
		inp.kick = inp.kick or Input.is_joy_button_pressed(joy, JOY_BUTTON_B)
		inp.throw = inp.get("throw", false) or Input.is_joy_button_pressed(joy, JOY_BUTTON_RIGHT_SHOULDER)
		jump_held = jump_held or Input.is_joy_button_pressed(joy, JOY_BUTTON_A)
	inp.jump = jump_held and not jump_prev   # salta al apretar, no mientras se mantiene
	jump_prev = jump_held
	return inp

# IA: se acerca, pega cuando está a tiro y a veces se cubre si le van a pegar.
var ai_wait := 0.5
var ai_action := ""
var ai_action_time := 0.0

func ai_input(delta: float) -> Dictionary:
	if opponent == null:
		return {}
	var dx := opponent.global_position.x - global_position.x
	var dist := absf(dx)
	var toward := signf(dx)
	ai_wait -= delta

	if ai_action_time > 0:
		ai_action_time -= delta
		match ai_action:
			"guard": return {crouch = true}
			"retreat": return {direction = -toward}

	# si le están por pegar, a veces se cubre
	if opponent.is_attacking and dist < 190 and ai_action == "" and randf() < lerpf(0.02, 0.12, dificultad):
		return start_ai("guard", 0.45)

	# si viene un objeto, a veces lo salta
	for l in get_tree().get_nodes_in_group("lanzables"):
		if l.dueno == opponent and not l.roto and signf(global_position.x - l.global_position.x) == l.dir \
				and absf(l.global_position.x - global_position.x) < 260 and randf() < lerpf(0.03, 0.12, dificultad):
			return {jump = true}

	if dist > attack_reach - 15:
		# de lejos, a veces tira su objeto
		if ai_wait <= 0 and dist > 300 and puede_lanzar() and randf() < lerpf(0.006, 0.02, dificultad):
			ai_wait = randf_range(0.6, 1.1)
			return {throw = true}
		if ai_wait <= 0 and randf() < 0.01:
			ai_wait = 0.6
			return {direction = toward, jump = true}
		if ai_wait <= 0 and dist < special_reach - 10 and randf() < 0.02:
			ai_wait = randf_range(0.8, 1.4) * ritmo()
			return {special = true}
		return {direction = toward}

	if ai_wait > 0:
		return {}
	ai_wait = randf_range(0.45, 1.0) * ritmo()
	var r := randf()
	if r < 0.4:
		return {attack = true}
	elif r < 0.6:
		return {kick = true}
	elif r < 0.75:
		return {special = true}
	elif r < 0.9:
		return start_ai("guard", 0.5)
	return start_ai("retreat", 0.35)

## Multiplica las esperas de la IA: más dificultad, menos espera entre golpes.
func ritmo() -> float:
	return lerpf(1.3, 0.55, dificultad)

func start_ai(action: String, time: float) -> Dictionary:
	ai_action = action
	ai_action_time = time
	return {}

func _process(_delta):
	if ai_action_time <= 0:
		ai_action = ""

# ---------- golpes ----------

func attack(anim := "attack"):
	if not sprite.sprite_frames.has_animation(anim):
		anim = "attack"
	is_attacking = true
	hit_done = false
	velocity.x = 0
	sprite.play(anim)

func puede_lanzar() -> bool:
	if lanzable_frames == null or lanzar_espera > 0 or is_attacking or is_crouching or not is_on_floor():
		return false
	for l in get_tree().get_nodes_in_group("lanzables"):
		if l.dueno == self:
			return false    # uno por vez
	return true

func lanzar():
	lanzando = true
	lanzar_espera = LANZAR_ESPERA
	attack()
	hit_done = true    # el movimiento del brazo no pega: pega el objeto

func soltar_objeto():
	lanzando = false
	var dir := -1.0 if sprite.flip_h else 1.0
	var obj := LANZABLE.new(lanzable_frames, self, dir)
	obj.global_position = global_position + Vector2(dir * 70, -135)
	get_parent().add_child(obj)

# El golpe conecta en el cuadro del brazo (o la pierna) estirado; cada luchador dice cuál es.
func _on_frame_changed():
	var anim := String(sprite.animation)
	if lanzando and anim == "attack" and sprite.frame == attack_hit_frame:
		soltar_objeto()
		return
	if not is_attacking or hit_done or not anim in GOLPES:
		return
	if sprite.frame != get(anim + "_hit_frame"):
		return
	hit_done = true
	var reach: float = get(anim + "_reach")
	if opponent == null or opponent.is_ko or not can_act:
		return
	var dx := opponent.global_position.x - global_position.x
	var facing := -1.0 if sprite.flip_h else 1.0
	if signf(dx) != facing and absf(dx) > 20:
		return   # está atrás
	if absf(dx) > reach or absf(opponent.global_position.y - global_position.y) > 150:
		return
	var dmg: int = get(anim + "_damage")
	if not is_player:
		dmg = roundi(dmg * lerpf(0.85, 1.25, dificultad))   # la IA difícil pega más fuerte
	opponent.take_hit(dmg, facing, anim)

func _on_animation_finished():
	if String(sprite.animation) in GOLPES:
		if lanzando:   # por si la animación no pasó por el cuadro del golpe
			soltar_objeto()
		is_attacking = false

func is_blocking() -> bool:
	return can_act and is_on_floor() and not is_attacking and (is_crouching or holding_back)

func take_hit(damage: int, from_dir: float, golpe := "attack"):
	if is_ko:
		return
	var blocked := is_blocking()
	if blocked:
		damage = maxi(1, roundi(damage * BLOCK_FACTOR))
	current_health = maxi(0, current_health - damage)
	health_changed.emit(current_health, max_health)

	is_attacking = false
	lanzando = false
	velocity.x = from_dir * KNOCKBACK * (0.4 if blocked else 1.0)
	flash(Color(0.6, 0.8, 1) if blocked else Color(1, 0.35, 0.35))
	# punto de contacto: a la altura del pecho (o de la cabeza si está agachado), del lado del golpe
	var punto := global_position + Vector2(-from_dir * 28, -70 if is_crouching else -125)
	golpeado.emit(punto, golpe, blocked, current_health == 0)

	if current_health == 0:
		knock_out(from_dir)
	elif blocked:
		stun = BLOCKSTUN
		if not is_crouching and sprite.sprite_frames.has_animation("block"):
			sprite.play("block")
	else:
		stun = HITSTUN
		if is_crouching:
			is_crouching = false
			set_collision_standing()
		if sprite.sprite_frames.has_animation("hurt"):
			sprite.play("hurt")
		else:
			sprite.play("idle")
			sprite.pause()

func flash(color: Color):
	sprite.modulate = color
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.25)

func knock_out(from_dir: float):
	is_ko = true
	is_attacking = false
	velocity = Vector2(from_dir * 260, -260)
	if sprite.sprite_frames.has_animation("ko"):
		sprite.play("ko")
		knocked_out.emit()
		return
	sprite.play("idle")
	sprite.pause()
	# sin animación de caída: lo tumba girándolo hacia el lado del empujón
	create_tween().tween_property(sprite, "rotation", from_dir * PI / 2, 0.45) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	knocked_out.emit()

## Deja al luchador como nuevo para el próximo round.
func reset(pos: Vector2):
	global_position = pos
	velocity = Vector2.ZERO
	current_health = max_health
	is_ko = false
	is_attacking = false
	is_crouching = false
	stun = 0
	lanzando = false
	lanzar_espera = 0
	ai_action_time = 0
	ai_wait = 0.8
	sprite.rotation = 0
	sprite.scale = escala_base
	estaba_en_piso = true
	sprite.modulate = Color.WHITE
	sprite.play("idle")
	set_collision_standing()
	health_changed.emit(current_health, max_health)

func celebrate():
	can_act = false
	if sprite.sprite_frames.has_animation("special"):
		sprite.play("special")

func update_facing(enemy_position):
	if is_attacking or is_crouching or is_ko or stun > 0:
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
