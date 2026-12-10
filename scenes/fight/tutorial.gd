extends CanvasLayer
## Tutorial guiado: un cartel arriba explica cada paso y se tilda solo cuando el jugador lo hace.
## Pasos: moverse, saltar, agacharse, golpear, cubrirse, combo, lanzar y súper.

const ORO := Color("f2c418")
const VERDE := Color("6fdc6f")

var pelea                    # la fight_scene
var paso := -1
var cuenta := 0              # contador del paso actual (golpes, bloqueos...)
var recorrido := 0.0
var x_anterior := 0.0
var agachado_t := 0.0
var listo := false           # el paso actual ya se cumplió (esperando el siguiente)
var terminado := false

var panel: Panel
var titulo: Label
var texto: Label
var progreso: Label

func _init(fight):
	pelea = fight
	layer = 12

func _ready():
	panel = Panel.new()
	panel.position = Vector2(276, 150)
	panel.size = Vector2(600, 130)
	var est := StyleBoxFlat.new()
	est.bg_color = Color(0.08, 0.09, 0.14, 0.88)
	est.border_color = ORO
	est.set_border_width_all(3)
	est.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", est)
	add_child(panel)
	titulo = etiqueta(20, Vector2(0, 8), Vector2(600, 30))
	titulo.modulate = ORO
	texto = etiqueta(19, Vector2(20, 40), Vector2(560, 60))
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	progreso = etiqueta(15, Vector2(0, 100), Vector2(600, 24))
	progreso.modulate = Color(1, 1, 1, 0.7)
	var p = pelea.player
	p.salto.connect(func(_pos): if paso == 1: cumplir())
	pelea.enemy.golpeado.connect(_rival_golpeado)
	p.golpeado.connect(_jugador_golpeado)
	await get_tree().create_timer(0.8).timeout
	siguiente()

func etiqueta(size: int, pos: Vector2, box: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = box
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	panel.add_child(l)
	return l

## Nombre del control para mostrar: la tecla configurada o el botón táctil.
func k(accion: String) -> String:
	if Tactil.visible:
		return {izquierda = "◀", derecha = "▶", saltar = "▲", agacharse = "▼", golpe = "GOLPE", patada = "PATADA",
			especial = "ESPECIAL", lanzar = "LANZAR", super_golpe = "SÚPER"}[accion]
	return Partida.nombre_tecla(Partida.teclas.solo[accion])

func pasos() -> Array:
	return [
		["MOVERSE", "Caminá para los dos lados con %s y %s." % [k("izquierda"), k("derecha")]],
		["SALTAR", "Saltá con %s." % k("saltar")],
		["AGACHARSE", "Agachate con %s y quedate así un momento." % k("agacharse")],
		["GOLPEAR", "Acercate y pegale 3 veces: golpe %s, patada %s o especial %s." % [k("golpe"), k("patada"), k("especial")]],
		["CUBRIRSE", "Ahora te ataca. Cubrite 2 veces: agachate (%s) o caminá hacia atrás cuando te va a pegar." % k("agacharse")],
		["COMBO", "Si el golpe entra, encadenalo: golpe %s, enseguida patada %s y especial %s. ¡Hacé un combo de 3!" % [k("golpe"), k("patada"), k("especial")]],
		["LANZAR", "Alejate y tirale tu objeto con %s. ¡Que le pegue!" % k("lanzar")],
		["SÚPER", "Tu barra de súper está llena (se carga pegando y recibiendo). Acercate y usala con %s." % k("super_golpe")],
	]

func siguiente():
	paso += 1
	cuenta = 0
	recorrido = 0.0
	agachado_t = 0.0
	listo = false
	var e = pelea.enemy
	var p = pelea.player
	var lista := pasos()
	if paso >= lista.size():
		fin()
		return
	# qué hace el rival en cada paso
	e.modo_practica = "ataca" if lista[paso][0] == "CUBRIRSE" else "quieto"
	if lista[paso][0] == "SÚPER":
		p.cargar_super(p.SUPER_MAX)
	x_anterior = p.global_position.x
	titulo.text = "PASO %d DE %d:  %s" % [paso + 1, lista.size(), lista[paso][0]]
	texto.text = lista[paso][1]
	progreso.text = ""
	panel.modulate = Color(1, 1, 1, 0)
	create_tween().tween_property(panel, "modulate:a", 1.0, 0.25)

func cumplir():
	if listo:
		return
	listo = true
	titulo.text = "¡MUY BIEN!"
	titulo.modulate = VERDE
	await get_tree().create_timer(1.3).timeout
	titulo.modulate = ORO
	siguiente()

func _process(delta):
	if terminado or paso < 0 or listo:
		return
	var p = pelea.player
	match paso:
		0:
			recorrido += absf(p.global_position.x - x_anterior)
			x_anterior = p.global_position.x
			progreso.text = "%d %%" % mini(100, int(recorrido / 2.5))
			if recorrido >= 250:
				cumplir()
		2:
			agachado_t = agachado_t + delta if p.is_crouching else 0.0
			if agachado_t > 0.5:
				cumplir()
		7:
			if p.super_carga < p.SUPER_MAX and not p.en_super and not pelea.congelado:
				p.cargar_super(p.SUPER_MAX)   # por si la gastó sin pegar

func _rival_golpeado(_pos, golpe: String, _bloq, _ko):
	if listo:
		return
	match paso:
		3:
			if golpe in ["attack", "kick", "special"]:
				cuenta += 1
				progreso.text = "%d de 3" % cuenta
				if cuenta >= 3:
					cumplir()
		5:
			var c: int = pelea.enemy.combo_recibido
			progreso.text = "Combo: %d" % c
			if c >= 3:
				cumplir()
		6:
			if golpe == "throw":
				cumplir()
		7:
			if golpe == "super":
				cumplir()

func _jugador_golpeado(_pos, _golpe, bloqueado: bool, _ko):
	if paso == 4 and not listo and bloqueado:
		cuenta += 1
		progreso.text = "%d de 2" % cuenta
		if cuenta >= 2:
			cumplir()

func fin():
	terminado = true
	pelea.enemy.modo_practica = "quieto"
	Partida.opciones.tutorial_visto = true
	Partida.guardar()
	titulo.text = "¡LISTO! YA SABÉS PELEAR"
	titulo.modulate = VERDE
	texto.text = "Probá La Torre: 8 rivales y un jefe final. Ganarla destraba trajes y un escenario secreto."
	progreso.text = "%s para volver al menú" % ("OK" if Tactil.visible else "ENTER")
	panel.modulate.a = 1.0

func _unhandled_input(event):
	if terminado and event.is_action_pressed("ui_accept"):
		get_tree().change_scene_to_file(Partida.MENU_SCENE)
