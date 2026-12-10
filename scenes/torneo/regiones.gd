extends Control
## Torneo: elegir región (o la Copa Nacional, si ya están las 6 regionales). ← → ↑ ↓ moverse, ENTER elegir.

const COLS := 3
var opciones := []      # ids de región (+ "nacional")
var cursor := 0
var cajas: Array[Panel] = []
var ayuda: Label

func _ready():
	var escs := Partida.stages()
	Estilo.fondo(self, escs.pick_random().texture if not escs.is_empty() else null, 0.35)
	Estilo.cinta(self, "♚  TORNEO POR REGIÓN", 40, 440, 28)
	opciones = Partida.ORDEN_REGIONES.duplicate()
	opciones.append("nacional")
	for i in opciones.size():
		var r: String = opciones[i]
		var nac := r == "nacional"
		var b := Panel.new()
		b.size = Vector2(320, 190) if not nac else Vector2(1000, 74)
		b.position = Vector2(76 + (i % COLS) * 340, 92 + (i / COLS) * 206) if not nac else Vector2(76, 510)
		b.pivot_offset = b.size / 2
		add_child(b)
		cajas.append(b)
		var c: Dictionary = Partida.copa(r)
		var nombre: String = "COPA NACIONAL" if nac else Partida.REGIONES[r].nombre.to_upper()
		if nac:
			Estilo.copa(b, Vector2(50, 40), r, c.nivel, 0.45)
			b.add_child(Estilo.etiqueta(nombre, 24, Vector2(90, 0), Vector2(500, 74), Estilo.ORO, HORIZONTAL_ALIGNMENT_LEFT))
			var t := "Final en las Islas Malvinas · rivales de todo el país" if Partida.nacional_destrabada() else "Ganá las 6 copas regionales para jugarla"
			b.add_child(Estilo.etiqueta(t, 15, Vector2(470, 0), Vector2(520, 74), Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_RIGHT))
		else:
			Estilo.copa(b, Vector2(160, 78), r, c.nivel, 0.85)
			b.add_child(Estilo.etiqueta(nombre, 21, Vector2(0, 128), Vector2(320, 28)))
			var sub := "Sin ganar" if c.nivel == 0 else "%s · ganada %d %s" % [Partida.NIVELES[c.nivel], c.veces, "vez" if c.veces == 1 else "veces"]
			b.add_child(Estilo.etiqueta(sub, 13, Vector2(0, 156), Vector2(320, 22), Estilo.METAL[c.nivel].lightened(0.3) if c.nivel > 0 else Color(1, 1, 1, 0.6)))
	ayuda = Estilo.etiqueta("", 15, Vector2(0, 594), Vector2(1152, 22), Color(1, 1, 1, 0.75))
	add_child(ayuda)
	add_child(Estilo.etiqueta("← → ↑ ↓ elegir    ENTER jugar    ESC menú", 13, Vector2(0, 620), Vector2(1152, 20), Color(1, 1, 1, 0.55)))
	refresh()

func disponible(i: int) -> bool:
	return opciones[i] != "nacional" or Partida.nacional_destrabada()

func refresh():
	for i in cajas.size():
		var sel := i == cursor
		var nivel: int = Partida.copa(opciones[i]).nivel
		cajas[i].add_theme_stylebox_override("panel", Estilo.caja(Color("6b3d05") if sel else Color(Estilo.AZUL, 0.92),
			Estilo.ORO if sel else (Estilo.METAL[nivel] if nivel > 0 else Estilo.AZUL_BORDE), 4 if sel else 2, 12))
		cajas[i].scale = Vector2(1.03, 1.03) if sel else Vector2.ONE
		cajas[i].modulate = Color.WHITE if disponible(i) else Color(0.6, 0.6, 0.65)
	var r: String = opciones[cursor]
	if r == "nacional":
		ayuda.text = "La final de todas: 5 peleas, la última en las Malvinas. Premio: trajes alternativos para todos."
	else:
		var g: Dictionary = Partida.REGIONES[r]
		ayuda.text = "%s · 5 peleas · Bronce: ganarla · Plata: con otro luchador · Oro: sin perder ninguna pelea" % g.copa

func _unhandled_input(event: InputEvent):
	if not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	var n := opciones.size()
	if event.is_action("ui_cancel"):
		get_tree().change_scene_to_file(Partida.MENU_SCENE)
	elif event.is_action("ui_left") or event.is_action("ui_right"):
		cursor = wrapi(cursor + (1 if event.is_action("ui_right") else -1), 0, n)
		refresh()
	elif event.is_action("ui_down"):
		cursor = mini(cursor + COLS, n - 1) if cursor < n - 1 else 0
		refresh()
	elif event.is_action("ui_up"):
		cursor = cursor - COLS if cursor >= COLS else (n - 1 if cursor < COLS else cursor)
		if opciones[cursor] == "nacional" and cursor - COLS >= 0 and event.is_action("ui_up"):
			pass
		refresh()
	elif event.is_action("ui_accept") or (event is InputEventKey and event.keycode == KEY_J):
		if not disponible(cursor):
			return
		Partida.modo = Partida.Modo.TORRE
		Partida.torneo = opciones[cursor]
		get_tree().change_scene_to_file(Partida.SELECT_SCENE)
