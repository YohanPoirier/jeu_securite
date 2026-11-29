extends RefCounted
## Le monde d'un niveau : un entrepôt dessiné sur une grille, un ou plusieurs robots, des voleurs.
## Un voleur arrive de l'extérieur par une fenêtre, la force, entre, va vers l'objet le plus proche
## (sur une étagère), le prend, puis essaie de ressortir par la fenêtre la plus proche.
## Simulation par ticks, déterministe pour une graine.
##
## La grille (`cells`) associe à chaque case (x, y) son type : couloir, sol (d'une salle), seuil
## (passage entre deux pièces), étagere, mur ou fenetre. Les cases absentes sont dehors.
## Elle vient soit d'un plan dessiné en texte dans le niveau (`plan`), soit, pour les niveaux
## « couloir droit », de la longueur et du nombre de salles : le couloir est alors la rangée y = 0
## (x de 0 à longueur - 1), les fenêtres en x = -1 et x = longueur, et les salles de part et d'autre
## (y = ±1 : seuil, ±2 : sol, ±3 : étagères). Par habitude, la coordonnée verticale s'appelle `ry`.
##
## Ordre d'un tick : 1) chaque robot exécute son programme (dans l'ordre de la liste)
##                   2) les voleurs avancent  3) interceptions.
## Un voleur est arrêté s'il est dans le couloir avec un robot sur sa case, ou s'ils se sont croisés.
## Un voleur qui ressort avec un objet fait perdre la partie.

const VM = preload("res://scripts/vm.gd")
const PyOps = preload("res://scripts/pyops.gd")

const API_ARITY := {
	"avancer": 0, "tourner": 1, "attendre": 1,
	"regarder": 0, "assommer": 0,
}

const API_DOC := {
	"avancer": "avancer() : avance d'une case dans la direction où tu regardes (1 tick)",
	"tourner": "tourner(direction) : te tourne vers nord, sud, est ou ouest (1 tick)",
	"attendre": "attendre(n) : ne fait rien pendant n ticks",
	"regarder": "regarder() : décrit la case devant toi : \"mur\", \"voleur\" ou \"rien\" (instantané)",
	"assommer": "assommer() : assomme le voleur qui est sur la case devant toi (1 tick). Attention : s'il n'y a personne, ton robot tombe en panne !",
}

var level: Dictionary
var length := 6
var robots: Array = []
var intruders: Array = []
var tick_n := 0
var status := "en_cours"  # en_cours | victoire | defaite
var events: Array = []  # robots tombés en panne (HS) pendant un tick : {id, nom, line, msg}
var message := ""
var seed_used := 0
var rng := RandomNumberGenerator.new()
var taken: Dictionary = {}  # étagères déjà vidées : case de l'étagère -> true
var cells: Dictionary = {}  # Vector2i -> "couloir" | "sol" | "seuil" | "porte" | "etagere" | "mur" | "fenetre"
var doors: Dictionary = {}  # portes des salles : case -> {state : fermee | crochetage | ouverte}
var lock_ticks := 20  # durée du crochetage d'une porte (ticks)
var shelves: Array = []  # cases des étagères, dans un ordre fixe
var windows: Array = []  # {pos, out (vers l'extérieur), state : ferme | force, forced : déjà forcée}
var bounds := Rect2i()  # rectangle qui contient toutes les cases de l'entrepôt
var _reserved: Dictionary = {}
const WALK := ["couloir", "sol", "seuil"]  # cases où l'on marche (robots et voleurs)
const DIRS := {"nord": Vector2i(0, -1), "sud": Vector2i(0, 1), "est": Vector2i(1, 0), "ouest": Vector2i(-1, 0)}
const START_OUT := 4
const COR_B := 6  # décalage vertical du second couloir (niveaux avec "couloir2")
const STEAL_TICKS := 3  # durée pour prendre l'objet  # les voleurs partent à cette distance en dehors de l'écran


## codes : {id du robot -> code compilé}. Un robot sans code reste immobile ; un code `null`
## (programme qui ne compile pas) met le robot hors service (HS) dès le départ.
func _init(p_level: Dictionary, codes: Dictionary, p_seed: int) -> void:
	level = p_level
	seed_used = p_seed
	rng.seed = p_seed
	if level.has("plan"):
		_build_from_plan(level.plan)
	else:
		var l = level.get("longueur", 6)
		if l is Array:
			length = rng.randi_range(int(l[0]), int(l[1]))
		else:
			length = int(l)
		_build_straight()
	_compute_bounds()
	lock_ticks = int(level.get("crochetage", lock_ticks))
	var cfg: Dictionary = level.get("intrus", {})
	var cnt = cfg.get("nombre", 1)
	var n: int = rng.randi_range(int(cnt[0]), int(cnt[1])) if cnt is Array else int(cnt)
	var ap: Array = cfg.get("apparition", [2, 6])
	var gap := int(cfg.get("ecart", 0))
	var periode := int(cfg.get("periode", 3))
	var forcer := int(cfg.get("forcer", 4))
	for i in n:
		var spawn := rng.randi_range(int(ap[0]), int(ap[1])) + i * gap
		# fenêtre par laquelle il arrive (le tirage est toujours fait : les graines gardent le même sens).
		# « cote » : 1 = la première fenêtre (à gauche du couloir droit), -1 = la seconde ; ou un numéro de fenêtre (« fenetre »).
		var nw := windows.size()
		var win := nw - 1 - rng.randi_range(0, nw - 1)
		if cfg.has("cote"):
			win = 0 if int(cfg["cote"]) == 1 else mini(1, nw - 1)
		if cfg.has("fenetre"):
			win = int(cfg["fenetre"])
		var w: Dictionary = windows[win]
		var p0: Vector2i = w.pos + w.out * (START_OUT - 1)
		var face0 := -int(w.out.x) if w.out.x != 0 else 1
		intruders.append({
			"spawn": spawn, "side": win, "dir": face0, "periode": periode, "t0": 0, "forcer": forcer,
			"x": p0.x, "ry": p0.y, "px": p0.x, "py": p0.y, "pos": p0.x, "prev": p0.x,
			"state": "attente", "phase": "arrivee", "path": [], "loot": false, "target": Vector2i.ZERO,
			"face": face0, "escaped": false, "exit_gate": win, "exit_cell": p0,
			"until": 0, "wf": p0, "wt": p0, "ws": 0,
			"pwf": p0, "pwt": p0, "pws": 0,
		})
	# voleurs « figés » (tuto) : déjà là au départ, immobiles jusqu'à ce qu'on les assomme.
	# "fixes" : cases données ; "fixes_alea" : [nombre, case min, case max] tirées au hasard (toutes différentes).
	var fixed: Array = cfg.get("fixes", []).duplicate()
	if cfg.has("fixes_alea") and not level.get("apercu", false):  # aperçu avant le lancement : les voleurs ne sont pas encore là
		var fa: Array = cfg["fixes_alea"]
		var pool: Array = range(int(fa[1]), int(fa[2]) + 1)
		for _k in mini(int(fa[0]), pool.size()):
			fixed.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	for cx in fixed:
		intruders.append({
			"spawn": 0, "side": 1, "dir": 1, "periode": periode, "t0": 0, "forcer": forcer,
			"x": int(cx), "ry": 0, "px": int(cx), "py": 0, "pos": int(cx), "prev": int(cx),
			"state": "actif", "phase": "fixe", "path": [], "loot": false, "target": Vector2i.ZERO,
			"face": -1, "escaped": false, "exit_gate": 0, "exit_cell": Vector2i.ZERO,
			"until": 1 << 30, "wf": Vector2i(int(cx), 0), "wt": Vector2i(int(cx), 0), "ws": 0,
			"pwf": Vector2i(int(cx), 0), "pwt": Vector2i(int(cx), 0), "pws": 0,
		})
	# voleurs « de ronde » (débogage) : font les cent pas dans le couloir, sans jamais voler, jusqu'à être assommés
	for rd in cfg.get("rondes", []):
		var rx := int(rd.x)
		var rdir := int(rd.get("dir", 1))
		intruders.append({
			"spawn": 0, "side": rdir, "dir": rdir, "periode": int(rd.get("periode", periode)), "t0": 0, "forcer": forcer,
			"x": rx, "ry": 0, "px": rx, "py": 0, "pos": rx, "prev": rx,
			"state": "actif", "phase": "ronde", "path": [], "loot": false, "target": Vector2i.ZERO,
			"face": rdir, "escaped": false, "exit_gate": 0, "exit_cell": Vector2i.ZERO,
			"until": 0, "wf": Vector2i(rx, 0), "wt": Vector2i(rx, 0), "ws": 0,
			"pwf": Vector2i(rx, 0), "pwt": Vector2i(rx, 0), "pws": 0,
		})
	var specs: Array = level.get("robots", [{"id": "robot", "nom": "Robot", "depart": 0}])
	for spec in specs:
		var dep = spec.get("depart", 0)
		var start: int
		var ry0: int
		if dep is Array:  # case [x, y] du plan
			start = int(dep[0])
			ry0 = int(dep[1])
		else:  # case du couloir droit (et, pour les niveaux de test, du second couloir)
			start = clampi(int(dep), 0, length - 1)
			ry0 = COR_B if (has_b() and int(spec.get("couloir", 1)) == 2) else 0
		var code = codes.get(spec.id, [])
		var face: Vector2i = DIRS.get(spec.get("orientation", "est"), Vector2i(1, 0))
		var rb := {"id": spec.id, "nom": spec.get("nom", spec.id), "pos": start, "prev": start, "ry": ry0, "pry": ry0, "dir": face, "vm": null, "hs": code == null, "facing": -1 if face.x < 0 else 1, "stun": false}
		var vm := VM.new(code if code != null else [], self, level.get("builtins", []))
		vm.robot_ref = rb
		vm.budget = int(level.get("reflexion", 200))
		vm.api = level.get("api", [])
		rb.vm = vm
		robots.append(rb)


# ---------- API fournie aux programmes ----------

func has_api(name: String) -> bool:
	return API_ARITY.has(name)


func call_api(name: String, args: Array, rb: Dictionary):
	if args.size() != API_ARITY[name]:
		return PyOps.err("TypeError : %s() attend %d argument(s), pas %d." % [name, API_ARITY[name], args.size()])
	match name:
		"avancer":
			var to := Vector2i(rb.pos + rb.dir.x, rb.ry + rb.dir.y)
			if not walkable(to.x, to.y):
				return PyOps.err("avancer() : il y a un mur devant toi, le robot s'est cogné ! Vérifie avec regarder() avant d'avancer.")
			rb.pos = to.x
			rb.ry = to.y
			return {"value": null, "cost": 1}
		"tourner":
			if typeof(args[0]) != TYPE_STRING or not DIRS.has(args[0]):
				return PyOps.err("ValueError : tourner(direction) attend nord, sud, est ou ouest.")
			rb.dir = DIRS[args[0]]
			if rb.dir.x != 0:
				rb.facing = rb.dir.x  # pour le dessin : le robot garde sa dernière orientation gauche/droite
			return {"value": null, "cost": 1}
		"attendre":
			if typeof(args[0]) != TYPE_INT or args[0] < 0:
				return PyOps.err("ValueError : attendre(n) attend un nombre entier positif ou nul.")
			return {"value": null, "cost": args[0]}
		"regarder":
			return {"value": _look(rb), "cost": 0}
		"assommer":
			var front := Vector2i(rb.pos + rb.dir.x, rb.ry + rb.dir.y)
			var someone := false
			for it in intruders:
				if it.state == "actif" and it.x == front.x and it.ry == front.y:
					someone = true
			if not someone:
				return PyOps.err("assommer() : il n'y a personne devant toi ! Regarde d'abord avec regarder().")
			rb.stun = true  # résolu à la fin du tick, sur la situation du début du tick (case devant le robot)
			return {"value": null, "cost": 1}
	return PyOps.err("Fonction inconnue : %s" % name)


# ---------- simulation ----------

## Les salles d'un couloir droit : colonne de départ (case du couloir) et largeur.
func rooms() -> Array:
	var n := clampi(int(level.get("salles", (length + 1) / 3)), 1, maxi(1, (length + 1) / 3))
	var free := length - (n - 1)
	var base := free / n
	var extra := free % n
	var out: Array = []
	var c := 0
	for i in n:
		var w := base + (1 if i < extra else 0)
		out.append({"c0": c, "w": w})
		c += w + 1
	return out


## Grille d'un couloir droit : couloir en y = 0, salles au nord et au sud, fenêtres aux deux bouts.
func _build_straight() -> void:
	for r in rooms():
		for sgn in [-1, 1]:
			cells[Vector2i(r.c0, sgn)] = "seuil"
			for j in r.w:
				cells[Vector2i(r.c0 + j, 2 * sgn)] = "sol"
				cells[Vector2i(r.c0 + j, 3 * sgn)] = "etagere"
	for x in length:
		cells[Vector2i(x, 0)] = "couloir"
	for x in range(-1, length + 1):
		for y in range(-4, 5):
			if not cells.has(Vector2i(x, y)):
				cells[Vector2i(x, y)] = "mur"
	if has_b():  # second couloir, fermé, sous l'entrepôt (niveaux de test)
		for x in range(-1, length + 1):
			for y in [COR_B - 1, COR_B, COR_B + 1]:
				cells[Vector2i(x, y)] = "couloir" if (y == COR_B and x >= 0 and x < length) else "mur"
	for e in [[Vector2i(-1, 0), Vector2i(-1, 0)], [Vector2i(length, 0), Vector2i(1, 0)]]:
		cells[e[0]] = "fenetre"
		windows.append({"pos": e[0], "out": e[1], "state": "ferme", "forced": false})
	# étagères : d'abord celles du nord puis du sud, salle par salle (ordre fixe pour les tirages)
	for r in rooms():
		for j in r.w:
			for sgn in [-1, 1]:
				shelves.append(Vector2i(r.c0 + j, 3 * sgn))


## Grille dessinée en texte : une chaîne par rangée.
## #  mur        .  couloir     ,  sol d'une salle     _  seuil (passage)
## E  étagère    F  fenêtre     P  porte verrouillée (le voleur la crochète, puis elle reste ouverte)
## (espace) dehors
func _build_from_plan(rows: Array) -> void:
	var kinds := {"#": "mur", ".": "couloir", ",": "sol", "_": "seuil", "E": "etagere", "F": "fenetre", "P": "porte"}
	length = 0
	for y in rows.size():
		var row: String = rows[y]
		length = maxi(length, row.length())
		for x in row.length():
			var ch := row[x]
			if kinds.has(ch):
				cells[Vector2i(x, y)] = kinds[ch]
				if ch == "E":
					shelves.append(Vector2i(x, y))
				if ch == "P":
					doors[Vector2i(x, y)] = {"state": "fermee"}
	for y in rows.size():
		for x in String(rows[y]).length():
			if String(rows[y])[x] == "F":
				var p := Vector2i(x, y)
				var out := Vector2i.ZERO
				for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					if not cells.has(p + d):
						out = d
				windows.append({"pos": p, "out": out, "state": "ferme", "forced": false})


func _compute_bounds() -> void:
	var first := true
	for c in cells:
		if first:
			bounds = Rect2i(c, Vector2i.ONE)
			first = false
		else:
			bounds = bounds.expand(c).merge(Rect2i(c, Vector2i.ONE))


func window_at(p: Vector2i) -> int:
	for i in windows.size():
		if windows[i].pos == p:
			return i
	return -1


## Parcours en largeur, depuis `start` : distances et prédécesseurs. Ce sont les voleurs qui cherchent
## leur chemin : ils passent par les portes, même verrouillées (ils savent les crocheter).
func _bfs(start: Vector2i) -> Dictionary:
	var dist := {start: 0}
	var prev := {}
	var queue: Array = [start]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not dist.has(n) and (walkable(n.x, n.y) or doors.has(n)):
				dist[n] = dist[c] + 1
				prev[n] = c
				queue.append(n)
	return {"dist": dist, "prev": prev}


## Chemin (sans la case de départ) jusqu'à `goal`, d'après un parcours en largeur.
func _path_from(bfs: Dictionary, goal: Vector2i) -> Array:
	var out: Array = []
	var c := goal
	while bfs.prev.has(c):
		out.push_front(c)
		c = bfs.prev[c]
	return out


## L'objet disponible le plus proche (en nombre de pas) : {shelf, stand} (case devant l'étagère).
func _nearest_item(from: Vector2i) -> Dictionary:
	var bfs := _bfs(from)
	var best := {}
	var best_len := 1 << 30
	var ties := 0
	for item in shelves:
		if taken.has(item) or _reserved.has(item):
			continue
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var stand: Vector2i = item + d
			if not bfs.dist.has(stand):
				continue
			var dl: int = bfs.dist[stand]
			if dl < best_len:
				best_len = dl
				best = {"shelf": item, "stand": stand, "bfs": bfs}
				ties = 1
			elif dl == best_len:
				ties += 1
				if rng.randi_range(1, ties) == 1:  # départage au hasard (déterministe : graine)
					best = {"shelf": item, "stand": stand, "bfs": bfs}
			break  # une seule case devant chaque étagère
	return best


## Chemin de sortie : jusqu'à la fenêtre la plus proche (à égalité : celle par laquelle il est entré),
## puis sur la fenêtre et dehors. Renvoie le numéro de la fenêtre choisie.
func _path_out(it: Dictionary) -> int:
	var bfs := _bfs(Vector2i(it.x, it.ry))
	var best := -1
	var best_len := 1 << 30
	for i in windows.size():
		var inside: Vector2i = windows[i].pos - windows[i].out
		if not bfs.dist.has(inside):
			continue
		var dl: int = bfs.dist[inside]
		if dl < best_len or (dl == best_len and i == it.side):
			best_len = dl
			best = i
	if best < 0:
		best = it.side
	var w: Dictionary = windows[best]
	it.path = _path_from(bfs, w.pos - w.out)
	it.path.append(w.pos)
	it.path.append(w.pos + w.out)
	it.exit_cell = w.pos + w.out
	return best


func _gate_index(it: Dictionary) -> int:
	return it.side


## Cases praticables par les robots (et par les voleurs, à l'intérieur) : couloir, sol des salles et seuils.
func has_b() -> bool:
	return bool(level.get("couloir2", false))


func walkable(x: int, ry: int) -> bool:
	var p := Vector2i(x, ry)
	if doors.has(p):
		return doors[p].state == "ouverte"  # une porte verrouillée bloque le robot comme un mur
	return WALK.has(cells.get(p, ""))


## Ce que voit un robot : la lampe n'éclaire que la case devant lui (un voleur sur sa propre case
## est dans son dos). Ce qui n'est pas praticable est un mur.
func _look(rb: Dictionary) -> String:
	var cell := Vector2i(rb.pos + rb.dir.x, rb.ry + rb.dir.y)
	for it in intruders:
		if it.state == "actif" and it.x == cell.x and it.ry == cell.y:
			return "voleur"
	if not walkable(cell.x, cell.y):
		return "mur"
	return "rien"


## Début d'une activité du voleur : une marche vers la case `to` (durée = periode ticks, animée en
## continu par l'affichage) ou une pause sur place (to = case actuelle, durée `duration`).
func _start(it: Dictionary, to: Vector2i, duration: int) -> void:
	it.pwf = it.wf
	it.pwt = it.wt
	it.pws = it.ws
	it.wf = Vector2i(it.x, it.ry)
	it.wt = to
	it.ws = tick_n
	it.until = tick_n + duration
	if to.x != it.x:
		it.face = 1 if to.x > it.x else -1


func _walk(it: Dictionary, to: Vector2i) -> void:
	_start(it, to, it.periode)


func _pause(it: Dictionary, duration: int) -> void:
	_start(it, Vector2i(it.x, it.ry), duration)


## Fin de l'activité en cours : arrivée sur la case visée, puis décision de la suite.
## Une fenêtre est une case du mur ; le voleur la force depuis la case juste dehors.
func _finish(it: Dictionary) -> void:
	var arrived: bool = it.wt != Vector2i(it.x, it.ry)
	if arrived:
		it.x = it.wt.x
		it.ry = it.wt.y
		it.pos = it.x
	var here := Vector2i(it.x, it.ry)
	var w: Dictionary = windows[it.side] if it.side < windows.size() else {}
	match it.phase:
		"arrivee":
			if here == w.pos + w.out:
				it.phase = "force"  # il force la fenêtre, depuis l'extérieur
				w.state = "force"
				_pause(it, it.forcer)
			else:
				_walk(it, here - w.out)
		"force":
			w.state = "ferme"
			w.forced = true
			it.phase = "fenetre"
			_walk(it, w.pos)  # sur la fenêtre
		"fenetre":
			it.phase = "entree"
			_walk(it, w.pos - w.out)  # à l'intérieur
		"entree":
			var found := _nearest_item(here)
			if found.is_empty():  # plus rien à voler : il repart
				it.exit_gate = _path_out(it)
				it.phase = "fuite"
				_continue_out(it)
				return
			it.target = found.shelf
			_reserved[found.shelf] = true
			it.path = _path_from(found.bfs, found.stand)
			it.phase = "va"
			_go_on(it)
		"va":
			_go_on(it)
		"crochete":
			var dp: Vector2i = it.path[0]
			doors[dp].state = "ouverte"
			it.phase = "va"
			_go_on(it)
		"vol":
			taken[it.target] = true
			it.loot = true
			it.exit_gate = _path_out(it)
			it.phase = "fuite"
			_continue_out(it)
		"force_sortie":
			windows[it.exit_gate].state = "ferme"
			windows[it.exit_gate].forced = true
			it.phase = "fuite"
			_walk(it, it.path.pop_front())
		"ronde":
			if not walkable(it.x + it.dir, it.ry):
				it.dir = -it.dir
			_walk(it, Vector2i(it.x + it.dir, it.ry))
		"fuite":
			if here == it.exit_cell:
				it.escaped = true  # jugé après les coups de matraque du même tick
			else:
				_continue_out(it)


## Suite du trajet vers l'étagère : vol une fois arrivé ; une porte verrouillée sur le chemin se
## crochète d'abord (le voleur reste devant, dans le couloir, pendant `lock_ticks` ticks).
func _go_on(it: Dictionary) -> void:
	if it.path.is_empty():
		it.phase = "vol"
		_pause(it, STEAL_TICKS)
		return
	var nxt: Vector2i = it.path[0]
	if doors.has(nxt) and doors[nxt].state != "ouverte":
		it.phase = "crochete"
		doors[nxt].state = "crochetage"
		_pause(it, lock_ticks)
		return
	_walk(it, it.path.pop_front())


## Suite de la fuite : si la prochaine case est une fenêtre encore intacte, il la force d'abord ;
## une fenêtre déjà forcée se franchit sans délai.
func _continue_out(it: Dictionary) -> void:
	var nxt: Vector2i = it.path[0]
	var g := window_at(nxt)
	if g >= 0 and not windows[g].forced:
		it.exit_gate = g
		it.phase = "force_sortie"
		windows[g].state = "force"
		_pause(it, it.forcer)
		return
	_walk(it, it.path.pop_front())


func tick() -> void:
	if status != "en_cours":
		return
	tick_n += 1
	for rb in robots:
		rb.prev = rb.pos
		rb.pry = rb.ry
		rb.stun = false
	for rb in robots:
		if rb.hs:
			continue
		var vm = rb.vm
		vm.step()
		if not vm.error.is_empty():
			# une erreur ne stoppe pas la partie : ce robot-là est simplement hors service
			rb.hs = true
			events.append({"id": rb.id, "nom": rb.nom, "line": vm.error.line, "msg": vm.error.msg})
	if level.get("panne_defaite", false):
		for rb in robots:
			if rb.hs:
				status = "defaite"
				message = "Ton robot est tombé en panne : regarde l'erreur dans les sorties."
				return
	var all_caught := true
	for it in intruders:
		it.px = it.x
		it.py = it.ry
		it.prev = it.x
		if it.state == "attente" and tick_n >= it.spawn:
			it.state = "actif"
			it.t0 = tick_n
			it.ws = tick_n
			it.pws = tick_n
			var w0: Dictionary = windows[it.side]
			_walk(it, Vector2i(it.x, it.ry) - w0.out)
		elif it.state == "actif" and tick_n >= it.until:
			_finish(it)
		# à mi-chemin de son pas, le voleur compte déjà comme étant dans la case suivante
		if it.state == "actif" and it.wt != Vector2i(it.x, it.ry) and 2 * (tick_n - it.ws) >= int(it.until - it.ws):
			it.x = it.wt.x
			it.ry = it.wt.y
			it.pos = it.x
	# les coups de matraque : sur les cases surveillées au DÉBUT du tick (le voleur qui vient de bouger est touché quand même)
	for rb in robots:
		if rb.hs or not rb.stun:
			continue
		var cell := Vector2i(rb.prev + rb.dir.x, rb.pry + rb.dir.y)
		for it in intruders:
			if it.state == "actif" and it.px == cell.x and it.py == cell.y:
				it.state = "arrete"
				if it.phase == "crochete" and not it.path.is_empty() and doors.has(it.path[0]):
					doors[it.path[0]].state = "fermee"  # assommé en plein crochetage : la porte reste verrouillée
	for it in intruders:
		if it.state != "arrete":
			if it.escaped:
				status = "defaite"
				message = "Un voleur s'est enfui avec un objet."
				return
			all_caught = false
	var duree := int(level.get("duree", 0))  # durée de la mission (ticks) : 0 = pas de limite
	if all_caught:
		if intruders.is_empty() and tick_n < duree:
			return  # pas de voleur : on laisse passer le temps, le robot ne doit pas tomber en panne
		status = "victoire"
		message = "Tous les intrus ont été arrêtés." if not intruders.is_empty() else "Aucun voleur ce coup-ci : rien à signaler."
	elif duree > 0 and tick_n >= duree:
		status = "defaite"
		message = "Le temps est écoulé : le voleur n'a pas été arrêté."
