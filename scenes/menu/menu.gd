extends Control
## Menú principal: elegir modo de juego. Flechas para moverse, ENTER / J para elegir.

const OPCIONES := [
	{texto = "LA TORRE", ayuda = "Subí piso por piso venciendo rivales hasta llegar al jefe final."},
	{texto = "CONTRA LA PC", ayuda = "Elegí tu luchador, el rival y el escenario. Una pelea suelta."},
	{texto = "VERSUS", ayuda = "Dos jugadores.  J1: WASD + F G H, R lanza, E súper  ·  J2: flechas + J K L, I lanza, O súper  ·  o dos joysticks."},
	{texto = "PRÁCTICA", ayuda = "Probá golpes y combos: vida infinita y súper siempre llena."},
	{texto = "OPCIONES", ayuda = "Dificultad, tiempo por round, rounds y pantalla completa."},
	{texto = "SALIR", ayuda = ""},
]
const ORO := Color("f2c418")
const CELESTE := Color("74acdf")

var cursor := 0
var items: Array[Label] = []
var ayuda: Label
var fondo: TextureRect

func _ready():
	var bg := ColorRect.new()
	bg.color = Color("14161f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# un escenario al azar de fondo, oscurecido, que se desliza despacio
	var escs := Partida.stages()
	if not escs.is_empty():
		fondo = TextureRect.new()
		fondo.texture = escs.pick_random().texture
		fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		fondo.size = Vector2(1400, 648)
		fondo.modulate = Color(0.35, 0.35, 0.45)
		add_child(fondo)
		var t := create_tween().set_loops()
		t.tween_property(fondo, "position:x", -248.0, 20.0).set_trans(Tween.TRANS_SINE)
		t.tween_property(fondo, "position:x", 0.0, 20.0).set_trans(Tween.TRANS_SINE)
	# franjas celeste y blanca detrás del título
	for i in 3:
		var f := ColorRect.new()
		f.color = [CELESTE, Color.WHITE, CELESTE][i]
		f.color.a = 0.85
		f.position = Vector2(0, 70 + i * 40)
		f.size = Vector2(1152, 40)
		add_child(f)
	var titulo := label("COMBATE ARGENTINO", 64, Vector2(0, 50), Vector2(1152, 160))
	titulo.add_theme_color_override("font_color", ORO)
	titulo.add_theme_constant_override("outline_size", 14)
	add_child(titulo)

	for i in OPCIONES.size():
		var l := label(OPCIONES[i].texto, 30, Vector2(0, 248 + i * 48), Vector2(1152, 44))
		add_child(l)
		items.append(l)
	ayuda = label("", 17, Vector2(0, 548), Vector2(1152, 30))
	add_child(ayuda)
	var pie := label("↑ ↓ moverse    ENTER / J elegir", 14, Vector2(0, 600), Vector2(1152, 24))
	pie.modulate = Color(1, 1, 1, 0.6)
	add_child(pie)
	refresh()

func label(text: String, size: int, pos: Vector2, box: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = box
	l.pivot_offset = box / 2
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", maxi(4, size / 5))
	return l

func refresh():
	for i in items.size():
		var sel := i == cursor
		items[i].text = ("▶  %s  ◀" if sel else "%s") % OPCIONES[i].texto
		items[i].modulate = ORO if sel else Color(1, 1, 1, 0.75)
		items[i].scale = Vector2(1.12, 1.12) if sel else Vector2.ONE
	ayuda.text = OPCIONES[cursor].ayuda

func _unhandled_input(event: InputEvent):
	if not event.is_pressed():
		return
	if event.is_action("ui_up") or event.is_action("ui_down"):
		cursor = wrapi(cursor + (1 if event.is_action("ui_down") else -1), 0, OPCIONES.size())
		refresh()
	elif event.is_action("ui_accept") or (event is InputEventKey and event.keycode == KEY_J):
		elegir()
	else:
		return
	get_viewport().set_input_as_handled()

func elegir():
	match cursor:
		0: Partida.modo = Partida.Modo.TORRE
		1: Partida.modo = Partida.Modo.CPU
		2: Partida.modo = Partida.Modo.VERSUS
		3: Partida.modo = Partida.Modo.PRACTICA
		4:
			get_tree().change_scene_to_file(Partida.OPCIONES_SCENE)
			return
		5:
			get_tree().quit()
			return
	get_tree().change_scene_to_file(Partida.SELECT_SCENE)
