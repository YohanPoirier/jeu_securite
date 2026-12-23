extends RefCounted
## Dessin de la caisse du robot (Bip) : un petit portique de bip posé sur le tapis roulant (le tapis
## continue dessous, sans rupture), et la tête du robot posée sur le portique. Pas de bras : les
## articles se bippent tout seuls en passant sous le portique ; le robot lit, calcule et annonce la
## somme (ce que programme le joueur). Deux têtes à comparer : 0 celle du robot-ticket (le ticket sort
## de sa bouche et pend devant le portique), 1 celle du périscope.
##   draw_portal(ci, P, true)  : ce qui est derrière les articles (montants arrière) ;
##   draw_portal(ci, P, false) : le reste (montants avant, linteau, laser, tête, ticket).
## P est calculé par la vue (rail_view.gd, _bip_pose). Repères : le portique en cases (s pixels),
## origine au milieu du dessus du linteau ; la tête en unités de personnage (u pixels).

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


# ---------- le portique et la tête ----------

const HALF_W := 0.19  # demi-largeur du portique (en cases)
const BEAM_H := 0.10  # hauteur du linteau


static func draw_portal(ci: CanvasItem, P: Dictionary, back: bool) -> void:
	var b: Vector2 = P.base
	var s: float = P.s
	var front_y: float = P.belt_front
	var back_y: float = P.belt_back
	var item_y: float = P.belt_y
	ci.draw_set_transform(b, 0.0, Vector2(s, s))
	if back:  # montants arrière, sur le bord du fond du tapis
		for sx in [-1.0, 1.0]:
			var r := Rect2(Vector2(sx * 0.165 - 0.02, BEAM_H * 0.5), Vector2(0.04, back_y - BEAM_H * 0.5))
			fill(ci, rr(r, 0.012), Color("#c3ccd9"), Color("#9aa6b8"))
			loop(ci, rr(r, 0.012), OUTL, 0.010)
		ci.draw_set_transform(Vector2.ZERO)
		return
	if bool(P.beep):  # rideau laser : l'article fait bip en passant
		ci.draw_rect(Rect2(Vector2(-0.14, BEAM_H), Vector2(0.28, item_y - BEAM_H)), Color(1.0, 0.25, 0.25, 0.10))
		for k in 5:
			var x := lerpf(-0.12, 0.12, float(k) / 4.0)
			ci.draw_line(Vector2(x, BEAM_H), Vector2(x, item_y), Color(1.0, 0.25, 0.25, 0.55), 0.008, true)
	for sx in [-1.0, 1.0]:  # montants avant, jusqu'au bord du tapis
		var r2 := Rect2(Vector2(sx * (HALF_W - 0.025) - 0.025, BEAM_H * 0.5), Vector2(0.05, front_y - BEAM_H * 0.5 + 0.01))
		shape(ci, rr(r2, 0.014), Color("#f4f6fa"), Color("#cfd6e2"), 0.012)
		ci.draw_line(Vector2(sx * (HALF_W - 0.025) - 0.012, BEAM_H), Vector2(sx * (HALF_W - 0.025) - 0.012, front_y - 0.02), Color(1, 1, 1, 0.8), 0.008, true)
		shape(ci, rr(Rect2(Vector2(sx * (HALF_W - 0.025) - 0.035, front_y - 0.015), Vector2(0.07, 0.03)), 0.01), Color("#6b7486"), Color("#4b5263"), 0.010)
	var beam := rr(Rect2(Vector2(-HALF_W - 0.02, 0.0), Vector2(2.0 * HALF_W + 0.04, BEAM_H)), 0.035)
	shape(ci, beam, Color("#ffffff"), Color("#dfe5ee"), 0.012)
	ci.draw_rect(Rect2(Vector2(-HALF_W - 0.005, BEAM_H * 0.52), Vector2(2.0 * HALF_W + 0.01, 0.022)), PY_BLUE)
	for sx in [-1.0, 1.0]:  # voyants
		var on := bool(P.beep)
		disc(ci, Vector2(sx * 0.13, BEAM_H * 0.28), 0.016, Color("#ff5a5a") if on else Color("#61d67e"), 0.007)
		if on:
			ci.draw_circle(Vector2(sx * 0.13, BEAM_H * 0.28), 0.04, Color(1.0, 0.3, 0.3, 0.25))
	# petit socle pivotant sous la tête
	var dome := PackedVector2Array()
	for i in 13:
		var a := PI + PI * float(i) / 12.0
		dome.append(Vector2(cos(a) * 0.075, sin(a) * 0.035))
	shape(ci, dome, Color("#c4cfe0"), Color("#8796b3"), 0.010)
	ci.draw_set_transform(Vector2.ZERO)
	# la tête
	var tilt := float(P.tilt)
	var u: float = P.u
	if int(P.head) == 0:
		_ticket_head(ci, P, mouth(P), tilt, HEAD_K)
		_front_ticket(ci, P)
	else:
		_periscope_head(ci, P, b + Vector2(0, -0.03 * s - 0.05 * u), tilt)
	if bool(P.beep):
		text(ci, b + Vector2(0.22 * s, -0.02 * s), "bip !", maxi(9, int(s * 0.15)), Color("#d63c3c"))


const HEAD_K := 0.92  # taille de la tête du robot-ticket


## la bouche-fente du robot-ticket (repère : P.feet, unités u), juste au-dessus du socle
static func mouth(P: Dictionary) -> Vector2:
	var s: float = P.s
	var u: float = P.u
	return Vector2(0, (-0.032 * s) / u - 0.071 * HEAD_K)


static func text(ci: CanvasItem, at: Vector2, txt: String, fs: int, col: Color) -> void:
	var font := ThemeDB.fallback_font
	ci.draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color.WHITE)
	ci.draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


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
	ci.draw_set_transform(Vector2.ZERO)


static func _front_ticket(ci: CanvasItem, P: Dictionary) -> void:
	var f: Vector2 = P.feet
	var u: float = P.u
	ci.draw_set_transform(f, 0.0, Vector2(u, u))
	var slot := mouth(P) + Vector2(0, 0.014 * HEAD_K)
	var w := 0.10
	var L := float(P.ticket)
	if L > 0.005:
		_strip(ci, slot, L, w, PAPER, int(P.lines), float(P.t), bool(P.total_line))
	var fall := float(P.tear)
	if fall >= 0.0 and fall < 1.0:  # le morceau coupé tombe vers le client, puis s'efface
		var L2 := float(P.torn_len)
		var off := Vector2(-0.10 * fall, 0.45 * fall * fall + 0.04 * fall)
		var a := 1.0 - sm((fall - 0.6) / 0.4)
		ci.draw_set_transform(f + (slot + off) * u, -0.35 * fall, Vector2(u, u))
		_strip(ci, Vector2.ZERO, L2, w, Color(PAPER, a), int(P.torn_lines), float(P.t), true, a)
	ci.draw_set_transform(Vector2.ZERO)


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


## la tête du périscope : boîtier jaune, casquette, deux grosses lunettes pour yeux
static func _periscope_head(ci: CanvasItem, P: Dictionary, at: Vector2, tilt: float) -> void:
	var u: float = P.u
	ci.draw_set_transform(at, tilt, Vector2(u, u))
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
	ci.draw_set_transform(Vector2.ZERO)
