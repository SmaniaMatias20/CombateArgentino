extends Control
## Opciones: ↑ ↓ elegir fila, ← → cambiar valor. Se guardan solas al cambiar.

const FILAS := ["dificultad", "tiempo", "rounds", "pantalla_completa", "tactil", "controles", "borrar", "volver"]
const TITULOS := {dificultad = "DIFICULTAD (CONTRA LA PC)", tiempo = "TIEMPO POR ROUND",
	rounds = "ROUNDS PARA GANAR", pantalla_completa = "PANTALLA COMPLETA", tactil = "BOTONES TÁCTILES",
	controles = "CONTROLES (CAMBIAR TECLAS)", borrar = "BORRAR PROGRESO", volver = "VOLVER"}
const ICONOS := {dificultad = "♟", tiempo = "◷", rounds = "♛", pantalla_completa = "▭", tactil = "☝",
	controles = "⌨", borrar = "✖", volver = "↩"}
const AYUDAS := {dificultad = "Qué tan difícil pelea la computadora en Contra la PC.",
	tiempo = "Segundos de cada round (o sin límite).", rounds = "Cuántos rounds hay que ganar para llevarse la pelea.",
	pantalla_completa = "Juego en ventana o a pantalla completa.", tactil = "Botones en pantalla para celulares y tablets.",
	controles = "Cambiá las teclas de un jugador y de cada jugador del Versus.",
	borrar = "Borra las torres ganadas y los desbloqueos.", volver = "Volver al menú principal."}

var cursor := 0
var items: Array[Panel] = []
var valores: Array[Label] = []
var confirmar_borrado := false
var aviso: Label
var ayuda: Label

func _ready():
	var escs := Partida.stages()
	Estilo.fondo(self, escs[0].texture if not escs.is_empty() else null, 0.35)
	Estilo.cinta(self, "⚙  OPCIONES", 44, 360, 30)
	for i in FILAS.size():
		var f: String = FILAS[i]
		var b := Estilo.boton(TITULOS[f], ICONOS[f], Vector2(720, 44), 19)
		b.position = Vector2(216, 96 + i * 52)
		add_child(b)
		items.append(b)
		var v := Estilo.etiqueta("", 19, Vector2(430, 0), Vector2(280, 44))
		v.name = "valor"
		b.add_child(v)
		valores.append(v)
	ayuda = Estilo.etiqueta("", 16, Vector2(0, 0), Vector2(720, 34))
	var caja := Estilo.panel(Vector2(216, 524), Vector2(720, 40))
	caja.add_child(ayuda)
	ayuda.size = caja.size
	add_child(caja)
	aviso = Estilo.etiqueta("", 14, Vector2(0, 572), Vector2(1152, 22), Color(1, 1, 1, 0.75))
	add_child(aviso)
	add_child(Estilo.etiqueta("↑ ↓ elegir    ← → cambiar    ENTER confirmar    ESC volver", 14, Vector2(0, 612), Vector2(1152, 24), Color(1, 1, 1, 0.6)))
	refresh()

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
		"borrar": return "¿SEGURO? ENTER" if confirmar_borrado else ""
	return ""

func refresh():
	for i in FILAS.size():
		var f: String = FILAS[i]
		var v := valor(f)
		var sel := i == cursor
		Estilo.marcar(items[i], sel)
		items[i].scale = Vector2.ONE   # en esta pantalla no se agranda: las filas van pegadas
		valores[i].text = ("◀  %s  ▶" % v) if v != "" and f != "borrar" else v
		valores[i].add_theme_color_override("font_color", Estilo.TINTA if sel else Estilo.ORO)
		valores[i].add_theme_constant_override("outline_size", 0 if sel else 4)
	ayuda.text = AYUDAS[FILAS[cursor]]
	var n: int = Partida.torres_ganadas.size()
	aviso.text = "♛ Torres ganadas: %d de %d   ·   %s" % [n, Partida.fighters().size(),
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
			"borrar":
				if confirmar_borrado:
					Partida.borrar_progreso()
					confirmar_borrado = false
				else:
					confirmar_borrado = true
				refresh()
			_: cambiar(1)
