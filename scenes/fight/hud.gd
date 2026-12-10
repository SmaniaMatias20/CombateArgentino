extends CanvasLayer
## Barras de vida, retratos, nombres, reloj, rounds ganados y carteles ("ROUND 1", "K.O.", ...).
## Los gráficos están en assets/ui/hud/ en tamaño real y se agrandan ESCALA veces (filtro de píxel).

const ESCALA := 3
const UI := "res://assets/ui/hud/"
const MARCO := preload(UI + "marco.png")                  # 128x20, relleno adentro desde (4, 4)
const VIDA := preload(UI + "relleno_vida.png")            # 120x12
const DANO := preload(UI + "relleno_dano.png")
const CRITICO := preload(UI + "relleno_critico.png")
const MARCO_RETRATO := preload(UI + "marco_retrato.png")  # 26x26, cara adentro desde (3, 3)
const MARCO_RELOJ := preload(UI + "marco_reloj.png")      # 56x44
const DIGITOS := preload(UI + "digitos_normal_sheet.png")  # 10 dígitos de 18x24
const DIGITOS_URGENTE := preload(UI + "digitos_urgente_sheet.png")

const TOP := 14.0
const BAR_W := 120.0 * ESCALA
const BAR_H := 12.0 * ESCALA

var bars := {}        # lado -> {fill, lag, x, right}
var guardias := {}    # lado -> {fill, x, right}
var supers := {}      # lado -> {fill, etiqueta, tween}
const SUPER_W := 150.0
const SUPER_H := 10.0
const SUPER_COLOR := Color("f2c418")
var names := {}
var wins := {}        # lado -> Array[Panel]
var portraits := {}
var digits: Array[TextureRect] = []
var infinito: Label
var cinta_banner: Control
var combos := {}      # lado -> {label, tween}
var lag_tweens := {}   # lado -> Tween de la franja de daño
var blink: Tween
var banner: Label
var sub_banner: Label

func _ready():
	layer = 10
	make_side("p1", false)
	make_side("cpu", true)
	make_clock()
	# cinta celeste y blanca detrás de los carteles grandes (ROUND 1, K.O....)
	cinta_banner = Control.new()
	add_child(cinta_banner)
	for i in 3:
		var f := ColorRect.new()
		f.color = [Color("74acdf"), Color(1, 1, 1, 0.92), Color("74acdf")][i]
		f.size = Vector2(1400, 30 if i == 1 else 26)
		f.position = Vector2(-124, 226 + [0, 26, 56][i])
		cinta_banner.add_child(f)
	cinta_banner.pivot_offset = Vector2(576, 268)
	cinta_banner.rotation = deg_to_rad(-3)
	cinta_banner.visible = false
	banner = make_label(84, Vector2(0, 214), Vector2(1152, 110))
	banner.add_theme_constant_override("outline_size", 18)
	banner.rotation = deg_to_rad(-3)
	sub_banner = make_label(26, Vector2(0, 336), Vector2(1152, 40))
	banner.visible = false
	sub_banner.visible = false

func tex_rect(tex: Texture2D, pos: Vector2, flip := false) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.size = tex.get_size() * ESCALA
	t.position = pos
	t.flip_h = flip
	return t

func make_side(side: String, right: bool):
	var retrato_w := 26.0 * ESCALA
	var marco_w := 128.0 * ESCALA
	var margin := 12.0
	var rx := 1152 - margin - retrato_w if right else margin
	var mx := rx - 6 - marco_w if right else rx + retrato_w + 6
	var my := TOP + (retrato_w - 20 * ESCALA) / 2

	# retrato
	add_child(tex_rect(MARCO_RETRATO, Vector2(rx, TOP)))
	var cara := TextureRect.new()
	cara.position = Vector2(rx, TOP) + Vector2(3, 3) * ESCALA
	cara.size = Vector2(20, 20) * ESCALA
	cara.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cara.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cara.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	cara.flip_h = right
	add_child(cara)
	portraits[side] = cara

	# barra: marco y, adentro, el daño (que baja despacio) y la vida; cada una recortada por un Control
	add_child(tex_rect(MARCO, Vector2(mx, my)))
	var x := mx + 4 * ESCALA
	var y := my + 4 * ESCALA
	var lag := clip_bar(DANO, x, y, right)
	var fill := clip_bar(VIDA, x, y, right)
	bars[side] = {fill = fill, lag = lag, x = x, right = right}

	# barra de súper: debajo del nombre, del lado de adentro (hacia el reloj)
	var sx := mx + marco_w - SUPER_W if not right else mx
	var sy := my + 20 * ESCALA + 34
	var fondo := Panel.new()
	var est := StyleBoxFlat.new()
	est.bg_color = Color(0.08, 0.09, 0.14, 0.85)
	est.border_color = Color("141622")
	est.set_border_width_all(2)
	est.set_corner_radius_all(3)
	fondo.add_theme_stylebox_override("panel", est)
	fondo.position = Vector2(sx, sy)
	fondo.size = Vector2(SUPER_W, SUPER_H)
	add_child(fondo)
	var relleno := ColorRect.new()
	relleno.color = SUPER_COLOR.darkened(0.25)
	relleno.position = Vector2(sx + 2, sy + 2)
	relleno.size = Vector2(0, SUPER_H - 4)
	add_child(relleno)
	var etiqueta := make_label(14, Vector2(sx - 70 if not right else sx + SUPER_W + 4, sy - 7), Vector2(66, 24))
	etiqueta.text = "SÚPER"
	etiqueta.modulate = SUPER_COLOR
	etiqueta.visible = false
	supers[side] = {fill = relleno, etiqueta = etiqueta, x = sx, right = right, tween = null}
	# guardia: rayita celeste debajo de la súper; solo se ve cuando está gastada
	var g := ColorRect.new()
	g.color = Color(0.55, 0.85, 1.0)
	g.position = Vector2(sx + 2, sy + SUPER_H + 3)
	g.size = Vector2(SUPER_W - 4, 4)
	g.visible = false
	add_child(g)
	guardias[side] = {fill = g, x = sx, right = right}

	var n := make_label(20, Vector2(mx, my + 20 * ESCALA + 2), Vector2(marco_w, 28))
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	names[side] = n

	# puntitos de rounds ganados, abajo del retrato
	var dots: Array[Panel] = []
	for i in 2:
		var d := Panel.new()
		d.size = Vector2(14, 14)
		d.position = Vector2(rx + retrato_w / 2 - 17 + i * 20, TOP + retrato_w + 6)
		add_child(d)
		dots.append(d)
	wins[side] = dots
	set_wins(side, 0)

func clip_bar(tex: Texture2D, x: float, y: float, right: bool) -> Control:
	var clip := Control.new()
	clip.clip_contents = true
	clip.position = Vector2(x, y)
	clip.size = Vector2(BAR_W, BAR_H)
	var t := tex_rect(tex, Vector2.ZERO, right)
	t.name = "tex"
	clip.add_child(t)
	add_child(clip)
	return clip

func make_clock():
	var size := MARCO_RELOJ.get_size() * 2  # escala entera: píxeles parejos
	var pos := Vector2((1152 - size.x) / 2, TOP - 4)
	var marco := tex_rect(MARCO_RELOJ, pos)
	marco.size = size
	add_child(marco)
	var dw := 18.0 * 2
	var dh := 24.0 * 2  # dígitos ×2, igual que el marco: dos dígitos (72x48) entran en el hueco interior (88x64)
	for i in 2:
		var d := TextureRect.new()
		d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		d.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		d.stretch_mode = TextureRect.STRETCH_SCALE
		d.size = Vector2(dw, dh)
		d.position = pos + Vector2(size.x / 2 - dw + i * dw, (size.y - dh) / 2 + 2)
		add_child(d)
		digits.append(d)

func make_label(size: int, pos: Vector2, box: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = box
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", max(4, size / 6))
	add_child(l)
	return l

func set_fighter(side: String, fighter):
	names[side].text = fighter.fighter_name.to_upper()
	# retrato dibujado (assets/ui/retratos/<id>.png); si no hay, la cara recortada del sprite
	var ret := "res://assets/ui/retratos/%s.png" % fighter.scene_file_path.get_file().get_basename()
	portraits[side].texture = load(ret) if ResourceLoader.exists(ret) else face(fighter.sprite.sprite_frames.get_frame_texture("idle", 0))

# Recorta la cabeza del primer cuadro de "quieto".
func face(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	var used := img.get_used_rect()
	var lado := int(used.size.y * 0.3)
	var cabeza := img.get_region(Rect2i(used.position.x, used.position.y, used.size.x, lado)).get_used_rect()
	var cx := used.position.x + cabeza.position.x + cabeza.size.x / 2
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(cx - lado / 2.0, used.position.y - 2, lado, lado)
	return at

func set_health(side: String, current: int, maximum: int, instant := false):
	var b: Dictionary = bars[side]
	var pct := clampf(current / float(maximum), 0, 1)
	var fill: Control = b.fill
	fill.get_node("tex").texture = CRITICO if pct < 0.3 else VIDA
	place(fill, b, BAR_W * pct)
	var lag: Control = b.lag
	if lag_tweens.has(side) and lag_tweens[side].is_valid():
		lag_tweens[side].kill()  # si entra otro golpe, corta la bajada anterior y sigue desde donde quedó
	if instant:
		place(lag, b, BAR_W * pct)
		return
	var t := create_tween()
	lag_tweens[side] = t
	t.tween_interval(0.3)
	t.tween_method(func(w): place(lag, b, w), lag.size.x, BAR_W * pct, 0.5)

# La barra del jugador se vacía hacia la izquierda y la del rival hacia la derecha (hacia los bordes).
func place(clip: Control, b: Dictionary, w: float):
	clip.size.x = w
	var tex: Control = clip.get_node("tex")
	if b.right:
		clip.position.x = b.x + BAR_W - w
		tex.position.x = -(BAR_W - w)
	else:
		clip.position.x = b.x

func set_super(side: String, valor: float, maximo: float):
	var sp: Dictionary = supers[side]
	var w := (SUPER_W - 4) * clampf(valor / maximo, 0, 1)
	var fill: ColorRect = sp.fill
	fill.size.x = w
	if sp.right:
		fill.position.x = sp.x + 2 + (SUPER_W - 4) - w   # la del rival se llena hacia el centro
	var llena := valor >= maximo
	sp.etiqueta.visible = llena
	if llena and sp.tween == null:
		# llena: titila entre dorado y blanco
		var t := create_tween().set_loops()
		t.tween_property(fill, "color", Color.WHITE, 0.25)
		t.tween_property(fill, "color", SUPER_COLOR, 0.25)
		sp.tween = t
	elif not llena and sp.tween != null:
		sp.tween.kill()
		sp.tween = null
		fill.color = SUPER_COLOR.darkened(0.25)

func set_guardia(side: String, valor: float, maximo: float):
	var g: Dictionary = guardias[side]
	var fill: ColorRect = g.fill
	var w := (SUPER_W - 4) * clampf(valor / maximo, 0, 1)
	fill.visible = valor < maximo
	fill.size.x = w
	fill.color = Color(1.0, 0.45, 0.35) if valor < maximo * 0.3 else Color(0.55, 0.85, 1.0)
	if g.right:
		fill.position.x = g.x + 2 + (SUPER_W - 4) - w

## Cartel de la súper: retrato grande que entra de costado, franja dorada y el nombre.
func show_super(side: String, nombre: String, titulo := "¡SÚPER!"):
	var right: bool = side != "p1"
	var raiz := Control.new()
	add_child(raiz)
	var franja := ColorRect.new()
	franja.color = Color(0.95, 0.76, 0.1, 0.9)
	franja.size = Vector2(1400, 150)
	franja.position = Vector2(-120, 250)
	franja.rotation = deg_to_rad(-6)
	raiz.add_child(franja)
	var cara := TextureRect.new()
	cara.texture = portraits[side].texture
	cara.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cara.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cara.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	cara.size = Vector2(250, 250)
	cara.flip_h = right
	var cx := 860.0 if right else 40.0
	cara.position = Vector2(cx + (300 if right else -300), 180)
	raiz.add_child(cara)
	var txt := make_label(64, Vector2(0, 0), Vector2(1152, 80))
	txt.text = titulo
	txt.add_theme_color_override("font_color", Color.WHITE)
	txt.position = Vector2(0, 248)
	txt.reparent(raiz)
	var n := make_label(26, Vector2(0, 0), Vector2(1152, 34))
	n.text = nombre.to_upper()
	n.position = Vector2(0, 322)
	n.reparent(raiz)
	raiz.modulate.a = 0
	var t := create_tween()
	t.tween_property(raiz, "modulate:a", 1.0, 0.08)
	t.parallel().tween_property(cara, "position:x", cx, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.5)
	t.tween_property(raiz, "modulate:a", 0.0, 0.15)
	t.tween_callback(raiz.queue_free)

## "3 GOLPES": del lado del que pega, desde el segundo golpe seguido.
func show_combo(side: String, n: int):
	if n < 2:
		return
	if not combos.has(side):
		var l := make_label(40, Vector2(30 if side == "p1" else 1152 - 330, 160), Vector2(300, 90))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if side == "p1" else HORIZONTAL_ALIGNMENT_RIGHT
		l.add_theme_color_override("font_color", Color("f2c418"))
		combos[side] = {label = l, tween = null}
	var c: Dictionary = combos[side]
	var l: Label = c.label
	l.text = "%d GOLPES" % n
	l.add_theme_font_size_override("font_size", 40 + mini(n, 8) * 3)   # más grande cuanto más largo
	l.pivot_offset = l.size / 2
	l.modulate.a = 1.0
	l.scale = Vector2(1.4, 1.4)
	if c.tween and c.tween.is_valid():
		c.tween.kill()
	var t := create_tween()
	t.tween_property(l, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK)
	t.tween_interval(0.9)
	t.tween_property(l, "modulate:a", 0.0, 0.3)
	c.tween = t

func set_wins(side: String, count: int):
	for i in wins[side].size():
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(7)
		s.set_border_width_all(2)
		s.border_color = Color("141622")
		s.bg_color = Color("f6be00") if i < count else Color(0.15, 0.17, 0.25, 0.9)
		wins[side][i].add_theme_stylebox_override("panel", s)

func set_time(seconds: int):
	for d in digits:
		d.visible = seconds >= 0
	if seconds < 0:   # sin límite
		if infinito == null:
			infinito = make_label(40, digits[0].position - Vector2(4, 6), Vector2(digits[0].size.x * 2 + 8, digits[0].size.y + 8))
			infinito.text = "∞"
			infinito.add_theme_color_override("font_color", Color("f6be00"))
		infinito.visible = true
		return
	if infinito:
		infinito.visible = false
	seconds = clampi(seconds, 0, 99)
	var sheet := DIGITOS_URGENTE if seconds <= 10 else DIGITOS
	for i in 2:
		var n := seconds / 10 if i == 0 else seconds % 10
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(n * 18, 0, 18, 24)
		digits[i].texture = at
	# últimos 10 segundos: los dígitos titilan
	if seconds <= 10 and seconds > 0:
		if blink == null or not blink.is_valid():
			blink = create_tween().set_loops()
			for d in digits:
				blink.parallel().tween_property(d, "modulate:a", 0.35, 0.25)
			blink.chain()
			for d in digits:
				blink.parallel().tween_property(d, "modulate:a", 1.0, 0.25)
	elif blink != null and blink.is_valid():
		blink.kill()
		for d in digits:
			d.modulate.a = 1.0

func show_banner(text: String, sub := "", color := Color.WHITE):
	banner.text = text
	# los carteles largos (ej. "DOÑA EULALIA VS DR. VENTURA") achican la letra para entrar en pantalla
	banner.add_theme_font_size_override("font_size", clampi(roundi(84.0 * 16.0 / maxf(16.0, text.length())), 40, 84))
	banner.modulate = Color.WHITE
	banner.add_theme_color_override("font_color", Color("f5c518") if color == Color.WHITE else color)
	cinta_banner.visible = true
	cinta_banner.scale = Vector2(0.2, 1)
	create_tween().tween_property(cinta_banner, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_CUBIC)
	sub_banner.text = sub
	banner.visible = true
	sub_banner.visible = sub != ""
	banner.pivot_offset = banner.size / 2
	banner.scale = Vector2(1.6, 1.6)
	create_tween().tween_property(banner, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)

func hide_banner():
	cinta_banner.visible = false
	banner.visible = false
	sub_banner.visible = false
