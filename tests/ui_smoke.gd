extends SceneTree
## Test de fumée de l'interface :  godot --headless --path . -s tests/ui_smoke.gd

func _init() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var fails := 0
	var L1 := _idx(main, "tuto_5")
	var L2 := _idx(main, "tuto_8")
	for i in main.levels.size():
		if main.levels[i].get("debug", false):
			continue
		main.unlock_all = true
		main._select_level(i)
		await process_frame
		if main.modal_kind != "scenario":
			print("ÉCHEC : la fenêtre de scénario devrait s'afficher au début du niveau")
			fails += 1
		main._close_modal()
		# clic sur un robot -> son éditeur s'ouvre
		var rid: String = main.levels[i].robots[0].id
		main._open_editor(rid)
		if not main.editor_panel.visible or main.open_robot != rid:
			print("ÉCHEC : l'éditeur ne s'ouvre pas")
			fails += 1
		for sp in main.levels[i].robots:  # tous les robots que le joueur programme dans ce niveau
			if not main.fixed.get(sp.id, false):
				main.editors[sp.id].text = main.levels[i].solutions[sp.id]
		main._on_run()
		var guard := 0
		while main.running and guard < 5000:
			main._process(0.1)
			guard += 1
		await process_frame
		var st: String = main.world.status
		print("%s : %s (%s)" % [main.levels[i].id, st, main.world.message])
		if main.modal_kind != "resultat":
			print("ÉCHEC : la fenêtre de résultat devrait s'ouvrir en fin de partie")
			fails += 1
		# après une victoire suivie d'un autre niveau : pas de bouton « Fermer », on passe à la suite
		var has_close := false
		for c in main.modal_box.get_children():
			if c is Button and c.text == "Fermer":
				has_close = true
		if st == "victoire" and bool(main.result_info.get("next", false)) and has_close:
			print("ÉCHEC : après une victoire, la fenêtre ne doit pas proposer « Fermer »")
			fails += 1
		main._close_modal()
		if st != "victoire":
			fails += 1
	# anciennes attaques : numérotées 1, 2, 3 ; rejouer l'attaque 1 donne la même chose, sans valider
	main.attacks.clear()
	main._select_level(L2)
	main._close_modal()
	main.editors["robo"].text = main.levels[L2].solutions["robo"]
	var traces: Array = []
	for r in 2:
		if r == 1:
			main._on_attack_chosen(1)  # id 1 = attaque n° 1
		main._on_run()
		var w1 = main.world
		var g := 0
		while main.running and g < 5000:
			main._process(0.1)
			g += 1
		traces.append([w1.tick_n, w1.status, w1.mecontentement, w1.clients.map(func(cl): return cl.spawn)])
	print("rejeu identique : ", traces[0] == traces[1], " ", traces[0])
	if traces[0] != traces[1]:
		fails += 1
	if main._level_attacks().size() != 1 or not main.run_replay:
		print("ÉCHEC : le rejeu ne doit pas créer de nouvelle attaque")
		fails += 1
	# un rejeu ne valide pas le niveau
	main.unlocked = L2 + 1
	main._select_level(L2)
	main._close_modal()
	main.editors["robo"].text = main.levels[L2].solutions["robo"]
	main._on_run()
	main._on_attack_chosen(1)
	main.attack_choice = 0
	main._stop()
	var u0: int = main.unlocked
	main._on_run()
	var g2 := 0
	while main.running and g2 < 2000:
		main._process(0.1)
		g2 += 1
	if main.unlocked != u0 or not main.run_replay:
		print("ÉCHEC : un rejeu ne doit pas débloquer de niveau")
		fails += 1
	# la vitesse met en pause tant qu'on n'a pas choisi
	main.speed_menu.about_to_popup.emit()
	if not main.sim_paused:
		print("ÉCHEC : le choix de vitesse devrait mettre en pause")
		fails += 1
	main.speed_menu.popup_hide.emit()
	if main.sim_paused:
		fails += 1
	# vrai clic de souris sur le robot dans l'entrepôt
	main._select_level(0)
	main._close_modal()
	main._close_editor()
	await process_frame
	var lay: Dictionary = main.view._layout()
	var pos: Vector2 = main.view._robot_center(lay, main.world.robots[0])
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	main.view._gui_input(ev)
	print("clic sur le robot -> éditeur ouvert : ", main.editor_panel.visible)
	if not main.editor_panel.visible:
		fails += 1
	# erreur de syntaxe : l'éditeur du robot fautif s'ouvre et la ligne est signalée
	main._select_level(0)
	main._close_modal()
	main._close_editor()
	main.editors["robo"].text = "x = 1\nfor i in range(3):\n    avancer()\n"
	main._on_run()
	print("éditeur ouvert après erreur : ", main.editor_panel.visible, " (attendu : false)")
	print("console : ", main.console.get_parsed_text().strip_edges().split("\n")[-1])
	if not main.running or not main.world.robots[0].hs:
		print("ÉCHEC : une erreur de syntaxe doit rendre le robot HS sans arrêter le jeu")
		fails += 1
	if main.editor_panel.visible or main.out_panel.visible or not main.out_badge.visible:
		print("ÉCHEC : une erreur n'ouvre ni l'éditeur ni les sorties (seulement la pastille)")
		fails += 1
	# print : n'ouvre pas les sorties, seule la pastille compte
	main._select_level(L1)
	main._close_modal()
	main.editors["robo"].text = "while True:\n    print(1)\n    deplacer(est)\n"
	main._on_run()
	for i in 5:
		main._process(0.2)
	print("sorties ouvertes : ", main.out_panel.visible, " pastille : ", main.out_badge_label.text)
	if main.out_panel.visible or not main.out_badge.visible or main.out_count < 1:
		print("ÉCHEC : print doit seulement compter sur la pastille")
		fails += 1
	main._set_out(true)
	if main.out_badge.visible:
		fails += 1
	# menu central : recommencer, aide, menu principal
	for k in ["menu", "aide", "principal", "scenario"]:
		main._show_modal(k)
		if not main.modal.visible or main.modal_kind != k:
			print("ÉCHEC : fenêtre ", k)
			fails += 1
	main._show_modal("principal")
	main._select_level(0)
	if main.modal_kind != "scenario":
		fails += 1
	main._on_run()
	main._process(0.5)
	main._restart_level()
	if main.modal.visible or main.running or main.world.tick_n != 0:
		print("ÉCHEC : recommencer le niveau")
		fails += 1
	quit(fails)


func _idx(main, id: String) -> int:
	for i in main.levels.size():
		if main.levels[i].id == id:
			return i
	return 0
