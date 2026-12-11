extends Node2D
## Objeto lanzado: vuela en línea recta, y si toca al rival le pega y se rompe.
## La textura es una tira de 8 cuadros de 192x192: 4 de vuelo (0-3) y 4 de impacto (4-7).

const VELOCIDAD := 560.0
const DANO := 10
const ESCALA := 0.4
const ALCANCE_X := 42.0        # qué tan cerca tiene que pasar del rival para pegarle
const DISTANCIA_MAX := 1400.0  # si se va tan lejos sin pegar, desaparece

static var viento := 0.0       # px/s que el viento lo sube o baja (lo pone la pelea)
var dueno: CharacterBody2D
var dir := 1.0
var sprite: AnimatedSprite2D
var roto := false
var recorrido := 0.0

static func armar(textura: Texture2D) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.add_animation("vuelo")
	sf.set_animation_speed("vuelo", 14)
	sf.add_animation("impacto")
	sf.set_animation_speed("impacto", 16)
	sf.set_animation_loop("impacto", false)
	for i in 8:
		var at := AtlasTexture.new()
		at.atlas = textura
		at.region = Rect2(i * 192, 0, 192, 192)
		sf.add_frame("vuelo" if i < 4 else "impacto", at)
	sf.remove_animation("default")
	return sf

func _init(frames: SpriteFrames, quien: CharacterBody2D, direccion: float):
	dueno = quien
	dir = direccion
	add_to_group("lanzables")
	z_index = 40
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.scale = Vector2(ESCALA, ESCALA)
	sprite.flip_h = dir < 0
	add_child(sprite)
	sprite.play("vuelo")

func _physics_process(delta: float):
	if roto:
		return
	var paso: float = VELOCIDAD * dir * delta
	position.x += paso
	position.y += viento * delta     # con viento se desvía
	recorrido += absf(paso)
	if recorrido > DISTANCIA_MAX:
		queue_free()
		return

	# choca con otro objeto que viene de frente: se rompen los dos
	for otro in get_tree().get_nodes_in_group("lanzables"):
		if otro != self and not otro.roto and otro.dueno != dueno \
				and absf(otro.global_position.x - global_position.x) < 40 \
				and absf(otro.global_position.y - global_position.y) < 60:
			otro.romper()
			romper()
			return

	var rival = dueno.opponent
	if rival == null or rival.is_ko or rival.derribado or rival.invencible > 0:
		return   # tirado en el piso o levantándose: le pasa por arriba
	var dx: float = rival.global_position.x - global_position.x
	var altura: float = rival.global_position.y - global_position.y   # cuánto más arriba del piso va el objeto
	var alto: float = rival.altura * (0.7 if rival.is_crouching else 1.0)
	if absf(dx) < ALCANCE_X and altura > 0 and altura < alto:
		var antes: int = rival.current_health
		rival.take_hit(DANO, dir, "throw")
		dueno.cargar_super((antes - rival.current_health) * 1.2 + 1)
		romper()

func romper():
	roto = true
	remove_from_group("lanzables")
	sprite.play("impacto")
	sprite.animation_finished.connect(queue_free)
