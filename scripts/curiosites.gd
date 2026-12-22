extends RefCounted
## Curiosités : de petits événements rares, purement décoratifs (un vélo qui passe, un chien qui
## court, un néon qui grésille…). Ils ne changent rien au jeu : ni la simulation (tirage au sort à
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
	"chien_pigeons": [2.0, "rue"], "ballon_enfant": [2.0, "rue"], "facteur": [3.0, "rue"], "livreur_velo": [2.0, "rue"],
	"poussette": [3.0, "rue"], "epaules": [2.0, "rue"], "baguette": [3.0, "rue"], "balayeur": [2.0, "rue"],
	"pigeons_dame": [1.5, "rue"], "chat_vitrine": [2.0, "rue"], "baudruche": [2.0, "rue"],
	"ecoliers": [1.0, "rue"], "canards": [0.8, "rue"], "caddie_fou": [0.8, "rue"], "cartons": [1.0, "rue"],
	"monocycle": [0.7, "rue"], "jongleur": [0.7, "rue"], "banane": [0.5, "rue"], "fanfare": [0.5, "rue"],
	"robot_livreur": [0.7, "rue"], "canard_geant": [0.5, "rue"], "python": [0.5, "rue"],
	"neon": [2.0, "magasin"], "annonce": [2.0, "magasin"], "chat_rayon": [1.0, "magasin"], "mouche": [2.0, "magasin"],
	"baille": [2.0, "magasin"], "danse": [2.0, "magasin"],
}
## Vitesse (cases par seconde) et voie sur le trottoir (0 : contre la façade, 0,28 : les passants).
const SPEED := {"velo": 3.2, "tandem": 2.8, "chien": 4.2, "ballon_pied": 1.5, "trottinette": 2.6, "skate": 2.4,
	"rollers": 2.2, "chien_laisse": 1.6, "chien_pigeons": 4.6, "ballon_enfant": 2.2, "facteur": 2.8, "livreur_velo": 3.4,
	"poussette": 1.1, "epaules": 1.2, "baguette": 1.4, "balayeur": 0.6, "pigeons_dame": 1.0, "chat_vitrine": 1.2,
	"ecoliers": 1.0, "canards": 0.8, "caddie_fou": 2.4, "cartons": 0.9, "monocycle": 1.4, "jongleur": 1.0,
	"banane": 0.8, "fanfare": 0.8, "robot_livreur": 0.7, "canard_geant": 1.1, "python": 1.1}
const LANE := {"velo": 0.38, "tandem": 0.38, "chien": 0.34, "trottinette": 0.36, "skate": 0.36, "rollers": 0.34,
	"facteur": 0.38, "livreur_velo": 0.40, "chien_pigeons": 0.34, "caddie_fou": 0.30, "chat_vitrine": -0.72}
const ANNONCES := ["M. Dupont est attendu à l'accueil.", "Le propriétaire d'une trottinette rouge est prié de venir à l'accueil.",
	"Petit Léo attend sa maman à la caisse 1.", "Promotion exceptionnelle au rayon fromages !",
	"Les chariots ne sont pas des voitures de course. Merci.", "Un parapluie bleu a été trouvé au rayon pâtes."]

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
			e.stops = [[absf(float(e.xc) - 0.9 * float(e.dir) - float(e.x0)), 9.0]]
		"chat_vitrine":
			e.stops = [[span * rng.randf_range(0.4, 0.6), 8.0]]
		"jongleur":  # il s'arrête devant la vitrine, loin de la porte (et de la file qui attend devant)
			var xs := (sx0 + sx1) / 2.0
			for c in w.cells:
				if w.cells[c] == "entree" and absf(xs - float(c.x)) < 5.0:
					xs = minf(float(c.x) + 5.0, sx1 - 2.0)
			if absf(_lamp_near(xs) - xs) < 1.2:  # pas juste devant un réverbère
				xs += 1.6
			e.stops = [[absf(xs - float(e.x0)), 7.0]]
		"baudruche":
			e["dur"] = 7.0
			e["x"] = rng.randf_range(sx0 + 2.0, sx1 - 2.0)
		"neon":
			e["dur"] = 5.5
			var sr: Rect2 = _interior_rect()
			e["c"] = Vector2(rng.randf_range(sr.position.x + 1.5, sr.end.x - 1.5), rng.randf_range(sr.position.y + 1.0, sr.end.y - 1.0))
		"annonce":
			e["dur"] = 6.5
			e["text"] = ANNONCES[rng.randi_range(0, ANNONCES.size() - 1)]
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
			for cl in w.clients:
				if cl.state == "actif" and cl.get("stage", "") == "file":
					cands.append(cl)
			if cands.is_empty():
				return false
			e["cl"] = cands[rng.randi_range(0, cands.size() - 1)]
			e["dur"] = 6.0
	for st in e.stops:
		e.dur = float(e.dur) + float(st[1])
	cur = e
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
	var xs: Array = [_pos(v.ev_t - float(cur.t0))[0]]
	return xs


## Ce qui arrive aux pigeons : {} rien de spécial ; {"fly": f} ils s'envolent (f de 0 à 1, puis ils
## reviennent) ; {"x": x} ils viennent picorer les miettes.
func pigeon_fx(k: int, x: float) -> Dictionary:
	if cur.is_empty():
		return {}
	var tr: float = v.ev_t - float(cur.t0)
	if cur.id == "chien_pigeons":
		var dx: float = _pos(tr)[0]
		var d := float(cur.dir) * (x - dx)
		# le chien arrive : envol quand il est à 1,5 case ; retour une fois l'événement presque fini
		var t_hit := (absf(x - float(cur.x0)) - 1.5) / float(cur.speed)
		var f := clampf((tr - t_hit) / 1.6, 0.0, 1.0)
		var back := clampf((float(cur.dur) - tr) / 1.5, 0.0, 1.0)
		if d < -3.0 and f <= 0.0:
			return {}
		return {"fly": minf(f, back), "dir": float(cur.dir)}
	if cur.id == "pigeons_dame":
		var st: Array = cur.stops[0]
		var t_arr: float = float(st[0]) / float(cur.speed)
		var g := clampf((tr - t_arr - 0.8) / 2.0, 0.0, 1.0) * clampf((t_arr + float(st[1]) + 3.0 - tr) / 2.0, 0.0, 1.0)
		if g <= 0.0:
			return {}
		return {"x": lerpf(x, float(cur.xc) + 0.35 + 0.5 * k, g)}
	return {}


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
				_crumbs(lay, tr)
		"rue_fond", "rue":
			if DEFS[id][1] == "rue" and id != "baudruche" and id != "chat_vitrine":
				var lane := float(LANE.get(id, 0.16))
				if (lane < 0.28) == (pass_name == "rue_fond"):
					_draw_street(lay, tr)
		"magasin":
			if id == "chat_rayon":
				_ev_cat_shelf(lay, tr)
		"dessus":
			match id:
				"baudruche":
					_ev_balloon(lay, tr)
				"neon":
					_ev_neon(lay, tr)
				"annonce":
					_ev_announce(lay, tr)
				"danse":
					_ev_dance_notes(lay, tr)
				"pigeons_dame":
					_extra_pigeons(lay, tr)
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
		"livreur_velo":
			_cycle(lay, x, lane, face, tr, _tenue(r, {"tc": 7, "ac": 0}), look, Color("#3a3f4b"), "cube")
		"tandem":
			_cycle(lay, x, lane, face, tr, _tenue(r), look, Color("#3fb6b0"), "tandem", _tenue(r))
		"chien":
			_dog(_feet(lay, x, lane), u, face, tr, "court", Color("#c98b4e") * L, 1.0)
		"chien_pigeons":
			_dog(_feet(lay, x, lane), u, face, tr, "court", Color("#f2f0ea") * L, 0.95)
		"chien_laisse":
			var stopped := not moving
			var dog_x := x + 0.85 * face
			var dp := _feet(lay, dog_x, lane + 0.04)
			var hp := _human(lay, x, lane, face, moving, _tenue(r), look, {"_tt": tt, "_rot": -0.10 * face if moving else 0.0, "_hand": Vector2(0.16, -0.40)})
			_dog(dp, u, face, tr, "renifle" if stopped else "tire", Color("#3a2a1d") * L, 0.85)
			var hand := hp + Vector2(face * u * 0.24, -u * 0.40)
			v.draw_line(hand, dp + Vector2(face * u * 0.14, -u * 0.28), Color("#d63c32"), maxf(1.0, u * 0.015))
		"ballon_pied":
			_human(lay, x, lane, face, true, _tenue(r, {"bs": 1}), look, {"_tt": tt})
			var kick := absf(sin(tt * PI))
			var bx := x + face * (0.24 + 0.22 * kick)
			_ball(_feet(lay, bx, lane + 0.02), u, tr * float(cur.speed) / 0.09 * face, 0.075, -absf(sin(tt * PI * 2.0)) * 0.05)
		"ballon_enfant":
			var bx := x + face * 1.1
			_ball(_feet(lay, bx, lane + 0.02), u, tr * float(cur.speed) / 0.09 * face, 0.09, -absf(sin(tr * 5.0)) * 0.08, Color("#e85d4a"))
			_human(lay, x, lane, face, true, _tenue(r, {"bs": 1}), look, {"_tt": tr * 2.4, "_scale": 0.68, "_hand": Vector2(0.10, -0.58)})
		"trottinette":
			_scooter(lay, x, lane, face, tr, _tenue(r), look)
		"skate":
			_skate(lay, x, lane, face, tr, _tenue(r, {"ac": 3}), look)
		"rollers":
			var ph := sin(tr * 3.0)
			_human(lay, x, lane, face, true, _tenue(r, {"bs": 1}), look, {"_tt": tr * 0.9, "_rot": 0.10 * face, "_hand": Vector2(-0.12 + 0.2 * ph, -0.34)})
			var fp := _feet(lay, x, lane)
			_tf(fp, u, face, 0.0)
			for sx: float in [-0.06, 0.06]:
				v.draw_line(Vector2(sx - 0.06, 0.02), Vector2(sx + 0.07, 0.02), Color("#3a3f4b"), 0.02)
				for wx: float in [-0.04, 0.04]:
					v.draw_circle(Vector2(sx + wx, 0.035), 0.018, Color("#f2b134"))
			_reset()
		"poussette":
			var hp := _human(lay, x, lane, face, true, _tenue(r), look, {"_tt": tt, "_hand": Vector2(0.20, -0.42)})
			_pram(hp + Vector2(face * u * 0.52, 0), u, face, tr, L)
		"epaules":
			var tn := _tenue(r)
			var kid := _tenue(r, {"bs": 1, "ac": 0})
			var hp := _feet(lay, x, lane)
			# l'enfant (derrière la tête de l'adulte), l'adulte, puis les jambes de l'enfant devant
			var bob := -absf(sin(tt * PI)) * 0.025
			_human(lay, x - 0.02 * face, lane - 0.80 + bob, face, false, kid, look + 7, {"_scale": 0.6, "_legs": false, "_noshadow": true, "_hand": Vector2(0.16, -0.20)})
			_human(lay, x, lane, face, true, tn, look, {"_tt": tt})
			_tf(hp + Vector2(0, -u * 0.80) + Vector2(0, bob * u), u, face)
			var pants: Color = v.T_BOTTOM_COLS[int(kid.bc)] * L
			for k in 2:
				var hx := 0.02 + 0.03 * k
				_cap(Vector2(hx, -0.32), Vector2(hx + 0.10, -0.16), 0.05, pants, 0.008)
				_ell(Vector2(hx + 0.12, -0.15), 0.035, 0.022, Color("#2b2f3a"), 0.006)
			_reset()
		"baguette":
			var hp := _human(lay, x, lane, face, true, _tenue(r), look, {"_tt": tt, "_hand": Vector2(0.04, -0.36)})
			var b := -absf(sin(tt * PI)) * u * 0.025
			_tf(hp + Vector2(0, b), u, face)
			var a := Vector2(-0.24, -0.30)
			var c := Vector2(0.30, -0.50)
			_cap(a, c, 0.06, Color("#e0a04a") * L, 0.008)
			for k in 4:
				var q := a.lerp(c, 0.2 + 0.18 * k)
				v.draw_line(q + Vector2(-0.015, -0.02), q + Vector2(0.02, 0.012), Color("#b9742e") * L, 0.01)
			v.draw_circle(Vector2(0.04, -0.36), 0.03, v.T_SKINS[3] * L)
			_reset()
		"balayeur":
			var sweep := sin(tr * 4.0) if not moving else sin(tr * 2.0) * 0.4
			var hp := _human(lay, x, lane, face, moving, _tenue(r, {"tc": 5, "ac": 3, "ts": 0, "bc": 4}), look,
				{"_tt": tt, "_hand": Vector2(0.14 + 0.06 * sweep, -0.38)})
			_tf(hp, u, face)
			v.draw_line(Vector2(-0.14, -0.33), Vector2(0.14, -0.33), Color("#e6ff3a") * L, 0.03)
			var top := Vector2(0.14 + 0.06 * sweep, -0.38)
			var foot := Vector2(0.40 + 0.10 * sweep, -0.02)
			v.draw_line(top + (top - foot).normalized() * 0.10, foot, Color("#8a6d4b") * L, 0.022)
			var n := (foot - top).normalized()
			var perp := Vector2(-n.y, n.x)
			v.draw_colored_polygon(PackedVector2Array([foot - perp * 0.07, foot + perp * 0.07, foot + perp * 0.10 + n * 0.06, foot - perp * 0.10 + n * 0.06]), Color("#5cb85c") * L)
			_reset()
		"pigeons_dame":
			var throw := (not moving) and fposmod(float(pm[2]) if pm.size() > 2 else 0.0, 1.4) < 0.5
			_human(lay, x, lane, face, moving, _tenue(r, {"hs": 2, "hc": 6, "bs": 2, "ac": 5}), look,
				{"_tt": tt * 0.8, "_hand": Vector2(0.20, -0.46) if throw else Vector2(0.10, -0.34)})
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
		"caddie_fou":
			var wob := sin(tr * 7.0) * 0.06
			_runaway_cart(_feet(lay, x, lane), u, face, tr, wob, L)
		"cartons":
			var sway := sin(tr * 2.3) * 0.05 + sin(tr * 0.9) * 0.04
			var hp := _human(lay, x, lane, face, true, _tenue(r), look, {"_tt": tt, "_hand": Vector2(0.20, -0.40), "_rot": -0.05 * face})
			_boxes(hp, u, face, sway, L, r)
		"monocycle":
			_unicycle(lay, x, lane, face, tr, _tenue(r, {"ac": 0, "bs": 0}), look)
		"jongleur":  # en marchant, il jongle un peu ; à l'arrêt, il se tourne vers nous et lance plus haut
			if moving:
				var hp := _human(lay, x, lane, face, true, _tenue(r, {"ts": 1, "tc": 0}), look, {"_tt": tt, "_hand": Vector2(0.18, -0.46)})
				_juggle(hp, u, face, tr, L, false)
			else:
				var hp := _human(lay, x, lane, 1.0, false, _tenue(r, {"ts": 1, "tc": 0}), look, {"_vert": 1, "_jug": tr})
				_juggle(hp, u, 1.0, tr, L, true)
		"banane":
			_banana(_feet(lay, x, lane), u, face, tr, L)
		"fanfare":
			for k in range(3, -1, -1):
				var xk := x - face * 0.75 * k
				var mp := _human(lay, xk, lane + 0.03 * (k % 2), face, true, _tenue(r, {"tc": 0, "ts": 2, "bc": 0, "bs": 0, "ac": 0}), look + k,
					{"_tt": tt + k * 0.25, "_hand": Vector2(0.22, -0.52) if k != 3 else Vector2(0.16, -0.40)})
				_band_gear(mp, u, face, tr, k, L)
		"robot_livreur":
			_delivery_bot(_feet(lay, x, lane), u, face, tr, L)
		"canard_geant":
			var hp := _human(lay, x, lane, face, true, _tenue(r), look, {"_tt": tt, "_hand": Vector2(0.22, -0.48)})
			_big_duck(hp + Vector2(0, -absf(sin(tt * PI)) * u * 0.025), u, face, L)
		"python":
			var hp := _human(lay, x, lane, face, true, _tenue(r, {"ac": 2}), look, {"_tt": tt, "_hand": Vector2(0.22, -0.44)})
			_terrarium(hp + Vector2(0, -absf(sin(tt * PI)) * u * 0.025), u, face, tr, L)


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
			var back := _from_person(Vector2(-0.22, -0.62), o, rot, face)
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


func _dog(p: Vector2, u: float, face: float, tr: float, gait: String, col: Color, sc: float) -> void:
	_shadow(p, u, 0.24 * sc)
	var s := u * sc
	var bob := 0.0
	var ph := tr * (14.0 if gait == "court" else 7.0)
	if gait == "court":
		bob = -absf(sin(ph)) * 0.04
	_tf(p + Vector2(0, bob * s), s, face)
	var dark := col.darkened(0.25)
	# pattes (deux paires, en opposition)
	var legs := [[-0.16, 0.0], [-0.10, PI], [0.12, PI * 0.5], [0.18, PI * 1.5]]
	for lg in legs:
		var swing := 0.0 if gait == "renifle" else sin(ph + float(lg[1])) * (0.09 if gait == "court" else 0.05)
		var top := Vector2(float(lg[0]), -0.20)
		v.draw_line(top, Vector2(float(lg[0]) + swing, -0.02), dark if int(lg[1] * 10) % 2 == 0 else col, 0.045)
		v.draw_circle(Vector2(float(lg[0]) + swing, -0.02), 0.024, dark)
	# queue qui remue
	var wag := sin(tr * 12.0) * 0.35
	var tail := PackedVector2Array([Vector2(-0.22, -0.26), Vector2(-0.30, -0.36 + wag * 0.05), Vector2(-0.34, -0.46 + wag * 0.08)])
	v.draw_polyline(tail, col, 0.04, true)
	_ell(Vector2(0.0, -0.25), 0.24, 0.10, col)
	var down := 0.10 if gait == "renifle" else 0.0
	var hc := Vector2(0.24, -0.36 + down)
	_ell(hc + Vector2(0.09, 0.03), 0.07, 0.05, col)  # museau
	_ell(hc, 0.09, 0.085, col)
	v.draw_circle(hc + Vector2(0.155, 0.02), 0.022, OUTL)  # truffe
	v.draw_circle(hc + Vector2(0.03, -0.02), 0.014, OUTL)
	_ell(hc + Vector2(-0.05, -0.02), 0.035, 0.07, dark, 0.01, 0.4 + (0.3 if gait == "court" else 0.0))  # oreille
	v.draw_line(hc + Vector2(-0.06, 0.07), hc + Vector2(0.02, 0.08), Color("#d63c32"), 0.025)  # collier
	if gait == "court":
		_ell(hc + Vector2(0.12, 0.08), 0.02, 0.03, Color("#f08a9a"), 0.006)  # langue
	_reset()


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


func _runaway_cart(p: Vector2, u: float, face: float, tr: float, wob: float, L: Color) -> void:
	_shadow(p, u, 0.36)
	_tf(p + Vector2(0, -absf(sin(tr * 9.0)) * u * 0.02), u, face, wob)
	var basket := PackedVector2Array([Vector2(-0.30, -0.62), Vector2(0.30, -0.62), Vector2(0.24, -0.26), Vector2(-0.22, -0.26)])
	v.draw_colored_polygon(basket, Color(0.79, 0.82, 0.86, 0.45))
	for k in range(1, 6):
		v.draw_line(Vector2(-0.30 + k * 0.10, -0.62), Vector2(-0.22 + k * 0.077, -0.26), Color("#8d98a8"), 0.008)
	basket.append(basket[0])
	v.draw_polyline(basket, Color("#6d7888"), 0.018, true)
	v.draw_line(Vector2(-0.18, -0.26), Vector2(-0.18, -0.06), Color("#6d7888"), 0.018)
	v.draw_line(Vector2(0.20, -0.26), Vector2(0.20, -0.06), Color("#6d7888"), 0.018)
	v.draw_line(Vector2(-0.18, -0.08), Vector2(0.20, -0.08), Color("#6d7888"), 0.014)
	v.draw_line(Vector2(-0.30, -0.62), Vector2(-0.40, -0.70), Color("#6d7888"), 0.02)
	_cap(Vector2(-0.44, -0.72), Vector2(-0.36, -0.68), 0.04, Color("#d63c32") * L, 0.0)
	for wx: float in [-0.18, 0.20]:
		v.draw_circle(Vector2(wx, -0.04), 0.04, Color("#333333"))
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


## Trois balles : en marchant, petites paraboles devant lui ; à l'arrêt (de face), une cascade
## d'une main à l'autre, au-dessus de sa tête.
func _juggle(hp: Vector2, u: float, face: float, tr: float, L: Color, show: bool) -> void:
	_tf(hp, u, face)
	var cols := [Color("#e85d4a"), Color("#f2b134"), Color("#4a90d9")]
	var rate := 0.9 if show else 1.2
	for k in 3:
		var ph := tr * rate + k / 3.0
		var f := fposmod(ph, 1.0)
		var right := int(floor(ph)) % 2 == 0
		var pos: Vector2
		var rr := 0.065 if show else 0.05
		if show:
			var xa := -0.21 if right else 0.21
			pos = Vector2(lerpf(xa, -xa, f), -0.44 - sin(f * PI) * 0.95)
		else:
			var xa := 0.02 if right else 0.26
			pos = Vector2(lerpf(xa, 0.28 - xa, f), -0.50 - sin(f * PI) * 0.70)
		v.draw_circle(pos, rr + 0.012, OUTL)
		v.draw_circle(pos, rr, cols[k] * L)
		v.draw_circle(pos + Vector2(-0.35, -0.35) * rr, rr * 0.35, Color(1, 1, 1, 0.55))
	_reset()


func _banana(p: Vector2, u: float, face: float, tr: float, L: Color) -> void:
	var ph := tr * float(cur.speed) * 0.75 * PI * 2.0
	_shadow(p, u, 0.26)
	_tf(p + Vector2(0, -absf(sin(ph / 2.0)) * u * 0.03), u, face)
	for sx: float in [-1.0, 1.0]:  # jambes
		var sw := sin(ph) * 0.05 * sx
		_cap(Vector2(sx * 0.07, -0.26), Vector2(sx * 0.07 + sw, -0.03), 0.06, Color("#2b2f3a"), 0.0)
	# le costume : une banane courbe
	var pts: Array = []
	for k in 11:
		var a := -PI * 0.5 + (k / 10.0 - 0.5) * 1.6
		pts.append(Vector2(0.55 * cos(a) - 0.38, -0.80 + 0.55 * sin(a) * 1.0))
	var outline := PackedVector2Array()
	for k in 11:
		outline.append(Vector2(-0.16 + 0.32 * k / 10.0 + sin(k / 10.0 * PI) * 0.04, -1.36 + 0.02 * sin(k * 0.6)))
	var body := PackedVector2Array([Vector2(-0.20, -0.25), Vector2(-0.24, -0.70), Vector2(-0.18, -1.15), Vector2(-0.06, -1.40),
		Vector2(0.04, -1.42), Vector2(0.10, -1.30), Vector2(0.18, -1.0), Vector2(0.22, -0.60), Vector2(0.18, -0.26)])
	v.draw_colored_polygon(body, Color("#f6d84a") * L)
	body.append(body[0])
	v.draw_polyline(body, OUTL, 0.014, true)
	v.draw_line(Vector2(-0.06, -1.40), Vector2(-0.04, -1.50), Color("#6b4a26"), 0.04)  # la queue de la banane
	v.draw_polyline(PackedVector2Array([Vector2(-0.10, -1.2), Vector2(-0.12, -0.8), Vector2(-0.10, -0.4)]), Color("#e3b93a") * L, 0.02, true)
	# visage
	v.draw_circle(Vector2(0.02, -0.98), 0.03, OUTL)
	v.draw_circle(Vector2(0.12, -0.98), 0.025, OUTL)
	v.draw_arc(Vector2(0.07, -0.90), 0.05, PI * 0.15, PI * 0.85, 8, OUTL, 0.014, true)
	# bras qui fait coucou
	var wave := sin(tr * 6.0) * 0.4
	var sh := Vector2(0.16, -0.70)
	var hd := sh + Vector2(0.10, -0.22).rotated(wave)
	_cap(sh, hd, 0.055, Color("#f6d84a") * L)
	v.draw_circle(hd, 0.04, Color.WHITE)
	v.draw_arc(hd, 0.04, 0, TAU, 12, OUTL, 0.01, true)
	_reset()


func _band_gear(mp: Vector2, u: float, face: float, tr: float, k: int, L: Color) -> void:
	_tf(mp, u, face)
	# shako
	v.draw_rect(Rect2(-0.12, -1.10, 0.24, 0.20), Color("#2c3e66") * L)
	v.draw_rect(Rect2(-0.12, -1.10, 0.24, 0.20), OUTL, false, 0.01)
	v.draw_rect(Rect2(-0.13, -0.92, 0.26, 0.03), Color("#f2c230"))
	v.draw_circle(Vector2(0.0, -1.12), 0.03, Color("#f4f6fa"))
	var gold := Color("#e8b84a") * L
	match k:
		0:  # trompette
			v.draw_line(Vector2(0.14, -0.66), Vector2(0.40, -0.62), gold, 0.03)
			v.draw_colored_polygon(PackedVector2Array([Vector2(0.38, -0.62), Vector2(0.48, -0.70), Vector2(0.48, -0.54)]), gold)
		1:  # clarinette
			v.draw_line(Vector2(0.12, -0.64), Vector2(0.30, -0.32), Color("#2b2f3a"), 0.03)
		2:  # tuba
			v.draw_arc(Vector2(0.10, -0.46), 0.14, -PI * 0.5, PI * 0.9, 16, gold, 0.06, true)
			v.draw_colored_polygon(PackedVector2Array([Vector2(0.10, -0.60), Vector2(0.02, -0.84), Vector2(0.26, -0.84)]), gold)
		3:  # tambour
			var hit := absf(sin(tr * 8.0))
			_ell(Vector2(0.18, -0.36), 0.12, 0.05, Color("#f4f6fa") * L, 0.01)
			v.draw_rect(Rect2(0.06, -0.36, 0.24, 0.14), Color("#e85d4a") * L)
			v.draw_rect(Rect2(0.06, -0.36, 0.24, 0.14), OUTL, false, 0.01)
			v.draw_line(Vector2(0.14, -0.40), Vector2(0.20, -0.44 - 0.10 * hit), Color("#8a6d4b"), 0.015)
	# des notes qui s'envolent
	if k == 0 or k == 2:
		var f := fposmod(tr * 0.7 + k * 0.3, 1.0)
		_note(Vector2(0.40 + f * 0.2, -0.80 - f * 0.6), 0.06, Color(OUTL, 1.0 - f))
	_reset()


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


func _big_duck(hp: Vector2, u: float, face: float, L: Color) -> void:
	_tf(hp, u, face)
	var y := Color("#f6d84a") * L
	_ell(Vector2(0.30, -0.50), 0.24, 0.16, y, 0.014)
	_ell(Vector2(0.44, -0.76), 0.12, 0.11, y, 0.014)
	v.draw_colored_polygon(PackedVector2Array([Vector2(0.54, -0.76), Vector2(0.66, -0.72), Vector2(0.54, -0.68)]), Color("#f07c3e"))
	v.draw_circle(Vector2(0.48, -0.80), 0.018, OUTL)
	v.draw_colored_polygon(PackedVector2Array([Vector2(0.08, -0.56), Vector2(0.02, -0.66), Vector2(0.14, -0.58)]), y)
	_reset()


func _terrarium(hp: Vector2, u: float, face: float, tr: float, L: Color) -> void:
	_tf(hp, u, face)
	var r := Rect2(0.06, -0.66, 0.46, 0.30)
	v.draw_rect(r, Color(0.75, 0.88, 0.80, 0.6))
	v.draw_rect(Rect2(r.position.x, r.end.y - 0.06, r.size.x, 0.06), Color("#c9a46a") * L)
	for k in 3:
		_ell(Vector2(0.12 + 0.15 * k, -0.42), 0.05, 0.03, Color("#4f9a55") * L, 0.0, -0.5)
	# le serpent, enroulé, qui sort un peu la tête
	var pts := PackedVector2Array()
	for k in 18:
		var a := k * 0.7
		pts.append(Vector2(0.28, -0.46) + Vector2(cos(a), sin(a) * 0.35) * (0.10 - k * 0.003))
	v.draw_polyline(pts, Color("#7fae3e") * L, 0.035, true)
	var head := Vector2(0.40 + 0.02 * sin(tr * 2.0), -0.54)
	_ell(head, 0.035, 0.025, Color("#7fae3e") * L, 0.008)
	if fposmod(tr, 1.6) < 0.25:
		v.draw_line(head + Vector2(0.03, 0), head + Vector2(0.07, 0.01), Color("#d63c32"), 0.008)
	v.draw_rect(r, OUTL, false, 0.012)
	v.draw_line(r.position + Vector2(0.04, 0.04), Vector2(r.position.x + 0.14, r.end.y - 0.08), Color(1, 1, 1, 0.5), 0.012)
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


func _cat(p: Vector2, u: float, face: float, tr: float, pose: String, L: Color) -> void:
	_shadow(p, u, 0.2)
	_tf(p, u, face)
	var col := Color("#5a5f6b") * L
	var ph := tr * 9.0
	if pose == "marche":
		for lg in [[-0.14, 0.0], [-0.08, PI], [0.10, PI * 0.5], [0.16, PI * 1.5]]:
			var sw: float = sin(ph + float(lg[1])) * 0.05
			v.draw_line(Vector2(float(lg[0]), -0.16), Vector2(float(lg[0]) + sw, -0.01), col, 0.035)
		v.draw_polyline(PackedVector2Array([Vector2(-0.20, -0.22), Vector2(-0.30, -0.34), Vector2(-0.28, -0.48)]), col, 0.035, true)
		_ell(Vector2(0.0, -0.20), 0.20, 0.07, col)
		_cat_head(Vector2(0.22, -0.30), col, false, tr)
	else:  # assis, la queue enroulée ; il se lèche la patte de temps en temps
		var lick := fposmod(tr, 3.0) < 1.2
		_ell(Vector2(0.0, -0.20), 0.12, 0.20, col)
		v.draw_arc(Vector2(0.04, -0.04), 0.14, PI * 0.0, PI * 0.9, 10, col, 0.04, true)
		var hc := Vector2(0.04, -0.46) + (Vector2(0.02, 0.06) if lick else Vector2.ZERO)
		if lick:
			_cap(Vector2(0.06, -0.24), Vector2(0.10, -0.40), 0.05, col, 0.008)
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


## Les miettes que la dame lance aux pigeons.
func _crumbs(lay: Dictionary, tr: float) -> void:
	var st: Array = cur.stops[0]
	var t_arr: float = float(st[0]) / float(cur.speed)
	if tr < t_arr + 0.4 or tr > t_arr + float(st[1]) + 4.0:
		return
	var u: float = lay.cell
	var n := mini(12, int((tr - t_arr) * 2.0))
	var r := RandomNumberGenerator.new()
	r.seed = int(cur.seed) + 5
	for k in n:
		var cx: float = float(cur.xc) + r.randf_range(-0.2, 1.4)
		var p := _feet(lay, cx, r.randf_range(0.2, 0.5))
		v.draw_circle(p, maxf(1.0, u * 0.012), Color("#e3c08a"))


## Trois pigeons de plus qui arrivent en volant pour les miettes, puis repartent.
func _extra_pigeons(lay: Dictionary, tr: float) -> void:
	var st: Array = cur.stops[0]
	var t_arr: float = float(st[0]) / float(cur.speed)
	var t_end: float = t_arr + float(st[1]) + 3.0
	var u: float = lay.cell
	for k in 3:
		var land := t_arr + 1.0 + 0.6 * k
		var leave := t_end + 0.4 * k
		if tr < land - 1.2 or tr > leave + 1.4:
			continue
		var gx: float = float(cur.xc) + 0.1 + 0.42 * k
		var ground := _feet(lay, gx, 0.42 - 0.08 * k)
		var fly := 0.0
		if tr < land:
			fly = (land - tr) / 1.2
		elif tr > leave:
			fly = (tr - leave) / 1.4
		var p := ground + Vector2((1.0 if k % 2 == 0 else -1.0) * fly * u * 2.0, -fly * fly * u * 3.0)
		v._pigeon_at(p, u, 1.0 if k % 2 == 0 else -1.0, fly > 0.0, tr * 4.0 + k, _light())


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

## Un néon qui grésille : la lumière d'un coin du magasin baisse et clignote quelques secondes.
func _ev_neon(lay: Dictionary, tr: float) -> void:
	var u: float = lay.cell
	var c: Vector2 = cur.c
	var ctr := Vector2(lay.x0 + (lay.ox + c.x) * u, lay.y0 + (lay.oy + c.y) * u)
	var on := sin(tr * 31.0) + sin(tr * 17.3) * 0.7 > 0.4 or tr > float(cur.dur) - 0.6
	var dim := 0.0 if on else 0.32
	if tr < 0.4:
		dim *= tr / 0.4
	var gt: Texture2D = v._glow()
	v.draw_texture_rect(gt, Rect2(ctr - Vector2(u * 2.4, u * 1.6), Vector2(u * 4.8, u * 3.2)), false, Color(0.05, 0.06, 0.12, dim))
	if on and fposmod(tr, 0.9) < 0.08:  # petit éclair
		v.draw_texture_rect(gt, Rect2(ctr - Vector2(u * 1.6, u * 1.0), Vector2(u * 3.2, u * 2.0)), false, Color(1, 1, 0.9, 0.18))


## Une annonce au micro, dans une bulle en haut du magasin (avec un petit haut-parleur).
func _ev_announce(lay: Dictionary, tr: float) -> void:
	var u: float = lay.cell
	var a := clampf(minf(tr, float(cur.dur) - tr) / 0.4, 0.0, 1.0)
	var sr: Rect2 = _interior_rect()
	var top := Vector2(lay.x0 + (lay.ox + sr.get_center().x) * u, lay.y0 + (lay.oy + sr.position.y) * u + u * 0.35)
	var fs := int(clampf(u * 0.24, 11, 18))
	var font: Font = v._font(false)
	var txt: String = cur.text
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(top - Vector2(tw / 2.0 + 44, 4), Vector2(tw + 60, fs + 16))
	v._box(r, Color(1, 1, 1, 0.95 * a), 8.0, false)
	v.draw_rect(r, Color(OUTL, a), false, 1.2)
	# haut-parleur et ondes
	var sp := r.position + Vector2(18, r.size.y / 2.0)
	v.draw_colored_polygon(PackedVector2Array([sp + Vector2(-8, -4), sp + Vector2(-3, -4), sp + Vector2(4, -10), sp + Vector2(4, 10), sp + Vector2(-3, 4), sp + Vector2(-8, 4)]), Color(OUTL, a))
	for k in 2:
		var on := fposmod(tr * 2.0, 1.0) > 0.3 * k
		if on:
			v.draw_arc(sp + Vector2(6, 0), 6.0 + 5.0 * k, -0.8, 0.8, 8, Color(OUTL, a), 1.5, true)
	v.draw_string(font, r.position + Vector2(38, fs + 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Color("#23262e"), a))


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
		_cat(p, u * 0.55, 1.0, tr, "marche", Color.WHITE)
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
		"neon":
			var c: Vector2 = cur.c
			return Vector2(lay.x0 + (lay.ox + c.x) * u, lay.y0 + (lay.oy + c.y) * u)
		"annonce":
			var sr := _interior_rect()
			return Vector2(lay.x0 + (lay.ox + sr.get_center().x) * u, lay.y0 + (lay.oy + sr.position.y) * u + u * 1.2)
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
