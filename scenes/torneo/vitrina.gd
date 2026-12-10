extends Control
## Vitrina: las copas de cada región (con su nivel), la Copa Nacional, torres ganadas y desbloqueos.

func _ready():
	var escs := Partida.stages()
	Estilo.fondo(self, escs[0].texture if not escs.is_empty() else null, 0.3)
	Estilo.cinta(self, "★  VITRINA DE TROFEOS", 40, 440, 28)
	var estante := Estilo.panel(Vector2(56, 84), Vector2(1040, 330), Estilo.ORO_OSCURO)
	add_child(estante)
	var todos := Partida.fighters()
	var nombres := {}
	for f in todos:
		nombres[f.id] = f.get("completo", f.name)
	for i in Partida.ORDEN_REGIONES.size():
		var r: String = Partida.ORDEN_REGIONES[i]
		var c: Dictionary = Partida.copa(r)
		var x := 90.0 + i * 163
		Estilo.copa(estante, Vector2(x, 110), r, c.nivel, 0.95)
		estante.add_child(Estilo.etiqueta(Partida.REGIONES[r].nombre.to_upper(), 14, Vector2(x - 80, 180), Vector2(160, 20)))
		estante.add_child(Estilo.etiqueta(Partida.NIVELES[c.nivel] if c.nivel > 0 else "—", 13, Vector2(x - 80, 200), Vector2(160, 18),
			Estilo.METAL[c.nivel].lightened(0.3) if c.nivel > 0 else Color(1, 1, 1, 0.4)))
		if c.veces > 0:
			estante.add_child(Estilo.etiqueta("×%d" % c.veces, 12, Vector2(x - 80, 218), Vector2(160, 16), Color(1, 1, 1, 0.6)))
			var quienes: Array = c.luchadores.map(func(id): return nombres.get(id, id).trim_prefix("El ").trim_prefix("La "))
			var l := Estilo.etiqueta(", ".join(quienes.slice(0, 3)), 11, Vector2(x - 78, 236), Vector2(156, 46), Color(1, 1, 1, 0.55))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			estante.add_child(l)
	var nac: Dictionary = Partida.copa("nacional")
	Estilo.copa(self, Vector2(160, 500), "nacional", nac.nivel, 1.2)
	var txt_nac: String = "COPA NACIONAL: " + (Partida.NIVELES[nac.nivel] + " (×%d)" % nac.veces if nac.nivel > 0 else ("¡DESTRABADA! Jugala en Torneo" if Partida.nacional_destrabada() else "ganá las 6 regionales"))
	add_child(Estilo.etiqueta(txt_nac, 20, Vector2(240, 440), Vector2(820, 30), Estilo.ORO, HORIZONTAL_ALIGNMENT_LEFT))
	var reg: int = Partida.ORDEN_REGIONES.filter(func(r): return Partida.copa(r).nivel > 0).size()
	var lineas := [
		"Copas regionales: %d de 6" % reg,
		"Torres ganadas: %d de %d   ·   %s" % [Partida.torres_ganadas.size(), todos.size(), "Escenario secreto ★" if Partida.secreto_destrabado() else "5 para el escenario secreto"],
		"Trajes alternativos para todos ★" if Partida.traje_dorado() else "Copa Nacional: trajes alternativos para todos",
	]
	add_child(Estilo.etiqueta("\n".join(lineas), 16, Vector2(240, 476), Vector2(820, 90), Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_LEFT))
	add_child(Estilo.etiqueta("ESC / ENTER volver", 13, Vector2(0, 618), Vector2(1152, 20), Color(1, 1, 1, 0.55)))

func _unhandled_input(event: InputEvent):
	if event.is_pressed() and not event.is_echo() and (event.is_action("ui_cancel") or event.is_action("ui_accept")):
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(Partida.MENU_SCENE)
