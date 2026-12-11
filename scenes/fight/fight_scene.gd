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
const PAUSA := preload("res://scenes/fight/pausa.gd")
const CLIMA := preload("res://scenes/fight/clima.gd")
const GLOBO := preload("res://scenes/fight/globo.gd")
const TUTORIAL := preload("res://scenes/fight/tutorial.gd")
const FRASES_ARCHIVO := "res://data/frases.json"
## Efectos de golpe: tiras de 9 cuadros de 176x176 en assets/fx/.
const REMATES_ARCHIVO := "res://data/remates.json"
const FX_DIR := "res://assets/fx/"
const FX_LISTA := ["fuego", "corte_azul", "salpicadura", "polvo", "lineas", "estrella_azul",
	"anillo_violeta", "piedras", "estrellas_mareo", "grieta",
	# en pixel art (10 cuadros de 160x160): los que se usan en los golpes
	"px_debil", "px_medio", "px_fuerte", "px_onda", "px_explosion", "px_corte", "px_polvo", "px_mareo"]
## Los que brillan se dibujan sumando luz (el negro desaparece y el brillo se ve mejor).
const FX_BRILLO := ["fuego", "corte_azul", "lineas", "estrella_azul", "anillo_violeta", "estrellas_mareo"]

# Congelado al conectar un golpe (segundos reales) y sacudida de cámara (píxeles).
const HITSTOP := {normal = 0.06, fuerte = 0.11, bloqueo = 0.035}
const SACUDIDA := {normal = 4.0, fuerte = 9.0, bloqueo = 1.5, ko = 16.0}
const HITSTOP_ESCALA := 0.02

var fx_frames := {}        # nombre -> SpriteFrames
var fx_suma: CanvasItemMaterial
var camara: Camera2D
var sacudida := 0.0        # fuerza actual; baja sola
var hitstop_resta := 0.0   # segundos (reales) que le quedan al congelado

enum Estado { PRESENTACION, PELEA, FIN_ROUND, FIN_COMBATE }

var stage
var player
var enemy
var hud
var pausa
var congelado := false
var frases := {}           # id del luchador -> {intro: [...], victoria: [...]}
var saltear := false       # ENTER durante las frases: las pasa rápido
var hablando := false     # durante la presentación de la súper
var estado := Estado.PRESENTACION
var round_num := 0
var wins := {p1 = 0, cpu = 0}
var time_left := 0.0
var clima_actual := "sol"
var granizo_espera := 4.0
var ultimo_ko := {}          # {lado, golpe} del golpe que dejó K.O.
var remates := {}
var stats := {p1 = {conectados = 0, bloqueados = 0, combo = 0, contras = 0, guardias = 0},
	cpu = {conectados = 0, bloqueados = 0, combo = 0, contras = 0, guardias = 0}}

func _ready():
	# Lo elegido en la pantalla de selección pisa lo que esté puesto en el Inspector.
	if Partida.player_scene:
		player_scene = Partida.player_scene
		enemy_scene = Partida.enemy_scene
		stage_scene = Partida.stage_scene
		if stage_scene:
			stage_scenes = [stage_scene]
	round_time = Partida.tiempo_round()
	rounds_to_win = 1 if Partida.modo == Partida.Modo.SUPERVIVENCIA else Partida.rounds_para_ganar()
	load_stage()
	spawn_fighters()
	if player == null or enemy == null:
		return

	hud = HUD.new()
	add_child(hud)
	var arch_r := FileAccess.open(REMATES_ARCHIVO, FileAccess.READ)
	if arch_r:
		remates = JSON.parse_string(arch_r.get_as_text())
	var arch := FileAccess.open(FRASES_ARCHIVO, FileAccess.READ)
	if arch:
		frases = JSON.parse_string(arch.get_as_text())
	pausa = PAUSA.new()
	add_child(pausa)
	if Partida.stage_noche:
		noche()
	elif not Partida.modo in [Partida.Modo.PRACTICA, Partida.Modo.TUTORIAL]:
		var clima = CLIMA.new()
		clima.preparar(stage_id(), stage.get_node_or_null("camera"))
		add_child(clima)
		clima_actual = clima.tipo
	if Partida.player_alt:
		player.usar_traje_alt()
	if Partida.enemy_alt:
		enemy.usar_traje_alt()
	if Partida.modo == Partida.Modo.PRACTICA:
		preparar_practica()
	elif Partida.modo == Partida.Modo.TUTORIAL:
		preparar_practica()
		add_child(TUTORIAL.new(self))
	hud.set_fighter("p1", player)
	hud.set_fighter("cpu", enemy)
	player.health_changed.connect(func(c, m): hud.set_health("p1", c, m))
	enemy.health_changed.connect(func(c, m): hud.set_health("cpu", c, m))
	for f in [player, enemy]:
		f.salto.connect(func(pos): efecto("px_polvo", pos, 0.5))
		f.aterrizo.connect(func(pos): efecto("px_polvo", pos, 0.7))
	player.guardia_cambio.connect(func(v): hud.set_guardia("p1", v, player.GUARDIA_MAX))
	enemy.guardia_cambio.connect(func(v): hud.set_guardia("cpu", v, enemy.GUARDIA_MAX))
	# estadísticas: lo que recibe uno lo anota el otro
	player.golpeado.connect(anotar_golpe.bind("cpu", player))
	enemy.golpeado.connect(anotar_golpe.bind("p1", enemy))
	player.super_cambio.connect(func(v): hud.set_super("p1", v, player.SUPER_MAX))
	enemy.super_cambio.connect(func(v): hud.set_super("cpu", v, enemy.SUPER_MAX))
	player.super_inicio.connect(on_super.bind(player))
	enemy.super_inicio.connect(on_super.bind(enemy))
	# contador de combo: se muestra del lado del que pega
	player.golpeado.connect(func(_a, _b, _c, _d): hud.show_combo("cpu", player.combo_recibido))
	enemy.golpeado.connect(func(_a, _b, _c, _d): hud.show_combo("p1", enemy.combo_recibido))
	player.burla_dicha.connect(on_burla.bind(player))
	enemy.burla_dicha.connect(on_burla.bind(enemy))
	player.especial_usado.connect(on_especial.bind(player))
	enemy.especial_usado.connect(on_especial.bind(enemy))
	player.golpeado.connect(on_golpe)
	enemy.golpeado.connect(on_golpe)
	camara = stage.get_node_or_null("camera")
	fx_suma = CanvasItemMaterial.new()
	fx_suma.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for n in FX_LISTA:
		fx_frames[n] = armar_fx(load(FX_DIR + n + ".png"))
	player.knocked_out.connect(on_ko)
	enemy.knocked_out.connect(on_ko)
	for f in [player, enemy]:
		f.clima = clima_actual
	var Lz = load("res://scenes/fight/lanzable.gd")
	Lz.viento = (40.0 if randf() < 0.5 else -55.0) if clima_actual in ["viento", "ventisca"] else 0.0
	await pantalla_consejo()
	start_round()

## Empuje entre luchadores: si están los dos en el piso y se pisan, se separan.
## En el aire no hay empuje, así se puede saltar por encima del rival; al caer encima, se lo corre del lado que quedó.
const SEPARACION := 70.0
func _physics_process(_delta):
	if player == null or enemy == null or player.is_ko or enemy.is_ko:
		return
	var dx: float = enemy.global_position.x - player.global_position.x
	var alto: float = absf(enemy.global_position.y - player.global_position.y)
	if absf(dx) >= SEPARACION or alto > minf(player.altura, enemy.altura) * 0.6:
		return   # lejos, o uno pasa bien por arriba del otro
	var lado := signf(dx) if dx != 0 else (1.0 if player.global_position.x < 0 else -1.0)
	var falta := (SEPARACION - absf(dx))
	var pp: bool = player.is_on_floor()
	var ep: bool = enemy.is_on_floor()
	if pp and ep:
		# los dos parados: mitad cada uno (si uno está contra la pared, el otro se corre todo)
		var p_bloq: bool = player.arrinconado() and signf(player.global_position.x) == -lado
		var e_bloq: bool = enemy.arrinconado() and signf(enemy.global_position.x) == lado
		var p_parte := 0.0 if p_bloq else (1.0 if e_bloq else 0.5)
		player.global_position.x -= lado * falta * p_parte
		enemy.global_position.x += lado * falta * (1.0 - p_parte)
	elif not pp and ep and player.velocity.y > 0 and alto < player.altura * 0.35:
		player.global_position.x -= lado * falta   # el que cae se corre del lado donde está
	elif not ep and pp and enemy.velocity.y > 0 and alto < enemy.altura * 0.35:
		enemy.global_position.x += lado * falta
	for f in [player, enemy]:
		f.global_position.x = clampf(f.global_position.x, -555.0, 555.0)

func _process(delta):
	if player == null or enemy == null:
		return
	actualizar_impacto(delta)
	player.update_facing(enemy.global_position)
	enemy.update_facing(player.global_position)

	if Partida.modo == Partida.Modo.PRACTICA:
		player.cargar_super(player.SUPER_MAX)   # súper siempre llena
		return
	if Partida.modo == Partida.Modo.TUTORIAL:
		return
	if estado == Estado.PELEA and not congelado and round_time > 0:
		time_left -= delta
	if estado == Estado.PELEA and not congelado and clima_actual == "granizo":
		granizo_espera -= delta
		if granizo_espera <= 0:
			granizo_espera = randf_range(3.0, 6.0)
			piedra_granizo(player if randf() < 0.5 else enemy)
		hud.set_time(maxi(0, ceili(time_left)))
		if time_left <= 0:
			end_round(true)

func _unhandled_input(event):
	if consejo_capa and (event.is_action_pressed("ui_accept") or (event is InputEventScreenTouch and event.pressed)):
		consejo_seguir = true
		get_viewport().set_input_as_handled()
		return
	if Partida.modo == Partida.Modo.PRACTICA and event is InputEventKey and event.pressed and not event.echo:
		var modos := {KEY_1: "quieto", KEY_2: "cubrirse", KEY_3: "pelea"}
		if modos.has(event.keycode):
			enemy.modo_practica = "" if modos[event.keycode] == "pelea" else modos[event.keycode]
			hud.show_banner("RIVAL: " + {"quieto": "QUIETO", "cubrirse": "SE CUBRE", "pelea": "PELEA"}[modos[event.keycode]])
			get_tree().create_timer(1.0).timeout.connect(hud.hide_banner)
			return
	if event.is_action_pressed("ui_accept") and hablando:
		saltear = true
	var pide_pausa: bool = event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START)
	if pide_pausa and estado != Estado.FIN_COMBATE:
		pausa.abrir()
	elif pide_pausa:
		# terminada la pelea, ESC sale: en la torre al menú, en los otros modos a elegir luchadores
		if Partida.modo == Partida.Modo.SUPERVIVENCIA and wins.p1 >= rounds_to_win:
			Partida.superv_vencidos += 1
			Partida.superv_perdio()   # abandonar también guarda el récord
		get_tree().change_scene_to_file(Partida.MENU_SCENE if Partida.modo in [Partida.Modo.TORRE, Partida.Modo.SUPERVIVENCIA] else Partida.SELECT_SCENE)
	elif estado == Estado.FIN_COMBATE and event.is_action_pressed("ui_accept"):
		if Partida.modo == Partida.Modo.SUPERVIVENCIA:
			if wins.p1 >= rounds_to_win:
				Partida.superv_gano(player.current_health, player.max_health)
				get_tree().reload_current_scene()
			else:
				get_tree().change_scene_to_file(Partida.MENU_SCENE)
		elif Partida.modo == Partida.Modo.TORRE and wins.p1 < rounds_to_win and Partida.torre_vidas <= 0:
			get_tree().change_scene_to_file(Partida.MENU_SCENE)   # sin vidas: se termina la torre
		elif Partida.modo == Partida.Modo.TORRE and wins.p1 >= rounds_to_win:
			Partida.torre_piso += 1
			Partida.torre_recien_ganado = true
			get_tree().change_scene_to_file(Partida.TORRE_SCENE)
		else:
			get_tree().reload_current_scene()   # revancha (en la torre: reintentar el mismo piso)

# ---------- práctica y escenario secreto ----------

func preparar_practica():
	for f in [player, enemy]:
		f.practica_vida = true
	enemy.modo_practica = "quieto"

## El Obelisco de noche: todo más oscuro y azulado, con las luces de la ciudad.
func noche():
	var cm := CanvasModulate.new()
	cm.color = Color(0.42, 0.46, 0.72)
	add_child(cm)

# ---------- frases ----------

func id_de(f) -> String:
	return f.scene_file_path.get_file().get_basename()

func frase(f, tipo: String) -> String:
	var lista: Array = frases.get(id_de(f), {}).get(tipo, [])
	return lista.pick_random() if not lista.is_empty() else ""

## Muestra un globo sobre la cabeza de f, espera a que se lea y lo cierra.
func decir(f, texto: String, extra := 1.1):
	if texto == "":
		return
	# esperar a que esté parado (al arrancar todavía viene cayendo desde el punto de aparición)
	var limite := 60
	while not f.is_on_floor() and limite > 0:
		await get_tree().physics_frame
		limite -= 1
	saltear = false
	hablando = true
	var g := GLOBO.new(texto)
	add_child(g)
	var cam_x: float = camara.global_position.x if camara else 0.0
	var dur: float = await g.mostrar(f.global_position + Vector2(0, -f.altura - 8), cam_x, 576)
	var hasta := Time.get_ticks_msec() + int((dur + extra) * 1000)
	while Time.get_ticks_msec() < hasta and not saltear:
		await get_tree().process_frame
	g.completar()
	if saltear:
		await get_tree().create_timer(0.12).timeout
	saltear = false
	hablando = false
	g.cerrar()

## Burla en plena pelea: globo cortito que no frena nada.
func on_burla(texto: String, f):
	var g := GLOBO.new(texto)
	add_child(g)
	var cam_x: float = camara.global_position.x if camara else 0.0
	var dur: float = await g.mostrar(f.global_position + Vector2(0, -f.altura - 8), cam_x, 576)
	await wait(dur + 0.9)
	if is_instance_valid(g):
		g.completar()
		g.cerrar()

## Antes del primer round: habla uno y le contesta el otro.
func presentacion():
	# cartel de presentación: nombres grandes y los apodos abajo
	hud.show_banner("%s  VS  %s" % [player.nombre_corto().to_upper(), enemy.nombre_corto().to_upper()],
		"%s   ·   %s" % [player.fighter_name, enemy.fighter_name])
	await wait(1.6)
	hud.hide_banner()
	await wait(0.2)
	await decir(player, frase(player, "intro"))
	await decir(enemy, frase(enemy, "intro"))

# ---------- especiales propios ----------

## Nombre del especial arriba de la cabeza y un efecto según el tipo.
func on_especial(nombre: String, tipo: String, f):
	var lado := "p1" if f == player else "cpu"
	if tipo == "contragolpe":
		stats[lado].contras += 1
	elif tipo == "guardia_rota":
		stats["cpu" if lado == "p1" else "p1"].guardias += 1
	var cabeza: Vector2 = f.global_position + Vector2(0, -f.altura - 30)
	var l := Estilo.etiqueta(nombre, 22, Vector2.ZERO, Vector2(360, 34), Estilo.ORO)
	var n := Node2D.new()
	n.z_index = 70
	n.global_position = cabeza
	l.position = Vector2(-180, -17)
	n.add_child(l)
	add_child(n)
	var t := create_tween()
	t.tween_property(n, "position:y", cabeza.y - 40, 0.9)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.5)
	t.tween_callback(n.queue_free)
	var pecho: Vector2 = f.global_position + Vector2(0, -f.altura * 0.55)
	match tipo:
		"cura": efecto("estrella_azul", pecho, 1.0)
		"potenciar": efecto("px_onda", pecho, 1.2)
		"escudo": efecto("px_onda", pecho, 1.0)
		"maldicion":
			efecto("anillo_violeta", pecho, 1.0)
			var o = enemy if f == player else player
			efecto("anillo_violeta", o.global_position + Vector2(0, -o.altura * 0.55), 1.2)
		"teletransporte": efecto("px_polvo", f.global_position, 0.8)
		"embestida": efecto("px_polvo", f.global_position, 1.0)
		"zafo":
			efecto("px_onda", pecho, 0.9)
		"guardia_rota":
			efecto("px_mareo", f.global_position + Vector2(0, -f.altura - 10), 0.9)
			sacudida = 6.0
		"llamarada":
			var frente := -1.0 if f.sprite.flip_h else 1.0
			for i in 3:
				efecto("fuego", pecho + Vector2(frente * (70 + i * 70), 0), 0.8)

# ---------- súper ----------

## Congela a los dos, oscurece el escenario, muestra el cartel y después larga el golpe.
func on_super(f):
	var otro = enemy if f == player else player
	congelado = true
	for x in [player, enemy]:
		x.set_physics_process(false)
		x.sprite.pause()
	f.sprite.play("special")
	f.sprite.pause()
	f.sprite.frame = 0
	var oscuro := ColorRect.new()
	oscuro.color = Color(0.02, 0.02, 0.08, 0)
	oscuro.size = Vector2(4000, 3000)
	oscuro.position = Vector2(-2000, -1500)
	stage.add_child(oscuro)   # encima del fondo, debajo de los luchadores
	create_tween().tween_property(oscuro, "color:a", 0.7, 0.12)
	efecto("anillo_violeta", f.global_position + Vector2(0, -f.altura * 0.55), 1.6)
	efecto("estrella_azul", f.global_position + Vector2(0, -f.altura * 0.55), 1.2)
	hud.show_super("p1" if f == player else "cpu", f.fighter_name)
	sacudida = 5.0
	await wait(0.85)
	var t := create_tween()
	t.tween_property(oscuro, "color:a", 0.0, 0.25)
	t.tween_callback(oscuro.queue_free)
	for x in [player, enemy]:
		x.set_physics_process(true)
		x.sprite.play()
	congelado = false
	if f.can_act and not f.is_ko:
		f.soltar_super()
	else:
		f.en_super = false

# ---------- impactos ----------

func armar_fx(sheet: Texture2D) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.set_animation_loop("default", false)
	sf.set_animation_speed("default", 24)
	var lado := sheet.get_height()
	for i in sheet.get_width() / lado:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(i * lado, 0, lado, lado)
		sf.add_frame("default", at)
	return sf

func on_golpe(punto: Vector2, golpe: String, bloqueado: bool, ko: bool):
	var fuerte := golpe != "attack"
	if bloqueado:
		efecto("px_onda", punto, 0.8)
	elif ko:
		efecto("px_explosion", punto, 1.7)
		efecto("px_fuerte", punto, 1.6)
		# el piso: los pies del que sigue parado (el que quedó K.O. puede estar volando)
		var parado = player if not player.is_ko else enemy
		var piso := Vector2(punto.x, parado.global_position.y)
		efecto("grieta", piso, 1.2)
		efecto("px_polvo", piso, 1.1)
		# estrellitas de mareo cuando ya está en el piso
		get_tree().create_timer(0.9, false, false, true).timeout.connect(func():
			var caido = enemy if enemy.is_ko else player
			efecto("px_mareo", caido.global_position + Vector2(0, -45), 0.9))
	else:
		match golpe:
			"kick":
				efecto("px_corte", punto, 1.0)
				efecto("px_medio", punto, 0.9)
			"special":
				efecto("px_fuerte", punto, 1.3)
			"throw":
				efecto("px_medio", punto, 1.1)
			"agarre":
				efecto("px_fuerte", punto, 1.1)
				efecto("px_polvo", punto + Vector2(0, 100), 0.9)
			"super":
				efecto("px_explosion", punto, 1.5)
				efecto("px_fuerte", punto, 1.5)
			_:
				efecto("px_debil", punto, 1.3)

	var tipo := "bloqueo" if bloqueado else ("fuerte" if fuerte else "normal")
	if golpe == "super" and not bloqueado:
		tipo = "fuerte"
		sacudida = SACUDIDA.ko
	sacudida = maxf(sacudida, SACUDIDA.ko if ko else SACUDIDA[tipo])
	if not ko:   # el K.O. ya tiene su cámara lenta
		congelar(HITSTOP[tipo])

func efecto(nombre: String, pos: Vector2, tam: float):
	if nombre.begins_with("px_"):
		tam *= 1.7   # los de pixel art vienen con el dibujo más chico dentro del cuadro
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = fx_frames[nombre]
	fx.global_position = pos
	fx.z_index = 50
	fx.scale = Vector2(tam, tam)
	# los efectos que tienen dirección miran hacia donde va el golpe; los demás se espejan al azar
	if nombre.begins_with("px_"):
		fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # pixel art: bordes nítidos
	if nombre in ["corte_azul", "lineas", "salpicadura", "px_corte"]:
		var golpeado_izq: bool = pos.x < (player.global_position.x + enemy.global_position.x) / 2
		fx.flip_h = golpeado_izq
	elif not nombre in ["polvo", "piedras", "grieta", "estrellas_mareo", "px_polvo", "px_mareo", "px_explosion"]:
		fx.flip_h = randf() < 0.5
	if nombre in ["polvo", "piedras", "grieta"]:
		fx.offset = Vector2(0, -84)   # vienen apoyados abajo del cuadro: que toquen el piso
	elif nombre == "px_polvo":
		fx.offset = Vector2(0, -78)
	if nombre in FX_BRILLO:
		fx.material = fx_suma
	if nombre in ["estrellas_mareo", "px_mareo"]:
		fx.speed_scale = 0.45   # que las estrellitas giren un rato
	add_child(fx)
	fx.play()
	fx.animation_finished.connect(fx.queue_free)

## Para la simulación de balance (tools/balance.gd): sin congelado, que se mide en tiempo real.
var sin_congelado := false

## Frena el juego un instante para que el golpe "pese". Usa tiempo real.
func congelar(segundos: float):
	if sin_congelado:
		return
	if Engine.time_scale < 1.0 and Engine.time_scale != HITSTOP_ESCALA:
		return   # hay cámara lenta del K.O.: no la piso
	Engine.time_scale = HITSTOP_ESCALA
	hitstop_resta = maxf(hitstop_resta, segundos)

func actualizar_impacto(delta: float):
	var real := delta / maxf(Engine.time_scale, 0.001)   # segundos reales de este cuadro
	# se descuenta con el tiempo real del cuadro (no con el reloj del sistema): así una pausa o un tirón no lo alargan
	if Engine.time_scale == HITSTOP_ESCALA:
		hitstop_resta -= real
		if hitstop_resta <= 0:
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
	for l in get_tree().get_nodes_in_group("lanzables"):
		l.queue_free()
	round_num += 1
	estado = Estado.PRESENTACION
	set_fighters_active(false)
	player.reset(stage.get_node("player_spawn").global_position)
	enemy.reset(stage.get_node("enemy_spawn").global_position)
	if Partida.modo == Partida.Modo.SUPERVIVENCIA and Partida.superv_vida > 0:
		player.current_health = Partida.superv_vida   # la vida viene de la pelea anterior
	hud.set_health("p1", player.current_health, player.max_health, true)
	hud.set_health("cpu", enemy.current_health, enemy.max_health, true)
	time_left = round_time
	hud.set_time(round_time if round_time > 0 else -1)   # -1: sin límite (∞)

	var final: bool = wins.p1 == rounds_to_win - 1 and wins.cpu == rounds_to_win - 1
	if Partida.modo == Partida.Modo.TUTORIAL:
		hud.set_time(-1)
		estado = Estado.PELEA
		set_fighters_active(true)
		return
	if Partida.modo == Partida.Modo.PRACTICA:
		hud.set_time(-1)
		estado = Estado.PELEA
		set_fighters_active(true)
		hud.show_banner("PRÁCTICA", "1 rival quieto  ·  2 se cubre  ·  3 pelea  ·  ESC pausa", Color("f2c418"))
		await wait(2.5)
		hud.hide_banner()
		return
	if round_num == 1:
		await presentacion()
	var sub := ""
	if Partida.modo == Partida.Modo.TORRE and round_num == 1:
		if Partida.torneo != "":
			sub = ("FINAL: CAMPEÓN DE " + Partida.nombre_torneo()) if Partida.es_jefe(Partida.torre_piso) else "%s · PELEA %d DE %d" % [Partida.nombre_torneo(), Partida.torre_piso + 1, Partida.torre_rivales.size()]
		else:
			sub = "JEFE FINAL" if Partida.es_jefe(Partida.torre_piso) else "PISO %d DE %d" % [Partida.torre_piso + 1, Partida.torre_rivales.size()]
	if Partida.modo == Partida.Modo.SUPERVIVENCIA:
		hud.show_banner("RIVAL %d" % (Partida.superv_vencidos + 1), "SUPERVIVENCIA · RÉCORD: %d" % Partida.superv_record)
	else:
		hud.show_banner("ROUND FINAL" if final else "ROUND %d" % round_num, sub)
	await wait(1.4)
	hud.show_banner("¡PELEEN!", "", Color("f2c418"))
	estado = Estado.PELEA
	set_fighters_active(true)
	await wait(0.7)
	if estado == Estado.PELEA:
		hud.hide_banner()

func on_ko():
	if estado == Estado.PELEA and not Partida.modo in [Partida.Modo.PRACTICA, Partida.Modo.TUTORIAL]:
		end_round(false)

func end_round(time_over: bool):
	estado = Estado.FIN_ROUND
	# un cuadro de margen: si el otro también cae en este mismo momento, es doble K.O.
	await get_tree().physics_frame
	await get_tree().physics_frame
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
	elif hay_remate(winner):
		await remate(player if winner == "p1" else enemy, enemy if winner == "p1" else player)
	else:
		hud.show_banner("K.O.", "", Color("ff5a4a"))
		Engine.time_scale = 0.35        # cámara lenta en el golpe final
		await wait(0.5)
		Engine.time_scale = 1.0

	await wait(1.2)
	if winner == "":
		# empate (o doble K.O.): suma un round cada uno, como en Street Fighter.
		# Si con eso ganarían los dos, se juega un round de desempate.
		hud.show_banner("EMPATE", "un round para cada uno")
		var ganarian_los_dos: bool = wins.p1 + 1 >= rounds_to_win and wins.cpu + 1 >= rounds_to_win
		for lado in ["p1", "cpu"]:
			wins[lado] = rounds_to_win - 1 if ganarian_los_dos else wins[lado] + 1
			hud.set_wins(lado, wins[lado])
	else:
		wins[winner] += 1
		hud.set_wins(winner, wins[winner])
		var f = player if winner == "p1" else enemy
		f.celebrate()
		hud.show_banner("GANA %s" % f.nombre_corto().to_upper())
		if wins[winner] >= rounds_to_win:
			await wait(0.6)
			hud.hide_banner()
			await decir(f, frase(f, "victoria"), 1.4)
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
				"%s gana el combate   ·   ENTER revancha   ·   ESC elegir otros" % f.nombre_completo(), oro)
		Partida.Modo.SUPERVIVENCIA:
			if gano_jugador:
				hud.show_banner("¡VENCISTE A %d!" % (Partida.superv_vencidos + 1),
					"Recuperás un poco de vida   ·   ENTER siguiente rival   ·   ESC abandonar", oro)
			else:
				var vencidos := Partida.superv_vencidos
				var record := Partida.superv_perdio()
				hud.show_banner("¡RÉCORD NUEVO!" if record else "FIN DE LA RACHA",
					"Venciste a %d %s   ·   récord: %d   ·   ENTER menú" % [vencidos, "rival" if vencidos == 1 else "rivales", Partida.superv_record],
					oro if record else rojo)
		Partida.Modo.TORRE:
			if gano_jugador:
				var ultimo := Partida.es_jefe(Partida.torre_piso)
				hud.show_banner("¡GANASTE!", "ENTER %s   ·   ESC menú" % ("ver el final" if ultimo else "subir al próximo piso"), oro)
			else:
				Partida.torneo_derrotas += 1
				Partida.torre_vidas -= 1
				if Partida.torre_vidas > 0:
					hud.show_banner("PERDISTE", "Te %s %d %s   ·   ENTER reintentar   ·   ESC menú" % [
						"queda" if Partida.torre_vidas == 1 else "quedan", Partida.torre_vidas, "vida" if Partida.torre_vidas == 1 else "vidas"], rojo)
				else:
					hud.show_banner("FIN DEL JUEGO", "Te quedaste sin vidas   ·   ENTER menú", rojo)
		_:
			hud.show_banner("¡GANASTE!" if gano_jugador else "PERDISTE",
				"%s gana el combate   ·   ENTER revancha   ·   ESC elegir otros" % f.nombre_completo(),
				oro if gano_jugador else rojo)

	mostrar_estadisticas()

func set_fighters_active(active: bool):
	player.can_act = active
	enemy.can_act = active

## Espera en segundos reales (no la afecta la cámara lenta).
func wait(seconds: float):
	await get_tree().create_timer(seconds, false, false, true).timeout   # se frena en la pausa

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
	for x in [player, enemy]:
		x.nombre_pila = Partida.nombres().get(x.scene_file_path.get_file().get_basename(), "")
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

## "obelisco", "bariloche", ... (sale del nombre del archivo del escenario).
func stage_id() -> String:
	return stage.scene_file_path.get_file().trim_prefix("stage_").trim_suffix(".tscn") if stage else ""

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
	get_tree().paused = false


# ---------- estadísticas ----------

func anotar_golpe(_punto, golpe: String, bloqueado: bool, ko: bool, lado: String, golpeado_f):
	if golpe == "guardia":
		return
	if ko:
		ultimo_ko = {lado = lado, golpe = golpe}
	var st: Dictionary = stats[lado]
	if bloqueado:
		st.bloqueados += 1
	else:
		st.conectados += 1
		st.combo = maxi(st.combo, golpeado_f.combo_recibido)

## Cuadro al final del combate: golpes, combos, contragolpes y puntería de cada uno.
func mostrar_estadisticas():
	if Partida.modo in [Partida.Modo.PRACTICA, Partida.Modo.TUTORIAL]:
		return
	var capa := CanvasLayer.new()
	capa.layer = 20
	add_child(capa)
	var ancho := 520.0
	var caja := Estilo.panel(Vector2((1152 - ancho) / 2, 392), Vector2(ancho, 206))
	caja.modulate.a = 0
	capa.add_child(caja)
	var filas := [["GOLPES QUE ENTRARON", "conectados"], ["GOLPES PARADOS", "bloqueados"], ["MEJOR COMBO", "combo"],
		["CONTRAGOLPES", "contras"], ["GUARDIAS ROTAS", "guardias"], ["PUNTERÍA", "punteria"]]
	caja.add_child(Estilo.etiqueta(player.nombre_corto().to_upper(), 18, Vector2(10, 6), Vector2(150, 24), Estilo.ORO))
	caja.add_child(Estilo.etiqueta(enemy.nombre_corto().to_upper(), 18, Vector2(ancho - 160, 6), Vector2(150, 24), Estilo.ORO))
	for i in filas.size():
		var y := 34.0 + i * 27
		caja.add_child(Estilo.etiqueta(filas[i][0], 16, Vector2(160, y), Vector2(ancho - 320, 24), Color(0.8, 0.85, 0.95)))
		for lado in ["p1", "cpu"]:
			var v := texto_stat(lado, filas[i][1])
			var x := 10.0 if lado == "p1" else ancho - 160
			caja.add_child(Estilo.etiqueta(v, 20, Vector2(x, y), Vector2(150, 24)))
	create_tween().tween_property(caja, "modulate:a", 1.0, 0.4).set_delay(0.8)

func texto_stat(lado: String, clave: String) -> String:
	var st: Dictionary = stats[lado]
	if clave == "punteria":
		var f = player if lado == "p1" else enemy
		if f.golpes_tirados == 0:
			return "-"
		return "%d%%" % mini(100, roundi(100.0 * (st.conectados + st.bloqueados) / f.golpes_tirados))
	if clave == "combo":
		return "%d golpes" % st.combo if st.combo > 1 else "-"
	return str(st[clave])


# ---------- remates ----------
# Si el golpe que define el combate es un especial o la súper, el ganador hace su remate:
# cámara lenta, pantalla oscura, cartel con el nombre, el efecto propio y su frase.
# Con sprite propio (assets/sprites/remates/<id>.png, cuadros en fila) se agrega esa animación.

const REMATE_GOLPES := ["special", "super"]
const REMATES_SPRITES := "res://assets/sprites/remates/"

func hay_remate(winner: String) -> bool:
	if winner == "" or Partida.modo in [Partida.Modo.PRACTICA, Partida.Modo.TUTORIAL]:
		return false
	if wins[winner] + 1 < rounds_to_win:
		return false   # solo el round que define el combate
	return ultimo_ko.get("lado", "") == winner and ultimo_ko.get("golpe", "") in REMATE_GOLPES

func remate(f, otro):
	var datos: Dictionary = remates.get(id_de(f), {nombre = "REMATE", frase = "", tipo = "volar"})
	var lado := "p1" if f == player else "cpu"
	# oscurece el escenario y frena el tiempo
	var oscuro := ColorRect.new()
	oscuro.color = Color(0.02, 0.0, 0.06, 0)
	oscuro.size = Vector2(4000, 3000)
	oscuro.position = Vector2(-2000, -1500)
	stage.add_child(oscuro)
	create_tween().tween_property(oscuro, "color:a", 0.75, 0.3)
	Engine.time_scale = 0.4
	var zoom_antes := camara.zoom if camara else Vector2.ONE
	if camara:
		create_tween().set_ignore_time_scale().tween_property(camara, "zoom", zoom_antes * 1.25, 0.5).set_trans(Tween.TRANS_CUBIC)
	hud.show_super(lado, datos.nombre, "¡REMATE!")
	await wait(0.5)
	var pecho: Vector2 = otro.global_position + Vector2(0, -otro.altura * 0.5)
	sprite_remate(f)
	match String(datos.tipo):
		"aplastar": await remate_aplastar(f, otro, 2.6)
		"lluvia": await remate_lluvia(f, otro)
		"volar": await remate_volar(f, otro)
		"fuego":
			for i in 6:
				efecto("fuego", pecho + Vector2(randf_range(-40, 40), randf_range(-50, 40)), 1.1)
				await wait(0.12)
			create_tween().tween_property(otro.sprite, "modulate", Color(0.25, 0.2, 0.2), 0.6)
			efecto("px_polvo", otro.global_position, 1.2)
			await wait(0.6)
		"explosion":
			efecto("px_explosion", pecho, 1.6)
			sacudida = 12.0
			await wait(0.3)
			efecto("px_explosion", pecho + Vector2(30, -40), 1.1)
			create_tween().tween_property(otro.sprite, "modulate", Color(0.3, 0.3, 0.3), 0.3)
			await wait(0.7)
		"mareo":
			for i in 4:
				efecto("px_mareo", otro.global_position + Vector2(0, -otro.altura * 0.2 - 30), 1.0)
				efecto("estrellas_mareo", otro.global_position + Vector2(0, -otro.altura * 0.2 - 30), 0.8)
				await wait(0.3)
		"rayo":
			var blanco := ColorRect.new()
			blanco.color = Color(1, 1, 1, 0.9)
			blanco.size = Vector2(4000, 3000)
			blanco.position = Vector2(-2000, -1500)
			blanco.z_index = 60
			stage.add_child(blanco)
			create_tween().set_ignore_time_scale().tween_property(blanco, "color:a", 0.0, 0.5)
			get_tree().create_timer(0.6, true, false, true).timeout.connect(blanco.queue_free)
			efecto("anillo_violeta", pecho, 1.6)
			efecto("estrella_azul", pecho, 1.3)
			sacudida = 8.0
			create_tween().tween_property(otro.sprite, "modulate", Color(0.35, 0.3, 0.5), 0.3)
			await wait(0.8)
	Engine.time_scale = 1.0
	if camara:
		create_tween().tween_property(camara, "zoom", zoom_antes, 0.4)
	await decir(f, String(datos.get("frase", "")), 1.0)
	var t := create_tween()
	t.tween_property(oscuro, "color:a", 0.0, 0.4)
	t.tween_callback(oscuro.queue_free)

## Si existe la hoja del remate propio, la reproduce sobre el ganador (si no, hace su especial).
func sprite_remate(f):
	var ruta := REMATES_SPRITES + id_de(f) + ".png"
	if ResourceLoader.exists(ruta):
		var tex: Texture2D = load(ruta)
		var n := maxi(1, roundi(tex.get_width() / float(tex.get_height())))   # cuadros cuadrados en fila
		var frames: SpriteFrames = f.sprite.sprite_frames
		if frames.has_animation("remate"):
			frames.remove_animation("remate")
		frames.add_animation("remate")
		frames.set_animation_loop("remate", false)
		frames.set_animation_speed("remate", 10)
		var w := tex.get_width() / n
		for i in n:
			var a := AtlasTexture.new()
			a.atlas = tex
			a.region = Rect2(i * w, 0, w, tex.get_height())
			frames.add_frame("remate", a)
		f.sprite.play("remate")
	elif f.sprite.sprite_frames.has_animation("special"):
		f.sprite.play("special")

## Le cae encima un objeto gigante (el lanzable del ganador) y lo aplasta.
func remate_aplastar(f, otro, tam: float):
	var obj := objeto_de(f)
	obj.scale = Vector2(tam, tam)
	obj.global_position = otro.global_position + Vector2(0, -700)
	obj.z_index = 55
	add_child(obj)
	var t := create_tween()
	t.tween_property(obj, "global_position:y", otro.global_position.y - 40, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await t.finished
	sacudida = 14.0
	efecto("px_polvo", otro.global_position, 2.0)
	efecto("px_fuerte", otro.global_position + Vector2(0, -30), 1.3)
	create_tween().tween_property(otro.sprite, "scale:y", otro.sprite.scale.y * 0.35, 0.12)
	await wait(0.9)
	var t2 := create_tween()
	t2.tween_property(obj, "modulate:a", 0.0, 0.3)
	t2.tween_callback(obj.queue_free)

## Le llueven objetos del ganador.
func remate_lluvia(f, otro):
	for i in 9:
		var obj := objeto_de(f)
		obj.scale = Vector2(1.3, 1.3)
		obj.global_position = otro.global_position + Vector2(randf_range(-90, 90), -650 - i * 40)
		obj.z_index = 55
		obj.rotation = randf_range(-1, 1)
		add_child(obj)
		var t := create_tween()
		t.tween_property(obj, "global_position:y", otro.global_position.y - randf_range(10, 60), 0.4).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(obj, "rotation", obj.rotation + randf_range(-4, 4), 0.4)
		t.tween_callback(func(): efecto("px_debil", obj.global_position, 0.8))
		t.tween_property(obj, "modulate:a", 0.0, 0.5).set_delay(0.4)
		t.tween_callback(obj.queue_free)
		await wait(0.1)
	sacudida = 8.0
	await wait(0.6)

## Sale volando hasta perderse en el cielo, con brillito al final.
func remate_volar(f, otro):
	efecto("px_fuerte", otro.global_position + Vector2(0, -otro.altura * 0.5), 1.4)
	sacudida = 10.0
	var dir := 1.0 if otro.global_position.x >= f.global_position.x else -1.0
	otro.set_physics_process(false)
	var origen: Vector2 = otro.global_position
	var destino: Vector2 = origen + Vector2(dir * 120, -900)   # casi para arriba: no se va de los costados
	var t := create_tween()
	t.tween_property(otro, "global_position", destino, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(otro.sprite, "rotation", dir * TAU * 3, 0.9)
	t.parallel().tween_property(otro, "scale", Vector2(0.15, 0.15), 0.9)
	await t.finished
	efecto("estrella_azul", destino, 0.8)
	await wait(0.5)
	# queda escondido donde estaba (no fuera de la pantalla)
	otro.visible = false
	otro.global_position = origen
	otro.scale = Vector2.ONE

## El objeto lanzable del luchador, quieto en su primer cuadro.
func objeto_de(f) -> Node2D:
	var s := AnimatedSprite2D.new()
	if f.lanzable_frames:
		s.sprite_frames = f.lanzable_frames
		s.play("vuelo")   # gira mientras cae
	else:
		var sf := SpriteFrames.new()
		sf.add_frame("default", fx_frames["px_fuerte"].get_frame_texture("default", 0))
		s.sprite_frames = sf
	return s


# ---------- pantalla de carga con consejo ----------

var consejo_capa: CanvasLayer
var consejo_seguir := false

## Antes de la pelea: un consejo de juego. Se va solo o con ENTER. (Sin ventana, en las pruebas, no se muestra.)
func pantalla_consejo():
	if DisplayServer.get_name() == "headless" or Partida.modo in [Partida.Modo.TUTORIAL, Partida.Modo.PRACTICA]:
		return
	var arch := FileAccess.open("res://data/consejos.json", FileAccess.READ)
	if arch == null:
		return
	var lista: Array = JSON.parse_string(arch.get_as_text())
	set_fighters_active(false)
	consejo_capa = CanvasLayer.new()
	consejo_capa.layer = 40
	add_child(consejo_capa)
	var fondo := ColorRect.new()
	fondo.color = Color(0.03, 0.04, 0.09, 0.93)
	fondo.size = Vector2(1152, 648)
	consejo_capa.add_child(fondo)
	var caja := Estilo.panel(Vector2(196, 230), Vector2(760, 170), Estilo.ORO)
	consejo_capa.add_child(caja)
	caja.add_child(Estilo.etiqueta("💡  CONSEJO", 22, Vector2(0, 12), Vector2(760, 30), Estilo.ORO))
	var t := Estilo.etiqueta(lista[randi() % lista.size()], 22, Vector2(30, 52), Vector2(700, 100))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(t)
	consejo_capa.add_child(Estilo.etiqueta("ENTER para seguir", 15, Vector2(0, 560), Vector2(1152, 24), Color(1, 1, 1, 0.6)))
	consejo_seguir = false
	var hasta := Time.get_ticks_msec() + 3200
	while Time.get_ticks_msec() < hasta and not consejo_seguir:
		await get_tree().process_frame
	var tw := create_tween()
	tw.tween_property(fondo, "color:a", 0.0, 0.25)
	tw.parallel().tween_property(caja, "modulate:a", 0.0, 0.2)
	await tw.finished
	consejo_capa.queue_free()
	consejo_capa = null


## Granizo: cada tanto una piedra le pega a uno (1 de daño, nunca deja K.O.).
func piedra_granizo(f):
	if f.is_ko or f.derribado or f.current_health <= 1:
		return
	f.current_health -= 1
	f.health_changed.emit(f.current_health, f.max_health)
	f.flash(Color(0.8, 0.9, 1.0))
	efecto("px_debil", f.global_position + Vector2(0, -f.altura - 5), 0.6)
