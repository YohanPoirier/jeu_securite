extends RefCounted
## Dessin du robot caissier (Bip). Il n'a pas de bras : c'est la caisse qui fait passer les articles
## (tunnel de scan sur le tapis) et qui reprend les décos (pince intégrée au comptoir) ; le robot, lui,
## lit, calcule et annonce la somme, c'est-à-dire ce que programme le joueur. Trois versions à comparer :
##   0 le robot-ticket, 1 le périscope, 2 la fusion des deux (tête du robot-ticket sur le cou du périscope).
## Repère local : origine aux pieds du robot (cachés par le comptoir), une unité = la taille d'un
## personnage (u pixels), x vers la droite, y vers le bas ; le haut du comptoir est à y = -0.315.
##   draw_back  : le robot, avant le comptoir ;
##   draw_front : ce qui passe devant le comptoir (le ticket), après les articles.
## La pose P (regard, cou, ticket…) est calculée par la vue (rail_view.gd, _bip_pose).

const OUTL := Color(0.10, 0.11, 0.15)
const PY_BLUE := Color("#2f7fd6")
const PAPER := Color("#fffdf4")


# ---------- petites formes ----------

static func rr(r: Rect2, rad: float, seg := 5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	var cs := [Vector2(r.end.x - rad, r.position.y + rad), Vector2(r.end.x - rad, r.end.y - rad),
		Vector2(r.position.x + rad, r.end.y - rad), Vector2(r.position.x + rad, r.position.y + rad)]
	var a0 := [-PI / 2.0, 0.0, PI / 2.0, PI]
	for k in 4:
		for i in seg + 1:
			var a: float = a0[k] + PI / 2.0 * float(i) / float(seg)
			pts.append(cs[k] + Vector2(cos(a), sin(a)) * rad)
	return pts


static func ell(c: Vector2, rx: float, ry: float, n := 36) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## remplissage en dégradé vertical (haut -> bas)
static func fill(ci: CanvasItem, pts: PackedVector2Array, top: Color, bot: Color) -> void:
	var y0 := INF
	var y1 := -INF
	for p in pts:
		y0 = minf(y0, p.y)
		y1 = maxf(y1, p.y)
	var cols := PackedColorArray()
	for p in pts:
		cols.append(top.lerp(bot, clampf((p.y - y0) / maxf(0.0001, y1 - y0), 0.0, 1.0)))
	ci.draw_polygon(pts, cols)


static func loop(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float) -> void:
	var q := pts.duplicate()
	q.append(pts[0])
	ci.draw_polyline(q, col, w, true)


static func shape(ci: CanvasItem, pts: PackedVector2Array, top: Color, bot: Color, w := 0.016) -> void:
	fill(ci, pts, top, bot)
	if w > 0.0:
		loop(ci, pts, OUTL, w)


static func disc(ci: CanvasItem, c: Vector2, r: float, col: Color, w := 0.014) -> void:
	ci.draw_circle(c, r, OUTL)
	ci.draw_circle(c, maxf(0.0, r - w), col)


static func sm(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## coude d'un bras à deux segments (de longueurs l1, l2) de l'épaule s à la main h ; up : coude vers le haut
static func elbow(s: Vector2, h: Vector2, l1: float, l2: float, up: bool) -> Vector2:
	var d := s.distance_to(h)
	d = clampf(d, absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var dir := (h - s).normalized()
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var hh := sqrt(maxf(0.0, l1 * l1 - a * a))
	var base := s + dir * a
	var perp := Vector2(-dir.y, dir.x)
	var e1 := base + perp * hh
	var e2 := base - perp * hh
	return e1 if (e1.y < e2.y) == up else e2


## des yeux qui regardent (look : -1 gauche … 1 droite ; look_y : -1 haut … 1 bas), et qui clignent
static func eye(ci: CanvasItem, c: Vector2, r: float, iris: Color, P: Dictionary) -> void:
	var lk := Vector2(float(P.look), float(P.look_y)) * r * 0.45
	if bool(P.hs):
		ci.draw_line(c + Vector2(-r, -r) * 0.7, c + Vector2(r, r) * 0.7, iris.darkened(0.4), r * 0.45, true)
		ci.draw_line(c + Vector2(-r, r) * 0.7, c + Vector2(r, -r) * 0.7, iris.darkened(0.4), r * 0.45, true)
		return
	if bool(P.blink):
		ci.draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), iris, r * 0.5, true)
		return
	ci.draw_circle(c + lk, r, iris)
	ci.draw_circle(c + lk + Vector2(-r, -r) * 0.35, r * 0.32, Color(1, 1, 1, 0.85))


## une paire de lunettes rondes
static func glasses(ci: CanvasItem, c1: Vector2, c2: Vector2, r: float, col: Color, w: float) -> void:
	for c in [c1, c2]:
		ci.draw_circle(c, r - w * 0.5, Color(0.80, 0.93, 1.0, 0.22))
		ci.draw_arc(c, r, 0.0, TAU, 28, col, w, true)
		ci.draw_arc(c, r * 0.62, -2.5, -1.7, 6, Color(1, 1, 1, 0.75), w * 0.6, true)  # reflet
	var mid := (c1 + c2) * 0.5
	ci.draw_arc(Vector2(mid.x, c1.y + r * 0.1), (c2.x - c1.x) * 0.5 - r, PI * 1.15, PI * 1.85, 8, col, w, true)


## pince à trois doigts arrondis (dans la direction dir) : celle de la caisse
static func gripper(ci: CanvasItem, h: Vector2, dir: Vector2, r: float, col: Color, closed: bool) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var spread := 0.60 if not closed else 0.26
	var tips := [h + dir * r * 1.6 + perp * r * spread * 1.7, h + dir * r * 1.85, h + dir * r * 1.6 - perp * r * spread * 1.7]
	for tp in tips:
		ci.draw_line(h, tp, OUTL, r * 0.62 + 0.024, true)
		ci.draw_circle(tp, r * 0.31 + 0.012, OUTL)
	ci.draw_circle(h, r + 0.012, OUTL)
	for tp in tips:
		ci.draw_line(h, tp, col.darkened(0.15), r * 0.62, true)
		ci.draw_circle(tp, r * 0.31, col.darkened(0.15))
	ci.draw_circle(h, r, col)
	ci.draw_circle(h - dir * r * 0.25 + perp * r * 0.3, r * 0.32, col.lightened(0.4))


## une déco du magasin (dessinée sur le tapis, dans la pince ou dans le bac), p : sa base, k : échelle
static func deco(ci: CanvasItem, p: Vector2, nm: String, k := 1.0) -> void:
	match nm:
		"Plante verte":
			for a in [-0.75, 0.0, 0.75]:
				var q := ell(p + Vector2(sin(a) * 0.035, -0.085 - cos(a) * 0.01) * k, 0.02 * k, 0.045 * k, 14)
				shape(ci, q, Color("#79cc66"), Color("#3e8a35"), 0.009)
			shape(ci, PackedVector2Array([p + Vector2(-0.035, -0.045) * k, p + Vector2(0.035, -0.045) * k, p + Vector2(0.027, 0.0) * k, p + Vector2(-0.027, 0.0) * k]), Color("#d27b4b"), Color("#9c5230"), 0.010)
		"Ballon":
			ci.draw_line(p, p + Vector2(0.006, -0.06) * k, OUTL, 0.008, true)
			disc(ci, p + Vector2(0.01, -0.10) * k, 0.045 * k, Color("#ef4b5a"), 0.010)
			ci.draw_circle(p + Vector2(-0.006, -0.118) * k, 0.012 * k, Color(1, 1, 1, 0.7))
		"Étoile dorée":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + PI * float(i) / 5.0
				var r2 := 0.055 if i % 2 == 0 else 0.024
				pts.append(p + Vector2(0, -0.05) * k + Vector2(cos(a), sin(a)) * r2 * k)
			shape(ci, pts, Color("#ffe39a"), Color("#e0a92a"), 0.010)
		"Guirlande":
			var q := PackedVector2Array()
			for i in 7:
				q.append(p + Vector2(-0.06 + 0.02 * float(i), -0.025 + (0.015 if i % 2 == 0 else -0.015)) * k)
			ci.draw_polyline(q, OUTL, 0.03 * k, true)
			ci.draw_polyline(q, Color("#3cc47a"), 0.018 * k, true)
			for i in 3:
				disc(ci, q[2 * i + 1], 0.012 * k, [Color("#ef4b5a"), Color("#f5c32a"), Color("#4a90d9")][i], 0.006)
		_:  # panneau promo, pancarte
			ci.draw_line(p, p + Vector2(0, -0.05) * k, OUTL, 0.012, true)
			shape(ci, rr(Rect2(p + Vector2(-0.055, -0.115) * k, Vector2(0.11, 0.065) * k), 0.01), Color("#ffe06a"), Color("#f2b134"), 0.010)
			ci.draw_line(p + Vector2(-0.035, -0.083) * k, p + Vector2(0.035, -0.083) * k, Color("#c0392b"), 0.014 * k, true)


# ---------- le robot ----------

static func draw_back(ci: CanvasItem, P: Dictionary) -> void:
	var f: Vector2 = P.feet
	var u: float = P.u
	ci.draw_set_transform(f, 0.0, Vector2(u, u))
	match int(P.style):
		0:
			_back_ticket(ci, P)
		1:
			_back_periscope(ci, P, false)
		2:
			_back_periscope(ci, P, true)
	ci.draw_set_transform(Vector2.ZERO)


static func draw_front(ci: CanvasItem, P: Dictionary) -> void:
	if int(P.style) == 1:
		return
	var f: Vector2 = P.feet
	var u: float = P.u
	ci.draw_set_transform(f, 0.0, Vector2(u, u))
	_front_ticket(ci, P)
	ci.draw_set_transform(Vector2.ZERO)


# 0 — le robot-ticket : une imprimante à tickets, rouleau de papier sur la tête, la fente est sa
# bouche ; le ticket sort et s'allonge à chaque article, il est coupé quand il annonce la somme.
static func _back_ticket(ci: CanvasItem, P: Dictionary) -> void:
	var bob := float(P.bob)
	var body := rr(Rect2(-0.11, -0.66 + bob, 0.22, 0.44), 0.04)
	shape(ci, body, Color("#ffffff"), Color("#d6dde8"))
	ci.draw_rect(Rect2(-0.11, -0.55 + bob, 0.22, 0.04), PY_BLUE)
	ci.draw_rect(Rect2(-0.11, -0.505 + bob, 0.22, 0.008), Color("#1d5aa3"))
	loop(ci, body, OUTL, 0.016)
	disc(ci, Vector2(-0.06, -0.455 + bob), 0.014, Color("#61d67e") if not bool(P.hs) else Color(0.4, 0.4, 0.4), 0.007)
	shape(ci, rr(Rect2(0.02, -0.47 + bob, 0.06, 0.03), 0.008), Color("#ff7466"), Color("#d84a3d"), 0.009)
	ci.draw_line(Vector2(-0.08, -0.40 + bob), Vector2(0.08, -0.40 + bob), Color("#b9c2cf"), 0.008, true)
	ci.draw_line(Vector2(-0.08, -0.375 + bob), Vector2(0.08, -0.375 + bob), Color("#b9c2cf"), 0.008, true)
	for sx in [-1.0, 1.0]:  # petites épaules rondes (pas de bras : la caisse manipule les articles)
		disc(ci, Vector2(sx * 0.11, -0.62 + bob), 0.03, PY_BLUE, 0.012)
	_ticket_head(ci, P, Vector2(0, -0.756 + bob * 1.3), 0.0, 1.0)


## la tête du robot-ticket, dessinée autour de sa fente-bouche placée en m, inclinée de rot, à l'échelle k
static func _ticket_head(ci: CanvasItem, P: Dictionary, m: Vector2, rot: float, k: float) -> void:
	var f: Vector2 = P.feet
	var u: float = P.u
	ci.draw_set_transform(f + m * u, rot, Vector2(u * k, u * k))
	var head := rr(Rect2(-0.155, -0.179, 0.31, 0.25), 0.07)
	shape(ci, head, Color("#ffffff"), Color("#dfe5ee"))
	ci.draw_arc(Vector2(-0.06, -0.104), 0.08, PI * 1.05, PI * 1.4, 8, Color(1, 1, 1, 0.9), 0.016, true)
	var roll := rr(Rect2(-0.125, -0.264, 0.25, 0.09), 0.045)
	shape(ci, roll, Color("#fffdf3"), Color("#eee7cf"))
	var spin := float(P.spin)
	for i in 4:
		var xx := -0.08 + fposmod(0.04 * float(i) + spin * 0.02, 0.16)
		ci.draw_line(Vector2(xx, -0.256), Vector2(xx, -0.182), Color(0.78, 0.74, 0.62, 0.6), 0.006, true)
	for sx in [-1.0, 1.0]:
		disc(ci, Vector2(sx * 0.122, -0.219), 0.042, Color("#f7f2e2"), 0.012)
		ci.draw_arc(Vector2(sx * 0.122, -0.219), 0.026, spin, spin + 4.5, 14, Color("#cfc3a2"), 0.008, true)
		disc(ci, Vector2(sx * 0.122, -0.219), 0.012, PY_BLUE, 0.006)
	eye(ci, Vector2(-0.055, -0.094), 0.026, Color("#1b2a44"), P)
	eye(ci, Vector2(0.055, -0.094), 0.026, Color("#1b2a44"), P)
	glasses(ci, Vector2(-0.055, -0.094), Vector2(0.055, -0.094), 0.05, PY_BLUE.darkened(0.15), 0.018)
	for sx in [-1.0, 1.0]:
		ci.draw_circle(Vector2(sx * 0.105, -0.029), 0.022, Color(1.0, 0.55, 0.6, 0.35))
	shape(ci, rr(Rect2(-0.085, -0.014, 0.17, 0.028), 0.014), Color("#2a2f3a"), Color("#15181f"), 0.010)
	ci.draw_set_transform(f, 0.0, Vector2(u, u))


## où sort le ticket (la fente-bouche), dans le repère du robot
static func slot_pos(P: Dictionary) -> Vector2:
	if int(P.style) == 2:
		return neck_top(P) + Vector2(0, -0.085).rotated(float(P.tilt))
	return Vector2(0, -0.756 + float(P.bob) * 1.3)


static func _front_ticket(ci: CanvasItem, P: Dictionary) -> void:
	var slot := slot_pos(P)
	var w := 0.11 * (0.85 if int(P.style) == 2 else 1.0)
	var L := float(P.ticket)
	if L > 0.005:
		_strip(ci, slot, L, w, PAPER, int(P.lines), float(P.t), bool(P.total_line))
	var fall := float(P.tear)
	if fall >= 0.0 and fall < 1.0:  # le morceau coupé tombe vers le client, puis s'efface
		var L2 := float(P.torn_len)
		var off := Vector2(0.02 * fall, 0.55 * fall * fall + 0.04 * fall)
		var a := 1.0 - sm((fall - 0.6) / 0.4)
		ci.draw_set_transform(P.feet + (slot + off) * float(P.u), 0.25 * fall, Vector2(P.u, P.u))
		_strip(ci, Vector2.ZERO, L2, w, Color(PAPER, a), int(P.torn_lines), float(P.t), true, a)
		ci.draw_set_transform(P.feet, 0.0, Vector2(P.u, P.u))


static func _strip(ci: CanvasItem, top: Vector2, L: float, w: float, col: Color, lines: int, t: float, total: bool, a := 1.0) -> void:
	var sway := sin(t * 2.3) * 0.012
	var pts := PackedVector2Array()
	pts.append(top + Vector2(-w * 0.5, 0))
	pts.append(top + Vector2(w * 0.5, 0))
	var b := top + Vector2(sway, L)
	var n := 6
	for i in n + 1:  # bord bas en dents de scie (papier coupé)
		var fx := w * 0.5 - w * float(i) / float(n)
		pts.append(b + Vector2(fx, 0.0 if i % 2 == 0 else -0.014))
	ci.draw_colored_polygon(pts, col)
	loop(ci, pts, Color(OUTL, 0.8 * a), 0.010)
	for i in lines:
		var y := top.y + 0.035 + 0.032 * float(i)
		if y > b.y - 0.02:
			break
		var xs := top.x + sway * (y - top.y) / maxf(0.01, L)
		ci.draw_line(Vector2(xs - w * 0.36, y), Vector2(xs + w * 0.12, y), Color(0.35, 0.37, 0.42, 0.85 * a), 0.008, true)
		ci.draw_line(Vector2(xs + w * 0.24, y), Vector2(xs + w * 0.38, y), Color(0.35, 0.37, 0.42, 0.85 * a), 0.008, true)
	if total and L > 0.08:
		var yt := b.y - 0.03
		var xt := top.x + sway * (yt - top.y) / maxf(0.01, L)
		ci.draw_line(Vector2(xt - w * 0.38, yt), Vector2(xt + w * 0.38, yt), Color(0.15, 0.16, 0.2, a), 0.014, true)


# 1 — le périscope : un petit corps caché derrière le comptoir, un cou télescopique qui se baisse pour
# lire les articles et se redresse pour le client ; tête jaune, deux grosses lunettes pour yeux.
# 2 — la fusion : le même cou, avec la tête du robot-ticket (le ticket sort de sa bouche).
static func _back_periscope(ci: CanvasItem, P: Dictionary, fusion: bool) -> void:
	var col := PackedVector2Array()
	for i in 17:
		var a := PI + PI * float(i) / 16.0
		col.append(Vector2(0, -0.30) + Vector2(cos(a) * 0.135, sin(a) * 0.11))
	shape(ci, col, Color("#ffffff") if fusion else Color("#9fb4d6"), Color("#c9d3e2") if fusion else Color("#5f7299"))
	ci.draw_line(Vector2(-0.125, -0.33), Vector2(0.125, -0.33), PY_BLUE if fusion else Color("#3d4c6b"), 0.014, true)
	for i in 3:
		disc(ci, Vector2(-0.05 + 0.05 * float(i), -0.36), 0.011, [Color("#61d67e"), Color("#f5c32a"), Color("#ef4b5a")][i], 0.006)
	var top := neck_top(P)
	var base := Vector2(0, -0.40)
	var widths := [0.074, 0.058, 0.044]
	for k in 3:
		var a0 := base.lerp(top, float(k) / 3.0)
		var a1 := base.lerp(top, minf(1.0, float(k + 1) / 3.0 + 0.04))
		var w: float = widths[k]
		var dv := (a1 - a0).normalized()
		var pp := Vector2(-dv.y, dv.x) * w * 0.5
		shape(ci, PackedVector2Array([a0 - pp, a0 + pp, a1 + pp, a1 - pp]), Color("#c4cfe0"), Color("#8796b3"), 0.012)
		ci.draw_line(a0 - pp * 0.55, a1 - pp * 0.55, Color(1, 1, 1, 0.55), w * 0.18, true)
		disc(ci, a1, w * 0.56, PY_BLUE if fusion else Color("#6c7ea3"), 0.010)
	var tilt := float(P.tilt)
	if fusion:  # la tête du robot-ticket, posée sur le cou (la bouche juste au-dessus du dernier tube)
		_ticket_head(ci, P, slot_pos(P), tilt, 0.85)
		return
	var f: Vector2 = P.feet
	var u: float = P.u
	ci.draw_set_transform(f + (top + Vector2(0, -0.02)) * u, tilt, Vector2(u, u))
	shape(ci, rr(Rect2(-0.16, -0.12, 0.32, 0.17), 0.06), Color("#ffd65a"), Color("#e9a92a"))
	ci.draw_rect(Rect2(-0.16, -0.012, 0.32, 0.018), Color("#d18a1e"))
	ci.draw_arc(Vector2(-0.07, -0.07), 0.06, PI * 1.05, PI * 1.45, 8, Color(1, 1, 1, 0.85), 0.014, true)
	shape(ci, PackedVector2Array([Vector2(-0.10, -0.12), Vector2(0.10, -0.12), Vector2(0.13, -0.155), Vector2(-0.07, -0.16)]), Color("#3a5fbf"), Color("#284696"), 0.012)
	for sx in [-1.0, 1.0]:
		var c := Vector2(sx * 0.068, -0.045)
		disc(ci, c, 0.062, Color("#1c2230"), 0.014)
		ci.draw_circle(c, 0.046, Color("#dff3ff"))
		eye(ci, c, 0.024, Color("#1c2a3e"), P)
		ci.draw_arc(c, 0.035, -2.6, -1.7, 6, Color(1, 1, 1, 0.9), 0.010, true)
	ci.draw_rect(Rect2(-0.012, -0.058, 0.024, 0.022), Color("#1c2230"))
	ci.draw_arc(Vector2(0, 0.0), 0.022, PI * 0.15, PI * 0.85, 8, OUTL, 0.010, true)
	ci.draw_set_transform(f, 0.0, Vector2(u, u))


## haut du cou télescopique (P.neck : 0 rentré … 1 sorti ; P.lean : penché vers le tapis)
static func neck_top(P: Dictionary) -> Vector2:
	var n := float(P.neck)
	var sway := sin(float(P.t) * 1.3) * 0.02 * n
	var lo := 0.26 if int(P.style) == 2 else 0.20
	return Vector2(sway + float(P.lean) * 0.07, -0.40 - lerpf(lo, 0.62, n))
