extends Node2D
## Globo de diálogo sobre la cabeza de un luchador: aparece con un rebote y escribe el texto letra por letra.
## Se acomoda para no salirse de la pantalla; la colita siempre apunta a la cabeza.

const ANCHO_MAX := 300.0
const LETRAS_POR_SEG := 45.0
const BORDE := Color("141622")

var caja: PanelContainer
var texto: Label
var cola: Polygon2D
var cola_borde: Polygon2D

func _init(frase: String):
	z_index = 60
	caja = PanelContainer.new()
	var est := StyleBoxFlat.new()
	est.bg_color = Color.WHITE
	est.border_color = BORDE
	est.set_border_width_all(4)
	est.set_corner_radius_all(14)
	est.content_margin_left = 14
	est.content_margin_right = 14
	est.content_margin_top = 8
	est.content_margin_bottom = 8
	caja.add_theme_stylebox_override("panel", est)
	texto = Label.new()
	texto.text = frase
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.add_theme_color_override("font_color", BORDE)
	texto.add_theme_font_size_override("font_size", 19)
	texto.visible_ratio = 0.0
	# ancho: el de la frase en una línea, hasta ANCHO_MAX (después baja de renglón)
	var font := texto.get_theme_font("font")
	var w := minf(font.get_string_size(frase, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 4, ANCHO_MAX)
	texto.custom_minimum_size.x = w
	caja.add_child(texto)
	cola_borde = Polygon2D.new()
	cola_borde.color = BORDE
	add_child(cola_borde)
	cola = Polygon2D.new()
	cola.color = Color.WHITE
	add_child(cola)
	add_child(caja)

## cabeza: punto arriba de la cabeza (global). limite_x: medio ancho visible alrededor de centro_x.
func mostrar(cabeza: Vector2, centro_x: float, limite_x: float) -> float:
	global_position = cabeza
	await get_tree().process_frame     # esperar a que el Label calcule su alto
	var tam := caja.get_combined_minimum_size()
	caja.size = tam
	# la caja va centrada arriba de la cabeza, pero sin salirse de la pantalla
	var x := clampf(-tam.x / 2, centro_x - limite_x + 12 - cabeza.x, centro_x + limite_x - 12 - tam.x - cabeza.x)
	caja.position = Vector2(x, -tam.y - 22)
	# colita: de la base de la caja hacia la cabeza
	var bx := clampf(0, x + 24, x + tam.x - 24)
	var base_y := -26.0
	cola_borde.polygon = PackedVector2Array([Vector2(bx - 14, base_y - 2), Vector2(bx + 14, base_y - 2), Vector2(0, 2)])
	cola.polygon = PackedVector2Array([Vector2(bx - 9, base_y - 2), Vector2(bx + 9, base_y - 2), Vector2(0, -5)])
	# aparece con rebote desde la colita y escribe
	scale = Vector2(0.3, 0.3)
	var dur := texto.text.length() / LETRAS_POR_SEG
	var t := create_tween()
	t.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(texto, "visible_ratio", 1.0, dur)
	return 0.22 + dur

## Termina de escribir de una (para saltear).
func completar():
	texto.visible_ratio = 1.0
	scale = Vector2.ONE

func cerrar():
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.15)
	t.tween_callback(queue_free)
