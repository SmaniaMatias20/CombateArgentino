class_name Estilo
## Estilo visual común de los menús: fondo de escenario, logo, carteles con la bandera, marcos y botones.
## Todo dibujado por código (StyleBoxFlat), así los botones se iluminan y se animan.

const ORO := Color("f2c418")
const ORO_OSCURO := Color("a8740a")
const CELESTE := Color("74acdf")
const AZUL := Color("15234a")
const AZUL_BORDE := Color("3d63b8")
const ROJO := Color("8e1f1f")
const TINTA := Color("0c1020")
const VERDE := Color("49c25a")

static func caja(fondo: Color, borde: Color, ancho := 3, radio := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = borde
	s.set_border_width_all(ancho)
	s.set_corner_radius_all(radio)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 3)
	return s

## Panel azul oscuro con borde (los recuadros de opciones, la torre, etc.).
static func panel(pos: Vector2, tam: Vector2, borde := AZUL_BORDE) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = tam
	p.add_theme_stylebox_override("panel", caja(Color(AZUL, 0.92), borde, 3, 10))
	return p

static func etiqueta(texto: String, tam: int, pos := Vector2.ZERO, caja_tam := Vector2.ZERO, color := Color.WHITE, alineado := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = texto
	l.position = pos
	if caja_tam != Vector2.ZERO:
		l.size = caja_tam
	l.horizontal_alignment = alineado
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", TINTA)
	l.add_theme_constant_override("outline_size", maxi(4, tam / 5))
	return l

## Fondo: un escenario, apenas oscurecido, que cubre la pantalla.
static func fondo(padre: Control, textura: Texture2D, oscuro := 0.75):
	var negro := ColorRect.new()
	negro.color = TINTA
	negro.size = Vector2(1152, 648)
	padre.add_child(negro)
	if textura:
		var t := TextureRect.new()
		t.texture = textura
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.size = Vector2(1152, 648)
		t.modulate = Color(oscuro, oscuro, oscuro * 1.05)
		padre.add_child(t)

## Cartel de título: cinta azul con borde dorado y franjas celestes y blancas a los costados.
static func cinta(padre: Control, texto: String, centro_y: float, ancho := 520.0, tam := 30) -> Panel:
	for lado in [-1, 1]:
		for i in 3:
			var f := ColorRect.new()
			f.color = [CELESTE, Color.WHITE, CELESTE][i]
			f.size = Vector2(1152 / 2.0, 9)
			f.position = Vector2(0 if lado < 0 else 576, centro_y - 13 + i * 9)
			padre.add_child(f)
	var c := Panel.new()
	c.size = Vector2(ancho, 54)
	c.position = Vector2(576 - ancho / 2, centro_y - 27)
	c.add_theme_stylebox_override("panel", caja(AZUL, ORO, 4, 12))
	padre.add_child(c)
	c.add_child(etiqueta(texto, tam, Vector2.ZERO, c.size))
	return c

## Sol de mayo dibujado: rayos alternados alrededor de un círculo.
static func sol(padre: Node, centro: Vector2, radio := 34.0) -> Node2D:
	var n := Node2D.new()
	n.position = centro
	var rayos := PackedVector2Array()
	for i in 32:
		var ang := TAU * i / 32.0
		var r := radio * (1.0 if i % 2 == 0 else 0.62)
		rayos.append(Vector2(cos(ang), sin(ang)) * r)
	var p := Polygon2D.new()
	p.polygon = rayos
	p.color = ORO
	n.add_child(p)
	var circ := PackedVector2Array()
	for i in 24:
		circ.append(Vector2(cos(TAU * i / 24.0), sin(TAU * i / 24.0)) * radio * 0.5)
	var c := Polygon2D.new()
	c.polygon = circ
	c.color = Color("f7a90f")
	n.add_child(c)
	padre.add_child(n)
	return n

## Logo "COMBATE ARGENTINO": bandera ondeando atrás, sol arriba y el título inclinado.
static func logo(padre: Control, centro: Vector2, escala := 1.0) -> Control:
	var raiz := Control.new()
	raiz.position = centro
	raiz.scale = Vector2(escala, escala)
	padre.add_child(raiz)
	# bandera: franjas hechas con polígonos ondulados
	for i in 3:
		var pts := PackedVector2Array()
		var y0 := -58.0 + i * 36
		var w := 520.0
		for k in 21:
			var x := -w / 2 + w * k / 20.0
			pts.append(Vector2(x, y0 + sin(k * 0.6) * 10 - x * 0.07))
		for k in range(20, -1, -1):
			var x := -w / 2 + w * k / 20.0
			pts.append(Vector2(x, y0 + 36 + sin(k * 0.6) * 10 - x * 0.07))
		var f := Polygon2D.new()
		f.polygon = pts
		f.color = [CELESTE, Color.WHITE, CELESTE][i]
		raiz.add_child(f)
	sol(raiz, Vector2(0, -112), 28)
	var t1 := etiqueta("COMBATE", 64, Vector2(-300, -86), Vector2(600, 76), Color.WHITE)
	t1.add_theme_constant_override("outline_size", 16)
	t1.pivot_offset = t1.size / 2
	t1.rotation = deg_to_rad(-4)
	raiz.add_child(t1)
	var t2 := etiqueta("ARGENTINO", 74, Vector2(-310, -20), Vector2(620, 84), ORO)
	t2.add_theme_constant_override("outline_size", 18)
	t2.add_theme_color_override("font_outline_color", Color("4a2200"))
	t2.pivot_offset = t2.size / 2
	t2.rotation = deg_to_rad(-4)
	raiz.add_child(t2)
	return raiz

## Botón de menú con ícono. Devuelve el Panel; usar marcar(boton, elegido) para iluminarlo.
static func boton(texto: String, icono := "", tam := Vector2(300, 44), tam_letra := 22) -> Panel:
	var b := Panel.new()
	b.size = tam
	b.pivot_offset = tam / 2
	var ic := etiqueta(icono, tam_letra + 2, Vector2(10, 0), Vector2(36, tam.y), Color.WHITE)
	ic.name = "icono"
	b.add_child(ic)
	var l := etiqueta(texto, tam_letra, Vector2(54, 0), Vector2(tam.x - 64, tam.y), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	l.name = "texto"
	b.add_child(l)
	marcar(b, false)
	return b

static func marcar(b: Panel, elegido: bool):
	if elegido:   # relleno dorado y letra oscura, como en los bocetos
		b.add_theme_stylebox_override("panel", caja(Color("f5c518"), Color("fff1a8"), 3, 10))
		b.scale = Vector2(1.05, 1.05)
		for n in ["texto", "icono"]:
			var l: Label = b.get_node(n)
			l.add_theme_color_override("font_color", TINTA)
			l.add_theme_constant_override("outline_size", 0)
	else:
		b.add_theme_stylebox_override("panel", caja(Color(AZUL, 0.94), AZUL_BORDE, 3, 10))
		b.scale = Vector2.ONE
		for n in ["texto", "icono"]:
			var l: Label = b.get_node(n)
			l.add_theme_color_override("font_color", Color.WHITE)
			l.add_theme_constant_override("outline_size", 4)

## Etiqueta chiquita de color (NUEVO, ★...).
static func chapita(texto: String, color := VERDE) -> Panel:
	var p := Panel.new()
	var l := etiqueta(texto, 13)
	p.add_theme_stylebox_override("panel", caja(color.darkened(0.3), color, 2, 6))
	p.size = Vector2(l.get_minimum_size().x + 14, 22)
	l.size = p.size
	p.add_child(l)
	return p

## Colores de cada nivel de copa (0 = todavía no ganada).
const METAL := [Color(0.25, 0.27, 0.35), Color("c97a3d"), Color("cfd6df"), Color("f5c518")]

## Copa. Si hay imagen en assets/ui/copas/<region>.png (dorada), se tiñe del metal del nivel;
## si no, se dibuja una copa provisoria con polígonos.
static func copa(padre: Node, centro: Vector2, region: String, nivel: int, tam := 1.0) -> Node2D:
	var n := Node2D.new()
	n.position = centro
	n.scale = Vector2(tam, tam)
	padre.add_child(n)
	var ruta := "res://assets/ui/copas/%s.png" % region
	if ResourceLoader.exists(ruta):
		# la copa va con sus colores; el nivel (bronce, plata, oro) es el brillo de atrás y el pedestal
		if nivel > 0:
			var halo := Polygon2D.new()
			var pts := PackedVector2Array()
			for i in 32:
				pts.append(Vector2.from_angle(TAU * i / 32.0) * 58)
			halo.polygon = pts
			halo.color = Color(METAL[nivel], 0.38)
			n.add_child(halo)
			var tw := halo.create_tween().set_loops()
			tw.tween_property(halo, "scale", Vector2(1.08, 1.08), 0.9).set_trans(Tween.TRANS_SINE)
			tw.tween_property(halo, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE)
			var pedestal := Polygon2D.new()
			pedestal.polygon = PackedVector2Array([Vector2(-40, 52), Vector2(40, 52), Vector2(34, 62), Vector2(-34, 62)])
			pedestal.color = METAL[nivel]
			n.add_child(pedestal)
		var s := Sprite2D.new()
		s.texture = load(ruta)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.scale = Vector2.ONE * (110.0 / maxf(s.texture.get_width(), s.texture.get_height()))
		if nivel == 0:
			s.modulate = Color(0.12, 0.12, 0.18, 0.85)   # silueta: todavía no ganada
		n.add_child(s)
		return n
	var c: Color = METAL[nivel]
	var osc := c.darkened(0.35)
	var pol := func(pts: Array, col: Color):
		var p := Polygon2D.new()
		p.polygon = PackedVector2Array(pts)
		p.color = col
		n.add_child(p)
	pol.call([Vector2(-30, 40), Vector2(30, 40), Vector2(24, 30), Vector2(-24, 30)], osc)          # base
	pol.call([Vector2(-6, 30), Vector2(6, 30), Vector2(4, 10), Vector2(-4, 10)], osc)              # tallo
	pol.call([Vector2(-34, -40), Vector2(34, -40), Vector2(26, -6), Vector2(0, 12), Vector2(-26, -6)], c)  # cuenco
	pol.call([Vector2(-34, -36), Vector2(-48, -30), Vector2(-44, -14), Vector2(-28, -10), Vector2(-30, -16), Vector2(-40, -18), Vector2(-42, -28), Vector2(-32, -30)], c)
	pol.call([Vector2(34, -36), Vector2(48, -30), Vector2(44, -14), Vector2(28, -10), Vector2(30, -16), Vector2(40, -18), Vector2(42, -28), Vector2(32, -30)], c)
	pol.call([Vector2(-22, -36), Vector2(-14, -36), Vector2(-16, -12), Vector2(-22, -16)], c.lightened(0.35))   # brillo
	return n
