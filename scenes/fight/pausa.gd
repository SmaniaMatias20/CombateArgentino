extends CanvasLayer
## Menú de pausa de la pelea. Se abre con ESC (o Start en el joystick) y congela todo menos a sí mismo.

const ORO := Color("f2c418")
func texto_controles() -> String:
	return "\n".join([
		"UN JUGADOR", Partida.resumen_teclas("solo"), "",
		"VERSUS: JUGADOR 1", Partida.resumen_teclas("p1"), "",
		"VERSUS: JUGADOR 2", Partida.resumen_teclas("p2"), "",
		"JOYSTICK", "cruceta / palanca moverse   A saltar   X golpe   B patada   Y especial   RB lanzar   LB súper   START pausa", "",
		"Para cubrirse: agacharse o caminar hacia atrás. Las teclas se cambian en Opciones > Controles.",
		"La barra de SÚPER se carga pegando y recibiendo golpes: cuando titila, está lista.",
		"Combos: si el golpe conecta, seguí con patada y después especial (y la súper si está llena).",
		"Agarre (solo los luchadores que lo tienen): golpe + patada juntos, pegado al rival. No se bloquea, pero te zafás apretando golpe + patada justo cuando te agarran. Los golpes desde un salto no se paran agachado.",
		"Barrida: agachado + patada. Solo se para agachado y derriba. Doble toque adelante: pique. Doble toque atrás: saltito que esquiva.",
		"Contragolpe: pegarle al rival mientras arranca su golpe hace un 30% más de daño.",
		"Burla (U · Versus J1: T · joystick: Select): provocás y cargás súper, pero un instante quedás sin poder cubrirte.",
		"Guardia: cubrirse gasta la rayita celeste. Si se termina, se rompe y quedás mareado.",
		"Rincón: saltá por encima del rival para salir, o cubrite contra la pared para empujarlo."])

var opciones: Array = []   # [{texto, accion}]
var items: Array[Panel] = []
var cursor := 0
var panel_controles: Control
var caja: Control

func _init():
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

func _ready():
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.6)
	fondo.size = Vector2(1152, 648)
	add_child(fondo)
	caja = Control.new()
	add_child(caja)
	Estilo.cinta(caja, "II  PAUSA", 150, 300, 30)

	opciones = [{texto = "SEGUIR", accion = "seguir"}, {texto = "REINTENTAR", accion = "reintentar"},
		{texto = "VER CONTROLES", accion = "controles"}]
	if not Partida.modo in [Partida.Modo.TORRE, Partida.Modo.TUTORIAL]:
		opciones.append({texto = "ELEGIR OTROS LUCHADORES", accion = "elegir"})
	opciones.append({texto = "SALIR AL MENÚ", accion = "menu"})
	var iconos := {seguir = "▶", reintentar = "↻", controles = "⌨", elegir = "☗", menu = "↩"}
	for i in opciones.size():
		var b := Estilo.boton(opciones[i].texto, iconos[opciones[i].accion], Vector2(400, 46), 21)
		b.position = Vector2(376, 216 + i * 56)
		caja.add_child(b)
		items.append(b)

	panel_controles = Control.new()
	panel_controles.visible = false
	add_child(panel_controles)
	var t := label("CONTROLES", 40, Vector2(0, 60), Vector2(1152, 50))
	t.modulate = ORO
	panel_controles.add_child(t)
	var c := label(texto_controles(), 15, Vector2(40, 120), Vector2(1072, 440))
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel_controles.add_child(c)
	var v := label("ESC / ENTER volver", 15, Vector2(0, 580), Vector2(1152, 24))
	v.modulate = Color(1, 1, 1, 0.6)
	panel_controles.add_child(v)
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

func refresh():
	for i in items.size():
		Estilo.marcar(items[i], i == cursor)

func abrir():
	cursor = 0
	panel_controles.visible = false
	caja.visible = true
	refresh()
	visible = true
	get_tree().paused = true

func cerrar():
	visible = false
	get_tree().paused = false

func es_pausa(event: InputEvent) -> bool:
	return event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START)

func _input(event: InputEvent):
	if not visible or not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if panel_controles.visible:
		if es_pausa(event) or event.is_action("ui_accept"):
			panel_controles.visible = false
			caja.visible = true
		return
	if es_pausa(event):
		cerrar()
	elif event.is_action("ui_up") or event.is_action("ui_down"):
		cursor = wrapi(cursor + (1 if event.is_action("ui_down") else -1), 0, opciones.size())
		refresh()
	elif event.is_action("ui_accept") or (event is InputEventKey and event.keycode == KEY_J):
		elegir(opciones[cursor].accion)

func elegir(accion: String):
	match accion:
		"seguir":
			cerrar()
		"controles":
			caja.visible = false
			panel_controles.visible = true
		"reintentar":
			get_tree().paused = false
			get_tree().reload_current_scene()
		"elegir":
			get_tree().paused = false
			get_tree().change_scene_to_file(Partida.SELECT_SCENE)
		"menu":
			get_tree().paused = false
			get_tree().change_scene_to_file(Partida.MENU_SCENE)
