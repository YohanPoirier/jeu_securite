extends RefCounted
## Curiosités : de petits événements rares, purement décoratifs (un vélo qui passe, un chien qui
## court, un frigo qui clignote…). Ils ne changent rien au jeu : ni la simulation (tirage au sort à
## part), ni ce que voient les robots (`regarder()` ne les voit pas), ni les rejeux. Horloge en temps
## réel (rail_view.ev_t), pour qu'on en voie aussi dans les scènes courtes d'avant l'ouverture.
## Dans le magasin, seulement des choses qui n'occupent pas de case (pas d'obstacle trompeur).

const OUTL := Color(0.10, 0.11, 0.15)
const FIRST := Vector2(25.0, 60.0)  # le premier, après 25 à 60 s
const GAP := Vector2(50.0, 130.0)  # puis un toutes les 50 à 130 s

## id : [poids du tirage, endroit]. Les plus rares ont un petit poids.
const DEFS := {
	"velo": [3.0, "rue"], "tandem": [1.5, "rue"], "chien": [3.0, "rue"], "ballon_pied": [3.0, "rue"],
	"trottinette": [3.0, "rue"], "skate": [2.0, "rue"], "rollers": [2.0, "rue"], "chien_laisse": [3.0, "rue"],
	"chien_pigeons": [2.0, "rue"], "ballon_enfant": [2.0, "rue"], "facteur": [3.0, "rue"], "facteur_chien": [1.0, "rue"],
	"livreur_velo": [2.0, "rue"], "poussette": [3.0, "rue"], "epaules": [2.0, "rue"], "baguette": [3.0, "rue"],
	"balayeur": [2.0, "rue"], "pigeons_dame": [1.5, "rue"], "chat_vitrine": [2.0, "rue"], "baudruche": [2.0, "rue"],
	"ecoliers": [1.0, "rue"], "canards": [0.8, "rue"], "cartons": [1.0, "rue"], "monocycle": [0.7, "rue"],
	"jongleur": [0.7, "rue"], "fanfare": [0.5, "rue"], "robot_livreur": [0.7, "rue"], "python": [0.5, "rue"],
	"frigo": [2.0, "magasin"], "chat_rayon": [1.0, "magasin"], "mouche": [2.0, "magasin"],
	"baille": [2.0, "magasin"], "danse": [2.0, "magasin"],
}
## Vitesse (cases par seconde) et voie sur le trottoir (0 : contre la façade, 0,28 : les passants).
const SPEED := {"velo": 3.2, "tandem": 2.8, "chien": 4.2, "ballon_pied": 1.5, "trottinette": 2.6, "skate": 2.4,
	"rollers": 2.0, "chien_laisse": 1.6, "chien_pigeons": 4.6, "ballon_enfant": 1.9, "facteur": 2.8, "facteur_chien": 4.0,
	"livreur_velo": 3.4, "poussette": 1.1, "epaules": 1.2, "baguette": 1.4, "balayeur": 1.0, "pigeons_dame": 1.0,
	"chat_vitrine": 1.2, "ecoliers": 1.0, "canards": 0.8, "cartons": 0.9, "monocycle": 1.4, "jongleur": 1.0,
	"fanfare": 0.8, "robot_livreur": 0.7, "python": 1.1}
const LANE := {"velo": 0.38, "tandem": 0.38, "chien": 0.34, "trottinette": 0.36, "skate": 0.36, "rollers": 0.34,
	"facteur": 0.38, "facteur_chien": 0.38, "livreur_velo": 0.40, "chien_pigeons": 0.34, "chat_vitrine": -0.72}
## Ceux qui ont un chien : les pigeons s'envolent sur la corniche quand il arrive.
const DOG_EVENTS := ["chien", "chien_pigeons", "chien_laisse", "facteur_chien"]

var v  # la vue (rail_view.gd)
var rng := RandomNumberGenerator.new()
var cur: Dictionary = {}  # l'événement en cours
var next_t := -1.0
var recent: Array = []


func _init(view) -> void:
	v = view
	rng.randomize()


# ---------------------------------------------------------------- tirage

func update() -> void:
	var t: float = v.ev_t
	if next_t < 0.0:
		next_t = t + rng.randf_range(FIRST.x, FIRST.y)
	if not cur.is_empty() and t > float(cur.t0) + float(cur.dur):
		cur = {}
		next_t = t + rng.randf_range(GAP.x, GAP.y)
	if cur.is_empty() and t >= next_t:
		for k in 8:
			if start(_pick()):
				break
		if cur.is_empty():
			next_t = t + 10.0


func _pick() -> String:
	var tot := 0.0
	for id in DEFS:
		if not recent.has(id):
			tot += float(DEFS[id][0])
	var r := rng.randf() * tot
	for id in DEFS:
		if recent.has(id):
			continue
		r -= float(DEFS[id][0])
		if r <= 0.0:
			return id
	return "velo"


## Lance l'événement id (renvoie faux s'il n'a pas de sens ici : pas de caissier libre, pas de client
## dans la file…).
func start(id: String) -> bool:
	var w = v.world
	if w == null or not DEFS.has(id):
		return false
	var e := {"id": id, "t0": v.ev_t, "dir": 1 if rng.randf() < 0.5 else -1, "seed": rng.randi_range(0, 99999)}
	var sx0 := float(w.sidewalk_x.x)
	var sx1 := float(w.sidewalk_x.y)
	var span := sx1 - sx0 + 8.0
	e["x0"] = sx0 - 4.0 if e.dir > 0 else sx1 + 4.0
	e["speed"] = float(SPEED.get(id, 1.3))
	e["dur"] = span / float(e.speed)
	e["stops"] = []
	match id:
		"chien_laisse":  # le chien s'arrête au pied d'un réverbère
			var lamp := _lamp_near((sx0 + sx1) / 2.0 + rng.randf_range(-3.0, 3.0))
			e.stops = [[absf(lamp - 0.8 * float(e.dir) - float(e.x0)), 2.4]]
		"balayeur":
			e.stops = [[span * 0.35, 3.0], [span * 0.62, 2.6]]
		"pigeons_dame":
			e["xc"] = _pigeon_mid()
			e.stops = [[absf(float(e.xc) - 0.9 * float(e.dir) - float(e.x0)), 10.0]]
		"chat_vitrine":
			e.stops = [[span * rng.randf_range(0.4, 0.6), 8.0]]
		"jongleur":  # il s'arrête devant la vitrine, loin de la porte (et de la file qui attend devant)
			var xs := (sx0 + sx1) / 2.0
			for c in w.cells:
				if w.cells[c] == "entree" and absf(xs - float(c.x)) < 5.0:
					xs = minf(float(c.x) + 5.0, sx1 - 2.0)
			if absf(_lamp_near(xs) - xs) < 1.2:  # pas juste devant un réverbère
				xs += 1.6
			e.stops = [[absf(xs - float(e.x0)), 8.0]]
		"baudruche":
			e["dur"] = 7.0
			e["x"] = rng.randf_range(sx0 + 2.0, sx1 - 2.0)
		"frigo":  # deux ou trois portes d'un frigo dont la lumière clignote
			var runs: Array = []
			for c in w.cells:
				if w.cells[c] == "frigo" and w.cells.get(c + Vector2i(1, 0), "") == "frigo":
					runs.append(c)
			if runs.is_empty():
				return false
			var c0: Vector2i = runs[rng.randi_range(0, runs.size() - 1)]
			var cs: Array = [c0, c0 + Vector2i(1, 0)]
			if w.cells.get(c0 + Vector2i(2, 0), "") == "frigo" and rng.randf() < 0.5:
				cs.append(c0 + Vector2i(2, 0))
			e["cells"] = cs
			e["dur"] = 6.0
		"chat_rayon":
			var runs := _shelf_runs()
			if runs.is_empty():
				return false
			var run: Array = runs[rng.randi_range(0, runs.size() - 1)]
			e["run"] = run
			e["dur"] = 30.0
		"mouche":
			if w.robots.is_empty():
				return false
			e["dur"] = 8.0
			e["rb"] = rng.randi_range(0, w.robots.size() - 1)
		"baille":
			var free: Array = []
			for cs in w.cashiers:
				if not _serving(cs.pos):
					free.append(cs.pos)
			if free.is_empty():
				return false
			e["k"] = free[rng.randi_range(0, free.size() - 1)]
			e["dur"] = 3.4
		"danse":
			var cands: Array = []
			for cl in w.clients:  # quelqu'un qui attend son tour, arrêté
				if cl.state == "actif" and cl.get("stage", "") == "file" and (cl.get("path", []) as Array).is_empty():
					cands.append(cl)
			if cands.is_empty():
				return false
			e["cl"] = cands[rng.randi_range(0, cands.size() - 1)]
			e["dur"] = 6.0
	for st in e.stops:
		e.dur = float(e.dur) + float(st[1])
	cur = e
	if DOG_EVENTS.has(id):  # on attend que les pigeons soient revenus de la corniche
		for k in 2:
			var pt: Array = _pigeon_times(k)
			cur.dur = maxf(float(cur.dur), minf(float(pt[1]) + 1.3, float(cur.dur) + 12.0))
	recent.append(id)
	if recent.size() > 6:
		recent.pop_front()
	return true


# ---------------------------------------------------------------- ce que le reste du dessin demande

## Le client cl danse-t-il (en attendant à la caisse) ? 0 à 1.
func dance_of(cl: Dictionary) -> float:
	if cur.is_empty() or cur.id != "danse" or not is_same(cur.cl, cl):
		return 0.0
	var tr: float = v.ev_t - float(cur.t0)
	return clampf(minf(tr, float(cur.dur) - tr) / 0.5, 0.0, 1.0)


## Le caissier de la caisse k bâille-t-il ? 0 à 1 (bras levés, bouche ouverte).
func yawn_of(k: Vector2i) -> float:
	if cur.is_empty() or cur.id != "baille" or cur.k != k:
		return 0.0
	var tr: float = v.ev_t - float(cur.t0)
	return clampf(minf(tr, float(cur.dur) - tr) / 0.7, 0.0, 1.0)


## Position (en cases) de ceux qui passent sur le trottoir : les pigeons s'écartent d'eux.
func walker_xs() -> Array:
	if cur.is_empty() or DEFS[cur.id][1] != "rue" or cur.id == "baudruche" or cur.id == "chat_vitrine":
		return []
	var tr: float = v.ev_t - float(cur.t0)
	var xs: Array = [_pos(tr)[0]]
	if DOG_EVENTS.has(cur.id):
		xs.append(_dog_x(tr))
	return xs


## Ce qui arrive aux pigeons : {} rien de spécial ; {"off": décalage en cases, "flying", "face",
## "perched"} ils se sont envolés sur la corniche (un chien) ; {"x", "face", "hop"} ils vont picorer les
## miettes de la dame, en sautillant.
func pigeon_fx(k: int, x: float) -> Dictionary:
	if cur.is_empty():
		return {}
	var tr: float = v.ev_t - float(cur.t0)
	var dir := float(cur.dir)
	if DOG_EVENTS.has(cur.id):
		var pt: Array = _pigeon_times(k)
		if tr < float(pt[0]):
			return {}
		var perch := _perch(k)
		var fo := clampf((tr - float(pt[0])) / 0.9, 0.0, 1.0)
		var fb := clampf((tr - float(pt[1])) / 1.0, 0.0, 1.0)
		if fb >= 1.0:
			return {}
		if fb > 0.0:  # il redescend
			return {"off": _flight(perch, Vector2.ZERO, fb), "flying": true, "face": dir}
		if fo < 1.0:  # il s'envole (à l'opposé du chien qui arrive)
			return {"off": _flight(Vector2.ZERO, perch, fo), "flying": true, "face": -dir}
		return {"off": perch, "flying": false, "perched": true, "face": dir if k == 0 else -dir}
	if cur.id == "pigeons_dame":
		var st: Array = cur.stops[0]
		var t_arr: float = float(st[0]) / float(cur.speed)
		var t_go: float = t_arr + float(st[1])
		var dest := _crumbs_x() + dir * (-0.35 + 0.7 * k)
		var g_in := clampf((tr - t_arr - 1.0) / 1.6, 0.0, 1.0)
		var g_out := clampf((tr - t_go - 1.0) / 1.8, 0.0, 1.0)
		var g := g_in * (1.0 - g_out)
		if g <= 0.0:
			return {}
		var to_crumbs := signf(dest - x) if dest != x else 1.0
		var moving := (g_in > 0.0 and g_in < 1.0) or (g_out > 0.0 and g_out < 1.0)
		var face := to_crumbs if g_out <= 0.0 else -to_crumbs
		if not moving:  # ils picorent, tournés vers la dame ou vers les miettes
			face = -dir if k == 0 else dir
		return {"x": lerpf(x, dest, g), "face": face, "hop": moving}
	return {}


## Où se pose le pigeon k quand un chien arrive : sur la tête d'un réverbère, derrière le chien
## (décalage en cases depuis sa place au sol).
func _perch(k: int) -> Vector2:
	var x: float = v.pigeon_home(k)
	var dir := float(cur.dir)
	var door := -999
	for c in v.world.cells:
		if v.world.cells[c] == "entree":
			door = c.x
	var lamps: Array = []
	for j in 2:
		var lc := _lamp_near(v.pigeon_home(j) - dir * 1.0)
		if absf(lc - 0.5 - float(door)) <= 1.0:  # (pas de réverbère devant la porte)
			lc -= dir * 5.0
		lamps.append(lc)
	var h0 := 1.10 - 0.06 * k  # hauteur de son sol au-dessus de la base du réverbère, moins 0,15
	if k == 1 and absf(float(lamps[1]) - float(lamps[0])) < 0.1:  # même réverbère : l'un sur la lanterne, l'autre en haut du poteau
		return Vector2(float(lamps[1]) + 0.02 - x, -(h0 - 0.15 + 0.03))
	return Vector2(float(lamps[k]) + 0.25 - x, -(h0 - 0.15))


## Vol d'un pigeon (en cases, décalage depuis sa place au sol) de a à b, en arc.
func _flight(a: Vector2, b: Vector2, f: float) -> Vector2:
	var e := f * f * (3.0 - 2.0 * f)
	return a.lerp(b, e) + Vector2(0, -sin(f * PI) * 0.7)


## Où est le chien (en cases) à l'instant tr.
func _dog_x(tr: float) -> float:
	var x: float = _pos(tr)[0]
	match cur.id:
		"chien_laisse":
			return x + 0.85 * float(cur.dir)
		"facteur_chien":
			return x - (0.95 + 0.25 * sin(tr * 2.3)) * float(cur.dir)
	return x


## [envol, retour] du pigeon k : il s'envole quand le chien arrive à 1,5 case, il revient quand le
## chien est loin (calculé une fois par événement).
func _pigeon_times(k: int) -> Array:
	if not cur.has("_pt"):
		cur["_pt"] = {}
	if cur._pt.has(k):
		return cur._pt[k]
	var x: float = v.pigeon_home(k)
	var dir := float(cur.dir)
	var t_hit := -1.0
	var t_ret := -1.0
	var t := 0.0
	var tmax := float(cur.dur) + 8.0
	while t < tmax:
		var d := dir * (_dog_x(t) - x)  # < 0 : le chien n'est pas encore arrivé
		if t_hit < 0.0 and d > -1.5:
			t_hit = t
		elif t_hit >= 0.0 and t > t_hit + 3.8 and absf(d) > 3.5:
			t_ret = t
			break
		t += 0.05
	if t_hit < 0.0:
		t_hit = 1e9
	if t_ret < 0.0:
		t_ret = t_hit + 3.0
	cur._pt[k] = [t_hit, t_ret]
	return cur._pt[k]


# ---------------------------------------------------------------- dessin

func draw(lay: Dictionary, pass_name: String) -> void:
	if cur.is_empty():
		return
	var tr: float = v.ev_t - float(cur.t0)
	if tr < 0.0 or tr > float(cur.dur):
		return
	var id: String = cur.id
	match pass_name:
		"facade":
			if id == "chat_vitrine":
				_ev_cat_window(lay, tr)
			elif id == "pigeons_dame":
				_crumbs(lay, tr, false)  # (le pain par terre)
		"rue_fond", "rue":
			if DEFS[id][1] == "rue" and id != "baudruche" and id != "chat_vitrine":
				var lane := float(LANE.get(id, 0.16))
				if (lane < 0.28) == (pass_name == "rue_fond"):
					_draw_street(lay, tr)
			if id == "pigeons_dame":
				_extra_pigeons(lay, tr, pass_name)
		"magasin":
			if id == "chat_rayon":
				_ev_cat_shelf(lay, tr)
			elif id == "frigo":
				_ev_fridge(lay, tr)
		"dessus":
			match id:
				"baudruche":
					_ev_balloon(lay, tr)
				"danse":
					_ev_dance_notes(lay, tr)
				"pigeons_dame":
					_extra_pigeons(lay, tr, "dessus")
					_crumbs(lay, tr, true)  # (le pain en l'air)
		"robots":
			if id == "mouche":
				_ev_fly(lay, tr)


## [abscisse en cases, en mouvement ?] de l'acteur principal à l'instant tr.
func _pos(tr: float) -> Array:
	var sp := float(cur.speed)
	var last := 0.0
	var time := tr
	for st in cur.stops:
		var seg := (float(st[0]) - last) / sp
		if time <= seg:
			return [float(cur.x0) + float(cur.dir) * (last + time * sp), true]
		time -= seg
		if time <= float(st[1]):
			return [float(cur.x0) + float(cur.dir) * float(st[0]), false, time]
		time -= float(st[1])
		last = float(st[0])
	return [float(cur.x0) + float(cur.dir) * (last + time * sp), true]


## Pixel des pieds de quelqu'un sur le trottoir (x en cases, voie lane), pour une échelle sc.
func _feet(lay: Dictionary, x: float, lane: float, sc := 1.0) -> Vector2:
	var cell: float = lay.cell
	var c := Vector2(lay.x0 + (lay.ox + x + 0.5) * cell, lay.y0 + (lay.oy + float(v.world.sidewalk_y) + lane + 0.5) * cell + (v.FACADE_H - 1.0) * cell)
	return c + Vector2(0, 0.36 * cell * sc)


func _light() -> Color:
	return v._daylight(v._hour_now())


## Une personne sur le trottoir, dessinée comme les clients (options : _legs, _hand, _rot, _scale,
## _noshadow, _tt…). Renvoie la position de ses pieds (pixels).
func _human(lay: Dictionary, x: float, lane: float, face: float, moving: bool, tn: Dictionary, look: int, opts := {}) -> Vector2:
	var d := {"state": "decor", "x": 0, "ry": 0, "face": face, "cart": false, "look": look, "fache_until": 0, "tenue": tn,
		"wt": Vector2i.ZERO, "wf": Vector2i.ZERO, "pwt": Vector2i.ZERO, "pwf": Vector2i.ZERO, "ws": 0,
		"_vp": Vector2(x, float(v.world.sidewalk_y) + lane), "_moving": moving, "items": 0}
	d.merge(opts, true)
	v.modulate_person = _light()
	v._draw_client(lay, d)
	v.modulate_person = Color.WHITE
	return _feet(lay, x, lane, float(opts.get("_scale", 1.0)))


func _tenue(r: RandomNumberGenerator, over := {}) -> Dictionary:
	var tn := {"hs": r.randi_range(0, 6), "hc": r.randi_range(0, 6), "sk": r.randi_range(0, 5), "ts": r.randi_range(0, 3),
		"tc": r.randi_range(0, 9), "bs": r.randi_range(0, 1), "bc": r.randi_range(0, 5), "ac": [0, 0, 2, 7, 5][r.randi_range(0, 4)]}
	tn.merge(over, true)
	if not v.world.outfit_ok(tn):
		tn.ac = 0
	return tn


func _tf(p: Vector2, u: float, face: float, rot := 0.0) -> void:
	v.draw_set_transform(p, rot, Vector2(face * u, u))


func _reset() -> void:
	v.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _shadow(p: Vector2, u: float, r: float) -> void:
	v.draw_set_transform(p, 0.0, Vector2(1.0, 0.3))
	v.draw_circle(Vector2.ZERO, u * r, Color(0, 0, 0, 0.18))
	_reset()


## Ellipse pleine avec contour (dans le repère courant).
func _ell(c: Vector2, rx: float, ry: float, fill: Color, w := 0.012, rot := 0.0) -> void:
	var pts := PackedVector2Array()
	for k in 20:
		var a := TAU * k / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	v.draw_colored_polygon(pts, fill)
	if w > 0.0:
		pts.append(pts[0])
		v.draw_polyline(pts, OUTL, w, true)


func _cap(a: Vector2, b: Vector2, w: float, fill: Color, ow := 0.012) -> void:  # trait épais aux bouts ronds, cerné
	if ow > 0.0:
		v.draw_line(a, b, OUTL, w + 2.0 * ow)
		v.draw_circle(a, w / 2.0 + ow, OUTL)
		v.draw_circle(b, w / 2.0 + ow, OUTL)
	v.draw_line(a, b, fill, w)
	v.draw_circle(a, w / 2.0, fill)
	v.draw_circle(b, w / 2.0, fill)


## Passage d'un repère à l'autre : point q du repère d'une personne (pieds en o, inclinée de rot,
## tournée vers face) → repère du véhicule (même échelle, sans inclinaison).
func _from_person(q: Vector2, o: Vector2, rot: float, face: float) -> Vector2:
	var m := Vector2(face * q.x, q.y).rotated(rot)
	return o + Vector2(face * m.x, m.y)


func _to_person(p: Vector2, o: Vector2, rot: float, face: float) -> Vector2:
	var d := p - o
	var m := Vector2(face * d.x, d.y).rotated(-rot)
	return Vector2(face * m.x, m.y)


# ---------------------------------------------------------------- sur le trottoir

func _draw_street(lay: Dictionary, tr: float) -> void:
	var id: String = cur.id
	var face := float(cur.dir)
	var u: float = lay.cell
	var r := RandomNumberGenerator.new()
	r.seed = int(cur.seed)
	var pm := _pos(tr)
	var x: float = pm[0]
	var moving: bool = pm[1]
	var lane := float(LANE.get(id, 0.16))
	var L := _light()
	var tt := tr * float(cur.speed) * 0.75  # cadence des pas
	var look := r.randi_range(0, 99)
	match id:
		"velo":
			_cycle(lay, x, lane, face, tr, _tenue(r), look, Color("#e85d4a"), "")
		"facteur":
			_cycle(lay, x, lane, face, tr, _tenue(r, {"tc": 4, "ac": 3, "ts": 0}), look, Color("#f2c230"), "facteur")
		"facteur_chien":  # le facteur pédale vite : un chien le poursuit en aboyant
			_cycle(lay, x, lane, face, tr, _tenue(r, {"tc": 4, "ac": 3, "ts": 0}), look, Color("#f2c230"), "facteur")
			var dpx := _feet(lay, _dog_x(tr), lane - 0.03)
			var col := _dog(dpx, u, face, tr * 1.2, "court", [Color("#d9b27a") * L, Color("#fff4e0") * L, Color("#8a5a2b") * L], 0.8)
			if fposmod(tr, 0.75) < 0.35:  # « ouaf ! »
				var m := col + Vector2(face * u * 0.24, -u * 0.06)
				for k in 3:
					var a := (-0.5 + 0.5 * k) * 0.8
					var d := Vector2(face * cos(a), sin(a))
					v.draw_line(m + d * u * 0.07, m + d * u * 0.15, OUTL, maxf(1.0, u * 0.018))
		"livreur_velo":
			_cycle(lay, x, lane, face, tr, _tenue(r, {"tc": 7, "ac": 0}), look, Color("#3a3f4b"), "cube")
		"tandem":
			_cycle(lay, x, lane, face, tr, _tenue(r), look, Color("#3fb6b0"), "tandem", _tenue(r))
		"chien":
			_dog(_feet(lay, x, lane), u, face, tr, "court", [Color("#c98b4e") * L, Color("#f6e7cc") * L, Color("#8a5a2b") * L], 1.0)
		"chien_pigeons":
			_dog(_feet(lay, x, lane), u, face, tr, "court", [Color("#f2f0ea") * L, Color("#ffffff") * L, Color("#b5824e") * L], 0.95)
		"chien_laisse":
			var stopped := not moving
			var rot := -0.10 * face if moving else 0.0
			var hp := _human(lay, x, lane, face, moving, _tenue(r), look, {"_tt": tt, "_rot": rot, "_hand": Vector2(0.18, -0.40)})
			var col := _dog(_feet(lay, x + 0.85 * face, lane + 0.04), u, face, tr, "renifle" if stopped else "tire",
				[Color("#3a2a1d") * L, Color("#c98b4e") * L, Color("#1f150d") * L], 0.85)
			var hand := hp + Vector2(face * u * 0.18, -u * 0.40).rotated(rot)
			var sag := u * (0.10 if stopped else 0.015)  # la laisse pend quand il renifle, tendue quand il tire
			var pts := PackedVector2Array()
			for k in 9:
				var f := float(k) / 8.0
				pts.append(hand.lerp(col, f) + Vector2(0, sin(f * PI) * sag))
			v.draw_polyline(pts, Color("#d63c32"), maxf(1.0, u * 0.016), true)
		"ballon_pied":
			_human(lay, x, lane, face, true, _tenue(r, {"bs": 1}), look, {"_tt": tt})
			var kick := absf(sin(tt * PI))
			var bx := x + face * (0.24 + 0.22 * kick)
			_ball(_feet(lay, bx, lane + 0.02), u, tr * float(cur.speed) / 0.09 * face, 0.075, -absf(sin(tt * PI * 2.0)) * 0.05)
		"ballon_enfant":  # un enfant qui court derrière son ballon et le relance du pied quand il le rattrape
			var tau := fposmod(tr, 1.6)
			var d := 0.25 + 1.2 * (1.0 - exp(-tau / 0.6)) - 0.70 * tau  # (le ballon part vite, ralentit, il le rattrape)
			var hop := -sin(tau / 0.35 * PI) * 0.06 if tau < 0.35 else 0.0
			var kid := _tenue(r, {"bs": 1, "ac": 0 if r.randf() < 0.6 else 3})
			_human(lay, x, lane, face, true, kid, look, {"_tt": tr * 2.0, "_scale": 0.72, "_hand": Vector2(0.08 + 0.10 * sin(tr * 4.0 * PI), -0.40)})
			var bx := x + face * d
			_ball(_feet(lay, bx, lane + 0.02), u, bx / 0.08, 0.08, hop, Color("#e85d4a"))
		"trottinette":
			_scooter(lay, x, lane, face, tr, _tenue(r), look)
		"skate":
			_skate(lay, x, lane, face, tr, _tenue(r, {"ac": 3}), look)
		"rollers":
			_rollers(lay, x, lane, face, tr, _tenue(r, {"bs": 0}), look)
		"poussette":
			var hp := _human(lay, x, lane, face, true, _tenue(r), look, {"_tt": tt, "_hand": Vector2(0.20, -0.42)})
			_pram(hp + Vector2(face * u * 0.52, 0), u, face, tr, L)
		"epaules":  # un enfant sur les épaules : assis derrière la tête, une jambe passe par-dessus l'épaule
			var tn := _tenue(r)
			var kid := _tenue(r, {"bs": 1, "ac": 0})
			var ks := 0.66
			var hp := _feet(lay, x, lane)
			var bob := -absf(sin(tt * PI)) * 0.025
			var hip := Vector2(-0.21, -0.66 + bob)  # (repère de l'adulte)
			var kf := hip + Vector2(0, 0.24 * ks)
			var kpants: Color = v.T_BOTTOM_COLS[int(kid.bc)] * L
			var kskin: Color = v.T_SKINS[int(kid.sk)] * L
			_tf(hp, u, face)  # la jambe du fond, qui pend dans le dos
			_cap(hip + Vector2(0.02, 0.0), hip + Vector2(0.04, 0.17), 0.05, kskin * 0.8, 0.01)
			_ell(hip + Vector2(0.06, 0.19), 0.042, 0.025, Color("#2b2f3a"), 0.006)
			_reset()
			_human(lay, x + face * kf.x, lane + kf.y + 0.36 * (1.0 - ks), face, false, kid, look + 7,
				{"_scale": ks, "_legs": false, "_noshadow": true, "_hand": Vector2(0.24, -0.68)})
			_human(lay, x, lane, face, true, tn, look, {"_tt": tt, "_hand": Vector2(0.13, -0.47)})
			_tf(hp, u, face)  # la jambe de devant : par-dessus l'épaule, le mollet qui pend devant la poitrine
			_cap(hip + Vector2(0.03, 0.03), Vector2(0.11, -0.575 + bob), 0.068, kpants, 0.01)
			_cap(Vector2(0.11, -0.575 + bob), Vector2(0.13, -0.43 + bob), 0.052, kskin, 0.01)
			_ell(Vector2(0.15, -0.41 + bob), 0.042, 0.025, Color("#2b2f3a"), 0.006)
			v.draw_circle(Vector2(0.13, -0.47), 0.032, v.T_SKINS[int(tn.sk)] * L)  # la main de l'adulte tient la jambe
			v.draw_arc(Vector2(0.13, -0.47), 0.032, 0, TAU, 10, OUTL, 0.006, true)
			_reset()
		"baguette":  # la baguette coincée sous le bras
			var tn := _tenue(r)
			var hand := Vector2(0.07, -0.33)
			var hp := _human(lay, x, lane, face, true, tn, look, {"_tt": tt, "_hand": hand})
			var b := -absf(sin(tt * PI)) * u * 0.025
			_tf(hp + Vector2(0, b), u, face)
			var a := Vector2(-0.28, -0.34)
			var c := Vector2(0.31, -0.47)
			_cap(a, c, 0.06, Color("#e0a04a") * L, 0.008)
			for k in 4:
				var q := a.lerp(c, 0.2 + 0.18 * k)
				v.draw_line(q + Vector2(-0.015, -0.02), q + Vector2(0.02, 0.012), Color("#b9742e") * L, 0.01)
			var shirt: Color = v.T_TOP_COLS[int(tn.tc)] * L
			v.draw_line(Vector2(0.0, -0.47), hand + Vector2(0, -0.02), shirt.darkened(0.14), 0.058)  # le bras, par-dessus
			v.draw_circle(Vector2(0.0, -0.47), 0.029, shirt.darkened(0.14))
			v.draw_circle(hand, 0.03, v.T_SKINS[int(tn.sk)] * L)
			_reset()
		"balayeur":  # il balaie à l'arrêt ; entre deux coups de balai, il marche le balai levé
			var sweeping := not moving
			var ts := float(pm[2]) if pm.size() > 2 else 0.0
			var sweep := sin(ts * 4.0) if sweeping else 0.0
			var top := Vector2(0.14 + 0.06 * sweep, -0.40) if sweeping else Vector2(0.16, -0.44)
			var cad := tr * 1.1
			var hp := _human(lay, x, lane, face, moving, _tenue(r, {"tc": 5, "ac": 3, "ts": 0, "bc": 4}), look, {"_tt": cad, "_hand": top})
			var b := -absf(sin(cad * PI)) * u * 0.025 if moving else 0.0
			_tf(hp + Vector2(0, b), u, face)
			v.draw_line(Vector2(-0.14, -0.33), Vector2(0.14, -0.33), Color("#e6ff3a") * L, 0.03)
			var foot := Vector2(0.40 + 0.12 * sweep, -0.02) if sweeping else Vector2(0.37, -0.22)
			v.draw_line(top + (top - foot).normalized() * 0.10, foot, Color("#8a6d4b") * L, 0.022)
			var n := (foot - top).normalized()
			var perp := Vector2(-n.y, n.x)
			v.draw_colored_polygon(PackedVector2Array([foot - perp * 0.07, foot + perp * 0.07, foot + perp * 0.10 + n * 0.06, foot - perp * 0.10 + n * 0.06]), Color("#5cb85c") * L)
			if sweeping:  # un peu de poussière
				for k in 4:
					var f := fposmod(ts * 1.3 + k * 0.25, 1.0)
					v.draw_circle(foot + Vector2(0.06 + 0.12 * f, -0.02 - 0.10 * f + 0.03 * sin(k * 2.0)), 0.025 + 0.02 * f, Color(0.72, 0.66, 0.56, 0.45 * (1.0 - f)))
			_reset()
		"pigeons_dame":  # elle s'arrête et lance des morceaux de pain (voir _bread)
			var ts := float(pm[2]) if pm.size() > 2 else -1.0
			var throw := (not moving) and ts > 0.55 and fposmod(ts - 0.55, 1.4) < 0.4
			var dame := _tenue(r, {"hs": 2, "hc": 6, "bs": 2, "ac": 5})
			var hp := _human(lay, x, lane, face, moving, dame, look,
				{"_tt": tr * 1.0, "_hand": Vector2(0.24, -0.52) if throw else Vector2(0.12, -0.35)})
			if not throw:  # le sac de pain, à la main
				var b := -absf(sin(tr * PI)) * u * 0.025 if moving else 0.0
				_tf(hp + Vector2(0, b), u, face)
				v.draw_rect(Rect2(0.07, -0.34, 0.11, 0.13), Color("#e8d3a8") * L)
				v.draw_rect(Rect2(0.07, -0.34, 0.11, 0.13), OUTL, false, 0.008)
				v.draw_rect(Rect2(0.09, -0.37, 0.06, 0.04), Color("#e0a04a") * L)
				v.draw_circle(Vector2(0.12, -0.35), 0.03, v.T_SKINS[int(dame.sk)] * L)
				_reset()
		"ecoliers":
			var maitresse := _tenue(r, {"bs": 2})
			for k in range(6, -1, -1):
				var xk := x - face * 0.55 * k
				if k == 0:
					_human(lay, xk, lane, face, true, maitresse, look, {"_tt": tt})
				else:
					var kp := _human(lay, xk, lane + 0.02 * (k % 2), face, true, _tenue(r, {"ac": 0}), look + k, {"_tt": tt * 1.3 + k * 0.3, "_scale": 0.62})
					_vest(kp, u * 0.62, face, L)
		"canards":
			for k in 6:
				var big := k == 0
				var xk := x - face * (0.0 if big else 0.30 + 0.26 * k)
				_duck(_feet(lay, xk, lane + 0.02 * (k % 2)), u, face, tr * 6.0 + k, big, L)
		"cartons":
			var sway := sin(tr * 2.3) * 0.05 + sin(tr * 0.9) * 0.04
			var hp := _human(lay, x, lane, face, true, _tenue(r), look, {"_tt": tt, "_hand": Vector2(0.20, -0.40), "_rot": -0.05 * face})
			_boxes(hp, u, face, sway, L, r)
		"monocycle":
			_unicycle(lay, x, lane, face, tr, _tenue(r, {"ac": 0, "bs": 0}), look)
		"jongleur":  # en marchant, il lance une balle d'une main ; arrêté, il se tourne vers nous et jongle
			var tn := _tenue(r, {"ts": 1, "tc": 0})
			if moving:
				var hp := _human(lay, x, lane, face, true, tn, look, {"_tt": tt, "_hand": Vector2(0.18, -0.44)})
				_tf(hp, u, face)
				var f := fposmod(tr * 1.3, 1.0)
				_jball(Vector2(0.19, -0.49 - 0.42 * 4.0 * f * (1.0 - f)), 0.055, JCOLS[0] * L)
				_reset()
			else:
				var hp := _feet(lay, x, lane)
				_hat(hp + Vector2(u * 0.36, u * 0.05), u, L)
				var jc := _cascade(float(pm[2]))
				_human(lay, x, lane, 1.0, false, tn, look, {"_vert": 1, "_jug": jc[1]})
				_tf(hp, u, 1.0)
				for k in 3:
					_jball(jc[0][k], 0.065, JCOLS[k] * L)
				_reset()
		"fanfare":
			var band := _tenue(r, {"tc": 0, "ts": 2, "bc": 0, "bs": 0, "ac": 0})
			for k in range(3, -1, -1):
				var xk := x - face * 0.75 * k
				var lk := lane + 0.03 * (k % 2)
				var ttk := tt + k * 0.25
				var mp := _feet(lay, xk, lk) + Vector2(0, -absf(sin(ttk * PI)) * u * 0.025)
				_band_gear(mp, u, face, tr, k, L, true)
				var hand := Vector2(0.24, -0.60) if k == 0 else Vector2(0.20, -0.58) if k == 1 else Vector2(0.21, -0.50) if k == 2 else Vector2(0.16, -0.40)
				_human(lay, xk, lk, face, true, _tenue(r, {"tc": 0, "ts": 2, "bc": 0, "bs": 0, "ac": 0}), look + k, {"_tt": ttk, "_hand": hand})
				_band_gear(mp, u, face, tr, k, L, false)
		"robot_livreur":
			_delivery_bot(_feet(lay, x, lane), u, face, tr, L)
		"python":  # un grand python sur les épaules
			var hp := _feet(lay, x, lane) + Vector2(0, -absf(sin(tt * PI)) * u * 0.025)
			_snake(hp, u, face, tr, L, true)
			_human(lay, x, lane, face, true, _tenue(r, {"ac": 2}), look, {"_tt": tt, "_hand": Vector2(0.21, -0.35)})
			_snake(hp, u, face, tr, L, false)


## Quelqu'un à vélo (variante : « facteur » avec sa sacoche, « cube » livreur avec son sac, « tandem »).
func _cycle(lay: Dictionary, x: float, lane: float, face: float, tr: float, tn: Dictionary, look: int, col: Color, kind: String, tn2 := {}) -> void:
	var u: float = lay.cell
	var L := _light()
	var p := _feet(lay, x, lane)
	var long := kind == "tandem"
	var wb := 0.54 if long else 0.30
	var rw := 0.17
	var ang := -tr * float(cur.speed) / rw  # les roues tournent
	var crank := tr * float(cur.speed) / rw * 0.45
	_shadow(p, u, 0.45 if long else 0.34)
	var riders: Array = [[-0.12 if not long else -0.32, tn, look]]
	if long:
		riders.append([0.18, tn2, look + 3])
	var rot := 0.16 * face
	var pants_far: Array = []
	# jambe du fond, vélo, cycliste(s), jambe de devant
	_tf(p, u, face)
	for rd in riders:
		var o := Vector2(float(rd[0]), -0.28)
		var hip := _from_person(Vector2(0.0, -0.22), o, rot, face)
		var bb := Vector2(float(rd[0]) + 0.10, -0.20)
		var pants: Color = v.T_BOTTOM_COLS[int((rd[1] as Dictionary).bc)] * L
		_pedal_leg(hip, bb, crank + PI, pants.darkened(0.25))
		pants_far.append(pants)
	_bike_frame(face, wb, rw, ang, col * L, riders, kind, L)
	_reset()
	for rd in riders:
		var o := Vector2(float(rd[0]), -0.28)
		var bar := Vector2(wb - 0.14, -0.62) if float(rd[0]) == float(riders[-1][0]) else Vector2(float(rd[0]) + 0.30, -0.50)
		var hand := _to_person(bar, o, rot, face)
		_human(lay, x + face * float(rd[0]), lane - 0.28, face, false, rd[1], int(rd[2]), {"_legs": false, "_noshadow": true, "_rot": rot, "_hand": hand})
		if kind == "cube":
			_tf(p, u, face, 0.0)
			var back := _from_person(Vector2(-0.27, -0.37), o, rot, face)
			v.draw_set_transform(p + Vector2(face * back.x, back.y) * u, rot, Vector2(face * u, u))
			v.draw_rect(Rect2(-0.13, -0.16, 0.26, 0.30), Color("#3fb6b0") * L)
			v.draw_rect(Rect2(-0.13, -0.16, 0.26, 0.30), OUTL, false, 0.012)
			v.draw_rect(Rect2(-0.13, -0.04, 0.26, 0.05), Color("#f4f6fa") * L)
			_reset()
	_tf(p, u, face)
	for i in riders.size():
		var rd: Array = riders[i]
		var o := Vector2(float(rd[0]), -0.28)
		var hip := _from_person(Vector2(0.0, -0.22), o, rot, face)
		var bb := Vector2(float(rd[0]) + 0.10, -0.20)
		_pedal_leg(hip, bb, crank, pants_far[i])
		v.draw_line(bb, bb + Vector2(cos(crank), sin(crank)) * 0.07, Color("#6d7482"), 0.02)
		v.draw_circle(bb, 0.025, Color("#6d7482"))
	_reset()


func _pedal_leg(hip: Vector2, bb: Vector2, ang: float, pants: Color) -> void:
	var foot := bb + Vector2(cos(ang), sin(ang)) * 0.07
	var d := foot - hip
	var dist := minf(d.length(), 0.37)
	var half := dist / 2.0
	var hgt := sqrt(maxf(0.0, 0.19 * 0.19 - half * half))
	var n := Vector2(-d.y, d.x).normalized()
	if n.x < 0.0:
		n = -n
	var knee := hip + d.normalized() * half + n * hgt
	_cap(hip, knee, 0.075, pants, 0.0)
	_cap(knee, foot, 0.07, pants, 0.0)
	_ell(foot + Vector2(0.02, 0.0), 0.045, 0.025, Color("#2b2f3a"), 0.0)


func _bike_frame(face: float, wb: float, rw: float, ang: float, col: Color, riders: Array, kind: String, L: Color) -> void:
	for c: Vector2 in [Vector2(-wb, -rw), Vector2(wb, -rw)]:
		v.draw_arc(c, rw, 0, TAU, 28, Color("#2b2f3a"), 0.035, true)
		v.draw_arc(c, rw - 0.025, 0, TAU, 28, Color("#9aa2b0") * L, 0.008, true)
		for k in 4:
			var a := ang + k * PI / 4.0
			v.draw_line(c - Vector2(cos(a), sin(a)) * (rw - 0.02), c + Vector2(cos(a), sin(a)) * (rw - 0.02), Color("#b9c0cc") * L, 0.006)
		v.draw_circle(c, 0.02, Color("#6d7482"))
	var head := Vector2(wb - 0.10, -0.50)
	var first := true
	var prev_bb := Vector2(-wb, -rw)
	for rd in riders:
		var seat := Vector2(float(rd[0]) - 0.01, -0.50)
		var bb := Vector2(float(rd[0]) + 0.10, -0.20)
		v.draw_line(prev_bb, bb, col, 0.03)
		if first:  # hauban, de la roue arrière à la selle
			v.draw_line(Vector2(-wb, -rw), seat, col, 0.03)
		v.draw_line(seat + Vector2(0, -0.02), bb, col, 0.03)
		_cap(seat + Vector2(-0.05, -0.03), seat + Vector2(0.05, -0.03), 0.035, Color("#2b2f3a"), 0.0)
		prev_bb = bb
		first = false
	var s0 := Vector2(float(riders[0][0]) - 0.01, -0.50)
	v.draw_line(s0, head, col, 0.03)
	v.draw_line(head, prev_bb, col, 0.03)
	v.draw_line(head, Vector2(wb, -rw), col, 0.028)
	v.draw_line(head, head + Vector2(-0.02, -0.12), Color("#6d7482"), 0.022)
	_cap(head + Vector2(-0.07, -0.12), head + Vector2(0.02, -0.13), 0.028, Color("#2b2f3a"), 0.0)
	if kind == "facteur":  # porte-bagages et sacoche
		v.draw_line(Vector2(-wb, -rw), Vector2(-wb + 0.02, -0.40), Color("#6d7482"), 0.015)
		v.draw_rect(Rect2(-wb - 0.14, -0.46, 0.28, 0.05), Color("#6d7482"))
		v.draw_rect(Rect2(-wb - 0.12, -0.42, 0.22, 0.17), Color("#8a5a2b") * L)
		v.draw_rect(Rect2(-wb - 0.12, -0.42, 0.22, 0.17), OUTL, false, 0.01)
		v.draw_rect(Rect2(-wb - 0.06, -0.36, 0.10, 0.05), Color("#f2c230") * L)
		v.draw_rect(Rect2(wb - 0.16, -0.64, 0.16, 0.10), Color("#d9b77e") * L)  # panier devant, avec du courrier
		v.draw_rect(Rect2(wb - 0.13, -0.69, 0.09, 0.06), Color("#f4f6fa") * L)


## Un chien, dans le style des gens (rond et doux) : gros corps arrondi, pattes épaisses, grosse tête,
## oreille tombante, museau clair. cols : [pelage, museau et ventre, oreille]. Allures : « court »
## (galop), « tire » (il marche vite en tirant sur sa laisse), « renifle » (arrêté, le nez au sol).
## Renvoie la position du collier (pixels), pour y accrocher une laisse.
func _dog(p: Vector2, u: float, face: float, tr: float, gait: String, cols: Array, sc: float) -> Vector2:
	var col: Color = cols[0]
	var col2: Color = cols[1]
	var ear: Color = cols[2]
	_shadow(p, u, 0.28 * sc)
	var s := u * sc
	var run := gait == "court"
	var still := gait == "renifle"
	var ph := tr * (12.0 if run else 8.5)
	var bob := 0.0 if still else -absf(sin(ph)) * (0.035 if run else 0.012)
	var pitch := sin(ph) * 0.06 if run else 0.0
	var org := p + Vector2(0, bob * s)
	_tf(org, s, face, pitch * face)
	var amp := 0.0 if still else (0.10 if run else 0.065)
	var far := col.darkened(0.18)
	# pattes du fond (au galop, celles de devant ensemble et celles de derrière ensemble)
	for lg in [[0.13, 0.5 if run else PI], [-0.12, PI + 0.5 if run else 0.0]]:
		_dog_leg(float(lg[0]), ph + float(lg[1]), amp, far, col2.darkened(0.12))
	# la queue qui remue
	var wag := sin(tr * (15.0 if run else 10.0)) * 0.28
	var t0 := Vector2(-0.20, -0.29)
	var t1 := t0 + Vector2(-0.07, -0.08).rotated(wag)
	var t2 := t1 + Vector2(-0.02, -0.10).rotated(wag * 1.6)
	for pass_k in 2:
		var w := 0.012 if pass_k == 0 else 0.0
		_cap(t0, t1, 0.055 + 2.0 * w, OUTL if pass_k == 0 else col, 0.0)
		_cap(t1, t2, 0.042 + 2.0 * w, OUTL if pass_k == 0 else col, 0.0)
	# cou, corps, ventre
	var head_dn := Vector2(0.05, 0.15) if still else Vector2.ZERO
	var nb := Vector2(0.13, -0.30)
	var nh := Vector2(0.21, -0.39) + head_dn * 0.8
	_cap(nb, nh, 0.15, col, 0.012)
	_cap(Vector2(-0.12, -0.26), Vector2(0.11, -0.275), 0.21, col, 0.012)
	_ell(Vector2(0.0, -0.195), 0.11, 0.032, col2, 0.0)
	# pattes de devant (le côté qu'on voit)
	for lg in [[0.17, 0.0], [-0.08, PI]]:
		_dog_leg(float(lg[0]), ph + float(lg[1]), amp, col, col2)
	# la tête
	var hc := Vector2(0.25, -0.43) + head_dn
	_ell(hc, 0.12, 0.112, col, 0.013)
	_ell(hc + Vector2(0.105, 0.04), 0.08, 0.058, col2, 0.012)  # museau
	_ell(hc + Vector2(0.178, 0.018), 0.03, 0.024, OUTL, 0.0)  # truffe
	v.draw_circle(hc + Vector2(0.17, 0.01), 0.008, Color(1, 1, 1, 0.6))
	v.draw_arc(hc + Vector2(0.12, 0.075), 0.03, PI * 0.2, PI * 0.8, 6, OUTL, 0.01, true)
	v.draw_circle(hc + Vector2(0.045, -0.025), 0.022, OUTL)  # œil
	v.draw_circle(hc + Vector2(0.052, -0.033), 0.008, Color(1, 1, 1, 0.9))
	if run:
		_ell(hc + Vector2(0.115, 0.11), 0.022, 0.035, Color("#f08a9a"), 0.008)  # langue
	var ea := 0.3 + (sin(ph) * 0.35 if run else 0.0)
	_ell(hc + Vector2(-0.05, 0.015), 0.048, 0.088, ear, 0.012, ea)  # oreille tombante
	# collier
	var cc := nb.lerp(nh, 0.62)
	var nd := (nh - nb).normalized()
	var pp := Vector2(-nd.y, nd.x)
	_cap(cc - pp * 0.07, cc + pp * 0.07, 0.035, Color("#d63c32"), 0.0)
	v.draw_circle(cc + pp * 0.075 + Vector2(0, 0.02), 0.022, Color("#f2c230"))
	_reset()
	return org + Vector2(face * s * cc.x, s * cc.y).rotated(pitch * face)


func _dog_leg(x: float, ph: float, amp: float, col: Color, paw: Color) -> void:
	var sw := sin(ph) * amp
	var lift := maxf(0.0, cos(ph)) * amp * 0.45
	var hip := Vector2(x, -0.19)
	var foot := Vector2(x + sw, -0.035 - lift)
	_cap(hip, foot, 0.075, col, 0.012)
	_ell(foot + Vector2(0.018, 0.006), 0.046, 0.028, paw, 0.01)


func _ball(p: Vector2, u: float, ang: float, rad: float, hop: float, col := Color.WHITE) -> void:
	_shadow(p, u, rad * 1.2)
	_tf(p + Vector2(0, hop * u), u, 1.0)
	var c := Vector2(0, -rad)
	v.draw_circle(c, rad, col * _light())
	for k in 3:
		var a := ang + k * TAU / 3.0
		v.draw_circle(c + Vector2(cos(a), sin(a)) * rad * 0.5, rad * 0.28, OUTL if col == Color.WHITE else col.darkened(0.3))
	v.draw_arc(c, rad, 0, TAU, 16, OUTL, 0.01, true)
	_reset()


func _scooter(lay: Dictionary, x: float, lane: float, face: float, tr: float, tn: Dictionary, look: int) -> void:
	var u: float = lay.cell
	var L := _light()
	var p := _feet(lay, x, lane)
	_shadow(p, u, 0.32)
	_human(lay, x - 0.04 * face, lane - 0.07, face, false, tn, look, {"_noshadow": true, "_hand": Vector2(0.24, -0.50), "_rot": 0.04 * face})
	_tf(p, u, face)
	v.draw_line(Vector2(-0.26, -0.05), Vector2(0.20, -0.05), Color("#3a3f4b"), 0.035)
	v.draw_line(Vector2(0.20, -0.05), Vector2(0.24, -0.62), Color("#9aa2b0") * L, 0.025)
	_cap(Vector2(0.18, -0.62), Vector2(0.30, -0.62), 0.025, Color("#2b2f3a"), 0.0)
	for wx: float in [-0.26, 0.22]:
		v.draw_circle(Vector2(wx, -0.04), 0.045, Color("#2b2f3a"))
		v.draw_circle(Vector2(wx, -0.04), 0.018, Color("#e85d4a") * L)
	_reset()


func _skate(lay: Dictionary, x: float, lane: float, face: float, tr: float, tn: Dictionary, look: int) -> void:
	var u: float = lay.cell
	var p := _feet(lay, x, lane)
	_shadow(p, u, 0.3)
	_human(lay, x, lane - 0.07, face, false, tn, look, {"_noshadow": true, "_rot": -0.06 * face, "_hand": Vector2(-0.20, -0.40)})
	_tf(p, u, face)
	var deck := PackedVector2Array([Vector2(-0.24, -0.08), Vector2(0.24, -0.08), Vector2(0.28, -0.11), Vector2(0.24, -0.06), Vector2(-0.24, -0.06), Vector2(-0.28, -0.11)])
	v.draw_colored_polygon(deck, Color("#9b59b6") * _light())
	deck.append(deck[0])
	v.draw_polyline(deck, OUTL, 0.01, true)
	for wx: float in [-0.16, 0.16]:
		v.draw_circle(Vector2(wx, -0.03), 0.028, Color("#f2f0ea"))
	_reset()


## Quelqu'un en rollers : penché en avant, une jambe pousse en arrière pendant que l'autre glisse
## sous lui (puis elle revient, levée) ; les bras se balancent.
func _rollers(lay: Dictionary, x: float, lane: float, face: float, tr: float, tn: Dictionary, look: int) -> void:
	var u: float = lay.cell
	var L := _light()
	var p := _feet(lay, x, lane)
	var rot := 0.16 * face
	var ph := tr * TAU / 1.25
	var pants: Color = v.T_BOTTOM_COLS[int(tn.bc)] * L
	_shadow(p, u, 0.24)
	_tf(p, u, face)
	for i in [1, 0]:  # la jambe du fond d'abord
		var phi := fposmod(ph + PI * i, TAU)
		var g: Vector2  # le point au sol (sous les roues)
		if phi < PI:  # elle pousse : du dessous du corps vers l'arrière, au sol
			g = Vector2(lerpf(0.07, -0.15, (1.0 - cos(phi)) / 2.0), 0.0)
		else:  # elle revient, levée
			var f := (phi - PI) / PI
			g = Vector2(lerpf(-0.15, 0.07, (1.0 - cos(f * PI)) / 2.0), -sin(f * PI) * 0.05)
		var hip := _from_person(Vector2(0.01 - 0.03 * i, -0.24), Vector2.ZERO, rot, face)
		var ankle := g + Vector2(0, -0.075)
		_ik_leg(hip, ankle, 0.105, pants.darkened(0.25) if i == 1 else pants)
		var boot := Color("#f4f6fa") * L * (0.85 if i == 1 else 1.0)
		_cap(ankle + Vector2(-0.04, 0.012), ankle + Vector2(0.06, 0.02), 0.07, boot, 0.01)
		v.draw_line(g + Vector2(-0.06, -0.022), g + Vector2(0.08, -0.022), Color("#3a3f4b"), 0.014)
		for wx: float in [-0.045, -0.005, 0.035, 0.07]:
			v.draw_circle(g + Vector2(wx, -0.012), 0.017, Color("#e85d4a") * L)
	_reset()
	var arm := Vector2(0.04 + 0.16 * cos(ph), -0.36 + 0.05 * sin(ph))
	_human(lay, x, lane, face, false, tn, look, {"_legs": false, "_noshadow": true, "_rot": rot, "_hand": arm})


## Une jambe en deux morceaux (cuisse, mollet), le genou vers l'avant.
func _ik_leg(hip: Vector2, foot: Vector2, seg: float, col: Color) -> void:
	var d := foot - hip
	var dist := minf(d.length(), seg * 1.98)
	var half := dist / 2.0
	var hgt := sqrt(maxf(0.0, seg * seg - half * half))
	var n := Vector2(-d.y, d.x).normalized()
	if n.x < 0.0:
		n = -n
	var knee := hip + d.normalized() * half + n * hgt
	var end := hip + d.normalized() * dist
	_cap(hip, knee, 0.075, col, 0.008)
	_cap(knee, end, 0.068, col, 0.008)


const JCOLS := [Color("#e85d4a"), Color("#f2b134"), Color("#4a90d9")]


## Jonglage à trois balles en cascade, vu de face : [positions des 3 balles, positions des 2 mains]
## à l'instant t (repère des pieds). Chaque balle vole 2 temps d'une main à l'autre (lancée de
## l'intérieur, rattrapée à l'extérieur) et reste 1 temps dans la main.
func _cascade(t: float) -> Array:
	var T := 0.30
	var balls: Array = []
	var y0 := -0.47
	var H := 0.88
	for k in 3:
		var tau := fposmod(t - 2.0 * k * T, 6.0 * T) / T
		var q: Vector2
		if tau < 2.0:
			var f := tau / 2.0
			q = Vector2(lerpf(-0.28, 0.40, f), y0 - H * 4.0 * f * (1.0 - f))
		elif tau < 3.0:
			var f := tau - 2.0
			q = Vector2(lerpf(0.40, 0.28, f), y0 + 0.06 * sin(f * PI))
		elif tau < 5.0:
			var f := (tau - 3.0) / 2.0
			q = Vector2(lerpf(0.28, -0.40, f), y0 - H * 4.0 * f * (1.0 - f))
		else:
			var f := tau - 5.0
			q = Vector2(lerpf(-0.40, -0.28, f), y0 + 0.06 * sin(f * PI))
		balls.append(q)
	var hands: Array = []
	var pp := fposmod(t, 2.0 * T) / T
	# main gauche : elle tient une balle pendant les temps impairs ; la droite pendant les pairs
	for side in 2:
		var sg := -1.0 if side == 0 else 1.0
		var holding := (pp >= 1.0) if side == 0 else (pp < 1.0)
		var f := pp - 1.0 if pp >= 1.0 else pp
		if holding:  # de l'extérieur (rattrapée) vers l'intérieur (lancée), en creusant
			hands.append(Vector2(sg * lerpf(0.40, 0.28, f), y0 + 0.06 * sin(f * PI)))
		else:  # main vide : elle retourne vers l'extérieur
			hands.append(Vector2(sg * lerpf(0.28, 0.40, f), y0 - 0.04 * sin(f * PI)))
	return [balls, hands]


func _jball(c: Vector2, rr: float, col: Color) -> void:
	v.draw_circle(c, rr + 0.012, OUTL)
	v.draw_circle(c, rr, col)
	v.draw_circle(c + Vector2(-0.35, -0.35) * rr, rr * 0.35, Color(1, 1, 1, 0.55))


## Le chapeau retourné du jongleur, par terre, avec quelques pièces.
func _hat(p: Vector2, u: float, L: Color) -> void:
	_tf(p, u, 1.0)
	_ell(Vector2(0, -0.02), 0.13, 0.04, Color("#2b2f3a") * L, 0.01)
	_ell(Vector2(0, -0.035), 0.085, 0.026, Color("#12151c"), 0.0)
	v.draw_circle(Vector2(-0.02, -0.04), 0.016, Color("#f2c230"))
	v.draw_circle(Vector2(0.03, -0.036), 0.013, Color("#d9dde5"))
	_reset()


## Le python sur les épaules (repère des pieds de celui qui le porte) : back : la queue qui pend dans
## le dos (dessinée avant lui) ; sinon le corps qui passe devant, et la tête qui regarde devant.
func _snake(p: Vector2, u: float, face: float, tr: float, L: Color, back: bool) -> void:
	_tf(p, u, face)
	var col := Color("#7aae3e") * L
	var spot := Color("#3f6f24") * L
	var pts: PackedVector2Array
	if back:
		pts = _smooth(PackedVector2Array([Vector2(-0.14, -0.58), Vector2(-0.21, -0.48), Vector2(-0.22, -0.36), Vector2(-0.19, -0.25), Vector2(-0.21, -0.14)]))
	else:
		var sw := sin(tr * 2.2) * 0.02
		var hd := Vector2(0.37 + 0.02 * sin(tr * 1.7), -0.60 + 0.03 * sin(tr * 2.3))
		pts = _smooth(PackedVector2Array([Vector2(-0.02, -0.585), Vector2(0.08, -0.565), Vector2(0.17, -0.50), Vector2(0.21, -0.40),
			Vector2(0.24, -0.34) + Vector2(0, sw), Vector2(0.30, -0.40), Vector2(0.33, -0.52), hd]))
	var n := pts.size()
	for pass_k in 2:  # contour, puis le corps (plus fin vers la queue)
		for i in n - 1:
			var w := 0.07
			if back:
				w = lerpf(0.07, 0.025, float(i) / float(n - 1))
			if pass_k == 0:
				v.draw_line(pts[i], pts[i + 1], OUTL, w + 0.024)
				v.draw_circle(pts[i], (w + 0.024) / 2.0, OUTL)
			else:
				v.draw_line(pts[i], pts[i + 1], col, w)
				v.draw_circle(pts[i], w / 2.0, col)
	for i in range(1, n - 1, 3):  # les taches du dessus
		v.draw_circle(pts[i] + Vector2(0, -0.008), 0.014, spot)
	if not back:
		var hd: Vector2 = pts[n - 1]
		var dirv := (pts[n - 1] - pts[n - 3]).normalized()
		var hc := hd + dirv * 0.03
		_ell(hc, 0.07, 0.048, col, 0.012, dirv.angle())
		v.draw_circle(hc + dirv.rotated(-0.9) * 0.035, 0.012, OUTL)  # œil
		v.draw_circle(hc + dirv.rotated(-0.9) * 0.035 + Vector2(0.003, -0.003), 0.004, Color(1, 1, 1, 0.9))
		if fposmod(tr, 1.5) < 0.3:  # la langue fourchue
			var t0 := hc + dirv * 0.07
			var t1 := t0 + dirv * 0.05
			v.draw_line(t0, t1, Color("#d63c32"), 0.009)
			v.draw_line(t1, t1 + dirv.rotated(0.5) * 0.025, Color("#d63c32"), 0.008)
			v.draw_line(t1, t1 + dirv.rotated(-0.5) * 0.025, Color("#d63c32"), 0.008)
	_reset()


## Courbe lisse (Catmull-Rom) passant par les points donnés.
func _smooth(q: PackedVector2Array, per := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := q.size()
	for i in n - 1:
		var p0 := q[maxi(i - 1, 0)]
		var p1 := q[i]
		var p2 := q[i + 1]
		var p3 := q[mini(i + 2, n - 1)]
		for j in per:
			var t := float(j) / float(per)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(q[n - 1])
	return out


func _pram(p: Vector2, u: float, face: float, tr: float, L: Color) -> void:
	_shadow(p + Vector2(face * u * 0.02, 0), u, 0.3)
	_tf(p, u, face)
	for wx: float in [-0.14, 0.16]:
		v.draw_circle(Vector2(wx, -0.07), 0.07, Color("#2b2f3a"))
		v.draw_circle(Vector2(wx, -0.07), 0.03, Color("#9aa2b0") * L)
	v.draw_line(Vector2(-0.14, -0.07), Vector2(-0.30, -0.44), Color("#6d7482"), 0.02)  # poignée
	_cap(Vector2(-0.34, -0.44), Vector2(-0.26, -0.44), 0.03, Color("#2b2f3a"), 0.0)
	var body := PackedVector2Array([Vector2(-0.20, -0.36), Vector2(0.24, -0.36), Vector2(0.20, -0.18), Vector2(-0.14, -0.16)])
	v.draw_colored_polygon(body, Color("#4a90d9") * L)
	body.append(body[0])
	v.draw_polyline(body, OUTL, 0.012, true)
	# capote, et le bébé qui regarde
	var hood := PackedVector2Array([Vector2(-0.20, -0.36)])
	for k in 9:
		var a := PI + k * (PI * 0.55) / 8.0
		hood.append(Vector2(-0.02, -0.36) + Vector2(cos(a), sin(a)) * 0.20)
	hood.append(Vector2(-0.02, -0.36))
	v.draw_colored_polygon(hood, Color("#2c3e66") * L)
	v.draw_circle(Vector2(0.10, -0.40), 0.06, Color("#f0d0b0") * L)
	v.draw_circle(Vector2(0.125, -0.41), 0.01, OUTL)
	v.draw_arc(Vector2(0.10, -0.40), 0.06, 0, TAU, 12, OUTL, 0.01, true)
	_reset()


func _vest(kp: Vector2, s: float, face: float, L: Color) -> void:  # gilet jaune d'écolier
	_tf(kp, s, face)
	v.draw_colored_polygon(PackedVector2Array([Vector2(-0.14, -0.50), Vector2(0.14, -0.50), Vector2(0.15, -0.26), Vector2(-0.15, -0.26)]), Color("#f6e83a") * L)
	v.draw_line(Vector2(-0.15, -0.34), Vector2(0.15, -0.34), Color("#cfd3da"), 0.03)
	_reset()


func _duck(p: Vector2, u: float, face: float, ph: float, big: bool, L: Color) -> void:
	var s := u * (1.0 if big else 0.5)
	_shadow(p, s, 0.16)
	var wob := sin(ph) * 0.08
	_tf(p, s, face, wob * face)
	var body := Color("#a7855a") * L if big else Color("#f6d84a") * L
	v.draw_line(Vector2(-0.04, -0.06), Vector2(-0.04, 0.0), Color("#e88a2a"), 0.02)
	v.draw_line(Vector2(0.04, -0.06), Vector2(0.04, 0.0), Color("#e88a2a"), 0.02)
	_ell(Vector2(0.0, -0.13), 0.16, 0.08, body)
	v.draw_colored_polygon(PackedVector2Array([Vector2(-0.14, -0.16), Vector2(-0.22, -0.22), Vector2(-0.12, -0.12)]), body)
	_ell(Vector2(0.12, -0.26), 0.065, 0.06, body if not big else Color("#6b5434") * L)
	v.draw_colored_polygon(PackedVector2Array([Vector2(0.17, -0.27), Vector2(0.25, -0.25), Vector2(0.17, -0.23)]), Color("#e88a2a"))
	v.draw_circle(Vector2(0.14, -0.28), 0.012, OUTL)
	if big:
		_ell(Vector2(-0.02, -0.14), 0.08, 0.04, Color("#3f6fb5") * L, 0.008)
	_reset()


func _boxes(hp: Vector2, u: float, face: float, sway: float, L: Color, r: RandomNumberGenerator) -> void:
	var base := hp + Vector2(face * u * 0.30, -u * 0.30)
	_tf(base, u, face, sway * face)
	var y := 0.0
	for k in 6:
		var w := 0.30 - 0.02 * (k % 3)
		var h := 0.15 + 0.03 * (k % 2)
		var off := sin(k * 1.7) * 0.03 + sway * k * 0.4
		var rr := Rect2(Vector2(-w / 2.0 + off, y - h), Vector2(w, h))
		v.draw_rect(rr, Color("#c9965a") * L)
		v.draw_rect(Rect2(rr.position + Vector2(w * 0.42, 0), Vector2(w * 0.16, h)), Color("#e3c08a") * L)
		v.draw_rect(rr, OUTL, false, 0.01)
		y -= h
	_reset()


func _unicycle(lay: Dictionary, x: float, lane: float, face: float, tr: float, tn: Dictionary, look: int) -> void:
	var u: float = lay.cell
	var L := _light()
	var p := _feet(lay, x, lane)
	var wob := sin(tr * 3.1) * 0.10 + sin(tr * 7.3) * 0.03
	_shadow(p, u, 0.2)
	var rw := 0.2
	var ang := -tr * float(cur.speed) / rw
	_tf(p, u, face, wob * face)
	var pants: Color = v.T_BOTTOM_COLS[int(tn.bc)] * L
	_pedal_leg(Vector2(0, -0.66), Vector2(0, -rw), -ang + PI, pants.darkened(0.25))
	v.draw_arc(Vector2(0, -rw), rw, 0, TAU, 28, Color("#2b2f3a"), 0.035, true)
	for k in 4:
		var a := ang + k * PI / 4.0
		v.draw_line(Vector2(0, -rw) - Vector2(cos(a), sin(a)) * (rw - 0.02), Vector2(0, -rw) + Vector2(cos(a), sin(a)) * (rw - 0.02), Color("#b9c0cc") * L, 0.006)
	v.draw_line(Vector2(0, -rw), Vector2(0, -0.66), Color("#e85d4a") * L, 0.03)
	_cap(Vector2(-0.06, -0.67), Vector2(0.06, -0.67), 0.04, Color("#2b2f3a"), 0.0)
	_reset()
	var o := Vector2(0, -0.44)
	_human(lay, x, lane - 0.44, face, false, tn, look, {"_legs": false, "_noshadow": true, "_rot": wob * face, "_hand": Vector2(0.26, -0.48)})
	_tf(p, u, face, wob * face)
	_pedal_leg(Vector2(0, -0.66), Vector2(0, -rw), -ang, pants)
	_reset()


## L'équipement des musiciens (repère des pieds mp) : back : ce qui passe derrière eux (le tube du
## soubassophone dans le dos) ; sinon, devant : shako, trompette, clarinette, soubassophone, tambour.
func _band_gear(mp: Vector2, u: float, face: float, tr: float, k: int, L: Color, back: bool) -> void:
	_tf(mp, u, face)
	var gold := Color("#e8b84a") * L
	if back:
		if k == 2:  # le tube du soubassophone : du pavillon, derrière la tête, puis dans le dos jusqu'à la taille
			_tube(_smooth(PackedVector2Array([Vector2(-0.02, -1.04), Vector2(-0.14, -0.94), Vector2(-0.20, -0.72), Vector2(-0.22, -0.50), Vector2(-0.19, -0.30)])), 0.06, gold)
		_reset()
		return
	if k != 2:  # shako
		v.draw_rect(Rect2(-0.12, -1.10, 0.24, 0.20), Color("#2c3e66") * L)
		v.draw_rect(Rect2(-0.12, -1.10, 0.24, 0.20), OUTL, false, 0.01)
		v.draw_rect(Rect2(-0.13, -0.92, 0.26, 0.03), Color("#f2c230"))
		v.draw_circle(Vector2(0.0, -1.12), 0.03, Color("#f4f6fa"))
	match k:
		0:  # trompette, à la bouche
			_tube(PackedVector2Array([Vector2(0.16, -0.66), Vector2(0.40, -0.64)]), 0.028, gold)
			for j in 3:
				v.draw_rect(Rect2(0.22 + 0.035 * j, -0.71, 0.022, 0.05), gold.darkened(0.15))
			v.draw_colored_polygon(PackedVector2Array([Vector2(0.38, -0.645), Vector2(0.49, -0.72), Vector2(0.49, -0.56)]), gold)
			_ell(Vector2(0.49, -0.64), 0.018, 0.08, gold.darkened(0.25), 0.008)
		1:  # clarinette
			v.draw_line(Vector2(0.14, -0.66), Vector2(0.30, -0.32), Color("#2b2f3a"), 0.032)
			_ell(Vector2(0.31, -0.30), 0.035, 0.022, Color("#2b2f3a"), 0.0, 1.1)
		2:  # soubassophone : la boucle autour de la taille, les pistons, et le grand pavillon au-dessus de la tête
			_tube(_smooth(PackedVector2Array([Vector2(-0.19, -0.30), Vector2(-0.05, -0.24), Vector2(0.14, -0.27), Vector2(0.22, -0.38), Vector2(0.21, -0.50)])), 0.06, gold)
			v.draw_rect(Rect2(0.17, -0.56, 0.09, 0.07), gold.darkened(0.12))
			v.draw_rect(Rect2(0.17, -0.56, 0.09, 0.07), OUTL, false, 0.008)
			_tube(PackedVector2Array([Vector2(0.20, -0.56), Vector2(0.18, -0.66)]), 0.02, gold)
			var bell := PackedVector2Array([Vector2(-0.04, -1.07), Vector2(-0.04, -1.01), Vector2(0.12, -0.97), Vector2(0.30, -0.90),
				Vector2(0.30, -1.30), Vector2(0.12, -1.18)])
			v.draw_colored_polygon(bell, gold)
			var bl := bell.duplicate()
			bl.append(bell[0])
			v.draw_polyline(bl, OUTL, 0.012, true)
			_ell(Vector2(0.30, -1.10), 0.045, 0.20, gold.darkened(0.30), 0.012)
			_ell(Vector2(0.305, -1.10), 0.025, 0.15, Color("#5a4418") * L, 0.0)
			v.draw_line(Vector2(0.0, -1.06), Vector2(0.24, -1.20), Color(1, 1, 1, 0.35), 0.015)
		3:  # tambour
			var hit := absf(sin(tr * 8.0))
			_ell(Vector2(0.18, -0.36), 0.12, 0.05, Color("#f4f6fa") * L, 0.01)
			v.draw_rect(Rect2(0.06, -0.36, 0.24, 0.14), Color("#e85d4a") * L)
			v.draw_rect(Rect2(0.06, -0.36, 0.24, 0.14), OUTL, false, 0.01)
			v.draw_line(Vector2(0.14, -0.40), Vector2(0.20, -0.44 - 0.10 * hit), Color("#8a6d4b"), 0.015)
	# des notes qui s'envolent
	if k == 0 or k == 2:
		var f := fposmod(tr * 0.7 + k * 0.3, 1.0)
		var o := Vector2(0.40, -0.80) if k == 0 else Vector2(0.36, -1.25)
		_note(o + Vector2(f * 0.2, -f * 0.6), 0.06, Color(OUTL, 1.0 - f))
	_reset()


## Un tube de cuivre (contour, cuivre, petit reflet).
func _tube(pts: PackedVector2Array, w: float, col: Color) -> void:
	v.draw_polyline(pts, OUTL, w + 0.024, true)
	for q in [pts[0], pts[pts.size() - 1]]:
		v.draw_circle(q, (w + 0.024) / 2.0, OUTL)
	v.draw_polyline(pts, col, w, true)
	for q in [pts[0], pts[pts.size() - 1]]:
		v.draw_circle(q, w / 2.0, col)
	var hl := PackedVector2Array()
	for q in pts:
		hl.append(q + Vector2(0, -w * 0.25))
	v.draw_polyline(hl, Color(1, 1, 1, 0.30), w * 0.25, true)


func _note(c: Vector2, sz: float, col: Color) -> void:  # une croche ♪, dans le repère courant
	_ell(c, sz * 0.55, sz * 0.4, col, 0.0, -0.4)
	v.draw_line(c + Vector2(sz * 0.5, 0), c + Vector2(sz * 0.5, -sz * 1.8), col, sz * 0.2)
	v.draw_line(c + Vector2(sz * 0.5, -sz * 1.8), c + Vector2(sz * 1.1, -sz * 1.4), col, sz * 0.2)


func _delivery_bot(p: Vector2, u: float, face: float, tr: float, L: Color) -> void:
	_shadow(p, u, 0.3)
	_tf(p + Vector2(0, -absf(sin(tr * 10.0)) * u * 0.008), u, face)
	for k in 3:
		var wx := -0.18 + 0.18 * k
		v.draw_circle(Vector2(wx, -0.05), 0.05, Color("#2b2f3a"))
		v.draw_circle(Vector2(wx, -0.05), 0.02, Color("#6d7482"))
	var body := Rect2(-0.26, -0.40, 0.52, 0.32)
	v.draw_rect(body, Color("#f4f6fa") * L)
	v.draw_rect(Rect2(-0.26, -0.40, 0.52, 0.06), Color("#dfe3e9") * L)
	v.draw_rect(Rect2(-0.26, -0.18, 0.52, 0.04), Color("#2f6fd1") * L)
	v.draw_rect(body, OUTL, false, 0.014)
	var scr := Rect2(0.10, -0.33, 0.13, 0.09)  # petit écran avec des yeux
	v.draw_rect(scr, Color("#11213a"))
	v.draw_circle(scr.get_center() + Vector2(-0.03, 0), 0.015, Color("#6fe8ff"))
	v.draw_circle(scr.get_center() + Vector2(0.03, 0), 0.015, Color("#6fe8ff"))
	v.draw_line(Vector2(-0.20, -0.40), Vector2(-0.24, -0.86), Color("#6d7482"), 0.01)  # antenne et fanion
	v.draw_colored_polygon(PackedVector2Array([Vector2(-0.24, -0.86), Vector2(-0.10, -0.82), Vector2(-0.23, -0.77)]), Color("#f07c3e"))
	if fposmod(tr, 1.0) < 0.5:
		v.draw_circle(Vector2(0.0, -0.43), 0.025, Color("#7dd3fc"))
	_reset()


# ---------------------------------------------------------------- contre la façade, au-dessus

## Le chat longe la façade, s'assoit devant une vitrine un moment (il se lèche la patte), repart.
func _ev_cat_window(lay: Dictionary, tr: float) -> void:
	var u: float = lay.cell
	var pm := _pos(tr)
	var face := float(cur.dir)
	var y0: float = lay.y0 + (lay.rows + v.FACADE_H) * u
	var p := Vector2(lay.x0 + (lay.ox + float(pm[0]) + 0.5) * u, y0 + u * 0.14)
	_cat(p, u * 1.05, face, tr, "assis" if not pm[1] else "marche", _light())


func _cat(p: Vector2, u: float, face: float, tr: float, pose: String, L: Color, fur := Color("#5a5f6b")) -> void:
	_shadow(p, u, 0.2)
	_tf(p, u, face)
	var col := fur * L
	var ph := tr * 9.0
	if pose == "marche":
		for lg in [[-0.14, 0.0], [-0.08, PI], [0.10, PI * 0.5], [0.16, PI * 1.5]]:
			var sw: float = sin(ph + float(lg[1])) * 0.05
			v.draw_line(Vector2(float(lg[0]), -0.16), Vector2(float(lg[0]) + sw, -0.01), col, 0.035)
		v.draw_polyline(PackedVector2Array([Vector2(-0.20, -0.22), Vector2(-0.30, -0.34), Vector2(-0.28, -0.48)]), col, 0.035, true)
		_ell(Vector2(0.0, -0.20), 0.20, 0.07, col)
		_cat_head(Vector2(0.22, -0.30), col, false, tr)
	else:  # assis : arrière-train rond, poitrail, pattes avant droites, la queue enroulée devant les pattes
		var lick := fposmod(tr, 3.0) < 1.2
		_ell(Vector2(-0.07, -0.11), 0.12, 0.11, col)  # arrière-train
		_ell(Vector2(0.03, -0.25), 0.08, 0.15, col, 0.012, -0.22)  # poitrail
		_cap(Vector2(0.09, -0.20), Vector2(0.10, -0.02), 0.042, col.darkened(0.12), 0.01)  # patte du fond
		if not lick:
			_cap(Vector2(0.05, -0.20), Vector2(0.055, -0.02), 0.045, col, 0.01)
		# la queue : elle part du bas de l'arrière-train et s'enroule devant les pattes
		var tail := _smooth(PackedVector2Array([Vector2(-0.17, -0.06), Vector2(-0.10, -0.005), Vector2(0.02, 0.0), Vector2(0.12, -0.015), Vector2(0.16, -0.06)]))
		v.draw_polyline(tail, OUTL, 0.065, true)
		v.draw_circle(tail[tail.size() - 1], 0.0325, OUTL)
		v.draw_polyline(tail, col, 0.042, true)
		v.draw_circle(tail[tail.size() - 1], 0.021, col)
		var hc := Vector2(0.05, -0.43) + (Vector2(0.02, 0.05) if lick else Vector2.ZERO)
		if lick:  # la patte levée jusqu'à la bouche
			_cap(Vector2(0.06, -0.22), Vector2(0.11, -0.38), 0.045, col, 0.01)
		_cat_head(hc, col, lick, tr)
	_reset()


func _cat_head(hc: Vector2, col: Color, eyes_shut: bool, tr: float) -> void:
	v.draw_colored_polygon(PackedVector2Array([hc + Vector2(-0.08, -0.04), hc + Vector2(-0.07, -0.15), hc + Vector2(-0.01, -0.07)]), col)
	v.draw_colored_polygon(PackedVector2Array([hc + Vector2(0.08, -0.04), hc + Vector2(0.07, -0.15), hc + Vector2(0.01, -0.07)]), col)
	_ell(hc, 0.09, 0.08, col)
	if eyes_shut or fposmod(tr, 4.0) < 0.15:
		v.draw_line(hc + Vector2(-0.05, -0.01), hc + Vector2(-0.02, -0.01), OUTL, 0.01)
		v.draw_line(hc + Vector2(0.02, -0.01), hc + Vector2(0.05, -0.01), OUTL, 0.01)
	else:
		v.draw_circle(hc + Vector2(-0.035, -0.01), 0.016, Color("#d8e26a"))
		v.draw_circle(hc + Vector2(0.035, -0.01), 0.016, Color("#d8e26a"))
		v.draw_circle(hc + Vector2(-0.035, -0.01), 0.007, OUTL)
		v.draw_circle(hc + Vector2(0.035, -0.01), 0.007, OUTL)
	v.draw_circle(hc + Vector2(0, 0.03), 0.01, Color("#f08a9a"))


## Où tombe le pain de la dame (en cases) : un peu devant elle.
func _crumbs_x() -> float:
	return float(cur.xc) + 0.2 * float(cur.dir)


## Les morceaux de pain lancés : [instant du lancer, x au sol, voie, instant où il est mangé].
func _bread() -> Array:
	if cur.has("_bread"):
		return cur._bread
	var out: Array = []
	var st: Array = cur.stops[0]
	var t_arr: float = float(st[0]) / float(cur.speed)
	var r := RandomNumberGenerator.new()
	r.seed = int(cur.seed) + 5
	var t := t_arr + 0.55
	while t < t_arr + float(st[1]) - 0.8:
		for i in 3:
			out.append([t + 0.06 * i, _crumbs_x() + float(cur.dir) * r.randf_range(-0.8, 0.9), r.randf_range(0.20, 0.56), t + r.randf_range(2.5, 7.0)])
		t += 1.4
	cur["_bread"] = out
	return out


## Le pain : par terre (air = faux) ou en l'air, de la main de la dame jusqu'au sol (air = vrai).
func _crumbs(lay: Dictionary, tr: float, air: bool) -> void:
	var u: float = lay.cell
	var st: Array = cur.stops[0]
	var xs: float = float(cur.x0) + float(cur.dir) * float(st[0])
	var hand := _feet(lay, xs, float(LANE.get("pigeons_dame", 0.16))) + Vector2(float(cur.dir) * u * 0.26, -u * 0.54)
	for bd in _bread():
		var t0: float = bd[0]
		if tr < t0 or tr > float(bd[3]):
			continue
		var g := _feet(lay, float(bd[1]), float(bd[2]))
		if tr < t0 + 0.45:
			if air:
				var f := (tr - t0) / 0.45
				_bread_piece(hand.lerp(g, f) + Vector2(0, -sin(f * PI) * u * 0.35), u, t0 * 7.0 + f * 5.0)
		elif not air:
			_bread_piece(g, u, t0 * 7.0)


func _bread_piece(p: Vector2, u: float, rot: float) -> void:
	var pts := PackedVector2Array()
	for k in 6:
		var a := TAU * k / 6.0 + rot
		pts.append(p + Vector2(cos(a), sin(a) * 0.7) * u * (0.045 + 0.015 * float(k % 2)))
	v.draw_colored_polygon(pts, Color("#ecc98c"))
	pts.append(pts[0])
	v.draw_polyline(pts, Color("#9c6a2c"), maxf(1.0, u * 0.008), true)


## Les pigeons qui arrivent du ciel pour le pain : ils se posent, picorent, sautillent d'un morceau à
## l'autre, puis repartent après la dame. pass_name : « rue_fond », « rue » (ceux qui sont au sol, selon
## qu'ils sont derrière ou devant les passants) ou « dessus » (en vol).
func _extra_pigeons(lay: Dictionary, tr: float, pass_name: String) -> void:
	var st: Array = cur.stops[0]
	var t_arr: float = float(st[0]) / float(cur.speed)
	var t_go: float = t_arr + float(st[1])
	var u: float = lay.cell
	var dir := float(cur.dir)
	var L := _light()
	var r := RandomNumberGenerator.new()
	r.seed = int(cur.seed) + 11
	var cx := _crumbs_x()
	for k in 9:
		var land := t_arr + 1.1 + 0.55 * k + r.randf_range(0.0, 0.3)
		var leave := t_go + 0.5 + 0.30 * k + r.randf_range(0.0, 0.3)
		var gx := cx + dir * r.randf_range(-1.0, 1.1)
		var lane := r.randf_range(0.18, 0.58)
		var side := -1.0 if r.randf() < 0.5 else 1.0
		var ph0 := r.randf_range(0.0, 10.0)
		if tr < land - 1.3 or tr > leave + 1.6:
			continue
		# petits sauts d'un morceau de pain à l'autre
		var seg := floorf((tr + ph0) / 1.7)
		var fp := fposmod(tr + ph0, 1.7) / 1.7
		var o_now := 0.18 * sin(seg * 1.9 + k)
		var o_prev := 0.18 * sin((seg - 1.0) * 1.9 + k)
		var hopping := fp < 0.16 and tr > land + 0.4 and tr < leave
		var ox := lerpf(o_prev, o_now, fp / 0.16) if hopping else o_now
		var face := signf(o_now - o_prev) if absf(o_now - o_prev) > 0.01 else side
		var ground := _feet(lay, gx + ox, lane)
		if tr < land:  # il arrive en volant
			if pass_name == "dessus":
				var f := 1.0 - (land - tr) / 1.3
				var e := f * (2.0 - f)
				v._pigeon_at(ground + Vector2(side * u * 2.6, -u * 3.0).lerp(Vector2.ZERO, e) + Vector2(0, -sin(f * PI) * u * 0.4), u, -side, true, tr * 4.0 + k, L)
		elif tr > leave:  # il repart
			if pass_name == "dessus":
				var f := (tr - leave) / 1.6
				v._pigeon_at(ground + Vector2(-side * u * 3.0 * f, -u * 3.4 * f * f), u, -side, true, tr * 4.0 + k, L)
		elif (pass_name == "rue") == (lane >= 0.28) and pass_name != "dessus":
			var hop := -absf(sin(fp / 0.16 * PI)) * u * 0.05 if hopping else 0.0
			v._pigeon_at(ground + Vector2(0, hop), u, face, false, tr * 1.3 + ph0, L, not hopping)


## Un ballon de baudruche qui s'envole du trottoir et disparaît au-dessus de la façade.
func _ev_balloon(lay: Dictionary, tr: float) -> void:
	var u: float = lay.cell
	var f := tr / float(cur.dur)
	var base := _feet(lay, float(cur.x) + sin(tr * 1.3) * 0.4 + tr * 0.15, 0.2)
	var p := base + Vector2(0, -u * (0.9 + f * 3.2))
	var y_top: float = lay.y0 + lay.rows * u
	var a := clampf((p.y - (y_top - u * 0.4)) / (u * 0.8), 0.0, 1.0)
	if a <= 0.0:
		return
	var col := Color("#e23b3b", a)
	v.draw_line(p + Vector2(0, u * 0.17), p + Vector2(sin(tr * 3.0) * u * 0.05, u * 0.55), Color(OUTL, 0.5 * a), 1.0)
	v.draw_set_transform(p, sin(tr * 1.7) * 0.15, Vector2(u, u))
	_ell(Vector2.ZERO, 0.13, 0.16, col, 0.0)
	v.draw_arc(Vector2.ZERO, 0.145, 0, TAU, 16, Color(OUTL, a), 0.012, true)
	v.draw_colored_polygon(PackedVector2Array([Vector2(-0.025, 0.16), Vector2(0.025, 0.16), Vector2(0, 0.19)]), col)
	_ell(Vector2(-0.05, -0.06), 0.03, 0.05, Color(1, 1, 1, 0.5 * a), 0.0, 0.4)
	_reset()


# ---------------------------------------------------------------- dans le magasin

## Un frigo dont la lumière clignote : ses portes s'assombrissent par moments, quelques secondes.
func _ev_fridge(lay: Dictionary, tr: float) -> void:
	var u: float = lay.cell
	var on := sin(tr * 23.0) + sin(tr * 13.1) * 0.8 + sin(tr * 5.3) * 0.6 > 0.7 or tr < 0.4 or tr > float(cur.dur) - 0.6
	var flash := on and fposmod(tr * 1.7, 1.0) < 0.06
	for c: Vector2i in cur.cells:
		var x0: float = lay.x0 + (lay.ox + c.x) * u
		var y0: float = lay.y0 + (lay.oy + c.y) * u
		var fy := y0 + u * 0.05
		var door := Rect2(x0 + 3, fy + u * 0.16, u - 6, u * 0.65)
		if not on:
			v.draw_rect(door, Color(0.05, 0.07, 0.13, 0.55))
			v.draw_rect(Rect2(door.position.x, door.end.y, door.size.x, u * 0.35), Color(0.05, 0.07, 0.13, 0.12))
		elif flash:
			v.draw_rect(door, Color(1, 1, 1, 0.22))


## Le chat du magasin, endormi en boule sur le haut d'un rayon (il arrive, dort, repart).
func _ev_cat_shelf(lay: Dictionary, tr: float) -> void:
	var u: float = lay.cell
	var run: Array = cur.run
	var st: Vector2i = run[0]
	var n: int = run[1]
	var spot := float(st.x) + float(n) * 0.5
	var x: float
	var pose := "dort"
	if tr < 2.5:
		x = lerpf(float(st.x) - 0.3, spot, tr / 2.5)
		pose = "marche"
	elif tr > float(cur.dur) - 2.5:
		x = lerpf(spot, float(st.x + n) + 0.3, (tr - (float(cur.dur) - 2.5)) / 2.5)
		pose = "marche"
	else:
		x = spot
	var p := Vector2(lay.x0 + (lay.ox + x) * u, lay.y0 + (lay.oy + float(st.y)) * u + u * 0.07)
	if pose == "marche":
		_cat(p, u * 0.55, 1.0, tr, "marche", Color.WHITE, Color("#e3a25a"))
		return
	_tf(p, u * 0.55, 1.0)
	var col := Color("#e3a25a")
	var breathe := 1.0 + sin(tr * 2.0) * 0.03
	_ell(Vector2(0, -0.10), 0.22 * breathe, 0.10 * breathe, col)
	v.draw_arc(Vector2(0, -0.10), 0.16, PI * 0.2, PI * 1.0, 10, col.darkened(0.2), 0.03, true)
	var hc := Vector2(0.15, -0.14)
	v.draw_colored_polygon(PackedVector2Array([hc + Vector2(-0.07, -0.03), hc + Vector2(-0.05, -0.13), hc + Vector2(0.0, -0.06)]), col)
	v.draw_colored_polygon(PackedVector2Array([hc + Vector2(0.07, -0.03), hc + Vector2(0.05, -0.13), hc + Vector2(0.0, -0.06)]), col)
	_ell(hc, 0.08, 0.065, col)
	v.draw_line(hc + Vector2(-0.045, -0.005), hc + Vector2(-0.015, -0.005), OUTL, 0.01)
	v.draw_line(hc + Vector2(0.015, -0.005), hc + Vector2(0.045, -0.005), OUTL, 0.01)
	_reset()
	# Z z z
	var font: Font = v._font(true)
	for k in 3:
		var f := fposmod(tr * 0.5 + k / 3.0, 1.0)
		var zp := p + Vector2(u * (0.12 + 0.12 * f), -u * (0.18 + 0.35 * f))
		v.draw_string(font, zp, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(maxf(8.0, u * (0.12 + 0.08 * f))), Color(OUTL, 1.0 - f))


## Une mouche qui tourne autour du robot (dessinée avec les robots).
func _ev_fly(lay: Dictionary, tr: float) -> void:
	var w = v.world
	var i: int = cur.rb
	if i >= w.robots.size():
		return
	var u: float = lay.cell
	var ci: CanvasItem = v._cv()
	var c: Vector2 = v._robot_center(lay, w.robots[i])
	var a := tr * 4.2
	var p := c + Vector2(cos(a) * u * 0.42, -u * 0.35 + sin(a * 1.7) * u * 0.18)
	var buzz := sin(tr * 90.0)
	ci.draw_circle(p, maxf(1.6, u * 0.025), OUTL)
	ci.draw_circle(p + Vector2(-u * 0.02, -u * 0.025 - buzz * u * 0.01), maxf(1.4, u * 0.022), Color(0.8, 0.9, 1.0, 0.7))
	ci.draw_circle(p + Vector2(u * 0.02, -u * 0.025 + buzz * u * 0.01), maxf(1.4, u * 0.022), Color(0.8, 0.9, 1.0, 0.7))
	var back := p - Vector2(cos(a + 1.5), sin(a + 1.5)) * u * 0.10
	ci.draw_line(back, back + Vector2(-u * 0.04, 0), Color(OUTL, 0.4), 1.0)
	ci.draw_line(back + Vector2(0, u * 0.03), back + Vector2(-u * 0.03, u * 0.03), Color(OUTL, 0.3), 1.0)


## Des notes de musique au-dessus du client qui danse en attendant son tour.
func _ev_dance_notes(lay: Dictionary, tr: float) -> void:
	var cl: Dictionary = cur.cl
	if cl.state != "actif":
		return
	var u: float = lay.cell
	var vp: Vector2 = v._thief_visual(cl)
	var c := Vector2(lay.x0 + (lay.ox + vp.x + 0.5) * u, lay.y0 + (lay.oy + vp.y + 0.5) * u)
	c.y -= v._counter_lift(vp) * u
	var head := c + Vector2(0, u * (0.36 - 0.95))
	v.draw_set_transform(head, 0.0, Vector2(u, u))
	for k in 2:
		var f := fposmod(tr * 0.8 + k * 0.5, 1.0)
		_note(Vector2(0.15 + 0.15 * sin(f * 6.0 + k), -0.1 - f * 0.5), 0.07, Color(Color("#2f6fd1"), 1.0 - f))
	_reset()


# ---------------------------------------------------------------- utilitaires

func _interior_rect() -> Rect2:
	var w = v.world
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for p in w.cells:
		if v._interior(p):
			mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
			mx = Vector2(maxf(mx.x, p.x + 1), maxf(mx.y, p.y + 1))
	return Rect2(mn, mx - mn)


func _shelf_runs() -> Array:
	var out: Array = []
	for p in v.world.cells:
		if v.world.cells[p] == "rayon" and not v._same(p + Vector2i(-1, 0), "rayon"):
			var run: Array = v._shelf_run(p)
			if int(run[1]) >= 3:
				out.append(run)
	return out


func _serving(k: Vector2i) -> bool:
	for cl in v.world.clients:
		if cl.state == "actif" and cl.has("co") and cl.co.k == k:
			return true
	return false


func _lamp_near(x: float) -> float:  # abscisse d'un réverbère (ils sont tous les 5 cases)
	var c := int(round((x - 2.5) / 5.0)) * 5 + 2
	return float(c) + 0.5


func _pigeon_mid() -> float:
	var w = v.world
	var span := float(w.sidewalk_x.y - w.sidewalk_x.x)
	return float(w.sidewalk_x.x) + span * 0.6


## (captures) Où regarder : le pixel autour duquel se passe l'événement en cours.
func focus(lay: Dictionary) -> Vector2:
	if cur.is_empty():
		return Vector2.ZERO
	var u: float = lay.cell
	var tr: float = v.ev_t - float(cur.t0)
	var id: String = cur.id
	match id:
		"baudruche":
			return _feet(lay, float(cur.x), 0.2) + Vector2(0, -u * 1.6)
		"chat_vitrine":
			var y0: float = lay.y0 + (lay.rows + v.FACADE_H) * u
			return Vector2(lay.x0 + (lay.ox + float(_pos(tr)[0]) + 0.5) * u, y0 + u * 0.1)
		"frigo":
			var c: Vector2i = cur.cells[0]
			return Vector2(lay.x0 + (lay.ox + c.x + 1.0) * u, lay.y0 + (lay.oy + c.y + 1.6) * u)
		"chat_rayon":
			var run: Array = cur.run
			var st: Vector2i = run[0]
			return Vector2(lay.x0 + (lay.ox + float(st.x) + float(run[1]) * 0.5) * u, lay.y0 + (lay.oy + float(st.y)) * u + u * 0.2)
		"mouche":
			return v._robot_center(lay, v.world.robots[int(cur.rb)])
		"baille":
			var k: Vector2i = cur.k
			return Vector2(lay.x0 + (lay.ox + float(k.x) + 0.7) * u, lay.y0 + (lay.oy + float(k.y)) * u + u * 0.2)
		"danse":
			var vp: Vector2 = v._thief_visual(cur.cl)
			return Vector2(lay.x0 + (lay.ox + vp.x + 0.5) * u, lay.y0 + (lay.oy + vp.y) * u)
	return _feet(lay, float(_pos(tr)[0]), float(LANE.get(id, 0.16))) + Vector2(0, -u * 0.85)
