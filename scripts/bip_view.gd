extends RefCounted
## Dessin du robot caissier (Bip), en quatre versions à comparer :
##   0 la caisse enregistreuse vivante, 1 le comptable au boulier, 2 le robot-ticket, 3 le périscope.
## Tout est dessiné dans un repère local : origine aux pieds du robot (cachés par le comptoir), une
## unité = la taille d'un personnage (u pixels), x vers la droite, y vers le bas (le haut du comptoir
## est à y = -0.315 : seul ce qui est au-dessus se voit).
##   draw_back  : le corps, avant le comptoir ;
##   draw_front : ce qui passe devant le comptoir (bras, mains, ticket, tiroir), après les articles.
## La pose P (mains, regard, étapes du passage en caisse) est calculée par la vue (rail_view.gd).

const OUTL := Color(0.10, 0.11, 0.15)
const COUNTER_Y := -0.315

## épaules, longueurs du bras et du avant-bras, largeur du bras, pour chaque version
const SHOULDER := [Vector2(0.118, -0.585), Vector2(0.122, -0.600), Vector2(0.125, -0.615), Vector2(0.118, -0.385)]
const ARM_L := [[0.19, 0.20], [0.20, 0.21], [0.19, 0.20], [0.13, 0.14]]
const ARM_W := [0.040, 0.034, 0.040, 0.042]
const REST_R := [Vector2(0.150, -0.205), Vector2(0.150, -0.205), Vector2(0.155, -0.210), Vector2(0.165, -0.235)]
const REST_L := [Vector2(-0.150, -0.205), Vector2(-0.150, -0.205), Vector2(-0.155, -0.210), Vector2(-0.165, -0.235)]
const REACH_R := [0.36, 0.38, 0.36, 0.33]

const BRASS_HI := Color("#f3d27a")
const BRASS := Color("#d9ac48")
const BRASS_LO := Color("#a87a26")
const PY_BLUE := Color("#2f7fd6")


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


## coude d'un bras à deux segments (de longueurs l1, l2) de l'épaule s à la main h, plié vers l'extérieur
static func elbow(s: Vector2, h: Vector2, l1: float, l2: float, side: float) -> Vector2:
	var d := s.distance_to(h)
	d = clampf(d, absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var dir := (h - s).normalized()
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var hh := sqrt(maxf(0.0, l1 * l1 - a * a))
	var base := s + dir * a
	var perp := Vector2(-dir.y, dir.x)
	var e1 := base + perp * hh
	var e2 := base - perp * hh
	# coude plutôt vers le bas (bras le long du corps), un peu vers l'extérieur
	var s1 := (e1.y - base.y) + (e1.x - base.x) * side * 0.35
	var s2 := (e2.y - base.y) + (e2.x - base.x) * side * 0.35
	return e1 if s1 > s2 else e2


## la main ne dépasse jamais la longueur du bras
static func reach(s: Vector2, h: Vector2, l: float) -> Vector2:
	if s.distance_to(h) > l * 0.985:
		return s + (h - s).normalized() * l * 0.985
	return h


static func text(ci: CanvasItem, P: Dictionary, p: Vector2, txt: String, size: float, col: Color, bold := true) -> void:
	var f: Vector2 = P.feet
	var u: float = P.u
	ci.draw_set_transform(Vector2.ZERO)
	var font := ThemeDB.fallback_font
	var fs := maxi(7, int(size * u))
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := f + p * u + Vector2(-w * 0.5, fs * 0.36)
	if bold:
		ci.draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(1, fs / 8), col.darkened(0.6))
	ci.draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	ci.draw_set_transform(f, 0.0, Vector2(u, u))


## des yeux qui regardent (look : -1 gauche … 1 droite ; look_y : -1 haut … 1 bas), et qui clignent
static func eye(ci: CanvasItem, c: Vector2, r: float, iris: Color, P: Dictionary, glow := false) -> void:
	var lk := Vector2(float(P.look), float(P.look_y)) * r * 0.45
	if bool(P.hs):
		ci.draw_line(c + Vector2(-r, -r) * 0.7, c + Vector2(r, r) * 0.7, iris.darkened(0.4), r * 0.45, true)
		ci.draw_line(c + Vector2(-r, r) * 0.7, c + Vector2(r, -r) * 0.7, iris.darkened(0.4), r * 0.45, true)
		return
	if bool(P.blink):
		ci.draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), iris, r * 0.5, true)
		return
	if glow:
		ci.draw_circle(c + lk, r * 1.8, Color(iris, 0.18))
	ci.draw_circle(c + lk, r, iris)
	ci.draw_circle(c + lk + Vector2(-r, -r) * 0.35, r * 0.32, Color(1, 1, 1, 0.85))


## une paire de lunettes rondes (demi-lunes si half)
static func glasses(ci: CanvasItem, c1: Vector2, c2: Vector2, r: float, col: Color, w: float, half := false) -> void:
	for c in [c1, c2]:
		if half:
			ci.draw_arc(c, r, 0.0, PI, 16, col, w, true)
			ci.draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), col, w, true)
			ci.draw_colored_polygon(_half_disc(c, r - w * 0.5), Color(0.75, 0.9, 1.0, 0.22))
		else:
			ci.draw_circle(c, r - w * 0.5, Color(0.80, 0.93, 1.0, 0.20))
			ci.draw_arc(c, r, 0.0, TAU, 28, col, w, true)
			ci.draw_arc(c, r * 0.62, -2.5, -1.7, 6, Color(1, 1, 1, 0.75), w * 0.6, true)  # reflet
	var mid := (c1 + c2) * 0.5
	var y := c1.y if half else c1.y - r * 0.15
	ci.draw_arc(Vector2(mid.x, y + r * 0.25), (c2.x - c1.x) * 0.5 - r, PI * 1.15, PI * 1.85, 8, col, w, true)


static func _half_disc(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI * float(i) / 12.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


# ---------- bras et mains ----------

## bras articulé : épaule, coude, main ; avec un passage de contour (plus épais, foncé) puis la couleur
static func arm(ci: CanvasItem, P: Dictionary, s: Vector2, h: Vector2, side: float, col: Color, joint: Color, hand: Color, closed: bool) -> void:
	var st: int = P.style
	var l1: float = ARM_L[st][0]
	var l2: float = ARM_L[st][1]
	var w: float = ARM_W[st]
	h = reach(s, h, l1 + l2)
	var e := elbow(s, h, l1, l2, side)
	var ow := 0.011
	ci.draw_polyline(PackedVector2Array([s, e, h]), OUTL, w + ow * 2.0, true)
	ci.draw_circle(e, (w + ow * 2.0) * 0.5, OUTL)
	ci.draw_circle(s, w * 0.75 + ow, OUTL)
	ci.draw_line(s, e, col, w, true)
	ci.draw_line(e, h, col.darkened(0.06), w * 0.92, true)
	ci.draw_line(s.lerp(e, 0.15), e.lerp(s, 0.25), col.lightened(0.35), w * 0.25, true)  # reflet
	if st == 1:  # comptable : manche de chemise et fixe-manche rouge
		var g := s.lerp(e, 0.55)
		var dv := (e - s).normalized()
		var pp := Vector2(-dv.y, dv.x) * (w * 0.62)
		ci.draw_line(g - pp, g + pp, Color("#c0392b"), w * 0.42, true)
	disc(ci, s, w * 0.75, joint, 0.012)
	disc(ci, e, w * 0.52, joint, 0.012)
	gripper(ci, h, (h - e).normalized(), w, hand, closed, st)


## pince à trois doigts arrondis (dans la direction dir)
static func gripper(ci: CanvasItem, h: Vector2, dir: Vector2, w: float, col: Color, closed: bool, st: int) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var r := w * 0.85
	var spread := 0.55 if not closed else 0.30
	var tips := [h + dir * r * 1.5 + perp * r * spread * 1.6, h + dir * r * 1.75, h + dir * r * 1.5 - perp * r * spread * 1.6]
	for tp in tips:  # contours
		ci.draw_line(h, tp, OUTL, r * 0.62 + 0.026, true)
		ci.draw_circle(tp, r * 0.31 + 0.013, OUTL)
	ci.draw_circle(h, r + 0.013, OUTL)
	for tp in tips:
		ci.draw_line(h, tp, col.darkened(0.08), r * 0.62, true)
		ci.draw_circle(tp, r * 0.31, col.darkened(0.08))
	ci.draw_circle(h, r, col)
	ci.draw_circle(h - dir * r * 0.25 + perp * r * 0.3, r * 0.32, col.lightened(0.4))
	if st == 0:  # caisse : rivet
		ci.draw_circle(h, r * 0.25, BRASS_LO)


## ce que Bip vient de reprendre à un client, tenu en l'air
static func deco(ci: CanvasItem, P: Dictionary, p: Vector2, nm: String) -> void:
	match nm:
		"Plante verte":
			disc(ci, p + Vector2(0, 0.03), 0.035, Color("#b4643c"))
			for a in [-0.7, 0.0, 0.7]:
				var q := ell(p + Vector2(sin(a) * 0.04, -0.035 - cos(a) * 0.02), 0.022, 0.04, 14)
				shape(ci, q, Color("#6cc05a"), Color("#3e8a35"), 0.010)
		"Ballon":
			ci.draw_line(p, p + Vector2(0.01, -0.07), OUTL, 0.008, true)
			disc(ci, p + Vector2(0.012, -0.12), 0.05, Color("#ef4b5a"))
			ci.draw_circle(p + Vector2(-0.006, -0.14), 0.013, Color(1, 1, 1, 0.7))
		"Étoile dorée":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + PI * float(i) / 5.0
				var rr2 := 0.06 if i % 2 == 0 else 0.026
				pts.append(p + Vector2(0, -0.04) + Vector2(cos(a), sin(a)) * rr2)
			shape(ci, pts, BRASS_HI, BRASS, 0.010)
		"Guirlande":
			var q := PackedVector2Array()
			for i in 9:
				q.append(p + Vector2(-0.08 + 0.02 * float(i), -0.02 + (0.02 if i % 2 == 0 else -0.02)))
			ci.draw_polyline(q, OUTL, 0.03, true)
			ci.draw_polyline(q, Color("#3cc47a"), 0.018, true)
			for i in 4:
				disc(ci, q[2 * i + 1], 0.012, [Color("#ef4b5a"), Color("#f5c32a"), Color("#4a90d9"), Color("#d94f8a")][i], 0.006)
		_:  # panneau, pancarte
			ci.draw_line(p, p + Vector2(0, -0.06), OUTL, 0.012, true)
			shape(ci, rr(Rect2(p + Vector2(-0.07, -0.13), Vector2(0.14, 0.075)), 0.01), Color("#ffe06a"), Color("#f2b134"), 0.010)
			ci.draw_line(p + Vector2(-0.045, -0.095), p + Vector2(0.045, -0.095), Color("#c0392b"), 0.016, true)


# ---------- les quatre versions ----------

static func draw_back(ci: CanvasItem, P: Dictionary) -> void:
	var f: Vector2 = P.feet
	var u: float = P.u
	ci.draw_set_transform(f, 0.0, Vector2(u, u))
	match int(P.style):
		0:
			_back_caisse(ci, P)
		1:
			_back_comptable(ci, P)
		2:
			_back_ticket(ci, P)
		3:
			_back_periscope(ci, P)
	ci.draw_set_transform(Vector2.ZERO)


static func draw_front(ci: CanvasItem, P: Dictionary) -> void:
	var f: Vector2 = P.feet
	var u: float = P.u
	ci.draw_set_transform(f, 0.0, Vector2(u, u))
	var st: int = P.style
	match st:
		0:
			_front_caisse(ci, P)
		2:
			_front_ticket(ci, P)
	var cols := [[BRASS, BRASS_HI, Color("#f6efe0")], [Color("#f4f5f7"), Color("#2f5d50"), Color("#e9ecef")],
		[Color("#f5f7fa"), PY_BLUE, Color("#f5f7fa")], [Color("#8fa6c8"), Color("#4a5f86"), Color("#f3c13a")]]
	var c: Array = cols[st]
	var sh: Vector2 = SHOULDER[st]
	var bob := float(P.bob)
	var sl := Vector2(-sh.x, sh.y + bob)
	var sr := Vector2(sh.x, sh.y + bob)
	arm(ci, P, sl, P.lh, -1.0, c[0], c[1], c[2], bool(P.lh_closed))
	arm(ci, P, sr, P.rh, 1.0, c[0], c[1], c[2], bool(P.rh_closed))
	if String(P.repris) != "" and float(P.repris_since) < 2.2:
		var rh: Vector2 = reach(sr, P.rh, ARM_L[st][0] + ARM_L[st][1])
		deco(ci, P, rh + Vector2(0.0, -0.03), String(P.repris))
	ci.draw_set_transform(Vector2.ZERO)


# 0 — la caisse enregistreuse vivante : tête en caisse de laiton (clavier, afficheur, fronton),
# lunettes noires posées sur l'afficheur ; des fanions à chiffres sortent quand il annonce la somme,
# et le tiroir-caisse de sa poitrine s'ouvre quand le client paie.
static func _back_caisse(ci: CanvasItem, P: Dictionary) -> void:
	var bob := float(P.bob)
	var t := float(P.t)
	# corps : un petit meuble en bois sombre à filets de laiton
	var body := rr(Rect2(-0.105, -0.625 + bob, 0.21, 0.40), 0.03)
	shape(ci, body, Color("#8a5632"), Color("#4e2c16"))
	ci.draw_rect(Rect2(-0.085, -0.60 + bob, 0.17, 0.012), BRASS)
	ci.draw_rect(Rect2(-0.085, -0.505 + bob, 0.17, 0.010), BRASS_LO)
	# façade du tiroir (fermé : il s'ouvre devant le comptoir, voir _front_caisse)
	shape(ci, rr(Rect2(-0.085, -0.49 + bob, 0.17, 0.10), 0.012), BRASS_HI, BRASS_LO, 0.012)
	disc(ci, Vector2(0, -0.44 + bob), 0.016, Color("#5a3a1a"), 0.008)
	# cou : une tige de laiton à deux bagues
	shape(ci, rr(Rect2(-0.028, -0.70 + bob, 0.056, 0.08), 0.01), BRASS_HI, BRASS_LO, 0.012)
	var hb := bob * 1.4
	# tête : clavier en pente (trapèze) …
	var kb := PackedVector2Array([Vector2(-0.205, -0.665 + hb), Vector2(0.205, -0.665 + hb), Vector2(0.165, -0.79 + hb), Vector2(-0.165, -0.79 + hb)])
	shape(ci, kb, BRASS, BRASS_LO)
	ci.draw_line(Vector2(-0.205, -0.665 + hb), Vector2(0.205, -0.665 + hb), BRASS_LO.darkened(0.3), 0.012, true)
	var pressed := int(P.key)
	for row in 3:
		for col in 6:
			var kx := lerpf(-0.165 + 0.012 * float(row), 0.165 - 0.012 * float(row), (float(col) + 0.5) / 6.0)
			var ky := -0.688 - 0.034 * float(row) + hb
			var dn := 0.006 if (row * 6 + col) == pressed else 0.0
			disc(ci, Vector2(kx, ky + 0.004), 0.0155, Color("#6b4a1c"), 0.0)
			disc(ci, Vector2(kx, ky + dn), 0.0145, Color("#f6efe0") if (row + col) % 4 != 0 else Color("#e8574b"), 0.008)
	# … boîtier de l'afficheur, avec ses volutes
	var top := rr(Rect2(-0.165, -0.975 + hb, 0.33, 0.19), 0.035)
	shape(ci, top, BRASS_HI, BRASS)
	for sx in [-1.0, 1.0]:
		ci.draw_arc(Vector2(sx * 0.13, -0.80 + hb), 0.03, PI * (0.5 if sx > 0 else 0.0), PI * (1.5 if sx > 0 else 1.0), 10, BRASS_LO, 0.012, true)
	# fronton en demi-cercle, avec une pièce « P »
	var crest := PackedVector2Array()
	for i in 17:
		var a := PI + PI * float(i) / 16.0
		crest.append(Vector2(0, -0.975 + hb) + Vector2(cos(a) * 0.11, sin(a) * 0.075))
	shape(ci, crest, BRASS_HI, BRASS)
	disc(ci, Vector2(0, -1.0 + hb), 0.028, Color("#ffe39a"), 0.010)
	ci.draw_arc(Vector2(0, -1.0 + hb), 0.017, 0.0, TAU, 14, BRASS_LO, 0.008, true)
	# fanions : ils sortent de derrière le fronton quand il annonce la somme
	var up := float(P.flags)
	if up > 0.0:
		var digits := str(int(P.prix))
		var nd := digits.length()
		for i in nd:
			var fx := (float(i) - float(nd - 1) * 0.5) * 0.088
			var ov := up + 0.12 * sin(clampf(up, 0.0, 1.0) * PI) * (1.0 if float(P.flags_t) < 0.5 else 0.0)
			var fy := -1.0 + hb - 0.14 * ov
			ci.draw_line(Vector2(fx, fy + 0.04), Vector2(fx, -0.99 + hb), OUTL, 0.012, true)
			shape(ci, rr(Rect2(fx - 0.04, fy - 0.06, 0.08, 0.092), 0.010), Color.WHITE, Color("#e9e6dc"), 0.012)
			ci.draw_rect(Rect2(fx - 0.04, fy - 0.06, 0.08, 0.016), Color("#c0392b"))
			text(ci, P, Vector2(fx, fy - 0.005), digits[i], 0.078, Color("#1b1f2a"), false)
		crest = PackedVector2Array()  # (le fronton repasse devant les tiges)
		for i in 17:
			var a := PI + PI * float(i) / 16.0
			crest.append(Vector2(0, -0.975 + hb) + Vector2(cos(a) * 0.11, sin(a) * 0.075))
		shape(ci, crest, BRASS_HI, BRASS)
		disc(ci, Vector2(0, -1.0 + hb), 0.028, Color("#ffe39a"), 0.010)
	# afficheur : vitre sombre, yeux ambre
	var win := rr(Rect2(-0.125, -0.935 + hb, 0.25, 0.115), 0.022)
	shape(ci, win, Color("#4a3b22"), Color("#241b0e"), 0.014)
	var amber := Color("#ffb53d")
	eye(ci, Vector2(-0.052, -0.878 + hb), 0.022, amber, P, true)
	eye(ci, Vector2(0.052, -0.878 + hb), 0.022, amber, P, true)
	ci.draw_line(Vector2(-0.10, -0.925 + hb), Vector2(-0.04, -0.925 + hb), Color(1, 1, 1, 0.16), 0.012, true)
	# lunettes noires, posées un peu bas sur l'afficheur
	for sx in [-1.0, 1.0]:  # branches
		ci.draw_line(Vector2(sx * 0.10, -0.88 + hb), Vector2(sx * 0.16, -0.895 + hb), Color("#15161b"), 0.010, true)
	glasses(ci, Vector2(-0.052, -0.872 + hb), Vector2(0.052, -0.872 + hb), 0.05, Color("#15161b"), 0.013)
	# manivelle sur le côté (elle tourne quand le client paie)
	var ang := float(P.crank)
	var hub := Vector2(0.19, -0.845 + hb)
	disc(ci, hub, 0.032, BRASS_LO, 0.010)
	disc(ci, hub, 0.014, BRASS_HI, 0.006)
	var tip := hub + Vector2(cos(ang), sin(ang)) * 0.075
	ci.draw_line(hub, tip, OUTL, 0.034, true)
	ci.draw_line(hub, tip, BRASS, 0.018, true)
	disc(ci, tip, 0.021, Color("#8c2a22"), 0.008)
	# badge du magasin
	shape(ci, rr(Rect2(0.03, -0.585 + bob, 0.06, 0.03), 0.006), Color("#5ea1ea"), PY_BLUE, 0.008)
	if float(P.ding) >= 0.0 and float(P.ding) < 0.6:  # « ding ! »
		var a2 := 1.0 - float(P.ding) / 0.6
		text(ci, P, Vector2(-0.30, -1.02 + hb - float(P.ding) * 0.1), "ding !", 0.075, Color(1.0, 0.85, 0.3, a2))
	if t < 0.0:
		pass


static func _front_caisse(ci: CanvasItem, P: Dictionary) -> void:
	var o := float(P.drawer)
	if o <= 0.001:
		return
	var bob := float(P.bob)
	# le tiroir sort vers nous : on voit son fond, ses cases et les pièces
	var y0 := -0.49 + bob
	var d := 0.17 * o
	var box := PackedVector2Array([Vector2(-0.095, y0), Vector2(0.095, y0), Vector2(0.115, y0 + 0.10 + d), Vector2(-0.115, y0 + 0.10 + d)])
	shape(ci, box, Color("#3b2414"), Color("#2a180c"))
	for i in 4:
		var cx := lerpf(-0.07, 0.07, float(i) / 3.0)
		for k in 3:
			disc(ci, Vector2(cx + 0.006 * float(k % 2), y0 + 0.03 + d * 0.5 + 0.02 * float(k)), 0.017, Color("#f2c94c") if (i + k) % 3 != 0 else Color("#cfd4dc"), 0.007)
	var front := rr(Rect2(-0.12, y0 + 0.09 + d, 0.24, 0.06), 0.012)
	shape(ci, front, BRASS_HI, BRASS_LO, 0.012)
	disc(ci, Vector2(0, y0 + 0.12 + d), 0.014, Color("#5a3a1a"), 0.008)


# 1 — le comptable au boulier : visière verte, lunettes en demi-lune au bout du nez (il regarde
# par-dessus), crayon derrière l'oreille, gilet ; un boulier sur la poitrine : une perle par article.
static func _back_comptable(ci: CanvasItem, P: Dictionary) -> void:
	var bob := float(P.bob)
	# buste fin : chemise blanche, gilet vert sombre, cravate
	var shirt := PackedVector2Array([Vector2(-0.125, -0.625 + bob), Vector2(0.125, -0.625 + bob), Vector2(0.10, -0.22), Vector2(-0.10, -0.22)])
	shape(ci, shirt, Color("#f7f8fa"), Color("#d9dde3"))
	var vest_l := PackedVector2Array([Vector2(-0.125, -0.625 + bob), Vector2(-0.035, -0.625 + bob), Vector2(0.0, -0.53 + bob), Vector2(0.0, -0.22), Vector2(-0.10, -0.22)])
	var vest_r := PackedVector2Array([Vector2(0.125, -0.625 + bob), Vector2(0.035, -0.625 + bob), Vector2(0.0, -0.53 + bob), Vector2(0.0, -0.22), Vector2(0.10, -0.22)])
	shape(ci, vest_l, Color("#3c7462"), Color("#24493d"))
	shape(ci, vest_r, Color("#3c7462"), Color("#24493d"))
	var tie := PackedVector2Array([Vector2(-0.016, -0.62 + bob), Vector2(0.016, -0.62 + bob), Vector2(0.012, -0.55 + bob), Vector2(0, -0.535 + bob), Vector2(-0.012, -0.55 + bob)])
	shape(ci, tie, Color("#c0392b"), Color("#8e2a20"), 0.010)
	# boulier intégré sur la poitrine : deux tringles, les perles passent de droite à gauche
	var fr := Rect2(-0.088, -0.515 + bob, 0.176, 0.105)
	shape(ci, rr(fr, 0.012), Color("#9a6a3c"), Color("#6e4825"), 0.012)
	ci.draw_rect(Rect2(fr.position + Vector2(0.012, 0.012), fr.size - Vector2(0.024, 0.024)), Color("#2b2620"))
	var moved := int(P.beads)
	var bf := float(P.bead_f)
	for rod in 2:
		var ry := fr.position.y + 0.035 + 0.035 * float(rod)
		ci.draw_line(Vector2(fr.position.x + 0.012, ry), Vector2(fr.end.x - 0.012, ry), Color("#c9ced6"), 0.006, true)
		for b in 5:
			var idx := rod * 5 + b  # perles comptées de gauche à droite
			var right_x := fr.end.x - 0.022 - 0.022 * float(4 - b)
			var left_x := fr.position.x + 0.022 + 0.022 * float(b)
			var x := right_x
			if idx < moved:
				x = left_x
			elif idx == moved:
				x = lerpf(right_x, left_x, sm(bf))
			disc(ci, Vector2(x, ry), 0.0125, Color("#e8574b") if rod == 0 else Color("#f2b134"), 0.006)
	# cou fin
	shape(ci, rr(Rect2(-0.022, -0.69 + bob, 0.044, 0.08), 0.01), Color("#dfe3e8"), Color("#b9c0c9"), 0.012)
	var hb := bob * 1.3
	# tête longue, oreilles
	for sx in [-1.0, 1.0]:
		disc(ci, Vector2(sx * 0.118, -0.86 + hb), 0.026, Color("#cdd3da"), 0.012)
	var head := ell(Vector2(0, -0.865 + hb), 0.118, 0.155)
	shape(ci, head, Color("#f4f6f8"), Color("#c9d0d8"))
	ci.draw_arc(Vector2(-0.03, -0.92 + hb), 0.07, PI * 1.05, PI * 1.45, 8, Color(1, 1, 1, 0.8), 0.014, true)
	# crayon derrière l'oreille droite
	var p0 := Vector2(0.085, -0.93 + hb)
	var p1 := Vector2(0.175, -1.005 + hb)
	ci.draw_line(p0, p1, OUTL, 0.034, true)
	ci.draw_line(p0, p1, Color("#f6c445"), 0.022, true)
	ci.draw_line(p1, p1 + (p1 - p0).normalized() * 0.022, Color("#ef8fa0"), 0.022, true)
	ci.draw_line(p0, p0 - (p1 - p0).normalized() * 0.02, Color("#e9cfa4"), 0.014, true)
	# yeux (au-dessus des lunettes : il regarde par-dessus) et sourcils
	var look_y := float(P.look_y)
	eye(ci, Vector2(-0.045, -0.862 + hb), 0.020, Color("#1f2a33"), P)
	eye(ci, Vector2(0.045, -0.862 + hb), 0.020, Color("#1f2a33"), P)
	for sx in [-1.0, 1.0]:
		ci.draw_line(Vector2(sx * 0.072, -0.895 + hb), Vector2(sx * 0.022, -0.90 + hb + (0.004 if look_y > 0.2 else 0.0)), OUTL, 0.012, true)
	# nez et lunettes en demi-lune posées au bout
	ci.draw_line(Vector2(0, -0.86 + hb), Vector2(0.004, -0.815 + hb), Color("#aab3bd"), 0.018, true)
	for sx in [-1.0, 1.0]:  # branches jusqu'aux oreilles
		ci.draw_line(Vector2(sx * 0.082, -0.815 + hb), Vector2(sx * 0.112, -0.85 + hb), Color("#3b2a1c"), 0.009, true)
	glasses(ci, Vector2(-0.046, -0.815 + hb), Vector2(0.046, -0.815 + hb), 0.038, Color("#3b2a1c"), 0.012, true)
	# bouche : une petite moue concentrée
	ci.draw_arc(Vector2(0, -0.755 + hb), 0.025, PI * 0.15, PI * 0.85, 8, OUTL, 0.011, true)
	# visière verte translucide, sur le front
	var vis := PackedVector2Array([Vector2(-0.125, -0.955 + hb), Vector2(0.125, -0.955 + hb), Vector2(0.175, -0.905 + hb), Vector2(-0.175, -0.905 + hb)])
	fill(ci, vis, Color(0.20, 0.70, 0.38, 0.78), Color(0.12, 0.50, 0.26, 0.85))
	loop(ci, vis, OUTL, 0.012)
	ci.draw_line(Vector2(-0.122, -0.957 + hb), Vector2(0.122, -0.957 + hb), Color("#1d4d2c"), 0.018, true)
	ci.draw_line(Vector2(-0.15, -0.912 + hb), Vector2(0.15, -0.912 + hb), Color(1, 1, 1, 0.25), 0.008, true)


# 2 — le robot-ticket : une imprimante à tickets, rouleau de papier sur la tête, la fente est sa
# bouche ; le ticket sort et s'allonge à chaque article, il le déchire quand il annonce la somme.
static func _back_ticket(ci: CanvasItem, P: Dictionary) -> void:
	var bob := float(P.bob)
	var t := float(P.t)
	var body := rr(Rect2(-0.11, -0.66 + bob, 0.22, 0.44), 0.04)
	shape(ci, body, Color("#ffffff"), Color("#d6dde8"))
	ci.draw_rect(Rect2(-0.11, -0.55 + bob, 0.22, 0.04), PY_BLUE)
	ci.draw_rect(Rect2(-0.11, -0.505 + bob, 0.22, 0.008), Color("#1d5aa3"))
	loop(ci, body, OUTL, 0.016)
	# petit pupitre : voyant vert et bouton « couper »
	disc(ci, Vector2(-0.06, -0.455 + bob), 0.014, Color("#61d67e") if not bool(P.hs) else Color(0.4, 0.4, 0.4), 0.007)
	shape(ci, rr(Rect2(0.02, -0.47 + bob, 0.06, 0.03), 0.008), Color("#ff7466"), Color("#d84a3d"), 0.009)
	ci.draw_line(Vector2(-0.08, -0.40 + bob), Vector2(0.08, -0.40 + bob), Color("#b9c2cf"), 0.008, true)
	ci.draw_line(Vector2(-0.08, -0.375 + bob), Vector2(0.08, -0.375 + bob), Color("#b9c2cf"), 0.008, true)
	var hb := bob * 1.3
	# tête : boîtier arrondi, fente-bouche
	var head := rr(Rect2(-0.155, -0.935 + hb, 0.31, 0.25), 0.07)
	shape(ci, head, Color("#ffffff"), Color("#dfe5ee"))
	ci.draw_arc(Vector2(-0.06, -0.86 + hb), 0.08, PI * 1.05, PI * 1.4, 8, Color(1, 1, 1, 0.9), 0.016, true)
	# rouleau de papier couché sur la tête (il tourne pendant l'impression)
	var roll := rr(Rect2(-0.125, -1.02 + hb, 0.25, 0.09), 0.045)
	shape(ci, roll, Color("#fffdf3"), Color("#eee7cf"))
	var spin := float(P.printing) * t * 9.0
	for i in 4:
		var xx := -0.08 + fposmod(0.05 * float(i) + spin * 0.02, 0.16)
		ci.draw_line(Vector2(xx, -1.012 + hb), Vector2(xx, -0.938 + hb), Color(0.78, 0.74, 0.62, 0.6), 0.006, true)
	for sx in [-1.0, 1.0]:
		disc(ci, Vector2(sx * 0.122, -0.975 + hb), 0.042, Color("#f7f2e2"), 0.012)
		ci.draw_arc(Vector2(sx * 0.122, -0.975 + hb), 0.026, spin, spin + 4.5, 14, Color("#cfc3a2"), 0.008, true)
		disc(ci, Vector2(sx * 0.122, -0.975 + hb), 0.012, PY_BLUE, 0.006)
	# yeux et lunettes bleues
	eye(ci, Vector2(-0.055, -0.85 + hb), 0.026, Color("#1b2a44"), P)
	eye(ci, Vector2(0.055, -0.85 + hb), 0.026, Color("#1b2a44"), P)
	glasses(ci, Vector2(-0.055, -0.85 + hb), Vector2(0.055, -0.85 + hb), 0.05, PY_BLUE.darkened(0.15), 0.018)
	# joues
	for sx in [-1.0, 1.0]:
		ci.draw_circle(Vector2(sx * 0.105, -0.785 + hb), 0.022, Color(1.0, 0.55, 0.6, 0.35))
	# fente d'impression (la bouche)
	shape(ci, rr(Rect2(-0.085, -0.77 + hb, 0.17, 0.028), 0.014), Color("#2a2f3a"), Color("#15181f"), 0.010)


static func _front_ticket(ci: CanvasItem, P: Dictionary) -> void:
	var hb := float(P.bob) * 1.3
	var slot := Vector2(0, -0.756 + hb)
	var w := 0.11
	var paper := Color("#fffdf4")
	# le ticket en cours : il pend de la fente, plus long à chaque article (une ligne par article)
	var L := float(P.ticket)
	if L > 0.005:
		_strip(ci, slot, L, w, paper, int(P.lines), float(P.t), bool(P.total_line))
	# le morceau déchiré tombe vers le client
	var fall := float(P.tear)
	if fall >= 0.0 and fall < 1.0:
		var L2 := float(P.torn_len)
		var off := Vector2(0.02 * fall, 0.55 * fall * fall + 0.04 * fall)
		var a := 1.0 - sm((fall - 0.6) / 0.4)
		var col := Color(paper, a)
		ci.draw_set_transform(P.feet + (slot + off) * float(P.u), 0.25 * fall, Vector2(P.u, P.u))
		_strip(ci, Vector2.ZERO, L2, w, col, int(P.torn_lines), float(P.t), true, a)
		ci.draw_set_transform(P.feet, 0.0, Vector2(P.u, P.u))


static func _strip(ci: CanvasItem, top: Vector2, L: float, w: float, col: Color, lines: int, t: float, total: bool, a := 1.0) -> void:
	var sway := sin(t * 2.3) * 0.012
	var pts := PackedVector2Array()
	pts.append(top + Vector2(-w * 0.5, 0))
	pts.append(top + Vector2(w * 0.5, 0))
	var b := top + Vector2(sway, L)
	# bord bas en dents de scie (papier déchiré)
	var n := 6
	for i in n + 1:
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


# 3 — le périscope : un tout petit corps caché derrière le comptoir, un cou télescopique qui s'allonge
# et se baisse pour lire les articles, une tête jaune dont les deux grosses lunettes sont les yeux.
static func _back_periscope(ci: CanvasItem, P: Dictionary) -> void:
	var bob := float(P.bob)
	var t := float(P.t)
	# collerette au ras du comptoir (les bras partent d'ici)
	var col := PackedVector2Array()
	for i in 17:
		var a := PI + PI * float(i) / 16.0
		col.append(Vector2(0, -0.30) + Vector2(cos(a) * 0.135, sin(a) * 0.11))
	shape(ci, col, Color("#9fb4d6"), Color("#5f7299"))
	ci.draw_line(Vector2(-0.14, -0.33), Vector2(0.14, -0.33), Color("#3d4c6b"), 0.012, true)
	for i in 3:
		disc(ci, Vector2(-0.06 + 0.06 * float(i), -0.355), 0.011, [Color("#61d67e"), Color("#f5c32a"), Color("#ef4b5a")][i], 0.006)
	# cou télescopique : trois tubes emboîtés (P.neck : 0 rentré … 1 sorti)
	var top := _neck_top(P)
	var base := Vector2(0, -0.40)
	var widths := [0.074, 0.058, 0.044]
	for k in 3:
		var f0 := float(k) / 3.0
		var f1 := float(k + 1) / 3.0 + 0.04
		var a0 := base.lerp(top, f0)
		var a1 := base.lerp(top, minf(1.0, f1))
		var w: float = widths[k]
		var dv := (a1 - a0).normalized()
		var pp := Vector2(-dv.y, dv.x) * w * 0.5
		var tube := PackedVector2Array([a0 - pp, a0 + pp, a1 + pp, a1 - pp])
		shape(ci, tube, Color("#c4cfe0"), Color("#8796b3"), 0.012)
		ci.draw_line(a0 - pp * 0.55, a1 - pp * 0.55, Color(1, 1, 1, 0.55), w * 0.18, true)
		disc(ci, a1, w * 0.56, Color("#6c7ea3"), 0.010)
	# tête : un boîtier jaune incliné, deux gros yeux-lunettes, une petite casquette
	var tilt := float(P.tilt)
	var f: Vector2 = P.feet
	var u: float = P.u
	ci.draw_set_transform(f + (top + Vector2(0, -0.02)) * u, tilt, Vector2(u, u))
	var head := rr(Rect2(-0.16, -0.12, 0.32, 0.17), 0.06)
	shape(ci, head, Color("#ffd65a"), Color("#e9a92a"))
	ci.draw_rect(Rect2(-0.16, -0.012, 0.32, 0.018), Color("#d18a1e"))
	ci.draw_arc(Vector2(-0.07, -0.07), 0.06, PI * 1.05, PI * 1.45, 8, Color(1, 1, 1, 0.85), 0.014, true)
	var cap := PackedVector2Array([Vector2(-0.10, -0.12), Vector2(0.10, -0.12), Vector2(0.13, -0.155), Vector2(-0.07, -0.16)])
	shape(ci, cap, Color("#3a5fbf"), Color("#284696"), 0.012)
	for sx in [-1.0, 1.0]:
		var c := Vector2(sx * 0.068, -0.045)
		disc(ci, c, 0.062, Color("#1c2230"), 0.014)
		ci.draw_circle(c, 0.046, Color("#dff3ff"))
		eye(ci, c, 0.024, Color("#1c2a3e"), P)
		ci.draw_arc(c, 0.035, -2.6, -1.7, 6, Color(1, 1, 1, 0.9), 0.010, true)
	ci.draw_rect(Rect2(-0.012, -0.058, 0.024, 0.022), Color("#1c2230"))
	ci.draw_arc(Vector2(0, 0.0), 0.022, PI * 0.15, PI * 0.85, 8, OUTL, 0.010, true)
	ci.draw_set_transform(f, 0.0, Vector2(u, u))
	if t < 0.0 or bob < -9.0:
		pass


static func _neck_top(P: Dictionary) -> Vector2:
	var n := float(P.neck)
	var sway := sin(float(P.t) * 1.3) * 0.02 * n
	return Vector2(sway + float(P.lean) * 0.06, -0.40 - lerpf(0.20, 0.62, n))
