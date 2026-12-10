extends CanvasLayer
## Controles táctiles en pantalla. Aparecen solos en pantallas táctiles (o si se fuerzan en Opciones).
##   En los menús: flechas, OK y ATRÁS (mandan las acciones ui_* como si fueran teclas).
##   En la pelea: cruceta a la izquierda y botones de golpe a la derecha, más PAUSA arriba.
## Soporta varios dedos a la vez (moverse y pegar al mismo tiempo).

const LADO := 92.0                     # tamaño de cada botón
const COLOR_BOTON := Color(1, 1, 1, 0.16)
const COLOR_APRETADO := Color(0.95, 0.76, 0.1, 0.55)
const BORDE := Color(1, 1, 1, 0.5)

## Estado de los botones de pelea (lo lee el luchador del jugador 1).
var pelea := {izquierda = false, derecha = false, saltar = false, agacharse = false,
	golpe = false, patada = false, especial = false, lanzar = false, super_golpe = false}

var botones := []          # [{rect, nombre, tipo: "pelea"|"accion", accion, nodo, capa}]
var dedos := {}            # índice de dedo -> nombre del botón que está apretando
var capa_menu: Control
var capa_pelea: Control
var en_pelea := false

func _ready():
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	capa_menu = Control.new()
	capa_pelea = Control.new()
	for c in [capa_menu, capa_pelea]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	# menús: flechas abajo a la izquierda, OK y ATRÁS abajo a la derecha
	var y := 648.0 - LADO - 14
	boton(capa_menu, "m_izq", "◀", Vector2(14, y), "accion", "ui_left")
	boton(capa_menu, "m_der", "▶", Vector2(14 + LADO * 2 + 16, y), "accion", "ui_right")
	boton(capa_menu, "m_arr", "▲", Vector2(14 + LADO + 8, y - LADO - 8), "accion", "ui_up")
	boton(capa_menu, "m_aba", "▼", Vector2(14 + LADO + 8, y), "accion", "ui_down")
	boton(capa_menu, "m_ok", "OK", Vector2(1152 - LADO - 14, y), "accion", "ui_accept")
	boton(capa_menu, "m_atras", "ATRÁS", Vector2(1152 - LADO * 2 - 26, y), "accion", "ui_cancel")
	# pelea: cruceta
	var cx := 30.0
	var cy := 648.0 - LADO * 2 - 30
	boton(capa_pelea, "izquierda", "◀", Vector2(cx, cy + LADO * 0.55), "pelea")
	boton(capa_pelea, "derecha", "▶", Vector2(cx + LADO * 2 + 8, cy + LADO * 0.55), "pelea")
	boton(capa_pelea, "saltar", "▲", Vector2(cx + LADO + 4, cy - LADO * 0.45), "pelea")
	boton(capa_pelea, "agacharse", "▼", Vector2(cx + LADO + 4, cy + LADO * 1.55), "pelea")
	# pelea: golpes (en arco, como un joystick)
	var bx := 1152.0 - LADO - 24
	var by := 648.0 - LADO - 24
	boton(capa_pelea, "golpe", "GOLPE", Vector2(bx - LADO - 12, by), "pelea", "ui_accept")
	boton(capa_pelea, "patada", "PATADA", Vector2(bx, by - LADO * 0.6), "pelea")
	boton(capa_pelea, "especial", "ESPECIAL", Vector2(bx - LADO * 2 - 24, by - LADO * 0.35), "pelea")
	boton(capa_pelea, "lanzar", "LANZAR", Vector2(bx - LADO - 12, by - LADO - 16), "pelea")
	boton(capa_pelea, "super_golpe", "SÚPER", Vector2(bx, by - LADO * 1.75), "pelea")
	boton(capa_pelea, "pausa", "II", Vector2(576 - 30, 96), "accion", "ui_cancel", Vector2(60, 44))
	actualizar()

func boton(capa: Control, nombre: String, texto: String, pos: Vector2, tipo: String, accion := "", tam := Vector2(LADO, LADO)):
	var p := Panel.new()
	p.position = pos
	p.size = tam
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var est := StyleBoxFlat.new()
	est.bg_color = COLOR_BOTON
	est.border_color = BORDE
	est.set_border_width_all(2)
	est.set_corner_radius_all(int(tam.y / 2))
	p.add_theme_stylebox_override("panel", est)
	var l := Label.new()
	l.text = texto
	l.size = tam
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 26 if texto.length() <= 2 else 15)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	p.add_child(l)
	capa.add_child(p)
	botones.append({rect = Rect2(pos, tam).grow(10), nombre = nombre, tipo = tipo, accion = accion, nodo = p, capa = capa})

## ¿Se muestran? Según la opción: "auto" (si la pantalla es táctil), "si" o "no".
func activo() -> bool:
	match Partida.opciones.get("tactil", "auto"):
		"si": return true
		"no": return false
	return DisplayServer.is_touchscreen_available()

func _process(_delta):
	var escena := get_tree().current_scene
	en_pelea = escena != null and escena.scene_file_path == Partida.FIGHT_SCENE
	actualizar()

func actualizar():
	var escena := get_tree().current_scene if is_inside_tree() else null
	var on := activo() and not (escena != null and escena.scene_file_path == "res://scenes/intro/intro.tscn")
	visible = on
	capa_menu.visible = on and not en_pelea
	capa_pelea.visible = on and en_pelea

func _input(event: InputEvent):
	if not visible:
		return
	var idx := -1
	var pos := Vector2.ZERO
	var apretado := false
	if event is InputEventScreenTouch:
		idx = event.index
		pos = event.position
		apretado = event.pressed
	elif event is InputEventScreenDrag:
		idx = event.index
		pos = event.position
		apretado = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		idx = 99    # con mouse (para probar en la compu con la opción en "Sí")
		pos = event.position
		apretado = event.pressed
	elif event is InputEventMouseMotion and dedos.has(99):
		idx = 99
		pos = event.position
		apretado = true
	else:
		return
	var nuevo := ""
	if apretado:
		for b in botones:
			if b.capa.visible and b.rect.has_point(pos):
				nuevo = b.nombre
				break
	var viejo: String = dedos.get(idx, "")
	if nuevo == viejo:
		if nuevo != "":
			get_viewport().set_input_as_handled()
		return
	if viejo != "":
		soltar(viejo)
		dedos.erase(idx)
	if nuevo != "":
		dedos[idx] = nuevo
		apretar(nuevo)
		get_viewport().set_input_as_handled()

func buscar(nombre: String) -> Dictionary:
	for b in botones:
		if b.nombre == nombre:
			return b
	return {}

func pintar(b: Dictionary, on: bool):
	var est: StyleBoxFlat = b.nodo.get_theme_stylebox("panel")
	est.bg_color = COLOR_APRETADO if on else COLOR_BOTON

func apretar(nombre: String):
	var b := buscar(nombre)
	pintar(b, true)
	if b.tipo == "pelea":
		pelea[nombre] = true
	if b.accion != "":
		accion(b.accion, true)

func soltar(nombre: String):
	var b := buscar(nombre)
	pintar(b, false)
	if b.tipo == "pelea":
		pelea[nombre] = false
	if b.accion != "":
		accion(b.accion, false)

func accion(nombre: String, apretada: bool):
	var ev := InputEventAction.new()
	ev.action = nombre
	ev.pressed = apretada
	Input.parse_input_event(ev)
