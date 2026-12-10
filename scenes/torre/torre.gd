extends Control
## La torre: muestra los pisos (rivales) de abajo hacia arriba, dónde está el jugador y quién sigue.
## ENTER / J pelear el piso actual · ESC volver al menú. Arriba de todo está el jefe final.

const P1_COLOR := Color("4aa3ff")
const ORO := Color("f2c418")
const ROJO := Color("ff5a4a")
const PISO_W := 330.0
const PISO_H := 56.0
const GAP := 7.0
const BASE_Y := 600.0     # borde de abajo del primer piso

var todos: Array
var marcador: Panel
var campeon := false

func _ready():
	todos = Partida.fighters()
	campeon = Partida.torre_piso >= Partida.torre_rivales.size()
	var bg := ColorRect.new()
	bg.color = Color("14161f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var franja := ColorRect.new()
	franja.color = Color(0.45, 0.7, 0.95, 0.08)
	franja.position = Vector2(411, 0)
	franja.size = Vector2(330, 648)
	add_child(franja)

	var titulo := label("¡CAMPEÓN DE LA TORRE!" if campeon else "LA TORRE", 34, Vector2(0, 14), Vector2(1152, 44))
	titulo.modulate = ORO
	add_child(titulo)
	if campeon:
		var nuevos: Array = Partida.marcar_torre(todos[Partida.torre_jugador].id)
		if not nuevos.is_empty():
			var d := label("¡DESTRABASTE!  " + "   ·   ".join(nuevos), 18, Vector2(0, 600), Vector2(1152, 22))
			d.modulate = Color("6fdc6f")
			add_child(d)
	var pie := label("ENTER volver al menú" if campeon else "ENTER / J pelear    ESC menú", 15, Vector2(0, 622), Vector2(1152, 24))
	pie.modulate = Color(1, 1, 1, 0.6)
	add_child(pie)

	var n := Partida.torre_rivales.size()
	for i in n:
		add_child(piso(i))

	# el jugador grande a la izquierda
	var yo: Dictionary = todos[Partida.torre_jugador]
	big_sprite(yo, Vector2(190, 500), false, "TU LUCHADOR", P1_COLOR, "special" if campeon else "idle")

	if campeon:
		mostrar_final(yo)
	if not campeon:
		var rival: Dictionary = todos[Partida.torre_rivales[Partida.torre_piso]]
		var tag := "JEFE FINAL" if Partida.es_jefe(Partida.torre_piso) else "PRÓXIMO RIVAL"
		big_sprite(rival, Vector2(962, 500), true, tag, ROJO, "idle")
		var esc := label(nombre_escenario(Partida.torre_escenarios[Partida.torre_piso]), 16, Vector2(822, 548), Vector2(280, 24))
		esc.modulate = Color(1, 1, 1, 0.7)
		add_child(esc)

	# marcador del jugador al costado del piso que le toca (o arriba de todo si ganó)
	marcador = Panel.new()
	marcador.size = Vector2(46, 46)
	marcador.add_theme_stylebox_override("panel", box(Color("232736"), P1_COLOR, 3))
	var cara := TextureRect.new()
	cara.texture = portrait(yo)
	cara.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cara.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cara.position = Vector2(3, 3)
	cara.size = Vector2(40, 40)
	marcador.add_child(cara)
	add_child(marcador)
	var destino := pos_marcador(Partida.torre_piso)
	if Partida.torre_recien_ganado:
		Partida.torre_recien_ganado = false
		marcador.position = pos_marcador(Partida.torre_piso - 1)
		var t := create_tween()
		t.tween_interval(0.4)
		t.tween_property(marcador, "position", destino, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		marcador.position = destino

## El final de este luchador, a la derecha de la torre (de data/finales.json).
func mostrar_final(f: Dictionary):
	var arch := FileAccess.open("res://data/finales.json", FileAccess.READ)
	if arch == null:
		return
	var finales: Dictionary = JSON.parse_string(arch.get_as_text())
	var texto: String = finales.get(f.id, "")
	if texto == "":
		return
	var panel := Panel.new()
	panel.position = Vector2(760, 130)
	panel.size = Vector2(370, 250)
	panel.add_theme_stylebox_override("panel", box(Color("1c2030"), ORO, 3))
	add_child(panel)
	var t := label("EL FINAL DE " + f.name.to_upper(), 18, Vector2(10, 12), Vector2(350, 30))
	t.modulate = ORO
	panel.add_child(t)
	var cuerpo := label(texto, 17, Vector2(20, 52), Vector2(330, 185))
	cuerpo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cuerpo.custom_minimum_size = Vector2(330, 0)
	cuerpo.set_deferred("size", Vector2(330, 185))
	cuerpo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cuerpo.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	cuerpo.visible_ratio = 0.0
	panel.add_child(cuerpo)
	panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(0.8)
	tw.tween_property(panel, "modulate:a", 1.0, 0.3)
	tw.tween_property(cuerpo, "visible_ratio", 1.0, texto.length() / 40.0)

func piso_y(i: int) -> float:
	return BASE_Y - (i + 1) * PISO_H - i * GAP

func pos_marcador(i: int) -> Vector2:
	if i >= Partida.torre_rivales.size():   # campeón: arriba de la torre
		return Vector2(576 - 23, piso_y(Partida.torre_rivales.size() - 1) - 52)
	return Vector2(576 - PISO_W / 2 - 58, piso_y(i) + (PISO_H - 46) / 2)

func piso(i: int) -> Panel:
	var f: Dictionary = todos[Partida.torre_rivales[i]]
	var jefe := Partida.es_jefe(i)
	var ganado := i < Partida.torre_piso
	var actual := i == Partida.torre_piso
	var p := Panel.new()
	p.position = Vector2(576 - PISO_W / 2, piso_y(i))
	p.size = Vector2(PISO_W, PISO_H)
	var borde := ORO if actual else (ROJO if jefe else Color(1, 1, 1, 0.2))
	var relleno := ROJO.darkened(0.75) if jefe else Color("232736")
	p.add_theme_stylebox_override("panel", box(relleno, borde, 4 if actual else 2))
	var cara := TextureRect.new()
	cara.texture = portrait(f)
	cara.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cara.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cara.position = Vector2(6, 4)
	cara.size = Vector2(48, PISO_H - 8)
	p.add_child(cara)
	var num := label("%d" % (i + 1), 14, Vector2(PISO_W - 34, 0), Vector2(28, PISO_H))
	num.modulate = Color(1, 1, 1, 0.5)
	p.add_child(num)
	var texto: String = f.name.to_upper()
	if jefe:
		texto = "JEFE: " + texto
	var nom := label(texto, 20, Vector2(60, 0), Vector2(PISO_W - 100, PISO_H))
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	nom.clip_text = true
	p.add_child(nom)
	if ganado:
		p.modulate = Color(1, 1, 1, 0.45)
		var ok := label("✓", 30, Vector2(PISO_W - 70, 0), Vector2(40, PISO_H))
		ok.modulate = Color("6fdc6f")
		p.add_child(ok)
	return p

func big_sprite(f: Dictionary, feet: Vector2, flip: bool, tag: String, color: Color, anim: String):
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = f.frames
	spr.scale = f.scale * 1.25
	spr.offset = f.offset
	spr.position = feet
	spr.flip_h = flip
	spr.play(anim if f.frames.has_animation(anim) else "idle")
	add_child(spr)
	var t := label(tag, 16, feet + Vector2(-140, -330), Vector2(280, 22))
	t.modulate = color
	add_child(t)
	add_child(label(f.name, 24, feet + Vector2(-140, 12), Vector2(280, 34)))

func nombre_escenario(scene: PackedScene) -> String:
	for s in Partida.stages():
		if s.scene.resource_path == scene.resource_path:
			return s.name
	return ""

# Igual que en la selección: el centro del primer cuadro de "quieto".
func portrait(f: Dictionary) -> Texture2D:
	var tex: Texture2D = f.frames.get_frame_texture("idle", 0)
	var at := AtlasTexture.new()
	at.atlas = tex
	var w := tex.get_height() * 0.75
	at.region = Rect2((tex.get_width() - w) / 2.0, 0, w, tex.get_height())
	return at

func label(text: String, size: int, pos: Vector2, box_size: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = box_size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4 if size > 14 else 2)
	return l

func box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(4)
	return s

func _unhandled_input(event: InputEvent):
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_accept") or (event is InputEventKey and event.keycode == KEY_J):
		get_viewport().set_input_as_handled()
		if campeon:
			get_tree().change_scene_to_file(Partida.MENU_SCENE)
		else:
			Partida.preparar_piso()
			get_tree().change_scene_to_file(Partida.FIGHT_SCENE)
	elif event.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(Partida.MENU_SCENE)
