extends Node2D
## Clima de la pelea: lluvia, tormenta (lluvia fuerte con relámpagos), nieve, granizo o viento con polvo.
## Algunos escenarios tienen su clima fijo; en los demás a veces llueve o graniza al azar.
## En Contra la PC y Versus se puede elegir (Partida.clima_elegido). Los efectos en la pelea están en
## base_fighter.gd (piso mojado, nieve), lanzable.gd (viento) y fight_scene.gd (granizo).

## Clima de cada escenario según su región: [clima, probabilidad] en orden; si no sale ninguno, "sol".
## Los que tienen un solo clima con probabilidad 1 siempre lo tienen.
const POR_ESCENARIO := {
	# selva misionera: llueve casi siempre, y fuerte
	"iguazu": [["tormenta", 0.6], ["lluvia", 0.4]],
	# Patagonia: nieve y frío
	"bariloche": [["nieve", 1.0]],
	"perito_moreno": [["ventisca", 0.5], ["nieve", 0.5]],
	"ushuaia": [["nieve", 0.6], ["ventisca", 0.3]],      # el fin del mundo
	"malvinas": [["viento", 0.45], ["llovizna", 0.25]],  # Atlántico Sur: viento y llovizna
	# costa atlántica: viento del mar y llovizna
	"mar_del_plata": [["llovizna", 0.5], ["lluvia", 0.15]],
	# noroeste y oeste: seco, con viento y polvo
	"purmamarca": [["viento", 0.7]],
	"talampaya": [["viento", 0.8]],
	"salta": [["viento", 0.2], ["lluvia", 0.1]],
	"tucuman": [["lluvia", 0.15], ["tormenta", 0.05]],   # el jardín de la república: sol y alguna lluvia
	"mendoza": [["viento", 0.3]],          # zonda
	"san_juan": [["viento", 0.35]],        # zonda
	"santiago": [["viento", 0.2]],         # calor seco
	"catamarca": [["viento", 0.35]],       # seco, con viento
	"chubut": [["viento", 0.5], ["llovizna", 0.1]],   # viento patagónico
	"neuquen": [["viento", 0.35], ["nieve", 0.15]],
	"san_luis": [["viento", 0.15], ["lluvia", 0.1]],
	"lujan": [["lluvia", 0.2], ["llovizna", 0.1]],
	"congreso": [["lluvia", 0.2], ["tormenta", 0.08]],
	"cabildo": [["llovizna", 0.25], ["lluvia", 0.1]],   # el 25 de mayo llovía
	"recoleta": [["llovizna", 0.2], ["tormenta", 0.1]],
	"polvorilla": [["viento", 0.45], ["nieve", 0.1]],   # puna a 4.220 m
	"humahuaca": [["viento", 0.4]],
	"cedron": [["lluvia", 0.2], ["tormenta", 0.05]],
	"colon": [["lluvia", 0.2], ["llovizna", 0.1]],
	"la_plata": [["lluvia", 0.2], ["tormenta", 0.08]],
	"playa_bristol": [["viento", 0.3], ["llovizna", 0.1]],
	"la_pampa": [["viento", 0.45]],        # llanura ventosa
	# Córdoba: famosa por el granizo
	"cordoba": [["granizo", 0.35], ["tormenta", 0.15]],
	# litoral: húmedo, tormentas
	"chaco": [["tormenta", 0.2], ["lluvia", 0.15]],
	"formosa": [["lluvia", 0.25], ["tormenta", 0.15]],   # húmedo y caluroso
	"corrientes": [["tormenta", 0.2], ["lluvia", 0.15]],
	"rosario": [["lluvia", 0.3], ["tormenta", 0.15]],
	"entre_rios": [["lluvia", 0.3], ["tormenta", 0.1]],
	# Buenos Aires: a veces llueve (sudestada)
	"obelisco": [["lluvia", 0.2], ["tormenta", 0.08], ["llovizna", 0.1]],
	"caminito": [["lluvia", 0.2], ["llovizna", 0.1]],
	"casa_rosada": [["lluvia", 0.2], ["tormenta", 0.08]],
	"bombonera": [["lluvia", 0.25], ["tormenta", 0.1]],
	"villa_31": [["lluvia", 0.2], ["tormenta", 0.08]],
	# bajo techo: siempre seco
	"boliche": [], "hospital": [], "estacion": [], "retiro": [],
}

const ANCHO := 1500.0
const ARRIBA := -380.0          # desde dónde cae, respecto del centro de la cámara

var tipo := "sol"
var camara: Camera2D
var piso_y := 0.0
var salpicadura: CPUParticles2D
var flash: ColorRect
var proximo_rayo := 0.0

func preparar(escenario: String, cam: Camera2D):
	camara = cam
	var forzado := Partida.clima_forzado()
	if forzado != "":
		tipo = forzado
		return
	var r := randf()
	for op in POR_ESCENARIO.get(escenario, []):
		if r < op[1]:
			tipo = op[0]
			break
		r -= op[1]

func _ready():
	z_index = 45     # delante de los luchadores
	if camara:
		global_position = camara.global_position
	match tipo:
		"llovizna": lluvia(240, Color(0.86, 0.88, 0.94), 0.55)
		"lluvia": lluvia(380, Color(0.78, 0.82, 0.92))
		"tormenta":
			lluvia(700, Color(0.6, 0.63, 0.76))
			rayos()
		"nieve": nieve()
		"ventisca": nieve(true)
		"granizo": granizo()
		"viento": viento()

# ---------- texturas hechas a mano (no hace falta ningún archivo) ----------

func textura_gota(alto: int, color: Color, ancho := 2) -> ImageTexture:
	var img := Image.create(ancho, alto, false, Image.FORMAT_RGBA8)
	for y in alto:
		var c := color
		c.a = color.a * (y + 1) / float(alto)   # más transparente arriba: parece estela
		for x in ancho:
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func textura_bolita(radio: int, color: Color) -> ImageTexture:
	var lado := radio * 2
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	for y in lado:
		for x in lado:
			var d := Vector2(x + 0.5 - radio, y + 0.5 - radio).length() / radio
			if d <= 1.0:
				var c := color
				c.a = color.a * clampf((1.0 - d) * 2.5, 0, 1)
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func particulas(cantidad: int, vida: float, tex: Texture2D) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = cantidad
	p.lifetime = vida
	p.texture = tex
	p.preprocess = vida     # que arranque ya lloviendo, no vacío
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(ANCHO / 2, 10)
	p.position = Vector2(0, ARRIBA)
	p.gravity = Vector2.ZERO
	add_child(p)
	return p

func oscurecer(color: Color):
	var cm := CanvasModulate.new()
	cm.color = color
	add_child(cm)

## El piso: lo toma de los luchadores cuando ya están parados.
func _process(delta):
	if salpicadura and piso_y == 0.0:
		var f = get_parent().get("player")
		if f and f.is_on_floor():
			piso_y = f.global_position.y
			salpicadura.global_position.y = piso_y - 4
			salpicadura.emitting = true
	if flash:
		proximo_rayo -= delta
		if proximo_rayo <= 0:
			proximo_rayo = randf_range(4.0, 10.0)
			relampago()

# ---------- climas ----------

func lluvia(cantidad: int, tinte: Color, opacidad := 0.8):
	oscurecer(tinte)
	var p := particulas(cantidad, 0.75, textura_gota(30, Color(0.9, 0.94, 1.0, opacidad), 3))
	p.direction = Vector2(0.18, 1)
	p.spread = 3
	p.initial_velocity_min = 1150
	p.initial_velocity_max = 1350
	p.particle_flag_align_y = true
	# salpicaduras en el piso
	salpicadura = CPUParticles2D.new()
	salpicadura.emitting = false
	salpicadura.amount = cantidad / 3
	salpicadura.lifetime = 0.22
	salpicadura.texture = textura_bolita(2, Color(0.85, 0.9, 1.0, 0.7))
	salpicadura.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	salpicadura.emission_rect_extents = Vector2(ANCHO / 2, 2)
	salpicadura.direction = Vector2(0, -1)
	salpicadura.spread = 55
	salpicadura.initial_velocity_min = 60
	salpicadura.initial_velocity_max = 140
	salpicadura.gravity = Vector2(0, 700)
	salpicadura.scale_amount_min = 0.6
	salpicadura.scale_amount_max = 1.2
	add_child(salpicadura)

func rayos():
	var capa := CanvasLayer.new()
	capa.layer = 5     # arriba de la pelea, abajo del HUD
	add_child(capa)
	flash = ColorRect.new()
	flash.color = Color(0.9, 0.93, 1.0, 0)
	flash.size = Vector2(1152, 648)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(flash)
	proximo_rayo = randf_range(2.0, 5.0)

func relampago():
	var t := create_tween()
	t.tween_property(flash, "color:a", 0.55, 0.04)
	t.tween_property(flash, "color:a", 0.0, 0.08)
	t.tween_interval(0.07)
	t.tween_property(flash, "color:a", 0.35, 0.03)
	t.tween_property(flash, "color:a", 0.0, 0.35)

## Ventisca: más copos, más rápido y de costado.
func nieve(fuerte := false):
	oscurecer(Color(0.82, 0.86, 0.95) if fuerte else Color(0.9, 0.93, 1.0))
	var p := particulas(520 if fuerte else 260, 3.0 if fuerte else 7.0, textura_bolita(3, Color(1, 1, 1, 0.95)))
	p.direction = Vector2(0.9, 1) if fuerte else Vector2(0.15, 1)
	p.spread = 15 if fuerte else 25
	p.initial_velocity_min = 220 if fuerte else 55
	p.initial_velocity_max = 340 if fuerte else 110
	if fuerte:
		p.emission_rect_extents.x = ANCHO   # viene de costado: que cubra también la izquierda
		p.position.x = -ANCHO / 2
	p.gravity = Vector2(0, 6)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	p.tangential_accel_min = -8     # que los copos vayan de un lado a otro
	p.tangential_accel_max = 8

func granizo():
	oscurecer(Color(0.72, 0.75, 0.84))
	var p := particulas(260, 0.7, textura_gota(12, Color(0.97, 0.98, 1.0, 1), 5))
	p.particle_flag_align_y = true
	p.direction = Vector2(0.1, 1)
	p.spread = 4
	p.initial_velocity_min = 1000
	p.initial_velocity_max = 1250
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.4
	# rebotan en el piso
	salpicadura = CPUParticles2D.new()
	salpicadura.emitting = false
	salpicadura.amount = 110
	salpicadura.lifetime = 0.45
	salpicadura.texture = textura_bolita(4, Color(0.97, 0.98, 1.0, 1))
	salpicadura.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	salpicadura.emission_rect_extents = Vector2(ANCHO / 2, 2)
	salpicadura.direction = Vector2(0, -1)
	salpicadura.spread = 35
	salpicadura.initial_velocity_min = 120
	salpicadura.initial_velocity_max = 260
	salpicadura.gravity = Vector2(0, 1400)
	salpicadura.scale_amount_min = 0.5
	salpicadura.scale_amount_max = 1.0
	add_child(salpicadura)

func viento():
	oscurecer(Color(1.0, 0.92, 0.82))
	# ráfagas: rayitas claras que cruzan la pantalla
	var r := particulas(90, 1.2, textura_gota(50, Color(1, 0.98, 0.92, 0.75), 3))
	r.emission_rect_extents = Vector2(10, 300)
	r.position = Vector2(-ANCHO / 2, 0)
	r.direction = Vector2(1, 0.04)
	r.spread = 3
	r.initial_velocity_min = 1300
	r.initial_velocity_max = 1700
	r.particle_flag_align_y = true
	# polvo: nubecitas más oscuras que el piso
	var p := particulas(140, 2.2, textura_bolita(7, Color(0.55, 0.36, 0.22, 0.75)))
	p.emission_rect_extents = Vector2(10, 140)
	p.position = Vector2(-ANCHO / 2, 160)
	p.direction = Vector2(1, -0.05)
	p.spread = 10
	p.initial_velocity_min = 600
	p.initial_velocity_max = 900
	p.scale_amount_min = 0.8
	p.scale_amount_max = 3.5
