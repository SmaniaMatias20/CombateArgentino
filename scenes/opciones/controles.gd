extends Control
## Cambiar teclas: ← → elige el esquema (un jugador, J1, J2), ↑ ↓ la acción, ENTER y después la tecla nueva.
## Si la tecla ya estaba en uso en ese esquema, se intercambian. ESC vuelve (o cancela la espera).

const ORO := Color("f2c418")
var esquema := 0
var cursor := 0
var esperando := false
var titulo: Label
var filas: Array[Label] = []
var aviso: Label

var botones: Array[Panel] = []

func _ready():
	var escs := Partida.stages()
	Estilo.fondo(self, escs[0].texture if not escs.is_empty() else null, 0.35)
	Estilo.cinta(self, "⌨  CONTROLES", 40, 380, 28)
	titulo = Estilo.etiqueta("", 20, Vector2(0, 78), Vector2(1152, 32), Estilo.ORO)
	add_child(titulo)
	for i in Partida.ACCIONES.size() + 2:
		var b := Estilo.boton("", "", Vector2(620, 34), 17)
		b.position = Vector2(266, 114 + i * 39)
		add_child(b)
		botones.append(b)
		filas.append(b.get_node("texto"))
	aviso = Estilo.etiqueta("", 14, Vector2(0, 612), Vector2(1152, 24), Color(1, 1, 1, 0.65))
	add_child(aviso)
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

func esq() -> String:
	return Partida.ESQUEMAS[esquema]

func refresh():
	titulo.text = "◀  %s  ▶" % Partida.NOMBRE_ESQUEMA[esq()]
	var n := Partida.ACCIONES.size()
	for i in filas.size():
		var txt := ""
		if i < n:
			var a: String = Partida.ACCIONES[i]
			var t: String = "..." if esperando and i == cursor else Partida.nombre_tecla(Partida.teclas[esq()][a])
			txt = "%s:   %s" % [Partida.NOMBRE_ACCION[a], t]
		elif i == n:
			txt = "RESTAURAR TECLAS DE ESTE ESQUEMA"
		else:
			txt = "VOLVER"
		filas[i].text = txt
		Estilo.marcar(botones[i], i == cursor)
		botones[i].scale = Vector2.ONE
	aviso.text = "Apretá la tecla nueva (ESC cancela)" if esperando else "← → esquema    ↑ ↓ elegir    ENTER cambiar    ESC volver    ·    el joystick no se configura"

func _unhandled_input(event: InputEvent):
	if not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if esperando:
		if event is InputEventKey:
			if event.keycode != KEY_ESCAPE:
				Partida.asignar_tecla(esq(), Partida.ACCIONES[cursor], event.keycode)
			esperando = false
			refresh()
		return
	var n := Partida.ACCIONES.size()
	if event.is_action("ui_cancel"):
		get_tree().change_scene_to_file(Partida.OPCIONES_SCENE)
	elif event.is_action("ui_left") or event.is_action("ui_right"):
		esquema = wrapi(esquema + (1 if event.is_action("ui_right") else -1), 0, Partida.ESQUEMAS.size())
		refresh()
	elif event.is_action("ui_up") or event.is_action("ui_down"):
		cursor = wrapi(cursor + (1 if event.is_action("ui_down") else -1), 0, n + 2)
		refresh()
	elif event.is_action("ui_accept"):
		if cursor < n:
			esperando = true
		elif cursor == n:
			Partida.restaurar_teclas(esq())
		else:
			get_tree().change_scene_to_file(Partida.OPCIONES_SCENE)
		refresh()
