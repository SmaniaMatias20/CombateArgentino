extends Control
## Pantalla de selección: 1) tu luchador, 2) el rival, 3) el escenario.
## Flechas para moverse, Enter/Espacio/J para elegir, Esc/K para volver, R elige al azar.

## Columnas de la grilla: las que hagan falta para 3 filas (entre 5 y 7; si no alcanza, cuarta fila).
var COLS := 5
## Tamaño de cada casilla: se achica si hacen falta muchas columnas, para no pisar los retratos grandes.
var CELL := Vector2(104, 132)
const GRID_MAX_W := 640.0
## Filas que se ven a la vez; si hay más, la grilla se desplaza con el cursor.
const VIS_ROWS := 4
const GAP := 8
const P1_COLOR := Color("4aa3ff")
const CPU_COLOR := Color("ff5a4a")

enum Paso { LUCHADOR, RIVAL, ESCENARIO }

var fighters: Array = []
var stages: Array = []      # stages[0] es "al azar"
var paso := Paso.LUCHADOR
var cursor := 0
var p1 := -1
var cpu := -1
var stage_idx := 0

var title: Label
var hint: Label
var grid_root: Control     # se mueve para desplazar la grilla
var grid_clip: Control     # recorta lo que queda fuera de las filas visibles
var scroll_row := 0
var arrow_up: Label
var arrow_down: Label
var cells: Array[Panel] = []
var stage_root: Control
var stage_tex: TextureRect
var stage_name: Label
var preview := {}           # lado -> {sprite, name}

const BASE := preload("res://scenes/fighters/base/base_fighter.gd")

func _ready():
	Partida.player_alt = false
	Partida.enemy_alt = false
	fighters = Partida.fighters()
	stages = [{id = "azar", scene = null, texture = null, name = "Al azar"}]
	stages.append_array(Partida.stages())
	build_ui()
	refresh()

# ---------- armado ----------

func build_ui():
	var bg := ColorRect.new()
	bg.color = Color("14161f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var franja := ColorRect.new()      # franja celeste y blanca de fondo
	franja.color = Color(0.45, 0.7, 0.95, 0.08)
	franja.position = Vector2(0, 236)
	franja.size = Vector2(1152, 176)
	add_child(franja)

	title = label("", 34, Vector2(0, 18), Vector2(1152, 44))
	add_child(title)
	hint = label("", 15, Vector2(0, 606), Vector2(1152, 24))
	add_child(hint)
	hint.modulate = Color(1, 1, 1, 0.6)

	# grilla de retratos
	COLS = clampi(ceili(fighters.size() / 3.0), 5, 7)   # más de 21: cuarta fila
	var k := minf(1.0, (GRID_MAX_W - (COLS - 1) * GAP) / (COLS * 104.0))
	CELL = (Vector2(104, 132) * k).floor()
	var rows := mini(ceili(fighters.size() / float(COLS)), VIS_ROWS)
	var w := COLS * CELL.x + (COLS - 1) * GAP
	grid_clip = Control.new()
	grid_clip.clip_contents = true
	grid_clip.position = Vector2((1152 - w) / 2.0, (390.0 if rows <= 3 else 372.0) - (rows * (CELL.y + GAP)) / 2.0)
	grid_clip.size = Vector2(w, rows * (CELL.y + GAP) - GAP)
	add_child(grid_clip)
	grid_root = Control.new()
	grid_clip.add_child(grid_root)
	# flechas al costado derecho: avisan que hay más filas arriba o abajo
	arrow_up = label("▲", 18, grid_clip.position + Vector2(w + 6, 0), Vector2(22, 22))
	arrow_down = label("▼", 18, grid_clip.position + Vector2(w + 6, grid_clip.size.y - 22), Vector2(22, 22))
	add_child(arrow_up)
	add_child(arrow_down)
	for i in fighters.size():
		var f: Dictionary = fighters[i]
		var cell := Panel.new()
		cell.position = Vector2(i % COLS, i / COLS) * (CELL + Vector2(GAP, GAP))
		cell.size = CELL
		grid_root.add_child(cell)
		var face := TextureRect.new()
		face.texture = portrait(f)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		face.position = Vector2(4, 4)
		face.size = CELL - Vector2(8, 28)
		cell.add_child(face)
		# nombres largos: letra más chica hasta que entren en la casilla
		var fs := 12 if k >= 1.0 else 10
		var font := cell.get_theme_font("font", "Label")
		while fs > 7 and font.get_string_size(f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6 > CELL.x:
			fs -= 1
		var n := label(f.name, fs, Vector2(0, CELL.y - 24), Vector2(CELL.x, 20))
		n.clip_text = true   # así el ancho no depende de la letra que tenía al crearse
		n.set_deferred("size", Vector2(CELL.x, 20))   # el mínimo se recalcula recién al cuadro siguiente
		cell.add_child(n)
		if Partida.gano_torre(f.id):   # ya ganó la torre: estrellita
			var est := label("★", 18, Vector2(CELL.x - 24, 2), Vector2(22, 22))
			est.modulate = Color("f2c418")
			cell.add_child(est)
		cells.append(cell)

	# elección de escenario (en el mismo lugar que la grilla)
	stage_root = Control.new()
	stage_root.position = Vector2(296, 110)
	add_child(stage_root)
	var marco := Panel.new()
	marco.size = Vector2(560, 315)
	marco.add_theme_stylebox_override("panel", box(Color.BLACK, Color.WHITE, 3))
	stage_root.add_child(marco)
	stage_tex = TextureRect.new()
	stage_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	stage_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	stage_tex.position = Vector2(3, 3)
	stage_tex.size = Vector2(554, 309)
	stage_tex.clip_contents = true
	marco.add_child(stage_tex)
	stage_name = label("", 28, Vector2(0, 330), Vector2(560, 40))
	stage_root.add_child(stage_name)

	# luchadores grandes a los costados
	var versus := Partida.modo == Partida.Modo.VERSUS
	preview["p1"] = side_preview(Vector2(150, 520), false, P1_COLOR, "JUGADOR 1" if versus else "JUGADOR")
	preview["cpu"] = side_preview(Vector2(1002, 520), true, CPU_COLOR, "JUGADOR 2" if versus else "RIVAL")

func side_preview(feet: Vector2, flip: bool, color: Color, who: String) -> Dictionary:
	var spr := AnimatedSprite2D.new()
	spr.position = feet
	spr.flip_h = flip
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(spr)
	var tag := label(who, 16, feet + Vector2(-140, -330), Vector2(280, 22))
	tag.modulate = color
	add_child(tag)
	var n := label("", 24, feet + Vector2(-140, 12), Vector2(280, 34))
	add_child(n)
	return {sprite = spr, name = n}

func label(text: String, size: int, pos: Vector2, box_size: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4 if size > 14 else 2)
	l.size = box_size
	return l

func box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(4)
	return s

# Recorta el centro del primer cuadro de "quieto" (los cuadros son anchos y la figura queda chica).
func portrait(f: Dictionary) -> Texture2D:
	var tex: Texture2D = f.frames.get_frame_texture("idle", 0)
	var at := AtlasTexture.new()
	at.atlas = tex
	var w := tex.get_height() * 0.75
	at.region = Rect2((tex.get_width() - w) / 2.0, 0, w, tex.get_height())
	return at

# ---------- estado ----------

func refresh():
	var eligiendo_escenario := paso == Paso.ESCENARIO
	grid_clip.visible = not eligiendo_escenario
	# desplazar la grilla para que se vea la fila del cursor
	var fila := cursor / COLS
	scroll_row = clampi(scroll_row, fila - VIS_ROWS + 1, fila)
	grid_root.position.y = -scroll_row * (CELL.y + GAP)
	var total_rows := ceili(fighters.size() / float(COLS))
	arrow_up.visible = grid_clip.visible and scroll_row > 0
	arrow_down.visible = grid_clip.visible and scroll_row + VIS_ROWS < total_rows
	stage_root.visible = eligiendo_escenario
	match paso:
		Paso.LUCHADOR:
			match Partida.modo:
				Partida.Modo.VERSUS: title.text = "JUGADOR 1: ELEGÍ TU LUCHADOR"
				Partida.Modo.TORRE: title.text = "LA TORRE: ELEGÍ TU LUCHADOR"
				Partida.Modo.PRACTICA: title.text = "PRÁCTICA: ELEGÍ TU LUCHADOR"
				_: title.text = "ELEGÍ TU LUCHADOR"
			hint.text = "← → ↑ ↓ moverse    ENTER / J elegir    R al azar    C traje (★)    ESC menú"
		Paso.RIVAL:
			title.text = "JUGADOR 2: ELEGÍ TU LUCHADOR" if Partida.modo == Partida.Modo.VERSUS else "ELEGÍ AL RIVAL"
			hint.text = "← → ↑ ↓ moverse    ENTER / J elegir    R al azar    C traje (★)    ESC volver"
		Paso.ESCENARIO:
			title.text = "ELEGÍ EL ESCENARIO"
			hint.text = "← → cambiar    ENTER / J pelear    ESC volver"

	for i in cells.size():
		var border := Color(1, 1, 1, 0.15)
		var width := 2
		var fill := Color("232736")
		if i == p1:
			border = P1_COLOR; width = 4; fill = P1_COLOR.darkened(0.7)
		if i == cpu:
			border = CPU_COLOR; width = 4; fill = CPU_COLOR.darkened(0.7)
		if i == cursor and paso != Paso.ESCENARIO:
			border = P1_COLOR if paso == Paso.LUCHADOR else CPU_COLOR
			border = border.lightened(0.4)
			width = 5
		cells[i].add_theme_stylebox_override("panel", box(fill, border, width))

	# luchadores grandes: el que está elegido, o el que está bajo el cursor
	var izq := p1 if p1 >= 0 else (cursor if paso == Paso.LUCHADOR else -1)
	var der := cpu if cpu >= 0 else (cursor if paso == Paso.RIVAL else -1)
	show_preview(preview["p1"], izq)
	show_preview(preview["cpu"], der)
	preview["p1"].sprite.material = BASE.material_alt() if Partida.player_alt and izq >= 0 and Partida.gano_torre(fighters[izq].id) else null
	preview["cpu"].sprite.material = BASE.material_alt() if Partida.enemy_alt and der >= 0 and Partida.gano_torre(fighters[der].id) else null

	var s: Dictionary = stages[stage_idx]
	stage_name.text = "◀  %s  ▶" % s.name
	stage_tex.texture = s.texture
	stage_tex.modulate = Color.WHITE if s.texture else Color(0, 0, 0)

func show_preview(p: Dictionary, idx: int):
	var spr: AnimatedSprite2D = p.sprite
	if idx < 0:
		spr.visible = false
		p.name.text = "?"
		return
	var f: Dictionary = fighters[idx]
	spr.visible = true
	if spr.sprite_frames != f.frames:
		spr.sprite_frames = f.frames
		spr.scale = f.scale * 1.25
		spr.offset = f.offset
		spr.play("idle")
	p.name.text = f.name

# ---------- entrada ----------

func _unhandled_input(event: InputEvent):
	if not event.is_pressed() or event.is_echo() and not is_move(event):
		return
	if is_move(event):
		get_viewport().set_input_as_handled()
		move(event)
	elif event.is_action("ui_accept") or is_key(event, KEY_J):
		get_viewport().set_input_as_handled()
		confirm()
	elif event.is_action("ui_cancel") or is_key(event, KEY_K):
		get_viewport().set_input_as_handled()
		back()
	elif is_key(event, KEY_C) and paso != Paso.ESCENARIO and Partida.gano_torre(fighters[cursor].id):
		get_viewport().set_input_as_handled()
		if paso == Paso.LUCHADOR:
			Partida.player_alt = not Partida.player_alt
		else:
			Partida.enemy_alt = not Partida.enemy_alt
		refresh()
	elif is_key(event, KEY_R) and paso != Paso.ESCENARIO:
		get_viewport().set_input_as_handled()
		cursor = randi() % fighters.size()
		confirm()

func is_key(event: InputEvent, key: Key) -> bool:
	return event is InputEventKey and event.keycode == key

func is_move(event: InputEvent) -> bool:
	for a in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		if event.is_action(a):
			return true
	return false

func move(event: InputEvent):
	var dx := 0
	var dy := 0
	if event.is_action("ui_left"): dx = -1
	elif event.is_action("ui_right"): dx = 1
	elif event.is_action("ui_up"): dy = -1
	elif event.is_action("ui_down"): dy = 1
	if paso == Paso.ESCENARIO:
		stage_idx = wrapi(stage_idx + dx + dy, 0, stages.size())
	else:
		var n := fighters.size()
		if dx != 0:
			cursor = wrapi(cursor + dx, 0, n)
		elif dy != 0:
			var c := cursor + dy * COLS
			if c >= 0 and c < n:
				cursor = c
	refresh()

func confirm():
	match paso:
		Paso.LUCHADOR:
			p1 = cursor
			if Partida.modo == Partida.Modo.TORRE:
				Partida.player_alt = Partida.player_alt and Partida.gano_torre(fighters[p1].id)
				Partida.nueva_torre(p1)
				get_tree().change_scene_to_file(Partida.TORRE_SCENE)
				return
			paso = Paso.RIVAL
			cursor = (p1 + 1) % fighters.size()
		Paso.RIVAL:
			cpu = cursor
			paso = Paso.ESCENARIO
		Paso.ESCENARIO:
			start_fight()
			return
	refresh()

func back():
	match paso:
		Paso.LUCHADOR:
			get_tree().change_scene_to_file(Partida.MENU_SCENE)
			return
		Paso.RIVAL:
			cursor = p1
			p1 = -1
			paso = Paso.LUCHADOR
		Paso.ESCENARIO:
			cursor = cpu
			cpu = -1
			paso = Paso.RIVAL
	refresh()

func start_fight():
	Partida.player_scene = fighters[p1].scene
	Partida.enemy_scene = fighters[cpu].scene
	Partida.stage_scene = stages[stage_idx].scene
	Partida.stage_noche = stages[stage_idx].get("noche", false)
	Partida.dificultad = Partida.dificultad_cpu()
	Partida.player_alt = Partida.player_alt and Partida.gano_torre(fighters[p1].id)
	Partida.enemy_alt = Partida.enemy_alt and Partida.gano_torre(fighters[cpu].id)
	get_tree().change_scene_to_file(Partida.FIGHT_SCENE)
