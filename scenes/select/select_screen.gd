extends Control
## Pantalla de selección: 1) tu luchador, 2) el rival, 3) el escenario.
## Flechas para moverse, Enter/Espacio/J para elegir, Esc/K para volver, R elige al azar.

## Columnas de la grilla: las que hagan falta para 3 filas (entre 5 y 7; si no alcanza, cuarta fila).
var COLS := 6
## Tamaño de cada casilla (retrato + nombre).
var CELL := Vector2(90, 94)
## Filas que se ven a la vez; si hay más, la grilla se desplaza con el cursor.
const VIS_ROWS := 5
const GAP := 6
## Escenarios: grilla de miniaturas, de a 12 por página.
const ESC_COLS := 4
const ESC_FILAS := 3
const MINI := Vector2(236, 122)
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
var miniaturas: Array[Panel] = []
var puntos: Label
var preview := {}           # lado -> {sprite, name, barras}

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
	var fondo_tex: Texture2D = null
	for e in Partida.stages():
		if e.id == "obelisco":
			fondo_tex = e.texture
	Estilo.fondo(self, fondo_tex, 0.4)
	var cinta := Estilo.cinta(self, "", 38, 560, 28)
	title = cinta.get_child(0)
	hint = Estilo.etiqueta("", 14, Vector2(0, 618), Vector2(1152, 24), Color(1, 1, 1, 0.65))
	add_child(hint)

	# grilla de retratos (6 columnas; si hay más de 5 filas se desplaza)
	var rows := mini(ceili(fighters.size() / float(COLS)), VIS_ROWS)
	var w := COLS * CELL.x + (COLS - 1) * GAP
	grid_clip = Control.new()
	grid_clip.clip_contents = true
	grid_clip.position = Vector2((1152 - w) / 2.0, 84)
	grid_clip.size = Vector2(w, rows * (CELL.y + GAP) - GAP)
	add_child(grid_clip)
	grid_root = Control.new()
	grid_clip.add_child(grid_root)
	arrow_up = Estilo.etiqueta("▲", 18, grid_clip.position + Vector2(w + 6, 0), Vector2(22, 22))
	arrow_down = Estilo.etiqueta("▼", 18, grid_clip.position + Vector2(w + 6, grid_clip.size.y - 22), Vector2(22, 22))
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
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		face.clip_contents = true
		face.position = Vector2(4, 4)
		face.size = CELL - Vector2(8, 24)
		cell.add_child(face)
		# nombres largos: letra más chica hasta que entren en la casilla
		var fs := 11
		var font := cell.get_theme_font("font", "Label")
		while fs > 7 and font.get_string_size(f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6 > CELL.x:
			fs -= 1
		var n := Estilo.etiqueta(f.name, fs, Vector2(0, CELL.y - 21), Vector2(CELL.x, 18))
		n.clip_text = true
		n.set_deferred("size", Vector2(CELL.x, 18))
		cell.add_child(n)
		if Partida.gano_torre(f.id):   # ya ganó la torre: estrellita
			var est := Estilo.etiqueta("★", 16, Vector2(CELL.x - 22, 2), Vector2(20, 20), Estilo.ORO)
			cell.add_child(est)
		cells.append(cell)

	# elección de escenario: grilla de miniaturas por páginas
	stage_root = Control.new()
	add_child(stage_root)
	var total_w := ESC_COLS * MINI.x + (ESC_COLS - 1) * 16
	for i in ESC_COLS * ESC_FILAS:
		var m := Panel.new()
		m.size = MINI + Vector2(0, 28)
		m.position = Vector2((1152 - total_w) / 2.0 + (i % ESC_COLS) * (MINI.x + 16), 92 + (i / ESC_COLS) * (MINI.y + 44))
		var tex := TextureRect.new()
		tex.name = "tex"
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tex.clip_contents = true
		tex.position = Vector2(4, 4)
		tex.size = MINI - Vector2(8, 4)
		m.add_child(tex)
		var q := Estilo.etiqueta("?", 64, Vector2.ZERO, MINI, Estilo.ORO)
		q.name = "azar"
		m.add_child(q)
		var nom := Estilo.etiqueta("", 15, Vector2(0, MINI.y + 1), Vector2(MINI.x, 24))
		nom.name = "nombre"
		nom.clip_text = true
		m.add_child(nom)
		stage_root.add_child(m)
		miniaturas.append(m)
	puntos = Estilo.etiqueta("", 18, Vector2(0, 590), Vector2(1152, 24), Estilo.ORO)
	stage_root.add_child(puntos)

	# luchadores grandes a los costados, con sus barras
	var versus := Partida.modo == Partida.Modo.VERSUS
	preview["p1"] = side_preview(Vector2(150, 470), false, P1_COLOR, "JUGADOR 1" if versus else "JUGADOR")
	preview["cpu"] = side_preview(Vector2(1002, 470), true, CPU_COLOR, "JUGADOR 2" if versus else "RIVAL")

func side_preview(feet: Vector2, flip: bool, color: Color, who: String) -> Dictionary:
	var raiz := Control.new()
	add_child(raiz)
	var spr := AnimatedSprite2D.new()
	spr.position = feet
	spr.flip_h = flip
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	raiz.add_child(spr)
	var tag := Estilo.etiqueta(who, 15, feet + Vector2(-120, -300), Vector2(240, 22), color)
	raiz.add_child(tag)
	var cartel := Panel.new()
	cartel.position = feet + Vector2(-118, 10)
	cartel.size = Vector2(236, 46)
	cartel.add_theme_stylebox_override("panel", Estilo.caja(Estilo.ROJO, Estilo.ORO, 3, 8))
	raiz.add_child(cartel)
	var n := Estilo.etiqueta("", 20, Vector2(0, 1), Vector2(236, 26))
	cartel.add_child(n)
	var apodo := Estilo.etiqueta("", 12, Vector2(0, 25), Vector2(236, 18), Color(1, 0.92, 0.7))
	cartel.add_child(apodo)
	# barras: poder, velocidad, alcance y resistencia (de 1 a 6 rayitas, comparando con el plantel)
	var caja := Panel.new()
	caja.position = feet + Vector2(-118, 60)
	caja.size = Vector2(236, 112)
	caja.add_theme_stylebox_override("panel", Estilo.caja(Color(Estilo.AZUL, 0.92), Estilo.ORO_OSCURO, 2, 8))
	raiz.add_child(caja)
	var barras := {}
	var nombres := {poder = "PODER", velocidad = "VELOCIDAD", alcance = "ALCANCE", vida = "RESISTENCIA"}
	var k := 0
	for b in ["poder", "velocidad", "alcance", "vida"]:
		caja.add_child(Estilo.etiqueta(nombres[b], 12, Vector2(10, 6 + k * 20), Vector2(100, 18), Estilo.ORO, HORIZONTAL_ALIGNMENT_LEFT))
		var rayas := []
		for r in 6:
			var c := ColorRect.new()
			c.position = Vector2(112 + r * 19, 9 + k * 20)
			c.size = Vector2(15, 12)
			caja.add_child(c)
			rayas.append(c)
		barras[b] = rayas
		k += 1
	var esp := Estilo.etiqueta("", 12, Vector2(8, 88), Vector2(220, 20), Color("9fe0ff"))
	caja.add_child(esp)
	return {sprite = spr, name = n, apodo = apodo, barras = barras, raiz = raiz, especial = esp}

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
	if f.get("retrato"):
		return f.retrato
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
				Partida.Modo.TORRE: title.text = ("%s: ELEGÍ TU LUCHADOR" % Partida.nombre_torneo()) if Partida.torneo != "" else "LA TORRE: ELEGÍ TU LUCHADOR"
				Partida.Modo.PRACTICA: title.text = "PRÁCTICA: ELEGÍ TU LUCHADOR"
				Partida.Modo.SUPERVIVENCIA: title.text = "SUPERVIVENCIA: ELEGÍ TU LUCHADOR  (récord: %d)" % Partida.superv_record
				_: title.text = "ELEGÍ TU LUCHADOR"
			hint.text = "← → ↑ ↓ moverse    ENTER / J elegir    R al azar    C traje (★)    ESC menú"
		Paso.RIVAL:
			title.text = "JUGADOR 2: ELEGÍ TU LUCHADOR" if Partida.modo == Partida.Modo.VERSUS else "ELEGÍ AL RIVAL"
			hint.text = "← → ↑ ↓ moverse    ENTER / J elegir    R al azar    C traje (★)    ESC volver"
		Paso.ESCENARIO:
			title.text = "ELEGÍ EL ESCENARIO"
			hint.text = "← → ↑ ↓ elegir    C clima: %s    ENTER / J pelear    ESC volver" % Partida.NOMBRE_CLIMA[Partida.clima_elegido]

	for i in cells.size():
		var border := Color(1, 1, 1, 0.15)
		var width := 2
		var fill := Color("1b2448")
		if i == p1:
			border = P1_COLOR; width = 4; fill = P1_COLOR.darkened(0.7)
		if i == cpu:
			border = CPU_COLOR; width = 4; fill = CPU_COLOR.darkened(0.7)
		if i == cursor and paso != Paso.ESCENARIO:
			border = P1_COLOR if paso == Paso.LUCHADOR else CPU_COLOR
			border = border.lightened(0.4)
			width = 5
		cells[i].add_theme_stylebox_override("panel", Estilo.caja(fill, border, width, 6))

	# luchadores grandes: el que está elegido, o el que está bajo el cursor
	var izq := p1 if p1 >= 0 else (cursor if paso == Paso.LUCHADOR else -1)
	var der := cpu if cpu >= 0 else (cursor if paso == Paso.RIVAL else -1)
	show_preview(preview["p1"], izq)
	show_preview(preview["cpu"], der)
	preview["p1"].sprite.material = BASE.material_alt() if Partida.player_alt and izq >= 0 and Partida.gano_torre(fighters[izq].id) else null
	preview["cpu"].sprite.material = BASE.material_alt() if Partida.enemy_alt and der >= 0 and Partida.gano_torre(fighters[der].id) else null

	for p in preview.values():
		p.raiz.visible = not eligiendo_escenario
	# miniaturas de la página del escenario elegido
	var por_pag := ESC_COLS * ESC_FILAS
	var pag := stage_idx / por_pag
	var paginas := ceili(stages.size() / float(por_pag))
	for i in miniaturas.size():
		var idx := pag * por_pag + i
		var m := miniaturas[i]
		m.visible = idx < stages.size()
		if not m.visible:
			continue
		var st: Dictionary = stages[idx]
		var tex: TextureRect = m.get_node("tex")
		tex.texture = st.texture
		(m.get_node("azar") as Label).visible = st.texture == null
		(m.get_node("nombre") as Label).text = st.name.to_upper()
		var sel := idx == stage_idx
		m.add_theme_stylebox_override("panel", Estilo.caja(Color("6b3d05") if sel else Estilo.ROJO.darkened(0.3), Estilo.ORO if sel else Estilo.ORO_OSCURO, 5 if sel else 2, 8))
		m.pivot_offset = m.size / 2
		m.scale = Vector2(1.05, 1.05) if sel else Vector2.ONE
		m.z_index = 1 if sel else 0
	var dots := ""
	for p in paginas:
		dots += ("●" if p == pag else "○") + "  "
	puntos.text = dots.strip_edges() if paginas > 1 else ""

func show_preview(p: Dictionary, idx: int):
	var spr: AnimatedSprite2D = p.sprite
	if idx < 0:
		spr.visible = false
		p.name.text = "?"
		p.apodo.text = ""
		p.especial.text = ""
		for b in p.barras:
			for r in p.barras[b]:
				r.color = Color(1, 1, 1, 0.12)
		return
	var f: Dictionary = fighters[idx]
	spr.visible = true
	if spr.sprite_frames != f.frames:
		spr.sprite_frames = f.frames
		spr.scale = f.scale * 1.12
		spr.offset = f.offset
		spr.play("idle")
	p.name.text = String(f.get("nombre", "")).to_upper() if f.get("nombre", "") != "" else f.name.to_upper()
	p.apodo.text = f.name if f.get("nombre", "") != "" else ""
	p.especial.text = "ESPECIAL: " + f.get("especial", "") if f.get("especial", "") != "" else ""
	for b in p.barras:
		var lleno: int = f.get("barra_" + b, 3)
		for r in 6:
			p.barras[b][r].color = Color("e8b21a").lerp(Color("d23a2a"), r / 5.0) if r < lleno else Color(1, 1, 1, 0.12)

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
	elif is_key(event, KEY_C) and paso == Paso.ESCENARIO:
		get_viewport().set_input_as_handled()
		var i := Partida.CLIMAS.find(Partida.clima_elegido)
		Partida.clima_elegido = Partida.CLIMAS[(i + 1) % Partida.CLIMAS.size()]
		refresh()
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
		if dx != 0:
			stage_idx = wrapi(stage_idx + dx, 0, stages.size())
		elif dy != 0:
			var c := stage_idx + dy * ESC_COLS
			if c >= 0 and c < stages.size():
				stage_idx = c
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
				if Partida.torneo != "":
					Partida.nuevo_torneo(p1, Partida.torneo)
				else:
					Partida.nueva_torre(p1)
				get_tree().change_scene_to_file(Partida.TORRE_SCENE)
				return
			if Partida.modo == Partida.Modo.SUPERVIVENCIA:
				Partida.player_alt = Partida.player_alt and Partida.gano_torre(fighters[p1].id)
				Partida.nueva_supervivencia(p1)
				get_tree().change_scene_to_file(Partida.FIGHT_SCENE)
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
			get_tree().change_scene_to_file(Partida.REGIONES_SCENE if Partida.torneo != "" else Partida.MENU_SCENE)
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
