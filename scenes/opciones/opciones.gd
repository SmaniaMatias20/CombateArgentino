extends Control
## Opciones: ↑ ↓ elegir fila, ← → cambiar valor. Se guardan solas al cambiar.

const ORO := Color("f2c418")
const FILAS := ["dificultad", "tiempo", "rounds", "pantalla_completa", "tactil", "controles", "borrar", "volver"]
const TITULOS := {dificultad = "DIFICULTAD (CONTRA LA PC)", tiempo = "TIEMPO POR ROUND",
	rounds = "ROUNDS PARA GANAR", pantalla_completa = "PANTALLA COMPLETA", tactil = "BOTONES TÁCTILES",
	controles = "CONTROLES (CAMBIAR TECLAS)", borrar = "BORRAR PROGRESO", volver = "VOLVER"}

var cursor := 0
var items: Array[Label] = []
var confirmar_borrado := false
var aviso: Label

func _ready():
	var bg := ColorRect.new()
	bg.color = Color("14161f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var t := label("OPCIONES", 44, Vector2(0, 40), Vector2(1152, 60))
	t.modulate = ORO
	add_child(t)
	for i in FILAS.size():
		var l := label("", 24, Vector2(0, 116 + i * 52), Vector2(1152, 42))
		add_child(l)
		items.append(l)
	aviso = label("", 16, Vector2(0, 540), Vector2(1152, 26))
	aviso.modulate = Color(1, 1, 1, 0.7)
	add_child(aviso)
	var pie := label("↑ ↓ elegir    ← → cambiar    ESC volver", 14, Vector2(0, 600), Vector2(1152, 24))
	pie.modulate = Color(1, 1, 1, 0.6)
	add_child(pie)
	refresh()

func label(text: String, size: int, pos: Vector2, box: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = box
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", maxi(4, size / 5))
	return l

func valor(fila: String) -> String:
	var o: Dictionary = Partida.opciones
	match fila:
		"dificultad": return Partida.DIFICULTADES[o.dificultad][0]
		"tiempo":
			var t: int = Partida.TIEMPOS[o.tiempo]
			return "SIN LÍMITE" if t == 0 else "%d SEGUNDOS" % t
		"rounds": return str(Partida.ROUNDS[o.rounds])
		"pantalla_completa": return "SÍ" if o.pantalla_completa else "NO"
		"tactil": return {"auto": "AUTOMÁTICO", "si": "SÍ", "no": "NO"}[o.get("tactil", "auto")]
		"borrar": return "¿SEGURO? ENTER PARA BORRAR" if confirmar_borrado else ""
	return ""

func refresh():
	for i in FILAS.size():
		var f: String = FILAS[i]
		var v := valor(f)
		var txt: String = TITULOS[f] + ("   ◀  %s  ▶" % v if v != "" and f != "borrar" else ("   " + v if v != "" else ""))
		items[i].text = txt
		items[i].modulate = ORO if i == cursor else Color(1, 1, 1, 0.75)
	var n: int = Partida.torres_ganadas.size()
	aviso.text = "Torres ganadas: %d de %d   ·   %s" % [n, Partida.fighters().size(),
		"Escenario secreto destrabado ★" if Partida.secreto_destrabado() else "Ganá %d para el escenario secreto" % Partida.TORRES_PARA_SECRETO]

func cambiar(d: int):
	var o: Dictionary = Partida.opciones
	match FILAS[cursor]:
		"dificultad": o.dificultad = wrapi(o.dificultad + d, 0, Partida.DIFICULTADES.size())
		"tiempo": o.tiempo = wrapi(o.tiempo + d, 0, Partida.TIEMPOS.size())
		"rounds": o.rounds = wrapi(o.rounds + d, 0, Partida.ROUNDS.size())
		"pantalla_completa":
			o.pantalla_completa = not o.pantalla_completa
			Partida.aplicar_pantalla()
		"tactil":
			var ops := ["auto", "si", "no"]
			o.tactil = ops[wrapi(ops.find(o.get("tactil", "auto")) + d, 0, 3)]
		_: return
	Partida.guardar()
	refresh()

func _unhandled_input(event: InputEvent):
	if not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if event.is_action("ui_cancel"):
		get_tree().change_scene_to_file(Partida.MENU_SCENE)
	elif event.is_action("ui_up") or event.is_action("ui_down"):
		cursor = wrapi(cursor + (1 if event.is_action("ui_down") else -1), 0, FILAS.size())
		confirmar_borrado = false
		refresh()
	elif event.is_action("ui_left"):
		cambiar(-1)
	elif event.is_action("ui_right"):
		cambiar(1)
	elif event.is_action("ui_accept") or (event is InputEventKey and event.keycode == KEY_J):
		match FILAS[cursor]:
			"volver": get_tree().change_scene_to_file(Partida.MENU_SCENE)
			"controles": get_tree().change_scene_to_file(Partida.CONTROLES_SCENE)
			"pantalla_completa": cambiar(1)
			"borrar":
				if confirmar_borrado:
					Partida.borrar_progreso()
					confirmar_borrado = false
				else:
					confirmar_borrado = true
				refresh()
			_: cambiar(1)
