extends SceneTree
## Lancer :  godot --headless --path . -s tests/run_tests.gd
## (code de sortie 0 si tout passe, 1 sinon)

const Interp = preload("res://scripts/interpreter.gd")
const VM = preload("res://scripts/vm.gd")
const World = preload("res://scripts/world.gd")

const ALL_SYNTAX := ["boucle_while", "conditions", "variables", "arithmetique", "boucle_for", "fonctions", "listes", "dictionnaires"]
const ALL_BUILTINS := ["print", "range", "abs", "min", "max", "int", "str", "len"]

var fails := 0
var passed := 0


func _init() -> void:
	test_cases()
	test_errors()
	test_gating()
	test_levels()
	test_produit()
	test_caisses()
	test_fin_journee()
	test_tenues()
	test_deplacer()
	test_pas_de_bousculade()
	test_hs()
	test_reflexion()
	test_tuto()
	test_noms_inconnus()
	test_mur()
	test_plan()
	test_debug_couloirs()
	print("")
	print("=== %d tests réussis, %d échecs ===" % [passed, fails])
	quit(1 if fails > 0 else 0)


func ok(cond: bool, name: String, detail: String = "") -> void:
	if cond:
		passed += 1
	else:
		fails += 1
		print("ÉCHEC : %s %s" % [name, detail])


# ---------- 1. comparaison avec CPython ----------

func run_program(src: String) -> Dictionary:
	var res := Interp.compile(src, ALL_SYNTAX, [], ALL_BUILTINS)
	if not res.ok:
		return {"error": "Ligne %d : %s" % [res.line, res.msg], "out": []}
	var vm := VM.new(res.code, null, ALL_BUILTINS)
	vm.budget = 100000000
	var guard := 0
	while not vm.done and vm.error.is_empty() and guard < 100:
		vm.step()
		guard += 1
	if not vm.error.is_empty():
		return {"error": "Ligne %d : %s" % [vm.error.line, vm.error.msg], "out": vm.printed}
	return {"error": "", "out": vm.printed}


func test_cases() -> void:
	var dir := DirAccess.open("res://tests/cases")
	var names: Array = []
	for f in dir.get_files():
		if f.ends_with(".py"):
			names.append(f.trim_suffix(".py"))
	names.sort()
	for name in names:
		var src := FileAccess.get_file_as_string("res://tests/cases/%s.py" % name)
		var expected := FileAccess.get_file_as_string("res://tests/cases/%s.out" % name)
		var r := run_program(src)
		var got_text := ""
		for line in r.out:
			got_text += str(line) + "\n"
		if r.error != "":
			ok(false, "CPython/" + name, "erreur : " + r.error + " (après %d lignes de sortie)" % r.out.size())
			continue
		if got_text == expected:
			ok(true, "CPython/" + name)
		else:
			var gl := got_text.split("\n")
			var el := expected.split("\n")
			var bad := 0
			while bad < mini(gl.size(), el.size()) and gl[bad] == el[bad]:
				bad += 1
			var g := gl[bad] if bad < gl.size() else "(rien)"
			var e := el[bad] if bad < el.size() else "(rien)"
			ok(false, "CPython/" + name, "ligne de sortie %d : obtenu « %s », attendu « %s »" % [bad + 1, g, e])
	print("%d programmes comparés à CPython" % names.size())


# ---------- 2. erreurs d'exécution et de syntaxe ----------

func expect_error(name: String, src: String, line: int, fragment: String) -> void:
	var r := run_program(src)
	var msg: String = r.error
	ok(msg.begins_with("Ligne %d" % line) and msg.contains(fragment), "erreur/" + name,
		"obtenu « %s », attendu ligne %d contenant « %s »" % [msg, line, fragment])


func test_errors() -> void:
	expect_error("div0", "x = 1\ny = 0\nprint(x // y)\n", 3, "ZeroDivisionError")
	expect_error("div0_float", "print(1 / 0)\n", 1, "ZeroDivisionError")
	expect_error("mod0", "print(5 % 0)\n", 1, "ZeroDivisionError")
	expect_error("nom_inconnu", "a = 1\nprint(b)\n", 2, "NameError")
	expect_error("parentheses_oubliees", "t = [1]\nn = len\n", 2, "il manque les parenthèses après « len »")
	expect_error("parentheses_oubliees_def", "def f():\n    return 1\nx = f\n", 3, "écris f().")
	expect_error("parentheses_oubliees_args", "def f(a, b):\n    return a\nprint(f)\n", 3, "écris f(a, b).")
	expect_error("argument_sans_parentheses", "print 3\n", 1, "Écris print(3).")
	expect_error("argument_sans_parentheses_appel", "t = [1]\nprint len(t)\n", 2, "Écris print(len(t)).")
	expect_error("argument_sans_parentheses_texte", "print \"bonjour\"\n", 1, "Écris print(\"bonjour\").")
	expect_error("type", "print(\"a\" + 1)\n", 1, "TypeError")
	expect_error("comparaison_types", "print(\"a\" < 1)\n", 1, "TypeError")
	expect_error("import", "x = 1\nimport math\n", 2, "pas disponible")
	expect_error("return_hors_def", "x = 1\nreturn x\n", 2, "en dehors d'une fonction")
	expect_error("def_dans_boucle", "while True:\n    def f():\n        pass\n", 2, "tout à gauche")
	expect_error("def_mauvais_nombre", "def f(a, b):\n    return a\nprint(f(1))\n", 3, "attend 2 argument")
	expect_error("recursion_infinie", "def f(n):\n    return f(n + 1)\nprint(f(0))\n", 2, "RecursionError")
	expect_error("locale_hors_fonction", "def f():\n    y = 2\nf()\nprint(y)\n", 4, "NameError")
	expect_error("appel_avant_def", "print(f(1))\ndef f(x):\n    return x\n", 1, "NameError")
	expect_error("cle_absente", "d = {\"a\": 1}\nprint(d[\"b\"])\n", 2, "KeyError")
	expect_error("accolade", "d = {\"a\" 1}\n", 1, "« : »")
	expect_error("in_entier", "print(1 in 5)\n", 1, "TypeError")
	expect_error("indice_hors_liste", "t = [1, 2]\nprint(t[2])\n", 2, "IndexError")
	expect_error("tuple_non_modifiable", "p = (1, 2)\np[0] = 3\n", 2, "ne se modifie pas")
	expect_error("methode_inconnue", "t = []\nt.ajouter(3)\n", 2, "AttributeError")
	expect_error("crochet_non_ferme", "t = [1, 2\n", 1, "crochet")
	expect_error("pop_vide", "t = []\nt.pop()\n", 2, "IndexError")
	expect_error("unpack_trop", "a, b = 1, 2, 3\n", 1, "ValueError")
	expect_error("unpack_pas_tuple", "x = 3\na, b = x\n", 2, "TypeError")
	expect_error("unpack_cible", "a, 3 = 1, 2\n", 1, "noms de variables")
	expect_error("def_nom_materiel", "def print(x):\n    pass\n", 1, "déjà une fonction")
	expect_error("parenthese", "print((1 + 2)\n", 1, "parenthèse")
	expect_error("deux_points", "if 1\n    pass\n", 1, "«")
	expect_error("indentation", "if 1:\npass\n", 2, "bloc indenté")
	expect_error("indentation_incoherente", "if 1:\n        x = 1\n    y = 2\n", 3, "indentation")
	expect_error("tabulation", "if 1:\n\tx = 1\n", 2, "espaces")
	expect_error("break_hors_boucle", "break\n", 1, "boucle")
	expect_error("for_pas_range", "for i in 5:\n    pass\n", 1, "range")
	expect_error("range0", "for i in range(0, 5, 0):\n    pass\n", 1, "ValueError")
	expect_error("affectation_invalide", "3 = x\n", 1, "affecter")
	expect_error("caractere", "x = 3 $ 4\n", 1, "Caractère")
	expect_error("texte_non_termine", "print(\"abc)\n", 1, "Texte non terminé")
	# boucle sans action : pas une erreur, le robot perd son tour (thinking), sans aucun message
	var res := Interp.compile("while True:\n    pass\n", ALL_SYNTAX, [], ALL_BUILTINS)
	var vm := VM.new(res.code, null, ALL_BUILTINS)
	vm.step()
	vm.step()
	ok(vm.error.is_empty() and vm.thinking, "boucle sans action = le robot perd son tour (cerveau), pas une erreur")


# ---------- 3. déblocage progressif ----------

func gate(src: String, syntaxe: Array) -> String:
	var res := Interp.compile(src, syntaxe, ["avancer"], ["print", "range"])
	return "" if res.ok else "Ligne %d : %s" % [res.line, res.msg]


func test_gating() -> void:
	ok(gate("while True:\n    avancer()\n", ["boucle_while"]) == "", "gating/while_ok")
	ok(gate("avancer()\n", []) == "", "gating/appel_ok")
	var ml := gate("t = []\n", ["variables"])
	ok(ml.contains("liste") and ml.contains("plus loin"), "gating/liste_refusee", ml)
	var mf := gate("def f():\n    avancer()\n", ["boucle_while"])
	ok(mf.begins_with("Ligne 1") and mf.contains("def") and mf.contains("plus loin"), "gating/def_refuse", mf)
	ok(gate("def f():\n    avancer()\nf()\n", ["fonctions"]) == "", "gating/def_ok")
	mf = gate("def avancer():\n    pass\n", ["fonctions"])
	ok(mf.contains("déjà une fonction du robot"), "gating/def_nom_materiel", mf)
	var m := gate("while True:\n    avancer()\n", [])
	ok(m.begins_with("Ligne 1") and m.contains("while") and m.contains("plus loin"), "gating/while_refuse", m)
	m = gate("if True:\n    avancer()\n", ["boucle_while"])
	ok(m.begins_with("Ligne 1") and m.contains("if") and m.contains("plus loin"), "gating/if_refuse", m)
	m = gate("x = 3\n", ["boucle_while", "conditions"])
	ok(m.begins_with("Ligne 1") and m.contains("plus loin"), "gating/variable_refusee", m)
	m = gate("while not True:\n    avancer()\n", ["boucle_while"])
	ok(m.contains("not") and m.contains("plus loin"), "gating/not_refuse", m)
	m = gate("while True:\n    avancer()\n    avancer() + 1\n", ["boucle_while"])
	ok(m.begins_with("Ligne 3") and m.contains("plus loin"), "gating/calcul_refuse", m)
	m = gate("for i in range(3):\n    avancer()\n", ["boucle_while", "conditions", "variables", "arithmetique"])
	ok(m.begins_with("Ligne 1") and m.contains("plus loin"), "gating/for_refuse", m)
	m = gate("for i in range(3):\n    avancer()\n", ["boucle_for", "variables"])
	ok(m == "", "gating/for_ok", m)
	m = gate("reculer()\n", [])
	ok(m == "", "gating/fonction inconnue : pas d'erreur avant l'exécution", m)


# ---------- 4. niveaux : la solution de référence doit gagner ----------

func load_level(id: String) -> Dictionary:
	var txt := FileAccess.get_file_as_string("res://levels/%s.json" % id)
	var d = JSON.parse_string(txt)
	return d if d is Dictionary else {}


func compile_all(level: Dictionary, sources: Dictionary) -> Dictionary:
	var compiled := {}
	for id in sources:
		var spec := {}
		for sp in level.get("robots", []):
			if sp.id == id:
				spec = sp
		var lib := ""
		if spec.has("importe"):
			lib = load_level(spec.importe.niveau).solutions[spec.importe.get("robot", id)]
		var res := Interp.compile_robot(level, spec, sources[id], lib)
		if not res.ok:
			print("   (compilation %s) Ligne %d : %s" % [id, res.line, res.msg])
			return {}
		compiled[id] = res.code
	return compiled


func play(level: Dictionary, compiled: Dictionary, seed_value: int) -> World:
	var w := World.new(level, compiled, seed_value)
	var guard := 0
	while w.status == "en_cours" and guard < 1000:
		w.tick()
		guard += 1
	return w


func test_produit() -> void:
	# scène 5 : frotter toutes les cases prend trop de temps (le magasin ouvre) : on perd
	var lv := load_level("tuto_5")
	var c := compile_all(lv, {"robo": "nettoyer()\nfor i in range(9):\n    deplacer(est)\n    nettoyer()\n"})
	var lost := 0
	for s in range(1, 21):
		if play(lv, c, s).status == "defaite":
			lost += 1
	ok(lost == 20, "taches/frotter partout : trop lent", "(%d/20)" % lost)
	# frotter une case propre n'est pas une panne, juste du temps perdu
	var w := World.new(lv, compile_all(lv, {"robo": "nettoyer()\n"}), 1)
	w.tick()
	w.tick()
	ok(not w.robots[0].hs, "taches/case propre : pas de panne")
	# scène 7 : un seul passage ne suffit pas pour les taches tenaces
	var l7 := load_level("tuto_7")
	var c7 := compile_all(l7, {"robo": "for i in range(9):\n    deplacer(est)\n    if sol() == \"sale\":\n        nettoyer()\n"})
	lost = 0
	for s in range(1, 41):
		if play(l7, c7, s).status == "defaite":
			lost += 1
	ok(lost >= 35, "taches tenaces/un seul passage : perd presque toujours", "(%d/40)" % lost)


func test_deplacer() -> void:
	# le robot laveur se déplace dans une direction absolue, sans orientation
	var lv := load_level("tuto_2")
	var w := World.new(lv, compile_all(lv, {"robo": "deplacer(est)\ndeplacer(ouest)\ndeplacer(est)\nnettoyer()\n"}), 1)
	var g := 0
	while w.status == "en_cours" and g < 100:
		w.tick()
		g += 1
	ok(w.status == "victoire", "deplacer/est, ouest, est puis nettoyer", w.status)
	var w2 := World.new(lv, compile_all(lv, {"robo": "deplacer(nord)\n"}), 1)
	w2.tick()
	w2.tick()
	ok(w2.robots[0].hs, "deplacer/vers un rayon : le robot se cogne")
	var bad := Interp.compile("deplacer(\"haut\")\n", lv.syntaxe, lv.api, lv.builtins)
	var w3 := World.new(lv, {"robo": bad.code}, 1)
	w3.tick()
	w3.tick()
	ok(w3.robots[0].hs, "deplacer/direction inconnue : ValueError")
	# fonctions acquises : aller est dans la boîte à outils au niveau de la caméra, on ne la réécrit pas
	var lcam := load_level("camera")
	var zspec: Dictionary = lcam.robots[1]
	var rz := Interp.compile_robot(lcam, zspec, "")
	ok(rz.ok, "acquis/aller fournie par le jeu", str(rz.get("msg", "")))
	var rdef := Interp.compile_robot(lcam, lcam.robots[2], "def aller(i, j):\n    pass\n")
	ok(not rdef.ok and String(rdef.msg).contains("boîte à outils") and int(rdef.line) == int(rdef.nlib) + 1, "acquis/réécrire aller est refusé", str(rdef))
	var t3 := load_level("tuto_3")
	ok(Interp.chars_used(t3.solutions.robo) <= int(t3.memoire), "deplacer/tuto 3 : la solution tient dans la mémoire", str(Interp.chars_used(t3.solutions.robo)))


func test_pas_de_bousculade() -> void:
	# les clients ne se marchent pas dessus (dans le magasin) : on attend que la case se libère
	var lv := load_level("tuto_8")
	var c := compile_all(lv, lv.solutions)
	var ov := 0
	for sd in range(1, 6):
		var w := World.new(lv, c, sd)
		while w.status == "en_cours":
			w.tick()
			var occ := {}
			for cl in w.clients:
				if cl.state != "actif" or int(cl.ry) >= w.sidewalk_y:
					continue
				var p := Vector2i(cl.x, cl.ry)
				if occ.has(p):
					ov += 1
				occ[p] = true
	ok(ov <= 40, "magasin/les clients ne se marchent pas dessus", "%d chevauchements" % ov)


func test_tenues() -> void:
	# tous les personnages sont différents, et ce sont les mêmes à chaque essai
	for id in ["tuto_8", "debug_magasin"]:
		var lv := load_level(id)
		var c := compile_all(lv, lv.solutions)
		var w1 := World.new(lv, c, 1)
		var w2 := World.new(lv, c, 7)
		var seen := {}
		var dup := 0
		var same := true
		var people: Array = w1.clients + w1.passersby
		var people2: Array = w2.clients + w2.passersby
		for k in people.size():
			var t: Dictionary = people[k].tenue
			var key := [t.hs, t.hc, t.tc]
			if seen.has(key):
				dup += 1
			seen[key] = true
			if str(t) != str(people2[k].tenue):
				same = false
		ok(dup == 0 and same, "magasin/%s tenues toutes différentes et stables" % id, "%d doublons" % dup)


func test_fin_journee() -> void:
	# la journée ne finit que quand le dernier client est sorti
	var lv := load_level("tuto_8")
	var c := compile_all(lv, lv.solutions)
	var restes := 0
	for sd in range(1, 11):
		var w := play(lv, c, sd)
		if w.status == "victoire":
			for cl in w.clients:
				if cl.state != "parti":
					restes += 1
	ok(restes == 0, "magasin/fin seulement quand tout le monde est sorti", str(restes))
	# fermeture anticipée des portes (clé « fermeture ») : plus personne n'entre, on finit plus tôt
	var lv2 := lv.duplicate(true)
	lv2.fermeture = 11.0
	var w2 := play(lv2, c, 1)
	ok(w2.status == "victoire" and w2.tick_n < int(lv.duree) and w2.closing_tick() == 95, "magasin/fermeture anticipée", "%s %d %d" % [w2.status, w2.tick_n, w2.closing_tick()])


func test_caisses() -> void:
	# jamais deux clients en même temps sur la même caisse (les autres attendent leur tour)
	var lv := load_level("debug_magasin")
	var c := compile_all(lv, lv.solutions)
	var conflits := 0
	var attente := 0
	var hors := 0
	var zone := 0
	for sd in range(1, 11):
		var w := World.new(lv, c, sd)
		while w.status == "en_cours":
			w.tick()
			var occ := {}
			for cl in w.clients:
				if cl.state == "actif" and cl.stage == "caisse" and (cl.co_state == "vide" or cl.co_state == "paie"):
					if occ.has(cl.lane):
						conflits += 1
					occ[cl.lane] = true
				if cl.state == "actif" and cl.phase == "file":
					attente += 1
				if cl.state == "actif" and cl.stage == "courses" and w.checkout_zone.has(cl.wt) and int(cl.step) > 3:
					zone += 1
				if cl.state == "actif":  # un client ne marche que sur des cases existantes (pas de « vol »)
					for pp in [cl.wf, cl.wt]:
						var kk: String = w.cells.get(pp, "")
						if kk == "" or kk == "mur":
							hors += 1
					if absi(cl.wf.x - cl.wt.x) + absi(cl.wf.y - cl.wt.y) > 1:  # jamais de saut
						hors += 1
	ok(conflits == 0, "caisses/un client à la fois", "(%d conflits)" % conflits)
	ok(hors == 0, "clients/toujours sur le sol (porte, trottoir, magasin), sans saut", "(%d)" % hors)
	ok(zone == 0, "clients/la zone des caisses est réservée à ceux qui ont fini", "(%d)" % zone)
	ok(attente > 0, "caisses/des clients font la queue")


func test_levels() -> void:
	var index: Array = JSON.parse_string(FileAccess.get_file_as_string("res://levels/index.json"))
	# les anciens niveaux de l'entrepôt restent testés (le moteur les fait toujours tourner)
	for i in range(1, 7):
		index.append("entrepot/tuto_%d" % i)
	index.append_array(["entrepot/niveau_01", "entrepot/niveau_02"])
	for id in index:
		var lv := load_level(id)
		ok(not lv.is_empty(), "niveau/" + id + "/lisible")
		if lv.is_empty() or lv.get("debug", false):  # les niveaux de débogage ne se gagnent pas
			continue
		var compiled := compile_all(lv, lv.solutions)
		ok(not compiled.is_empty(), "niveau/%s/solutions compilent" % id)
		if compiled.is_empty():
			continue
		for spec in lv.robots:
			ok(lv.solutions.has(spec.id), "niveau/%s/solution du robot %s" % [id, spec.id])
		var wins := 0
		var first_loss := ""
		for s in range(1, 61):
			var w := play(lv, compiled, s)
			if w.status == "victoire":
				wins += 1
			elif first_loss == "":
				first_loss = "graine %d : %s %s" % [s, w.status, w.message]
		ok(wins == 60, "niveau/%s/solution gagne sur 60 graines" % id, "(%d/60) %s" % [wins, first_loss])
		# le code de départ ne doit jamais produire d'erreur : la partie se termine par victoire ou défaite
		var start_code := {}
		for spec in lv.robots:
			start_code[spec.id] = lv.solutions[spec.id] if spec.has("fige") else spec.get("code_initial", lv.code_initial)
		var start_compiled := compile_all(lv, start_code)
		ok(not start_compiled.is_empty(), "niveau/%s/code de départ compile" % id)
		var start_bad := ""
		for s in range(1, 41):
			var w0 := play(lv, start_compiled, s)
			if w0.status != "victoire" and w0.status != "defaite":
				start_bad = "graine %d : %s %s" % [s, w0.status, w0.message]
				break
		ok(start_bad == "", "niveau/%s/code de départ finit par victoire ou défaite" % id, start_bad)
		# des robots qui ne font rien ne doivent PAS gagner à tous les coups
		var idle := {}
		for spec in lv.robots:
			idle[spec.id] = []
		var idle_wins := 0
		for s in range(1, 61):
			if play(lv, idle, s).status == "victoire":
				idle_wins += 1
		ok(idle_wins < 60, "niveau/%s/ne rien faire ne suffit pas" % id, "(%d/60 victoires sans rien faire)" % idle_wins)
		print("niveau %s : solution %d/60, robots inactifs %d/60" % [id, wins, idle_wins])


## Une erreur ne stoppe pas le jeu : le robot est hors service (HS) et n'arrête plus personne.
func test_hs() -> void:
	var lv := load_level("entrepot/niveau_01")
	# programme qui ne compile pas : code null = HS dès le départ, la partie se joue quand même
	var w := play(lv, {"garde": null}, 5)
	ok(w.robots[0].hs and w.status == "defaite", "hs/code null : robot HS, la partie va à son terme", w.status)
	var wins := 0
	for s in range(1, 41):
		if play(lv, {"garde": null}, s).status == "victoire":
			wins += 1
	ok(wins == 0, "hs/un robot HS n'arrête aucun intrus", "(%d victoires)" % wins)
	# erreur d'exécution : le robot tombe en panne, la partie continue
	var res := Interp.compile("avancer()\ntourner(\"haut\")\n", lv.syntaxe, lv.api, lv.builtins)
	ok(res.ok, "hs/programme à erreur d'exécution compile")
	var w2 := World.new(lv, {"garde": res.code}, 5)
	var guard := 0
	while w2.status == "en_cours" and guard < 1000:
		w2.tick()
		guard += 1
	ok(w2.robots[0].hs and w2.events.size() == 1 and w2.status != "en_cours" and w2.tick_n > 2,
		"hs/erreur d'exécution : robot HS, un événement, la partie continue", "%s tick %d" % [w2.status, w2.tick_n])


## La réflexion est gratuite si elle est légère ; trop longue, elle compte comme une action.
func test_reflexion() -> void:
	var lv1 := load_level("entrepot/niveau_01")
	var lv3 := load_level("entrepot/niveau_02")
	lv3.syntaxe = lv3.syntaxe + ["variables", "arithmetique"]  # pour tester une boucle qui calcule
	# une boucle infinie sans action ne bloque rien, dès le premier niveau (et avec variables ensuite)
	for case in [[lv1, "while True:\n    pass\n"], [lv3, "i = 0\nwhile True:\n    i = i + 1\n"]]:
		var res := Interp.compile(case[1], case[0].syntaxe, case[0].api, case[0].builtins)
		ok(res.ok, "reflexion/compile : " + case[1].substr(0, 12), str(res))
		if not res.ok:
			continue
		var w := World.new(case[0], {"garde": res.code}, 3)
		var seen := false
		var guard := 0
		while w.status == "en_cours" and guard < 1000:
			w.tick()
			seen = seen or w.robots[0].vm.thinking
			guard += 1
		ok(w.status != "en_cours" and w.events.is_empty() and seen, "reflexion/boucle sans action ne bloque pas (cerveau affiché)", w.status)
	# réflexion légère : jamais de cerveau
	var sol := compile_all(lv1, lv1.solutions)
	var w1 := World.new(lv1, sol, 3)
	var never := true
	var g := 0
	while w1.status == "en_cours" and g < 1000:
		w1.tick()
		never = never and not w1.robots[0].vm.thinking
		g += 1
	ok(never, "reflexion/réflexion légère = gratuite, jamais de cerveau")
	# réflexion lourde : le robot avance moins vite qu'un robot qui agit directement
	var light := Interp.compile("while True:\n    avancer()\n", lv3.syntaxe, lv3.api, lv3.builtins)
	var heavy := Interp.compile("while True:\n    i = 0\n    while i < 150:\n        i = i + 1\n    avancer()\n", lv3.syntaxe, lv3.api, lv3.builtins)
	var wl := World.new(lv3, {"garde": light.code}, 3)
	var wh := World.new(lv3, {"garde": heavy.code}, 3)
	for t in 3:
		wl.tick()
		wh.tick()
	ok(wh.robots[0].pos < wl.robots[0].pos, "reflexion/réflexion lourde = moins d'actions", "léger %d, lourd %d" % [wl.robots[0].pos, wh.robots[0].pos])


## Tuto : mémoire en caractères, assommer dans le vide, alternance voleur / pas de voleur.
func test_tuto() -> void:
	var I = Interp
	ok(I.chars_used("avancer()\n") == 9, "tuto/chars simple", str(I.chars_used("avancer()\n")))
	ok(I.chars_used("# commentaire\n\nassommer()  # fin\n") == 10, "tuto/chars commentaires et lignes vides ignorés", str(I.chars_used("# commentaire\n\nassommer()  # fin\n")))
	ok(I.chars_used("x = \"#a\"\n") == 8, "tuto/chars # dans une chaîne compte", str(I.chars_used("x = \"#a\"\n")))
	# tuto 3 : la solution « à la main » tient dans la mémoire
	var t3 := load_level("entrepot/tuto_3")
	ok(I.chars_used(t3.solutions.garde) <= int(t3.memoire), "tuto/3 solution dans la mémoire", str(I.chars_used(t3.solutions.garde)))
	# tuto 4 : 14 fois avancer() ne tient pas, la boucle for tient
	var t4 := load_level("entrepot/tuto_4")
	var by_hand := "avancer()\n".repeat(14) + "assommer()\n"
	ok(I.chars_used(by_hand) > int(t4.memoire), "tuto/4 à la main dépasse la mémoire", str(I.chars_used(by_hand)))
	ok(I.chars_used(t4.solutions.garde) <= int(t4.memoire), "tuto/4 la boucle for tient", str(I.chars_used(t4.solutions.garde)))
	var rej := I.compile(by_hand, t4.syntaxe, t4.api, t4.builtins)
	ok(rej.ok, "tuto/4 syntaxe à la main acceptée par le jeu (la limite est celle de la mémoire)")
	# tuto 5 : trois voleurs figés, à des endroits tirés au hasard ; un balayage aveugle tombe en panne
	var t5 := load_level("entrepot/tuto_5")
	var blind := compile_all(t5, {"garde": "for i in range(9):\n    avancer()\n    assommer()\n"})
	var blind_wins := 0
	var cells_seen := {}
	for sd in range(1, 41):
		var wb := play(t5, blind, sd)
		if wb.status == "victoire":
			blind_wins += 1
		for it in wb.intruders:
			cells_seen[it.x] = true
	ok(blind_wins == 0, "tuto/5 assommer sans regarder ne gagne jamais", "(%d victoires)" % blind_wins)
	ok(cells_seen.size() >= 5, "tuto/5 les voleurs changent de place selon l'attaque", str(cells_seen.keys()))
	var w5 := World.new(t5, {}, 7)
	var xs := w5.intruders.map(func(it): return it.x)
	ok(xs.size() == 3 and xs.size() == {xs[0]: 1, xs[1]: 1, xs[2]: 1}.size(), "tuto/5 trois voleurs sur des cases différentes", str(xs))
	# assommer dans le vide met le robot hors service
	var lv := load_level("entrepot/niveau_01")
	var res := compile_all(lv, {"garde": "assommer()\n"})
	var w := World.new(lv, res, 3)
	w.tick()
	ok(w.robots[0].hs and w.events.size() == 1 and String(w.events[0].msg).contains("personne"), "tuto/assommer dans le vide : robot HS", str(w.events))


## Une fonction inconnue ou pas encore disponible n'échoue qu'à l'exécution de sa ligne.
func test_debug_couloirs() -> void:
	# le second couloir du moteur (niveaux avec "couloir2") : praticable, fermé, séparé du premier
	var lv := load_level("debug_01")
	lv["couloir2"] = true
	lv["longueur"] = 12
	lv["robots"] = [{"id": "garde", "depart": 0, "couloir": 2}]
	var w := World.new(lv, {"garde": []}, 1)
	ok(w.robots[0].ry == World.COR_B, "debug/un robot peut démarrer dans le second couloir")
	ok(w.walkable(0, World.COR_B) and w.walkable(11, World.COR_B) and not w.walkable(12, World.COR_B) and not w.walkable(0, World.COR_B - 1),
		"debug/le second couloir est praticable, fermé et séparé du premier")
	# le niveau de test : un couloir de 4 cases, le voleur de ronde le parcourt en entier
	var lv2 := load_level("debug_01")
	var w2 := World.new(lv2, compile_all(lv2, lv2.solutions), 1)
	var xs := {}
	for _t in 60:
		w2.tick()
		xs[w2.intruders[0].x] = true
	ok(xs.size() == 4 and not w2.intruders[0].loot, "debug/le voleur fait les cent pas sur les 4 cases", str(xs.keys()))


func test_plan() -> void:
	# niveau dessiné en texte : le couloir en L
	var lv := load_level("entrepot/niveau_02")
	var w := World.new(lv, {}, 1)
	var outs := w.windows.map(func(x): return [x.pos, x.out])
	ok(outs == [[Vector2i(6, 0), Vector2i(0, -1)], [Vector2i(0, 7), Vector2i(-1, 0)]], "plan/fenêtres et leur côté extérieur", str(outs))
	ok(w.walkable(1, 7) and w.walkable(6, 1) and not w.walkable(7, 1) and not w.walkable(0, 7) and not w.walkable(7, 7) and not w.walkable(2, 2),
		"plan/cases praticables (couloir) et non praticables (porte verrouillée, fenêtre, mur, dehors)")
	ok(w.robots[0].pos == 1 and w.robots[0].ry == 7, "plan/départ du robot sur une case [x, y]")
	# chaque voleur va voler dans la réserve de sa fenêtre
	var rooms_ok := true
	for sd in range(1, 21):
		var w2 := World.new(lv, {}, sd)
		var guard := 0
		while w2.status == "en_cours" and guard < 400:
			w2.tick()
			guard += 1
		for it in w2.intruders:
			if it.target != Vector2i.ZERO:
				var expect_right: bool = it.side == 0  # fenêtre du nord -> réserve de droite (x 8-9)
				if (it.target.x >= 8) != expect_right:
					rooms_ok = false
	ok(rooms_ok, "plan/chaque voleur vole dans la réserve la plus proche de sa fenêtre")
	ok(World.new(load_level("entrepot/niveau_01"), {}, 1).windows.size() == 2, "plan/niveau 1 : deux fenêtres")
	# portes : le voleur crochète pendant `crochetage` ticks, devant la porte ; ensuite elle reste ouverte
	var lv1 := load_level("entrepot/niveau_01")
	var w3 := World.new(lv1, {}, 4)
	var start := -1
	var opened := -1
	var door := Vector2i.ZERO
	var guard2 := 0
	while w3.status == "en_cours" and guard2 < 400:
		w3.tick()
		guard2 += 1
		for it in w3.intruders:
			if it.phase == "crochete" and start < 0:
				start = w3.tick_n
				door = it.path[0]
		if start >= 0 and opened < 0 and w3.doors[door].state == "ouverte":
			opened = w3.tick_n
	ok(start > 0 and opened - start == int(lv1.crochetage), "porte/le crochetage dure %d ticks" % int(lv1.crochetage), "%d -> %d" % [start, opened])
	ok(opened > 0 and w3.walkable(door.x, door.y) and w3._look({"pos": door.x, "ry": door.y + 1, "dir": Vector2i(0, -1)}, Vector2i(0, -1)) != "mur",
		"porte/une fois crochetée, la porte reste ouverte (le robot peut passer)")
	# assommé pendant qu'il crochète : la porte reste verrouillée
	var sol1 := compile_all(lv1, lv1.solutions)
	var caught_picking := 0
	var stuck := 0
	for sd in range(1, 41):
		var w5 := World.new(lv1, sol1, sd)
		var g5 := 0
		while w5.status == "en_cours" and g5 < 400:
			w5.tick()
			g5 += 1
		for it in w5.intruders:
			if it.state == "arrete" and it.phase == "crochete":
				caught_picking += 1
		for d in w5.doors:
			if w5.doors[d].state == "crochetage":
				stuck += 1
	ok(caught_picking > 0 and stuck == 0, "porte/voleur assommé en plein crochetage : la porte reste verrouillée", "%d assommés en crochetant, %d portes bloquées" % [caught_picking, stuck])
	var w4 := World.new(lv1, {}, 4)
	ok(not w4.walkable(1, 3) and w4._look({"pos": 1, "ry": 4, "dir": Vector2i(0, -1)}, Vector2i(0, -1)) == "mur", "porte/verrouillée : un mur pour le robot")


func test_mur() -> void:
	var lv := load_level("debug_01")  # couloir de 4 cases, robot en 0 tourné vers l'est
	var w := World.new(lv, compile_all(lv, {"garde": "for i in range(4):\n    avancer()\n"}), 1)
	for _t in 6:
		w.tick()
	ok(w.robots[0].hs and w.events.size() == 1 and String(w.events[0].msg).contains("mur") and w.robots[0].pos == 3,
		"mur/avancer dans un mur met le robot en panne", str(w.events))


func test_noms_inconnus() -> void:
	var lv := load_level("entrepot/tuto_2")
	var typo := compile_all(lv, {"garde": "avancer()\nassomer()\n"})
	ok(not typo.is_empty(), "noms/la faute de frappe compile")
	var w := World.new(lv, typo, 1)
	w.tick()
	ok(not w.robots[0].hs, "noms/pas d'erreur avant d'atteindre la ligne fautive")
	w.tick()
	ok(w.robots[0].hs and w.events.size() == 1 and w.events[0].line == 2 and String(w.events[0].msg).contains("assomer"),
		"noms/erreur à la ligne fautive, au moment de l'exécution", str(w.events))
	# une fonction d'un autre niveau (regarder n'est pas encore disponible au tuto 2)
	var lv2 := load_level("entrepot/tuto_2")
	var early := compile_all(lv2, {"garde": "regarder()\n"})
	var w2 := World.new(lv2, early, 1)
	w2.tick()
	ok(w2.robots[0].hs and String(w2.events[0].msg).contains("pas disponible"), "noms/fonction pas encore disponible : erreur à l'exécution", str(w2.events))
