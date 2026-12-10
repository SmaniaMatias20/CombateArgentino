extends Control
## La torre: muestra los pisos (rivales) de abajo hacia arriba, dónde está el jugador y quién sigue.
## ENTER / J pelear el piso actual · ESC volver al menú. Arriba de todo está el jefe final.

const P1_COLOR := Color("4aa3ff")
const ORO := Color("f2c418")
const ROJO := Color("ff5a4a")
## Fondo: el Obelisco con los casilleros de los pisos. Se muestra recortado (sin cielo ni plaza).
const OBELISCO := preload("res://assets/ui/torre_obelisco.png")
const RECORTE := Rect2(0, 120, 1024, 1180)        # parte de la imagen que se ve
const ESCALA_OB := 648.0 / 1180.0
const OB_X := (1152.0 - 1024.0 * ESCALA_OB) / 2.0
## Casilleros en la imagen (arriba y abajo de cada uno), de abajo hacia arriba; el último es el rojo del jefe.
const CASILLEROS := [[1162, 1246], [1063, 1149], [964, 1050], [865, 950], [766, 852], [670, 753],
	[573, 657], [475, 560], [379, 462], [283, 367], [165, 270]]

var todos: Array
var marcador: Panel
var campeon := false

func _ready():
	todos = Partida.fighters()
	campeon = Partida.torre_piso >= Partida.torre_rivales.size()
	var fondo_tex: Texture2D = null
	for e in Partida.stages():
		if e.id == "obelisco":
			fondo_tex = e.texture
	Estilo.fondo(self, fondo_tex, 0.3)
	var ob := TextureRect.new()
	var at := AtlasTexture.new()
	at.atlas = OBELISCO
	at.region = RECORTE
	ob.texture = at
	ob.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ob.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ob.position = Vector2(OB_X, 0)
	ob.size = Vector2(1024, 1180) * ESCALA_OB
	add_child(ob)
	# título arriba a la izquierda (la punta del Obelisco es el casillero del jefe)
	var cartel := Panel.new()
	cartel.position = Vector2(20, 16)
	cartel.size = Vector2(250 if not campeon else 268, 50)
	cartel.add_theme_stylebox_override("panel", Estilo.caja(Estilo.AZUL, ORO, 4, 12))
	add_child(cartel)
	var titulo_txt := "♛  LA TORRE"
	if Partida.torneo != "":
		titulo_txt = "♚  " + Partida.nombre_torneo()
		cartel.size.x = 330
	if not campeon:   # vidas que quedan
		var v := Estilo.etiqueta("VIDAS  " + "♥ ".repeat(Partida.torre_vidas).strip_edges() + "  " + "♡ ".repeat(Partida.VIDAS_TORRE - Partida.torre_vidas).strip_edges(),
			20, Vector2(20, 72), Vector2(330, 30), Color("ff6b6b"), HORIZONTAL_ALIGNMENT_LEFT)
		add_child(v)
	cartel.add_child(Estilo.etiqueta("♛  ¡CAMPEÓN!" if campeon else titulo_txt, 22 if Partida.torneo != "" else 26, Vector2.ZERO, cartel.size, Estilo.ORO))
	if campeon:
		var nuevos: Array = Partida.marcar_copa(todos[Partida.torre_jugador].id) if Partida.torneo != "" else Partida.marcar_torre(todos[Partida.torre_jugador].id)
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
	var t := label("EL FINAL DE " + String(f.get("nombre", f.name)).to_upper(), 18, Vector2(10, 12), Vector2(350, 30))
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

## Rectángulo en pantalla del casillero del piso i (0 = abajo). El Obelisco se angosta hacia arriba.
func casillero(i: int) -> Rect2:
	# el jefe (o campeón del torneo) siempre va en el casillero rojo de arriba
	if i == Partida.torre_rivales.size() - 1:
		i = CASILLEROS.size() - 1
	var c: Array = CASILLEROS[mini(i, CASILLEROS.size() - 1)]
	var y0: float = c[0]
	var y1: float = c[1]
	var med := (y0 + y1) / 2.0
	var izq := 370.0 - (med - 670.0) * 0.035
	var der := 655.0 + (med - 670.0) * 0.035
	var pos := Vector2(OB_X + izq * ESCALA_OB, (y0 - RECORTE.position.y) * ESCALA_OB)
	return Rect2(pos, Vector2(der - izq, y1 - y0) * ESCALA_OB)

func pos_marcador(i: int) -> Vector2:
	if i >= Partida.torre_rivales.size():   # campeón: en la punta del Obelisco
		var r := casillero(Partida.torre_rivales.size() - 1)
		return Vector2(r.get_center().x - 23, r.position.y - 52)
	var r := casillero(i)
	return Vector2(r.position.x - 52, r.get_center().y - 23)

func piso(i: int) -> Panel:
	var f: Dictionary = todos[Partida.torre_rivales[i]]
	var jefe := Partida.es_jefe(i)
	var ganado := i < Partida.torre_piso
	var actual := i == Partida.torre_piso
	var p := Panel.new()
	var r := casillero(i)
	p.position = r.position + Vector2(2, 2)
	p.size = r.size - Vector2(4, 4)
	var PISO_W := p.size.x
	var PISO_H := p.size.y
	# adentro del casillero del Obelisco: casi transparente, con borde dorado en el piso que toca
	var borde := ORO if actual else Color(0, 0, 0, 0)
	var relleno := Color(0, 0, 0, 0.0) if jefe else Color(0.05, 0.05, 0.12, 0.35)
	p.add_theme_stylebox_override("panel", box(relleno, borde, 3 if actual else 0))
	var cara := TextureRect.new()
	cara.texture = portrait(f)
	cara.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cara.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# solo la cara, centrada en el casillero (el nombre no entra)
	cara.position = Vector2(3, 3)
	cara.size = Vector2(PISO_W - 6, PISO_H - 6)
	p.add_child(cara)
	if ganado:
		p.modulate = Color(1, 1, 1, 0.45)
		var ok := label("✓", 26, Vector2.ZERO, Vector2(PISO_W, PISO_H))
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
	var pila: String = f.get("nombre", "")
	add_child(label(pila if pila != "" else f.name, 24, feet + Vector2(-140, 12), Vector2(280, 34)))
	if pila != "":
		add_child(label(f.name, 15, feet + Vector2(-140, 42), Vector2(280, 22)))

func nombre_escenario(scene: PackedScene) -> String:
	for s in Partida.stages():
		if s.scene.resource_path == scene.resource_path:
			return s.name
	return ""

# Igual que en la selección: el centro del primer cuadro de "quieto".
func portrait(f: Dictionary) -> Texture2D:
	if f.get("retrato"):
		return f.retrato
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
	return Estilo.caja(fill, border, width, 8)

func _unhandled_input(event: InputEvent):
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_accept") or (event is InputEventKey and event.keycode == KEY_J):
		get_viewport().set_input_as_handled()
		if campeon:
			get_tree().change_scene_to_file(Partida.VITRINA_SCENE if Partida.torneo != "" else Partida.MENU_SCENE)
		else:
			Partida.preparar_piso()
			get_tree().change_scene_to_file(Partida.FIGHT_SCENE)
	elif event.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(Partida.MENU_SCENE)
