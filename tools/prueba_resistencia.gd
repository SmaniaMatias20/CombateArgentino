extends SceneTree
## Prueba de resistencia: la computadora pelea contra sí misma y se revisa en cada cuadro que no pase nada raro.
##   godot --headless --fixed-fps 60 -s tools/prueba_resistencia.gd -- [peleas] [semilla]
## Al final imprime cada problema encontrado (con luchadores, escenario y segundo) y un resumen.

var problemas := []
var historia := {}
var ultimo := {}
var P

func anotar(fs, que: String):
	var t: float = fs.round_time - fs.time_left
	var clave := que.get_slice(":", 0)
	for p in problemas:
		if p.clave == clave:
			p.veces += 1
			return
	problemas.append({clave = clave, veces = 1, detalle = "%s  [%s vs %s en %s, round %d, %.1f s]" % [que,
		fs.player.fighter_name, fs.enemy.fighter_name, fs.stage_id(), fs.round_num, t]})

func _init():
	await process_frame
	var args := OS.get_cmdline_user_args()
	var peleas := int(args[0]) if args.size() > 0 else 60
	seed(int(args[1]) if args.size() > 1 else 1)
	P = root.get_node("Partida")
	var F: Array = P.fighters()
	var S: Array = P.stages()
	var modos := [P.Modo.CPU, P.Modo.SUPERVIVENCIA, P.Modo.TORRE, P.Modo.PRACTICA]
	P.clima_elegido = "azar"   # en Contra la PC prueba todos los climas (y sus efectos)
	var hechas := 0
	var cuadros_total := 0
	for n in peleas:
		var modo = modos[n % modos.size()]
		P.opciones.rounds = 1
		P.opciones.tiempo = [0, 1, 3][n % 3]          # 30, 45 y 99 segundos
		if modo == P.Modo.TORRE:
			P.nueva_torre(randi() % F.size())
			P.torre_piso = randi() % P.torre_rivales.size()
			P.preparar_piso()
		elif modo == P.Modo.SUPERVIVENCIA:
			P.nueva_supervivencia(randi() % F.size())
			P.superv_vencidos = randi() % 8
			P.superv_vida = randi_range(20, 100)
		else:
			P.modo = modo
			P.player_scene = F[randi() % F.size()].scene
			P.enemy_scene = F[randi() % F.size()].scene
			P.stage_scene = S[randi() % S.size()].scene
			P.dificultad = randf_range(0.2, 1.0)
		change_scene_to_file(P.FIGHT_SCENE)
		await process_frame
		await process_frame
		var fs = current_scene
		fs.frases = {}
		fs.player.is_player = false
		fs.player.dificultad = randf_range(0.2, 1.0)
		var limite := 60 * (60 if modo == P.Modo.PRACTICA else 400)   # práctica: 60 s; el resto: hasta 400 s (3 rounds largos + desempate)
		if modo == P.Modo.PRACTICA:
			fs.enemy.modo_practica = ""
		var quieto := {}
		var lento := 0
		var pegados := 0
		var c := 0
		while c < limite:
			await process_frame
			c += 1
			if fs.estado == fs.Estado.FIN_COMBATE:
				break
			for f in [fs.player, fs.enemy]:
				if f.current_health < 0 or f.current_health > f.max_health:
					anotar(fs, "vida fuera de rango: %d de %d" % [f.current_health, f.max_health])
				if absf(f.global_position.x) > 575:
					anotar(fs, "luchador fuera de la pantalla: x=%d" % f.global_position.x)
				if not f.is_on_floor() and f.velocity.y > 2500:
					anotar(fs, "luchador cayendo sin piso: y=%d" % f.global_position.y)
				var hid: int = f.get_instance_id()
				var h: Array = historia.get(hid, [])
				h.append("%s%d%s%s%s" % [f.sprite.animation.substr(0, 3), f.sprite.frame, "A" if f.is_attacking else "", "S" if f.en_super else "", "" if f.is_physics_processing() else "P"])
				if h.size() > 40: h.pop_front()
				historia[hid] = h
				if fs.estado == fs.Estado.PELEA:
					# trabado: el estado sigue activo y la animación no avanza (mismo cuadro) durante 4 s
					var cuadro := "%s%d" % [f.sprite.animation, f.sprite.frame]
					for k in ["is_attacking", "derribado", "en_super"]:
						var id := "%s%s" % [f.get_instance_id(), k]
						var igual: bool = ultimo.get(id, "") == cuadro
						ultimo[id] = cuadro
						quieto[id] = quieto.get(id, 0) + 1 if f.get(k) and igual else 0
						if quieto[id] == 60 * 4:
							anotar(fs, "trabado en %s más de 4 s: anim %s cuadro %d %s, especial '%s', lanzando %s, embestida %.2f, can_act %s, piso %s" % [k,
								f.sprite.animation, f.sprite.frame, "andando" if f.sprite.is_playing() else "QUIETA", f.en_especial, f.lanzando,
								f.embestida_t, f.can_act, f.is_on_floor()])
					if f.stun > 3.0:
						anotar(fs, "aturdido demasiado: %.1f s" % f.stun)
			if fs.estado == fs.Estado.PELEA and Engine.time_scale < 0.99 and not fs.congelado:
				lento += 1
				if lento == 90:
					anotar(fs, "cámara lenta más de 1,5 s en plena pelea (time_scale %.2f)" % Engine.time_scale)
			else:
				lento = 0
			var dx: float = absf(fs.player.global_position.x - fs.enemy.global_position.x)
			if fs.estado == fs.Estado.PELEA and dx < 35 and fs.player.is_on_floor() and fs.enemy.is_on_floor():
				pegados += 1
				if pegados == 45:
					anotar(fs, "luchadores superpuestos en el piso más de 0,75 s")
			else:
				pegados = 0
		cuadros_total += c
		if modo != P.Modo.PRACTICA and fs.estado != fs.Estado.FIN_COMBATE:
			anotar(fs, "la pelea no terminó en %d s (estado %s, reloj %.0f)" % [limite / 60, fs.Estado.keys()[fs.estado], fs.time_left])
		fs.set_fighters_active(false)
		for i in 30: await process_frame   # un congelado de golpe recién empezado dura unos cuadros
		if Engine.time_scale != 1.0:
			anotar(fs, "al terminar quedó time_scale = %.2f" % Engine.time_scale)
		hechas += 1
	print("\n===== PRUEBA DE RESISTENCIA: %d peleas, %.0f minutos de juego =====" % [hechas, cuadros_total / 3600.0])
	if problemas.is_empty():
		print("Sin problemas.")
	for p in problemas:
		print("× %d  %s" % [p.veces, p.detalle])
	quit()
