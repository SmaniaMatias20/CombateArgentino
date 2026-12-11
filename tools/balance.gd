extends SceneTree
## Simulación de balance: la computadora pelea contra sí misma, todos contra todos.
## Uso (sin ventana y a toda velocidad):
##   godot --headless --fixed-fps 60 -s tools/balance.gd -- [desde] [hasta] [salida.csv] [solo_id]
## Pelea los pares de luchadores con índice de par entre "desde" y "hasta" (para repartir en varios procesos).
## Cada par pelea dos veces (cambiando de lado), a 1 round, con la IA a dificultad 0,6 de los dos lados.

func _init():
	await process_frame
	var args := OS.get_cmdline_user_args()
	var P = root.get_node("Partida")
	P.opciones.rounds = 0            # 1 round para ganar
	P.opciones.tiempo = 3            # 99 segundos
	var F: Array = P.fighters()
	var pares := []
	var solo: String = args[3] if args.size() > 3 else ""   # opcional: solo los pares de este luchador
	for i in F.size():
		for j in range(i + 1, F.size()):
			if solo == "" or F[i].id == solo or F[j].id == solo:
				pares.append([i, j])
	var desde := int(args[0]) if args.size() > 0 else 0
	var hasta := int(args[1]) if args.size() > 1 else pares.size()
	var salida: String = args[2] if args.size() > 2 else "user://balance.csv"
	var arch := FileAccess.open(salida, FileAccess.WRITE)
	arch.store_line("izq,der,ganador,vida_ganador,segundos")
	var escenario = P.stages()[0].scene
	for k in range(desde, mini(hasta, pares.size())):
		for lado in 2:
			var a: int = pares[k][lado]
			var b: int = pares[k][1 - lado]
			P.modo = P.Modo.CPU
			P.player_scene = F[a].scene
			P.enemy_scene = F[b].scene
			P.stage_scene = escenario
			P.stage_noche = false
			P.dificultad = 0.6
			change_scene_to_file(P.FIGHT_SCENE)
			await process_frame
			await process_frame
			var fs = current_scene
			fs.player.is_player = false
			fs.player.dificultad = 0.6
			fs.frases = {}               # sin frases: más rápido
			fs.sin_congelado = true      # el congelado se mide en tiempo real: acá rompería todo
			Engine.time_scale = 1.0
			var cuadros := 0
			while fs.estado != fs.Estado.FIN_COMBATE and cuadros < 9000:
				await process_frame
				cuadros += 1
			var gana_izq: bool = fs.wins.p1 > fs.wins.cpu
			var ganador = fs.player if gana_izq else fs.enemy
			arch.store_line("%s,%s,%s,%d,%.1f" % [F[a].id, F[b].id, F[a].id if gana_izq else F[b].id,
				ganador.current_health, fs.round_time - fs.time_left])
			arch.flush()
	arch.close()
	quit()
