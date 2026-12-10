extends Control
## Menú principal: logo, luchadores en fila y la columna de botones a la derecha.
## ↑ ↓ moverse, ENTER / J elegir.

const OPCIONES := [
	{texto = "LA TORRE", icono = "♛", ayuda = "Subí piso por piso venciendo rivales hasta llegar al jefe final."},
	{texto = "TORNEO", icono = "♚", ayuda = "Ganá la copa de cada región del país. Con las 6, se juega la Copa Nacional."},
	{texto = "SUPERVIVENCIA", icono = "♥", ayuda = "Una sola vida contra rivales sin fin. Al ganar recuperás un poco. ¿Cuántos aguantás?"},
	{texto = "CONTRA LA PC", icono = "☗", ayuda = "Elegí tu luchador, el rival y el escenario. Una pelea suelta."},
	{texto = "VERSUS", icono = "⚔", ayuda = "Dos jugadores en el mismo teclado o con dos joysticks."},
	{texto = "PRÁCTICA", icono = "◎", ayuda = "Probá golpes y combos: vida infinita y súper siempre llena."},
	{texto = "TUTORIAL", icono = "✎", ayuda = "Aprendé a pelear paso a paso: moverse, cubrirse, combos, lanzar y súper."},
	{texto = "VITRINA", icono = "★", ayuda = "Tus copas, torres ganadas y desbloqueos."},
	{texto = "OPCIONES", icono = "⚙", ayuda = "Dificultad, tiempo, rounds, pantalla completa, botones táctiles y teclas."},
	{texto = "SALIR", icono = "↩", ayuda = ""},
]
const BOTON := Vector2(290, 42)

var cursor := 0
var items: Array[Panel] = []
var ayuda: Label

func _ready():
	var escs := Partida.stages()
	Estilo.fondo(self, escs.pick_random().texture if not escs.is_empty() else null, 0.85)
	# luchadores en fila, abajo a la izquierda (distintos cada vez)
	var todos := Partida.fighters().duplicate()
	todos.shuffle()
	for i in mini(7, todos.size()):
		var f: Dictionary = todos[i]
		var s := AnimatedSprite2D.new()
		s.sprite_frames = f.frames
		s.scale = f.scale * 0.72
		s.offset = f.offset
		s.position = Vector2(90 + i * 96, 616)
		s.flip_h = i >= 4
		s.play("idle")
		s.speed_scale = randf_range(0.85, 1.15)
		add_child(s)
	Estilo.logo(self, Vector2(390, 128), 0.95)
	# franja oscura con la ayuda de la opción elegida
	var banda := ColorRect.new()
	banda.color = Color(0.03, 0.04, 0.1, 0.7)
	banda.position = Vector2(60, 240)
	banda.size = Vector2(660, 40)
	add_child(banda)
	ayuda = Estilo.etiqueta("", 17, banda.position, banda.size)
	add_child(ayuda)

	for i in OPCIONES.size():
		var o: Dictionary = OPCIONES[i]
		var b := Estilo.boton(o.texto, o.icono, BOTON)
		b.position = Vector2(820, 96 + i * 50)
		add_child(b)
		items.append(b)
		if o.texto == "TUTORIAL" and not Partida.opciones.get("tutorial_visto", false):
			var nuevo := Estilo.chapita("NUEVO")
			nuevo.position = Vector2(BOTON.x - nuevo.size.x - 10, 11)
			b.add_child(nuevo)
	var pie := Estilo.etiqueta("↑ ↓ moverse    ENTER / J elegir", 14, Vector2(780, 616), Vector2(370, 24), Color(1, 1, 1, 0.6))
	add_child(pie)
	if not Partida.opciones.get("tutorial_visto", false):
		cursor = 5   # la primera vez, el cursor arranca en el tutorial
	refresh()

func refresh():
	for i in items.size():
		Estilo.marcar(items[i], i == cursor)
	ayuda.text = OPCIONES[cursor].ayuda

func _unhandled_input(event: InputEvent):
	if not event.is_pressed():
		return
	if event.is_action("ui_up") or event.is_action("ui_down"):
		cursor = wrapi(cursor + (1 if event.is_action("ui_down") else -1), 0, OPCIONES.size())
		refresh()
	elif event.is_action("ui_accept") or (event is InputEventKey and event.keycode == KEY_J):
		get_viewport().set_input_as_handled()   # antes de cambiar de escena (después ya no hay viewport)
		elegir()
		return
	else:
		return
	get_viewport().set_input_as_handled()

func elegir():
	match OPCIONES[cursor].texto:
		"LA TORRE":
			Partida.modo = Partida.Modo.TORRE
			Partida.torneo = ""
		"TORNEO":
			get_tree().change_scene_to_file(Partida.REGIONES_SCENE)
			return
		"VITRINA":
			get_tree().change_scene_to_file(Partida.VITRINA_SCENE)
			return
		"SUPERVIVENCIA":
			Partida.modo = Partida.Modo.SUPERVIVENCIA
			Partida.torneo = ""
		"CONTRA LA PC": Partida.modo = Partida.Modo.CPU
		"VERSUS": Partida.modo = Partida.Modo.VERSUS
		"PRÁCTICA": Partida.modo = Partida.Modo.PRACTICA
		"TUTORIAL":
			Partida.preparar_tutorial()
			get_tree().change_scene_to_file(Partida.FIGHT_SCENE)
			return
		"OPCIONES":
			get_tree().change_scene_to_file(Partida.OPCIONES_SCENE)
			return
		"SALIR":
			get_tree().quit()
			return
	get_tree().change_scene_to_file(Partida.SELECT_SCENE)
