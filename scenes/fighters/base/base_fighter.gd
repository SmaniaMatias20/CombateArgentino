extends CharacterBody2D
## Luchador genérico: movimiento, golpes, daño, defensa, K.O. y una IA simple para el rival.

signal health_changed(current: int, maximum: int)
signal knocked_out
## Recibió un golpe: dónde conectó, con qué ("attack", "kick", "special"), si se cubrió y si lo dejó K.O.
## Usó su especial propio (para mostrar el nombre arriba de la cabeza y su efecto).
signal especial_usado(nombre: String, tipo: String)
## Despegó o aterrizó (para el polvito en el piso).
## Cambió la carga de la súper (0 a SUPER_MAX).
signal super_cambio(valor: float)
signal guardia_cambio(valor: float)
signal burla_dicha(texto: String)
## Arrancó la súper: la pelea congela todo, oscurece y muestra el cartel.
signal super_inicio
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
const GOLPES := ["attack", "kick", "special", "agarre"]   # "agarre": solo si el luchador tiene esa animación
const LANZABLE := preload("res://scenes/fight/lanzable.gd")
const TRAJE_ALT := preload("res://scenes/fighters/base/traje_alt.gdshader")
const LANZAR_ESPERA := 2.2     # segundos entre un lanzamiento y otro
const SUPER_MAX := 100.0
const SUPER_DANO := 30
const SUPER_ALCANCE := 260.0
const SUPER_BLOQUEO := 0.35    # la súper bloqueada igual saca algo

var current_health: int = 100
var gravity_force: float = 980.0
var is_attacking: bool = false
var is_crouching: bool = false
var is_ko: bool = false
## La pelea lo apaga durante la presentación y entre rounds.
var can_act: bool = false
var opponent: CharacterBody2D

var stun := 0.0
var barrida_t := 0.0           # barrida en curso (golpe bajo que se desliza)
var barrida_pego := false
var dash_t := 0.0              # pique / saltito para atrás en curso
var dash_dir := 0.0
var ultima_dir := 0.0
var toque_en := {}             # dirección → cuándo se tocó (para el doble toque)
const BARRIDA_DANO := 9
const BARRIDA_VEL := 420.0
const BARRIDA_DURA := 0.32
const CONTRA_FACTOR := 1.3
const DOBLE_TOQUE_MS := 260
const GUARDIA_MAX := 100.0
const GUARDIA_RECARGA := 14.0     # por segundo, después de un ratito sin cubrirse
const GUARDIA_ROTA_STUN := 1.3
var guardia := GUARDIA_MAX
var guardia_espera := 0.0
var golpes_tirados := 0      # para las estadísticas del final
var nombre_pila := ""          # de data/nombres.json (lo pone la pelea)
const BURLA_DURA := 0.9          # tiempo que queda expuesto (sin poder cubrirse)
const BURLA_SUPER := 12.0        # cuánta súper carga
const BURLA_ESPERA := 4.0        # entre burla y burla
const BURLA_CASTIGO := 1.25      # los golpes que recibe burlándose entran más fuerte
var burlando := false
var burla_espera := 0.0
static var _burlas := {}
var clima := "sol"            # lo pone la pelea: piso mojado resbala, nieve frena
var hit_done := false          # el golpe actual ya conectó
var holding_back := false
var lanzando := false          # el golpe actual es tirar el objeto, no un golpe cuerpo a cuerpo
var lanzar_espera := 0.0
var lanzable_frames: SpriteFrames
var super_carga := 0.0
var en_super := false          # el especial actual es la súper
var escala_base := Vector2.ONE
## Altura del cuerpo parado (sale de la colisión): ubica chispas, objetos lanzados, etc.
var altura := 216.0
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
	cargar_especial()
	suavizar_caminata()
	# los luchadores no chocan entre sí como cuerpos físicos (capa 2, solo ven el escenario en la capa 1):
	# el empuje entre los dos lo maneja la pelea, y así en el aire se puede pasar por encima del rival.
	collision_layer = 2
	collision_mask = 1
	if collision_standard and collision_standard.shape is RectangleShape2D:
		altura = collision_standard.shape.size.y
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
	if practica_vida and current_health < max_health:
		practica_espera -= delta
		if practica_espera <= 0:   # un ratito sin recibir golpes: vuelve a la vida completa
			current_health = max_health
			health_changed.emit(current_health, max_health)

	invencible = maxf(0, invencible - delta)
	guardia_espera = maxf(0, guardia_espera - delta)
	burla_espera = maxf(0, burla_espera - delta)
	if guardia < GUARDIA_MAX and guardia_espera <= 0:
		guardia = minf(GUARDIA_MAX, guardia + GUARDIA_RECARGA * delta)
		guardia_cambio.emit(guardia)
	escape_espera = maxf(0, escape_espera - delta)
	if is_ko or derribado:
		velocity.x = move_toward(velocity.x, 0, 900 * delta)
		move_and_slide()
		return
	actualizar_estados(delta)
	if embestida_t > 0:
		seguir_embestida(delta)
		return
	if barrida_t > 0 and stun <= 0:
		seguir_barrida(delta)
		return
	barrida_t = 0
	if dash_t > 0 and stun <= 0:
		dash_t -= delta
		move_and_slide()
		if dash_t <= 0 and is_on_floor():
			velocity.x = 0
		return
	dash_t = 0

	# Aturdido: se lo lleva el empujón y no puede hacer nada
	if stun > 0:
		stun -= delta
		if stun <= 0:
			combo_recibido = 0
		velocity.x = move_toward(velocity.x, 0, 1400 * delta)
		move_and_slide()
		return

	var vx_antes := velocity.x
	var input := read_input(delta) if can_act else {}
	var direction: float = input.get("direction", 0.0)
	holding_back = direction != 0 and opponent != null and sign(direction) != sign(opponent.global_position.x - global_position.x)

	registrar_apretadas(input)
	if can_act and is_on_floor() and not is_attacking and detectar_doble_toque(direction):
		pique(direction)
		return
	# barrida: agachado + patada
	if input.get("crouch", false) and quiere(input, "kick") and is_on_floor() and not is_attacking \
			and puede_golpear("kick"):
		usar("kick")
		barrida()
		return
	# Ataque (si el golpe anterior conectó, se puede encadenar: golpe → patada → especial → súper)
	if (input.get("agarre", false) or golpe_y_patada_juntos()) and puede_agarrar():
		agarrar()
	elif quiere(input, "attack") and puede_golpear("attack"):
		usar("attack")
		attack()
	elif quiere(input, "kick") and puede_golpear("kick"):
		usar("kick")
		attack("kick")
	elif quiere(input, "special") and puede_golpear("special") and is_on_floor():
		usar("special")
		if tiene_especial() and esp_espera <= 0:
			hacer_especial()
		else:
			attack("special")   # sin especial propio (o esperando que se recargue): el especial común
	elif quiere(input, "throw") and puede_lanzar():
		usar("throw")
		lanzar()
	elif quiere(input, "super_golpe") and (puede_super() or (puede_cancelar() and super_carga >= SUPER_MAX)):
		usar("super_golpe")
		is_attacking = false
		hacer_super()
	elif quiere(input, "burla") and puede_burlarse():
		usar("burla")
		burlarse()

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
		# solo al agacharse: si se vuelve a llamar con la animación ya terminada, Godot la reinicia (y "rebota")
		if sprite.animation != "crouch":
			sprite.play("crouch")
	elif not is_attacking:
		velocity.x = direction * speed * factor_velocidad()
		if piso_mojado() and is_on_floor() and (direction == 0 or signf(direction) != signf(vx_antes)):
			velocity.x = move_toward(vx_antes, velocity.x, 1100 * delta)   # piso mojado: patina al frenar

		if input.get("jump", false) and is_on_floor():
			velocity.y = jump_force
			deformar(Vector2(0.86, 1.14), 0.18)   # se estira al despegar
			salto.emit(global_position)

		if not is_on_floor():
			if sprite.animation != "jump":
				sprite.play("jump")
		elif direction != 0:
			# hacia atrás, la caminata va al revés (si no, parece que camina para adelante y se desliza)
			if holding_back and sprite.sprite_frames.has_animation("retroceder"):
				sprite.play("retroceder", factor_velocidad())
			elif holding_back:
				sprite.play("walk", -factor_velocidad())
			else:
				sprite.play("walk", factor_velocidad())
		else:
			sprite.play("idle")
	elif is_on_floor():
		velocity.x = move_toward(vx_antes, 0, 1100 * delta) if piso_mojado() else 0.0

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

# Las teclas de cada esquema ("solo", "p1", "p2") se configuran en Opciones > Controles (ver Partida.teclas).
var jump_prev := false

func tecla(accion: String) -> bool:
	# los botones táctiles manejan al jugador 1 (un jugador o J1 en versus)
	if controls != "p2" and Tactil.visible and Tactil.pelea.get(accion, false):
		return true
	return Input.is_key_pressed(Partida.teclas[controls][accion])

func read_input(delta: float) -> Dictionary:
	if modo_practica == "quieto":
		return {}
	if modo_practica == "cubrirse":
		return {crouch = true}
	if modo_practica == "ataca":   # tutorial: se acerca y tira un golpe cada tanto, nada más
		var dx := opponent.global_position.x - global_position.x
		practica_espera_golpe -= delta
		if absf(dx) > attack_reach - 20:
			return {direction = signf(dx)}
		if practica_espera_golpe <= 0 and not is_attacking:
			practica_espera_golpe = 1.4
			return {attack = true}
		return {}
	if not is_player:
		return ai_input(delta)
	var inp := {
		direction = float(tecla("derecha")) - float(tecla("izquierda")),
		crouch = tecla("agacharse"),
		attack = tecla("golpe"),
		kick = tecla("patada"),
		special = tecla("especial"),
		throw = tecla("lanzar"),
		super_golpe = tecla("super_golpe"),
		burla = tecla("burla"),
	}
	var jump_held := tecla("saltar")
	# joystick: cruceta o palanca izquierda, A salta, X golpe, Y especial, B patada, RB lanzar, LB súper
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
		inp.super_golpe = inp.get("super_golpe", false) or Input.is_joy_button_pressed(joy, JOY_BUTTON_LEFT_SHOULDER)
		inp.burla = inp.get("burla", false) or Input.is_joy_button_pressed(joy, JOY_BUTTON_BACK)
		jump_held = jump_held or Input.is_joy_button_pressed(joy, JOY_BUTTON_A)
	inp.jump = jump_held and not jump_prev   # salta al apretar, no mientras se mantiene
	jump_prev = jump_held
	return inp

# ---------- IA ----------
# Cada luchador tiene un estilo (sale de sus números, o se fuerza con estilo_ia en el Inspector):
#   agresivo: rápidos, encima todo el tiempo · tanque: lentos y duros, se cubren y castigan
#   tirador: se queda lejos y tira su objeto · equilibrado: un poco de todo
@export_enum("auto", "agresivo", "tanque", "tirador", "equilibrado") var estilo_ia := "auto"
const ESTILOS := {
	#            espera  cubrirse  lanzar  alejarse  distancia ideal
	agresivo = {espera = 0.75, cubrirse = 0.7, lanzar = 0.6, alejarse = 0.4, distancia = 0.0},
	tanque = {espera = 1.1, cubrirse = 1.5, lanzar = 0.7, alejarse = 0.5, distancia = 0.0},
	tirador = {espera = 1.0, cubrirse = 1.0, lanzar = 2.5, alejarse = 1.6, distancia = 340.0},
	equilibrado = {espera = 1.0, cubrirse = 1.0, lanzar = 1.0, alejarse = 1.0, distancia = 0.0},
}
const TIRADORES := ["mago", "tarotista", "bruja", "influencer", "kiosquero"]

var ai_wait := 0.5
var ai_action := ""
var ai_action_time := 0.0
var ai_ultimo := ""
var ai_salto_golpe := false      # saltó para pegar desde arriba              # último golpe que tiró, para no repetirlo tanto
var estilo := {}

func elegir_estilo():
	var e := estilo_ia
	if e == "auto":
		var id := scene_file_path.get_file().get_basename()
		if id in TIRADORES:
			e = "tirador"
		elif speed >= 250:
			e = "agresivo"
		elif max_health >= 125:
			e = "tanque"
		else:
			e = "equilibrado"
	estilo = ESTILOS[e]

func ai_input(delta: float) -> Dictionary:
	if opponent == null:
		return {}
	if estilo.is_empty():
		elegir_estilo()
	var dx := opponent.global_position.x - global_position.x
	var dist := absf(dx)
	var toward := signf(dx)
	var d := dificultad
	ai_wait -= delta

	if ai_action_time > 0:
		ai_action_time -= delta
		match ai_action:
			"guard": return {crouch = true}
			"retreat": return {direction = -toward}

	# acorralada contra la pared: a veces salta por encima para salir
	if arrinconado() and dist < 140 and is_on_floor() and ai_wait <= 0 and randf() < lerpf(0.02, 0.08, d):
		ai_wait = 0.6
		return {direction = toward, jump = true}
	# el rival está en el piso: esperar a que se levante
	if opponent.derribado:
		return {}
	# agarre: si el rival se encierra cubriéndose y está pegado
	if dist < AGARRE_ALCANCE - 10 and (opponent.is_crouching or opponent.holding_back) and not opponent.is_attacking \
			and puede_agarrar() and randf() < lerpf(0.02, 0.12, d):
		ai_wait = 0.6 * ritmo()
		return {agarre = true}
	# salto con golpe: contra un rival que se queda agachado
	if opponent.is_crouching and dist > 120 and dist < 230 and is_on_floor() and ai_wait <= 0 and randf() < lerpf(0.01, 0.05, d):
		ai_wait = 0.5
		ai_salto_golpe = true
		return {direction = toward, jump = true}
	if ai_salto_golpe and not is_on_floor() and velocity.y > -120 and dist < attack_reach + 30:
		ai_salto_golpe = false
		return {kick = true}

	# combo: si el golpe conectó, a veces lo encadena con el siguiente
	if puede_cancelar() and randf() < lerpf(0.08, 0.5, d):
		match String(sprite.animation):
			"attack": return {kick = true}
			"kick": return {special = true}

	# súper: si la tiene llena y está cerca, la usa (más seguido cuanto más difícil)
	if puede_super() and dist < SUPER_ALCANCE - 30 and randf() < lerpf(0.01, 0.06, d):
		return {super_golpe = true}

	# barrida contra el que se cubre parado
	if opponent.holding_back and not opponent.is_crouching and dist < 150 and ai_wait < 0.3 \
			and randf() < lerpf(0.02, 0.15, d):
		ai_wait = randf_range(0.5, 0.9) * ritmo()
		return {crouch = true, kick = true}
	# pique para acortar distancia
	if dist > 380 and is_on_floor() and not is_attacking and randf() < lerpf(0.003, 0.02, d):
		pique(signf(opponent.global_position.x - global_position.x))
		return {}

	# burla: con el rival lejos o en el piso, de vez en cuando
	if (opponent.derribado or dist > 420) and puede_burlarse() and randf() < 0.004:
		return {burla = true}

	# castigar: el rival tiró un golpe que no llegó y está terminando el movimiento
	if opponent.is_attacking and opponent.hit_done and not opponent.lanzando and dist < attack_reach + 30 \
			and ai_wait < 0.3 and randf() < lerpf(0.05, 0.35, d):
		ai_wait = randf_range(0.3, 0.6) * ritmo()
		return golpe_variado()

	# si le están por pegar, a veces se cubre
	if opponent.is_attacking and not opponent.hit_done and dist < 190 and ai_action == "" \
			and randf() < lerpf(0.02, 0.12, d) * estilo.cubrirse:
		return start_ai("guard", 0.45)

	# antiaéreo: el rival le cae encima de un salto
	if not opponent.is_on_floor() and dist < 200 and opponent.velocity.y > 0 and ai_wait < 0.4 \
			and randf() < lerpf(0.03, 0.2, d):
		ai_wait = 0.5 * ritmo()
		return {kick = true}

	# si viene un objeto, a veces lo salta
	for l in get_tree().get_nodes_in_group("lanzables"):
		if l.dueno == opponent and not l.roto and signf(global_position.x - l.global_position.x) == l.dir \
				and absf(l.global_position.x - global_position.x) < 260 and randf() < lerpf(0.03, 0.12, d):
			return {jump = true}

	var arrinconado: bool = opponent.is_on_wall() or absf(opponent.global_position.x) > 480
	var ideal: float = estilo.distancia

	# el tirador mantiene distancia: si lo encaran, retrocede (salvo que ya lo tengan contra la pared)
	if ideal > 0 and dist < ideal - 120 and not is_on_wall() and ai_wait <= 0 and randf() < 0.05 * estilo.alejarse:
		return start_ai("retreat", 0.4)

	if dist > attack_reach - 15:
		# de lejos, tira su objeto
		if ai_wait <= 0 and dist > 280 and puede_lanzar() and randf() < lerpf(0.006, 0.02, d) * estilo.lanzar:
			ai_wait = randf_range(0.6, 1.1)
			return {throw = true}
		if ideal > 0 and dist < ideal:
			return {}   # ya está a su distancia: espera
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
	# con el rival contra la pared no se aleja: sigue apretando
	var p_alejarse: float = 0.0 if arrinconado else 0.1 * estilo.alejarse
	var p_cubrirse: float = 0.15 * estilo.cubrirse
	if r < p_alejarse:
		return start_ai("retreat", 0.35)
	if r < p_alejarse + p_cubrirse:
		return start_ai("guard", 0.5)
	return golpe_variado()

## Elige golpe, patada o especial, sin repetir siempre el mismo.
func golpe_variado() -> Dictionary:
	var pesos := {attack = 0.45, kick = 0.33, special = 0.22}
	if ai_ultimo != "":
		pesos[ai_ultimo] *= 0.35
	var total := 0.0
	for k in pesos: total += pesos[k]
	var r := randf() * total
	for k in pesos:
		r -= pesos[k]
		if r <= 0:
			ai_ultimo = k
			return {k: true}
	ai_ultimo = "attack"
	return {attack = true}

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

# ---------- especial propio (data/especiales.json) ----------
# Cada luchador tiene un tipo de especial con sus números. Si está recargándose, el botón hace el especial común.
static var _especiales := {}
var esp := {}                  # datos del especial de este luchador
var esp_espera := 0.0          # recarga
var en_especial := ""          # tipo del especial en curso
var lento := 0.0               # maldición: va más lento (segundos)
var potenciado := 0.0          # potenciado (segundos)
var potencia := ""             # "dano" o "velocidad"
var escudo_t := 0.0
var contra_t := 0.0
var embestida_t := 0.0
var embestida_vel := 0.0
var embestida_pego := false

func cargar_especial():
	if _especiales.is_empty():
		var f := FileAccess.open("res://data/especiales.json", FileAccess.READ)
		if f:
			_especiales = JSON.parse_string(f.get_as_text())
	esp = _especiales.get(scene_file_path.get_file().get_basename(), {})

func tiene_especial() -> bool:
	if esp.is_empty():
		cargar_especial()
	return esp.has("tipo")

func piso_mojado() -> bool:
	return clima in ["lluvia", "tormenta", "llovizna"]

func factor_velocidad() -> float:
	var f := 0.85 if clima in ["nieve", "ventisca"] else 1.0
	if lento > 0:
		f *= 0.6
	if potenciado > 0 and potencia == "velocidad":
		f *= 1.45
	return f

func actualizar_estados(delta: float):
	esp_espera = maxf(0, esp_espera - delta)
	for v in ["lento", "potenciado", "escudo_t", "contra_t"]:
		var antes_v: float = get(v)
		set(v, maxf(0, antes_v - delta))
	# colores: violeta si está maldito, dorado si está potenciado, celeste con escudo
	var c := Color.WHITE
	if lento > 0: c = Color(0.8, 0.6, 1.0)
	if potenciado > 0: c = Color(1.0, 0.9, 0.55)
	if escudo_t > 0: c = Color(0.6, 0.85, 1.0)
	if contra_t > 0: c = Color(1.0, 0.75, 0.75)
	sprite.self_modulate = c

func n(clave: String, defecto: float) -> float:
	return float(esp.get(clave, defecto))

func hacer_especial():
	var tipo: String = esp.tipo
	en_especial = tipo
	esp_espera = n("espera", 2.5)
	especial_usado.emit(esp.get("nombre", ""), tipo)
	var frente := -1.0 if sprite.flip_h else 1.0
	match tipo:
		"embestida":
			attack("special")
			hit_done = true
			embestida_t = n("dura", 0.4)
			embestida_vel = n("velocidad", 700) * frente
			embestida_pego = false
		"antiaereo":
			attack("special")
			velocity.y = jump_force * 0.85
		"cura", "potenciar", "escudo", "contra", "maldicion", "teletransporte":
			attack("special")
			hit_done = true
			resolver_sin_golpe(tipo, frente)
		_:
			attack("special")   # aturde, ráfaga, empujón, atrae, llamarada, robos: pegan en el cuadro del golpe

## Especiales que no son un golpe: se resuelven solos.
func resolver_sin_golpe(tipo: String, frente: float):
	match tipo:
		"cura":
			await get_tree().create_timer(0.35).timeout
			if en_especial == "cura" and not is_ko:   # si le pegaron en el medio, no se cura
				current_health = mini(max_health, current_health + int(n("cura", 12)))
				health_changed.emit(current_health, max_health)
				flash(Color(0.6, 1.0, 0.6))
		"potenciar":
			potenciado = n("dura", 5)
			potencia = esp.get("efecto", "dano")
		"escudo":
			escudo_t = n("dura", 1.2)
		"contra":
			contra_t = n("dura", 0.8)
			if sprite.sprite_frames.has_animation("block"):
				sprite.play("block")
			# si nadie le pegó mientras esperaba, vuelve a la normalidad (la animación "block" no termina sola)
			await get_tree().create_timer(n("dura", 0.8)).timeout
			if en_especial == "contra" and is_attacking and String(sprite.animation) == "block":
				en_especial = ""
				is_attacking = false
				contra_t = 0
				sprite.play("idle")
		"maldicion":
			await get_tree().create_timer(0.2).timeout
			if opponent and absf(opponent.global_position.x - global_position.x) <= n("alcance", 450) and not opponent.is_ko:
				opponent.lento = n("dura", 4)
				opponent.flash(Color(0.7, 0.4, 1.0))
		"teletransporte":
			if opponent == null:
				return
			var t := create_tween()
			t.tween_property(sprite, "modulate:a", 0.0, 0.12)
			await t.finished
			var x: float = opponent.global_position.x - signf(opponent.global_position.x - global_position.x) * -90.0
			global_position.x = clampf(x, -540, 540)
			create_tween().tween_property(sprite, "modulate:a", 1.0, 0.12)
			# aparece detrás y pega por la espalda (no se puede bloquear: el rival está mirando para el otro lado)
			sprite.flip_h = opponent.global_position.x < global_position.x
			await get_tree().create_timer(0.1).timeout
			if is_ko or opponent.is_ko or stun > 0:
				return
			var dx := opponent.global_position.x - global_position.x
			if absf(dx) < kick_reach + 20:
				var vida_antes: int = opponent.current_health
				opponent.take_hit(int(n("dano", 12)), signf(dx), "agarre")
				conecto = true
				cargar_super(maxf(0, vida_antes - opponent.current_health) * 1.2)

## En el cuadro del golpe del especial: según el tipo.
func golpe_especial():
	var tipo := en_especial
	var frente := -1.0 if sprite.flip_h else 1.0
	var dx := opponent.global_position.x - global_position.x
	var adelante := signf(dx) == frente or absf(dx) < 20
	var dist := absf(dx)
	var alcance := n("alcance", special_reach)
	var vida_antes: int = opponent.current_health
	match tipo:
		"aturde":
			if adelante and dist <= alcance:
				opponent.take_hit(int(n("dano", 8)), frente, "special")
				if not opponent.derribado and not opponent.is_ko and opponent.current_health < vida_antes - 2:
					opponent.stun = maxf(opponent.stun, n("aturde", 1.0))   # bloqueado no aturde (el daño baja mucho)
		"rafaga":
			for i in int(n("golpes", 3)):
				if is_ko or stun > 0 or derribado:   # si le pegaron en el medio, se corta
					break
				dx = opponent.global_position.x - global_position.x
				if signf(dx) == frente and absf(dx) <= special_reach + 20:
					opponent.take_hit(int(n("dano", 6)), frente, "attack" if i < int(n("golpes", 3)) - 1 else "special")
				await get_tree().create_timer(0.11).timeout
		"empujon":
			if adelante and dist <= special_reach + 10:
				opponent.take_hit(int(n("dano", 13)), frente, "special")
				if not opponent.is_ko and not opponent.derribado:
					opponent.derribar(frente * 2.2)
		"atrae":
			if adelante and dist <= alcance:
				opponent.global_position.x = global_position.x + frente * 75
				opponent.take_hit(int(n("dano", 8)), -frente, "special")
				if not opponent.derribado and not opponent.is_ko:
					opponent.stun = maxf(opponent.stun, 0.6)
		"llamarada":
			for i in int(n("golpes", 3)):
				if is_ko or stun > 0 or derribado:
					break
				dx = opponent.global_position.x - global_position.x
				if signf(dx) == frente and absf(dx) <= alcance:
					opponent.take_hit(int(n("dano", 6)), frente, "special" if i == int(n("golpes", 3)) - 1 else "attack")
				await get_tree().create_timer(0.15).timeout
		"antiaereo":
			if adelante and dist <= special_reach + 10 and absf(opponent.global_position.y - global_position.y) < 260:
				opponent.take_hit(int(n("dano", 14)), frente, "special")
				if not opponent.is_ko and not opponent.derribado:
					opponent.derribar(frente)
		"robo_super":
			if adelante and dist <= alcance:
				opponent.take_hit(int(n("dano", 5)), frente, "special")
				var robado := minf(opponent.super_carga, n("roba", 35))
				opponent.cargar_super(-robado)
				cargar_super(robado)
		"robo_vida":
			if adelante and dist <= alcance:
				opponent.take_hit(int(n("dano", 10)), frente, "special")
				if opponent.current_health < vida_antes:
					current_health = mini(max_health, current_health + int(n("cura", 8)))
					health_changed.emit(current_health, max_health)
	conecto = opponent.current_health < vida_antes
	cargar_super(maxf(0, vida_antes - opponent.current_health) * 1.2)

## Embestida: cruza la pantalla y al que se lleva puesto lo tira.
func seguir_embestida(delta: float):
	embestida_t -= delta
	velocity.x = embestida_vel
	move_and_slide()
	if embestida_pego or opponent == null or opponent.is_ko:
		return
	var dx := opponent.global_position.x - global_position.x
	if absf(dx) < 80 and signf(dx) == signf(embestida_vel) and absf(opponent.global_position.y - global_position.y) < 150:
		embestida_pego = true
		embestida_t = minf(embestida_t, 0.06)
		var vida_antes: int = opponent.current_health
		opponent.take_hit(int(n("dano", 14)), signf(embestida_vel), "special")
		if opponent.current_health < vida_antes - 3 and not opponent.is_ko and not opponent.derribado:
			opponent.derribar(signf(embestida_vel))
		conecto = true
		cargar_super(maxf(0, vida_antes - opponent.current_health) * 1.2)
	if embestida_t <= 0:
		velocity.x = 0

## Contra: si le pegan mientras espera, esquiva y devuelve un golpe que tira.
func contraatacar(from_dir: float):
	contra_t = 0
	var frente := -from_dir
	sprite.flip_h = frente < 0
	attack("kick")
	hit_done = true
	if opponent and not opponent.is_ko:
		opponent.take_hit(int(n("dano", 14)), frente, "special")
		if not opponent.is_ko and not opponent.derribado:
			opponent.derribar(frente)
	especial_usado.emit("¡CONTRA!", "contra")

# ---------- margen de entrada y agarre ----------

## Anota cuándo se apretó cada acción (el flanco: de suelta a apretada).
func registrar_apretadas(input: Dictionary):
	var ahora := Time.get_ticks_msec()
	for a in ["attack", "kick", "special", "throw", "super_golpe", "burla"]:
		var ap: bool = input.get(a, false)
		if ap and not antes.get(a, false):
			apretado_en[a] = ahora
			tocado_en[a] = ahora
		antes[a] = ap

## La acción está apretada, o se apretó hace muy poco (margen de entrada).
func quiere(input: Dictionary, a: String) -> bool:
	return input.get(a, false) or Time.get_ticks_msec() - apretado_en.get(a, -100000) < MARGEN_MS

func usar(a: String):
	apretado_en[a] = -100000
	golpes_tirados += 1

func golpe_y_patada_juntos() -> bool:
	var g: int = apretado_en.get("attack", -100000)
	var p: int = apretado_en.get("kick", -100000)
	var ahora := Time.get_ticks_msec()
	return ahora - g < MARGEN_MS and ahora - p < MARGEN_MS and absi(g - p) <= AGARRE_JUNTOS_MS

func puede_agarrar() -> bool:
	# solo los luchadores que tienen la animación de agarre pueden agarrar
	return sprite.sprite_frames.has_animation("agarre") and not is_attacking and is_on_floor() and not is_crouching and opponent != null \
		and not opponent.is_ko and not opponent.derribado and opponent.invencible <= 0 and opponent.is_on_floor()

## Agarre: si el rival está pegado, lo revolea (no se puede bloquear). Si no, es un manotazo al aire.
func agarrar():
	usar("attack")
	usar("kick")
	attack("agarre")   # si no tiene la animación propia, usa la del golpe
	hit_done = true          # el movimiento no pega como golpe normal
	var inicio := Time.get_ticks_msec()
	if opponent and not opponent.is_player:
		opponent.ia_zafar(inicio)
	await get_tree().create_timer(AGARRE_DEMORA).timeout
	if not is_attacking or opponent == null or opponent.is_ko or opponent.derribado:
		return
	var dx := opponent.global_position.x - global_position.x
	var frente := -1.0 if sprite.flip_h else 1.0
	if absf(dx) <= AGARRE_ALCANCE and signf(dx) == frente and opponent.invencible <= 0:
		if opponent.se_zafa(inicio):
			zafado(frente)
			return
		var vida_antes: int = opponent.current_health
		opponent.take_hit(AGARRE_DANO, frente, "agarre")
		conecto = true
		cargar_super((vida_antes - opponent.current_health) * 1.2 + 1)

## Lo tira al piso: cae, queda un momento y se levanta protegido.
func derribar(dir: float):
	derribado = true
	is_attacking = false
	lanzando = false
	en_super = false
	stun = 0
	combo_recibido = 0
	is_crouching = false
	set_collision_standing()
	velocity = Vector2(dir * 240, -230)
	if sprite.sprite_frames.has_animation("ko"):
		sprite.play("ko")
	await get_tree().create_timer(DERRIBO_PISO + 0.35).timeout
	if is_ko or not derribado:
		return
	if sprite.sprite_frames.has_animation("ko"):
		sprite.play_backwards("ko")   # se levanta: la caída al revés
		await get_tree().create_timer(0.35).timeout
	if is_ko:
		return
	derribado = false
	invencible = LEVANTARSE_PROTEGIDO
	sprite.play("idle")
	flash(Color(1, 1, 1, 0.5))

# ---------- combos ----------
## Orden de la cadena: cada golpe solo se cancela en uno de más arriba.
const CADENA := {attack = 0, kick = 1, special = 2}
var conecto := false            # el golpe actual le pegó al rival (aunque se haya cubierto)
## Golpes seguidos que viene recibiendo este luchador sin poder reaccionar.
var combo_recibido := 0
## Cada golpe del combo pega un poco menos (el primero entero, después 88 %, 76 %... hasta 40 %).
const COMBO_BAJA := 0.12
const COMBO_MIN := 0.4

func puede_cancelar() -> bool:
	return is_attacking and conecto and not lanzando and String(sprite.animation) in CADENA

func puede_golpear(anim: String) -> bool:
	if is_crouching:
		return false
	if not is_attacking:
		return true
	return puede_cancelar() and CADENA[anim] > CADENA[String(sprite.animation)]

func attack(anim := "attack"):
	if not sprite.sprite_frames.has_animation(anim):
		anim = "attack"
	if is_attacking and opponent:   # cancelando en un combo: un pasito hacia el rival
		global_position.x += signf(opponent.global_position.x - global_position.x) * 22
		# y el rival sigue aturdido hasta que llegue este golpe (si no, el combo se cortaría solo)
		if opponent.stun > 0 and anim in CADENA:
			var hasta_golpe: float = get(anim + "_hit_frame") / maxf(1.0, sprite.sprite_frames.get_animation_speed(anim))
			opponent.stun = maxf(opponent.stun, hasta_golpe + 0.08)
	is_attacking = true
	hit_done = false
	conecto = false
	velocity.x = 0
	sprite.play(anim)

## Traje alternativo (se destraba ganando la torre con este luchador).
static func material_alt() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TRAJE_ALT
	m.set_shader_parameter("giro", 0.45)
	return m

func usar_traje_alt():
	sprite.material = material_alt()

# ---------- modo práctica ----------
## "" (normal), "quieto", "cubrirse" o "pelea" (la IA normal). Solo para el rival en práctica.
var modo_practica := ""
## En práctica nadie queda K.O.: la vida vuelve a llenarse sola.
var practica_vida := false
var practica_espera := 0.0
var practica_espera_golpe := 0.0

# ---------- derribos, agarre y margen de entrada ----------
## En el piso después de un derribo (no puede hacer nada ni recibir golpes).
var derribado := false
## Escape del rincón (ver take_hit): empuje al atacante y espera entre usos.
const ESCAPE_EMPUJE := 520.0
const ESCAPE_ESPERA := 1.5
const BORDE_X := 470.0          # a partir de acá se considera "contra la pared"
var escape_espera := 0.0
## Segundos de protección al levantarse (los golpes no le entran).
var invencible := 0.0
const DERRIBO_PISO := 0.6        # segundos tirado en el piso
const LEVANTARSE_PROTEGIDO := 0.4
## Agarre: golpe y patada juntos, de cerca. No se puede bloquear y derriba.
const AGARRE_DANO := 14
const AGARRE_ALCANCE := 100.0
const AGARRE_JUNTOS_MS := 130    # cuán juntos tienen que apretarse golpe y patada
## Margen de entrada: una tecla apretada se recuerda este tiempo (para encadenar combos sin precisión de reloj).
const MARGEN_MS := 150
var apretado_en := {}            # acción -> momento en que se apretó (ms)
var tocado_en := {}              # igual, pero no se borra al usarla (para zafarse del agarre)
const ZAFAR_ANTES_MS := 120      # se puede apretar un poquito antes de que lo agarren
const AGARRE_DEMORA := 0.25      # tiempo entre que estira los brazos y lo agarra (ventana para zafarse)
var antes := {}                  # acción -> si estaba apretada el cuadro anterior

# ---------- súper ----------

func cargar_super(cuanto: float):
	var antes := super_carga
	super_carga = clampf(super_carga + cuanto, 0, SUPER_MAX)
	if super_carga != antes:
		super_cambio.emit(super_carga)

func puede_super() -> bool:
	return super_carga >= SUPER_MAX and not is_attacking and not is_crouching and is_on_floor() and can_act

func hacer_super():
	cargar_super(-SUPER_MAX)
	en_super = true
	super_inicio.emit()      # la pelea congela, oscurece y después llama a soltar_super()

## Lo llama la pelea cuando termina la presentación de la súper.
func soltar_super():
	attack("special")
	hit_done = false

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
	obj.global_position = global_position + Vector2(dir * 70, -altura * 0.6)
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
	var reach: float = SUPER_ALCANCE if en_super and anim == "special" else get(anim + "_reach")
	if opponent == null or opponent.is_ko or not can_act:
		return
	if en_especial != "" and anim == "special":
		golpe_especial()   # el especial propio resuelve su golpe, con su propio alcance
		return
	var dx := opponent.global_position.x - global_position.x
	var facing := -1.0 if sprite.flip_h else 1.0
	if signf(dx) != facing and absf(dx) > 20:
		return   # está atrás
	if absf(dx) > reach or absf(opponent.global_position.y - global_position.y) > 150:
		return
	var dmg: int = get(anim + "_damage")
	var golpe := anim
	if en_super and anim == "special":
		dmg = SUPER_DANO
		golpe = "super"
	if not is_player:
		dmg = roundi(dmg * lerpf(0.85, 1.25, dificultad))   # la IA difícil pega más fuerte
	if potenciado > 0 and potencia == "dano":
		dmg = roundi(dmg * 1.4)
	dmg = aplicar_contra(dmg)
	var vida_antes: int = opponent.current_health
	opponent.take_hit(dmg, facing, golpe, not is_on_floor())
	conecto = true
	if golpe != "super":
		cargar_super((vida_antes - opponent.current_health) * 1.2 + 1)   # pegar carga la súper

func _on_animation_finished():
	if String(sprite.animation) in GOLPES:
		en_super = false
		en_especial = ""
		if lanzando:   # por si la animación no pasó por el cuadro del golpe
			soltar_objeto()
		is_attacking = false

func is_blocking() -> bool:
	return can_act and is_on_floor() and not is_attacking and (is_crouching or holding_back)

func take_hit(damage: int, from_dir: float, golpe := "attack", aereo := false):
	if is_ko or derribado or invencible > 0:
		return
	if contra_t > 0 and golpe != "throw":
		contraatacar(from_dir)
		return
	if escudo_t > 0:
		damage = 0
		golpeado.emit(global_position + Vector2(-from_dir * 28, -altura * 0.58), golpe, true, false)
		return
	# el agarre no se bloquea; un golpe que viene de un salto no se para agachado (hay que cubrirse parado)
	# la barrida (golpe bajo) solo se para agachado
	if burlando:
		damage = roundi(damage * BURLA_CASTIGO)   # agarrado burlándose: entra más fuerte
		burlando = false
	var blocked := is_blocking() and golpe != "agarre" and not (aereo and is_crouching) \
			and not (golpe == "barrida" and not is_crouching)
	# combo: si todavía estaba aturdido por el golpe anterior, cuenta como golpe seguido
	if blocked:
		combo_recibido = 0
		# cada golpe parado gasta la guardia; si se termina, se rompe y queda mareado
		guardia -= damage * 1.8 + 5
		guardia_espera = 1.0
		if guardia <= 0:
			guardia = GUARDIA_MAX
			guardia_cambio.emit(guardia)
			romper_guardia(from_dir)
			return
		guardia_cambio.emit(guardia)
	else:
		combo_recibido = combo_recibido + 1 if stun > 0 else 1
		if combo_recibido > 1:
			damage = maxi(1, roundi(damage * maxf(COMBO_MIN, 1.0 - COMBO_BAJA * (combo_recibido - 1))))
	if blocked:
		damage = maxi(1, roundi(damage * (SUPER_BLOQUEO if golpe == "super" else BLOCK_FACTOR)))
		# escape del rincón: cubrirse contra la pared empuja al atacante hacia atrás
		if arrinconado() and escape_espera <= 0 and opponent and not opponent.is_ko:
			escape_espera = ESCAPE_ESPERA
			opponent.velocity.x = signf(opponent.global_position.x - global_position.x) * ESCAPE_EMPUJE
			opponent.is_attacking = false
			opponent.stun = maxf(opponent.stun, 0.25)
			flash(Color(0.7, 0.95, 1.0))
	cargar_super(damage * 0.5 + (1.0 if blocked else 0.0))   # recibir también carga, bastante menos que pegar
	en_super = false
	# lo que entra cubriéndose no puede terminar la pelea: deja al menos 1 de vida
	current_health = maxi(1 if (practica_vida or blocked) else 0, current_health - damage)
	practica_espera = 1.2
	health_changed.emit(current_health, max_health)

	is_attacking = false
	lanzando = false
	# en pleno combo el empujón es menor, para que el siguiente golpe llegue
	velocity.x = from_dir * KNOCKBACK * (1.25 if piso_mojado() else 1.0) * (0.4 if blocked else (0.45 if combo_recibido > 1 else 0.7 if stun > 0 else 1.0))
	flash(Color(0.6, 0.8, 1) if blocked else Color(1, 0.35, 0.35))
	# punto de contacto: a la altura del pecho (o de la cabeza si está agachado), del lado del golpe
	var punto := global_position + Vector2(-from_dir * 28, -altura * (0.33 if is_crouching else 0.58))
	golpeado.emit(punto, golpe, blocked, current_health == 0)

	# derriba: el agarre, la súper, el especial que cierra un combo y el tercer golpe seguido
	var derriba := not blocked and (golpe in ["agarre", "super", "barrida"] or combo_recibido >= 3 or (golpe == "special" and combo_recibido >= 2))
	if current_health == 0:
		knock_out(from_dir)
	elif derriba:
		derribar(from_dir)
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
	guardia = GUARDIA_MAX
	guardia_espera = 0
	burlando = false
	burla_espera = 0
	guardia_cambio.emit(guardia)
	is_ko = false
	is_attacking = false
	is_crouching = false
	stun = 0
	combo_recibido = 0
	derribado = false
	en_especial = ""
	esp_espera = 0
	lento = 0
	potenciado = 0
	escudo_t = 0
	contra_t = 0
	embestida_t = 0
	sprite.self_modulate = Color.WHITE
	invencible = 0
	apretado_en = {}
	antes = {}
	en_super = false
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
	if sprite.sprite_frames.has_animation("victoria"):
		sprite.play("victoria")
	elif sprite.sprite_frames.has_animation("special"):
		sprite.play("special")

## Caminata más pareja: ida y vuelta (1 2 3 4 3 2) en vez de saltar del último al primero,
## y la velocidad de la animación acompaña la velocidad del luchador (que no "patine").
func suavizar_caminata():
	var sf := sprite.sprite_frames
	if not sf.has_animation("walk") or sf.get_frame_count("walk") < 3 or sf.has_meta("caminata_ok"):
		return
	var n := sf.get_frame_count("walk")
	if n >= 8:
		# caminata completa (un paso de cada pie): no hace falta ida y vuelta, solo la velocidad
		var v := (7.0 * speed / 220.0 + 2.0) * n / 6.0
		sf.set_animation_speed("walk", v)
		if sf.has_animation("retroceder"):
			sf.set_animation_speed("retroceder", v * sf.get_frame_count("retroceder") / n)
		sf.set_meta("caminata_ok", true)
		return
	for i in range(n - 2, 0, -1):
		sf.add_frame("walk", sf.get_frame_texture("walk", i))
	sf.set_animation_speed("walk", 7.0 * speed / 220.0 + 2.0)
	sf.set_meta("caminata_ok", true)

func arrinconado() -> bool:
	return is_on_wall() or absf(global_position.x) > BORDE_X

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


# ---------- Barrida, contragolpe y pique ----------

## Golpe bajo: se tira deslizándose; solo se bloquea agachado y derriba.
func barrida():
	is_attacking = true
	hit_done = true          # no pasa por el golpe normal de la animación
	barrida_t = BARRIDA_DURA
	barrida_pego = false
	is_crouching = true
	set_collision_crouch()
	var facing := -1.0 if sprite.flip_h else 1.0
	velocity.x = facing * BARRIDA_VEL
	if sprite.sprite_frames.has_animation("crouch"):
		sprite.play("crouch")
		sprite.frame = sprite.sprite_frames.get_frame_count("crouch") - 1
		sprite.pause()
	salto.emit(global_position)   # polvareda

func seguir_barrida(delta: float):
	barrida_t -= delta
	velocity.x = move_toward(velocity.x, 0, 900 * delta)
	move_and_slide()
	if not barrida_pego and barrida_t < BARRIDA_DURA - 0.08 and opponent and not opponent.is_ko:
		var facing := -1.0 if sprite.flip_h else 1.0
		var dx := opponent.global_position.x - global_position.x
		if absf(dx) < 140 and (signf(dx) == facing or absf(dx) < 20) and opponent.is_on_floor():
			barrida_pego = true
			var dmg := BARRIDA_DANO
			if not is_player:
				dmg = roundi(dmg * lerpf(0.85, 1.25, dificultad))
			if potenciado > 0 and potencia == "dano":
				dmg = roundi(dmg * 1.4)
			dmg = aplicar_contra(dmg)
			var vida_antes: int = opponent.current_health
			opponent.take_hit(dmg, facing, "barrida", false)
			conecto = true
			cargar_super((vida_antes - opponent.current_health) * 1.2 + 1)
	if barrida_t <= 0:
		barrida_t = 0
		is_attacking = false
		velocity.x = 0
		sprite.play()

## Contragolpe: si el rival estaba arrancando su golpe, entra más fuerte.
func aplicar_contra(dmg: int) -> int:
	if opponent and opponent.is_attacking and not opponent.hit_done and not opponent.derribado:
		especial_usado.emit("¡CONTRA!", "contragolpe")
		return roundi(dmg * CONTRA_FACTOR)
	return dmg

## Doble toque de una dirección (soltar y volver a apretar rápido).
func detectar_doble_toque(direction: float) -> bool:
	var d := signf(direction)
	var nuevo := d != 0 and d != ultima_dir
	ultima_dir = d
	if not nuevo:
		return false
	var ahora := Time.get_ticks_msec()
	var antes_t: int = toque_en.get(d, -100000)
	toque_en[d] = ahora
	if ahora - antes_t < DOBLE_TOQUE_MS:
		toque_en[d] = -100000
		return true
	return false

## Pique para adelante, o saltito para atrás que esquiva.
func pique(direction: float):
	var hacia_rival := opponent != null and signf(direction) == signf(opponent.global_position.x - global_position.x)
	dash_dir = signf(direction)
	if hacia_rival:
		dash_t = 0.2
		velocity.x = dash_dir * 680
		if sprite.sprite_frames.has_animation("walk"):
			sprite.play("walk", 2.0)
	else:
		dash_t = 0.3
		velocity.x = dash_dir * 520
		velocity.y = jump_force * 0.35
		invencible = maxf(invencible, 0.2)
		if sprite.sprite_frames.has_animation("jump"):
			sprite.play("jump")
	salto.emit(global_position)


## Guardia rota: se le abre la defensa y queda mareado, a merced del rival.
func romper_guardia(from_dir: float):
	is_attacking = false
	lanzando = false
	is_crouching = false
	set_collision_standing()
	stun = GUARDIA_ROTA_STUN
	velocity.x = from_dir * KNOCKBACK * 0.5
	flash(Color(1, 0.9, 0.3))
	especial_usado.emit("¡GUARDIA ROTA!", "guardia_rota")
	golpeado.emit(global_position + Vector2(-from_dir * 28, -altura * 0.58), "guardia", true, false)
	if sprite.sprite_frames.has_animation("hurt"):
		sprite.play("hurt")


## "Damián" (o el apodo si no tiene nombre) y "Damián, El Tío Borracho".
func nombre_corto() -> String:
	return nombre_pila if nombre_pila != "" else fighter_name

func nombre_completo() -> String:
	return ("%s, %s" % [nombre_pila, fighter_name]) if nombre_pila != "" else fighter_name


# ---------- zafarse del agarre ----------

## ¿Apretó golpe + patada (juntos) desde un poquito antes de que lo agarren hasta que lo agarran?
func se_zafa(inicio: int) -> bool:
	if not can_act or stun > 0.6:
		return false
	var desde := inicio - ZAFAR_ANTES_MS
	var g: int = tocado_en.get("attack", -100000)
	var p: int = tocado_en.get("kick", -100000)
	return g >= desde and p >= desde and absi(g - p) <= AGARRE_JUNTOS_MS * 2

## La IA a veces se zafa (más seguido cuanto más difícil): simula apretar los dos botones.
func ia_zafar(inicio: int):
	if randf() < lerpf(0.05, 0.45, dificultad):
		await get_tree().create_timer(randf_range(0.05, AGARRE_DEMORA - 0.05)).timeout
		tocado_en["attack"] = Time.get_ticks_msec()
		tocado_en["kick"] = Time.get_ticks_msec()

## El rival se soltó: los dos se separan y el que agarró queda un instante sin poder hacer nada.
func zafado(frente: float):
	is_attacking = false
	stun = maxf(stun, 0.3)
	velocity.x = -frente * 320
	opponent.velocity.x = frente * 320
	opponent.tocado_en.clear()
	opponent.flash(Color(0.7, 1, 0.7))
	opponent.especial_usado.emit("¡SE ZAFÓ!", "zafo")
	if sprite.sprite_frames.has_animation("hurt"):
		sprite.play("hurt")


# ---------- burla ----------

func puede_burlarse() -> bool:
	return burla_espera <= 0 and not is_attacking and is_on_floor() and not is_crouching and stun <= 0

## Provoca con una frase: carga un poco la súper, pero un instante no se puede cubrir y lo que entra pega más.
func burlarse():
	burlando = true
	is_attacking = true
	hit_done = true
	burla_espera = BURLA_ESPERA
	velocity.x = 0
	var anim := "victoria" if sprite.sprite_frames.has_animation("victoria") else "special"
	if sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)
	burla_dicha.emit(texto_burla())
	cargar_super(BURLA_SUPER)
	await get_tree().create_timer(BURLA_DURA).timeout
	if burlando:
		burlando = false
		if not is_ko and not derribado and stun <= 0:
			is_attacking = false
			sprite.play("idle")

func texto_burla() -> String:
	if _burlas.is_empty():
		var a := FileAccess.open("res://data/burlas.json", FileAccess.READ)
		if a:
			_burlas = JSON.parse_string(a.get_as_text())
	var id := scene_file_path.get_file().get_basename()
	var propias: Array = _burlas.get(id, [])
	var generales: Array = _burlas.get("generales", ["¿Eso es todo?"])
	var lista: Array = propias if (not propias.is_empty() and randf() < 0.7) else generales
	return lista[randi() % lista.size()]
