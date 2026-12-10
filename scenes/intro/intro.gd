extends Control
## Presentación: franjas celeste y blanca, el título que cae con golpe, un escenario de fondo y
## una fila de luchadores que entran corriendo de los costados. Cualquier tecla (o toque) sigue al menú.

const ORO := Color("f2c418")
const CELESTE := Color("74acdf")
const CANTIDAD := 7

var listo := false          # ya se puede seguir (terminó lo principal)
var saliendo := false
var cartel: Label
var raiz: Control           # todo lo que se sacude

func _ready():
	var negro := ColorRect.new()
	negro.color = Color.BLACK
	negro.size = Vector2(1152, 648)
	add_child(negro)
	raiz = Control.new()
	add_child(raiz)

	# fondo: un escenario al azar, oscuro, que aparece despacio
	var escs := Partida.stages()
	var fondo := TextureRect.new()
	fondo.texture = escs.pick_random().texture
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fondo.size = Vector2(1152, 648)
	fondo.modulate = Color(0.3, 0.3, 0.4, 0)
	raiz.add_child(fondo)

	# franjas de la bandera: entran desde los costados
	var franjas := []
	for i in 3:
		var f := ColorRect.new()
		f.color = [CELESTE, Color.WHITE, CELESTE][i]
		f.size = Vector2(1152, 56)
		f.position = Vector2(-1152 if i % 2 == 0 else 1152, 96 + i * 56)
		raiz.add_child(f)
		franjas.append(f)

	var t1 := titulo("COMBATE", 96, 92)
	var t2 := titulo("ARGENTINO", 96, 172)
	var sol := Estilo.sol(raiz, Vector2(576, 60), 34)
	sol.modulate.a = 0

	# luchadores: unos cuantos al azar, de distintos tamaños, parados abajo
	var todos := Partida.fighters().duplicate()
	todos.shuffle()
	var elegidos := todos.slice(0, CANTIDAD)
	var sprites := []
	for i in elegidos.size():
		var f: Dictionary = elegidos[i]
		var s := AnimatedSprite2D.new()
		s.sprite_frames = f.frames
		s.scale = f.scale * 0.95
		s.offset = f.offset
		s.play("idle")
		var x := 100.0 + i * (952.0 / (CANTIDAD - 1))
		var desde_izq := i < CANTIDAD / 2.0
		s.flip_h = not desde_izq
		s.position = Vector2(-150 if desde_izq else 1300, 620)
		s.set_meta("x", x)
		raiz.add_child(s)
		sprites.append(s)

	cartel = Label.new()
	cartel.text = "TOCÁ LA PANTALLA" if Tactil.activo() else "APRETÁ CUALQUIER TECLA"
	cartel.size = Vector2(1152, 40)
	cartel.position = Vector2(0, 300)
	cartel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cartel.add_theme_font_size_override("font_size", 26)
	cartel.add_theme_color_override("font_outline_color", Color.BLACK)
	cartel.add_theme_constant_override("outline_size", 6)
	cartel.modulate.a = 0
	add_child(cartel)

	# la secuencia
	var t := create_tween()
	t.tween_interval(0.25)
	for i in 3:
		t.parallel().tween_property(franjas[i], "position:x", 0.0, 0.35).set_delay(i * 0.07).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_callback(golpe_titulo.bind(t1))
	t.tween_interval(0.3)
	t.tween_callback(golpe_titulo.bind(t2))
	t.parallel().tween_property(sol, "modulate:a", 1.0, 0.4)
	t.tween_interval(0.35)
	t.tween_property(fondo, "modulate:a", 1.0, 0.6)
	for i in sprites.size():
		var s: AnimatedSprite2D = sprites[i]
		t.parallel().tween_property(s, "position:x", s.get_meta("x"), 0.45).set_delay(i * 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func(): listo = true)
	t.tween_property(cartel, "modulate:a", 1.0, 0.3)
	# el cartel titila mientras espera
	var b := create_tween().set_loops()
	b.tween_interval(2.6)
	b.tween_property(cartel, "modulate:a", 0.25, 0.5)
	b.tween_property(cartel, "modulate:a", 1.0, 0.5)

func titulo(texto: String, size: int, y: float) -> Label:
	var l := Label.new()
	l.text = texto
	l.size = Vector2(1152, 90)
	l.position = Vector2(0, y)
	l.pivot_offset = l.size / 2
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ORO)
	l.add_theme_color_override("font_outline_color", Color("141622"))
	l.add_theme_constant_override("outline_size", 18)
	l.modulate.a = 0
	raiz.add_child(l)
	return l

## El título cae desde grande y la pantalla se sacude.
func golpe_titulo(l: Label):
	l.scale = Vector2(3, 3)
	var t := create_tween()
	t.tween_property(l, "modulate:a", 1.0, 0.08)
	t.parallel().tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(sacudir)

func sacudir():
	var t := create_tween()
	for i in 6:
		t.tween_property(raiz, "position", Vector2(randf_range(-10, 10), randf_range(-8, 8)) * (1.0 - i / 6.0), 0.03)
	t.tween_property(raiz, "position", Vector2.ZERO, 0.03)

func _input(event: InputEvent):
	var toco: bool = (event is InputEventKey or event is InputEventJoypadButton or event is InputEventScreenTouch \
		or event is InputEventMouseButton or event is InputEventAction) and event.is_pressed()
	if not toco or saliendo:
		return
	get_viewport().set_input_as_handled()
	saliendo = true
	var t := create_tween()
	t.tween_property(self, "modulate", Color.BLACK, 0.25)
	t.tween_callback(func(): get_tree().change_scene_to_file(Partida.MENU_SCENE))
