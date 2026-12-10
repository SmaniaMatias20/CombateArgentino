extends Node2D
## La pelea: carga escenario y luchadores, y maneja rounds, reloj, K.O. y el final del combate.

@export var stage_scene: PackedScene
## Cada pelea elige uno de estos al azar. Si la lista está vacía, usa todos los de scenes/fight/stages/.
@export var stage_scenes: Array[PackedScene] = []
@export var player_scene: PackedScene
@export var enemy_scene: PackedScene
@export var rounds_to_win := 2
@export var round_time := 60

const STAGES_DIR := "res://scenes/fight/stages/"
const HUD := preload("res://scenes/fight/hud.gd")
const FX_FUEGO := preload("res://assets/fx/impacto_fuego.png")      # 7 cuadros de 64x64
const FX_BLOQUEO := preload("res://assets/fx/impacto_bloqueo.png")

# Congelado al conectar un golpe (segundos reales) y sacudida de cámara (píxeles).
const HITSTOP := {normal = 0.06, fuerte = 0.11, bloqueo = 0.035}
const SACUDIDA := {normal = 4.0, fuerte = 9.0, bloqueo = 1.5, ko = 16.0}
const HITSTOP_ESCALA := 0.02

var fx_frames := {}        # "fuego"/"bloqueo" -> SpriteFrames
var camara: Camera2D
var sacudida := 0.0        # fuerza actual; baja sola
var hitstop_hasta := 0     # ms (reloj real) en que termina el congelado

enum Estado { PRESENTACION, PELEA, FIN_ROUND, FIN_COMBATE }

var stage
var player
var enemy
var hud
var estado := Estado.PRESENTACION
var round_num := 0
var wins := {p1 = 0, cpu = 0}
var time_left := 0.0

func _ready():
	# Lo elegido en la pantalla de selección pisa lo que esté puesto en el Inspector.
	if Partida.player_scene:
		player_scene = Partida.player_scene
		enemy_scene = Partida.enemy_scene
		stage_scene = Partida.stage_scene
		if stage_scene:
			stage_scenes = [stage_scene]
	load_stage()
	spawn_fighters()
	if player == null or enemy == null:
		return

	hud = HUD.new()
	add_child(hud)
	hud.set_fighter("p1", player)
	hud.set_fighter("cpu", enemy)
	player.health_changed.connect(func(c, m): hud.set_health("p1", c, m))
	enemy.health_changed.connect(func(c, m): hud.set_health("cpu", c, m))
	player.golpeado.connect(on_golpe)
	enemy.golpeado.connect(on_golpe)
	camara = stage.get_node_or_null("camera")
	fx_frames = {fuego = armar_fx(FX_FUEGO), bloqueo = armar_fx(FX_BLOQUEO)}
	player.knocked_out.connect(on_ko)
	enemy.knocked_out.connect(on_ko)
	start_round()

func _process(delta):
	if player == null or enemy == null:
		return
	actualizar_impacto(delta)
	player.update_facing(enemy.global_position)
	enemy.update_facing(player.global_position)

	if estado == Estado.PELEA:
		time_left -= delta
		hud.set_time(maxi(0, ceili(time_left)))
		if time_left <= 0:
			end_round(true)

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		# en la torre, ESC vuelve al menú; en los otros modos, a elegir luchadores
		get_tree().change_scene_to_file(Partida.MENU_SCENE if Partida.modo == Partida.Modo.TORRE else Partida.SELECT_SCENE)
	elif estado == Estado.FIN_COMBATE and event.is_action_pressed("ui_accept"):
		if Partida.modo == Partida.Modo.TORRE and wins.p1 >= rounds_to_win:
			Partida.torre_piso += 1
			Partida.torre_recien_ganado = true
			get_tree().change_scene_to_file(Partida.TORRE_SCENE)
		else:
			get_tree().reload_current_scene()   # revancha (en la torre: reintentar el mismo piso)

# ---------- impactos ----------

func armar_fx(sheet: Texture2D) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.set_animation_loop("default", false)
	sf.set_animation_speed("default", 16)
	for i in sheet.get_width() / 64:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(i * 64, 0, 64, 64)
		sf.add_frame("default", at)
	return sf

func on_golpe(punto: Vector2, bloqueado: bool, fuerte: bool, ko: bool):
	var tipo := "bloqueo" if bloqueado else ("fuerte" if fuerte else "normal")
	# chispa: fuego si entró, celeste si se cubrió; más grande en golpes fuertes y en el K.O.
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = fx_frames.bloqueo if bloqueado else fx_frames.fuego
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.global_position = punto
	fx.z_index = 50
	var tam := 1.6 if bloqueado else (3.4 if ko else (2.6 if fuerte else 2.0))
	fx.scale = Vector2(tam, tam)
	fx.rotation = randi() % 4 * PI / 2     # así no se ve siempre igual
	fx.flip_h = randf() < 0.5
	add_child(fx)
	fx.play()
	fx.animation_finished.connect(fx.queue_free)

	sacudida = maxf(sacudida, SACUDIDA.ko if ko else SACUDIDA[tipo])
	if not ko:   # el K.O. ya tiene su cámara lenta
		congelar(HITSTOP[tipo])

## Frena el juego un instante para que el golpe "pese". Usa tiempo real.
func congelar(segundos: float):
	if Engine.time_scale < 1.0 and Engine.time_scale != HITSTOP_ESCALA:
		return   # hay cámara lenta del K.O.: no la piso
	Engine.time_scale = HITSTOP_ESCALA
	hitstop_hasta = maxi(hitstop_hasta, Time.get_ticks_msec() + int(segundos * 1000))

func actualizar_impacto(delta: float):
	var real := delta / maxf(Engine.time_scale, 0.001)   # segundos reales de este cuadro
	if Engine.time_scale == HITSTOP_ESCALA and Time.get_ticks_msec() >= hitstop_hasta:
		Engine.time_scale = 1.0
	if camara:
		if sacudida > 0.2:
			camara.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * sacudida
			sacudida = move_toward(sacudida, 0, sacudida * 10 * real + 8 * real)
		else:
			sacudida = 0
			camara.offset = Vector2.ZERO

# ---------- rounds ----------

func start_round():
	round_num += 1
	estado = Estado.PRESENTACION
	set_fighters_active(false)
	player.reset(stage.get_node("player_spawn").global_position)
	enemy.reset(stage.get_node("enemy_spawn").global_position)
	hud.set_health("p1", player.current_health, player.max_health, true)
	hud.set_health("cpu", enemy.current_health, enemy.max_health, true)
	time_left = round_time
	hud.set_time(round_time)

	var final: bool = wins.p1 == rounds_to_win - 1 and wins.cpu == rounds_to_win - 1
	var sub := ""
	if Partida.modo == Partida.Modo.TORRE and round_num == 1:
		sub = "JEFE FINAL" if Partida.es_jefe(Partida.torre_piso) else "PISO %d DE %d" % [Partida.torre_piso + 1, Partida.torre_rivales.size()]
	hud.show_banner("ROUND FINAL" if final else "ROUND %d" % round_num, sub)
	await wait(1.4)
	hud.show_banner("¡PELEEN!", "", Color("f2c418"))
	estado = Estado.PELEA
	set_fighters_active(true)
	await wait(0.7)
	if estado == Estado.PELEA:
		hud.hide_banner()

func on_ko():
	if estado == Estado.PELEA:
		end_round(false)

func end_round(time_over: bool):
	estado = Estado.FIN_ROUND
	set_fighters_active(false)

	var p1_pct: float = player.current_health / float(player.max_health)
	var cpu_pct: float = enemy.current_health / float(enemy.max_health)
	var winner := ""
	if p1_pct > cpu_pct:
		winner = "p1"
	elif cpu_pct > p1_pct:
		winner = "cpu"

	if time_over:
		hud.show_banner("¡TIEMPO!")
	elif player.is_ko and enemy.is_ko:
		hud.show_banner("DOBLE K.O.", "", Color("ff5a4a"))
	else:
		hud.show_banner("K.O.", "", Color("ff5a4a"))
		Engine.time_scale = 0.35        # cámara lenta en el golpe final
		await wait(0.5)
		Engine.time_scale = 1.0

	await wait(1.2)
	if winner == "":
		hud.show_banner("EMPATE")
	else:
		wins[winner] += 1
		hud.set_wins(winner, wins[winner])
		var f = player if winner == "p1" else enemy
		f.celebrate()
		hud.show_banner("GANA %s" % f.fighter_name.to_upper())
	await wait(2.0)

	if wins.p1 >= rounds_to_win or wins.cpu >= rounds_to_win:
		end_match()
	else:
		start_round()

func end_match():
	estado = Estado.FIN_COMBATE
	var gano_jugador: bool = wins.p1 >= rounds_to_win
	var f = player if gano_jugador else enemy
	var oro := Color("f2c418")
	var rojo := Color("ff5a4a")
	match Partida.modo:
		Partida.Modo.VERSUS:
			hud.show_banner("¡GANA JUGADOR %d!" % (1 if gano_jugador else 2),
				"%s gana el combate   ·   ENTER revancha   ·   ESC elegir otros" % f.fighter_name, oro)
		Partida.Modo.TORRE:
			if gano_jugador:
				var ultimo := Partida.es_jefe(Partida.torre_piso)
				hud.show_banner("¡GANASTE!", "ENTER %s   ·   ESC menú" % ("ver el final" if ultimo else "subir al próximo piso"), oro)
			else:
				hud.show_banner("PERDISTE", "ENTER reintentar el piso   ·   ESC menú", rojo)
		_:
			hud.show_banner("¡GANASTE!" if gano_jugador else "PERDISTE",
				"%s gana el combate   ·   ENTER revancha   ·   ESC elegir otros" % f.fighter_name,
				oro if gano_jugador else rojo)

func set_fighters_active(active: bool):
	player.can_act = active
	enemy.can_act = active

## Espera en segundos reales (no la afecta la cámara lenta).
func wait(seconds: float):
	await get_tree().create_timer(seconds, true, false, true).timeout

# ---------- armado ----------

func load_stage():
	var scene := stage_scene
	if stage_scenes.is_empty():
		stage_scenes = all_stages()
	if not stage_scenes.is_empty():
		scene = stage_scenes.pick_random()
	if scene == null:
		push_error("❌ No asignaste stage_scene en el Inspector")
		return

	stage = scene.instantiate()
	add_child(stage)

func spawn_fighters():
	if stage == null:
		push_error("❌ Stage no cargado")
		return
	if player_scene == null or enemy_scene == null:
		push_error("❌ Falta player_scene o enemy_scene")
		return

	var player_spawn = stage.get_node_or_null("player_spawn")
	var enemy_spawn = stage.get_node_or_null("enemy_spawn")
	if player_spawn == null or enemy_spawn == null:
		push_error("❌ Falta player_spawn o enemy_spawn en el escenario")
		return

	player = player_scene.instantiate()
	enemy = enemy_scene.instantiate()
	player.is_player = true
	enemy.is_player = Partida.modo == Partida.Modo.VERSUS
	enemy.dificultad = Partida.dificultad
	if Partida.modo == Partida.Modo.VERSUS:
		player.controls = "p1"
		enemy.controls = "p2"
		player.joy = 0
		enemy.joy = 1
	else:
		player.joy = 0
	if Partida.modo == Partida.Modo.TORRE and Partida.es_jefe(Partida.torre_piso):
		enemy.max_health = roundi(enemy.max_health * 1.5)   # el jefe aguanta más
	player.opponent = enemy
	enemy.opponent = player

	player.global_position = player_spawn.global_position
	enemy.global_position = enemy_spawn.global_position

	add_child(player)
	add_child(enemy)

# Todos los escenarios de la carpeta (menos la base).
func all_stages() -> Array[PackedScene]:
	var out: Array[PackedScene] = []
	for f in ResourceLoader.list_directory(STAGES_DIR):
		if f.begins_with("stage_") and f.ends_with(".tscn") and f != "stage_base.tscn":
			out.append(load(STAGES_DIR + f))
	return out

# Si se sale de la pelea en pleno congelado o cámara lenta, el juego vuelve a velocidad normal.
func _exit_tree():
	Engine.time_scale = 1.0
