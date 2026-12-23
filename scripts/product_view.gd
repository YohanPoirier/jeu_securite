extends RefCounted
## Les produits du magasin, dessinés de face (sur le tapis de caisse, dans les planches de catalogue).
##   draw(ci, at, px, nom) : at = milieu du bas de l'article à l'écran ; px = pixels pour une unité,
##   une unité étant la hauteur d'un grand article (brique de lait, boîte de céréales).
## Repère local : x vers la droite, y vers le bas, le bas de l'article en y = 0 (il monte vers y < 0).

const BipView = preload("res://scripts/bip_view.gd")
const OUTL := Color(0.10, 0.11, 0.15)

## Les produits, rangés par rayon (ordre des planches).
const RAYONS := [
	["Fruits et légumes", ["Pommes", "Bananes", "Fraises", "Framboises", "Figues", "Citrons", "Ananas", "Pastèque",
		"Raisin", "Tomates", "Carottes", "Salade", "Brocoli", "Champignons", "Fenouil"]],
	["Crèmerie", ["Lait", "Beurre", "Yaourts", "Fromage", "Œufs"]],
	["Boulangerie", ["Pain", "Baguette", "Croissants"]],
	["Boucherie, poissonnerie, traiteur", ["Poulet", "Saumon", "Jambon", "Pizza"]],
	["Épicerie", ["Riz", "Pâtes", "Farine", "Sucre", "Huile", "Ketchup", "Confiture", "Miel", "Chocolat",
		"Biscuits", "Céréales", "Chips", "Café", "Thé"]],
	["Surgelés", ["Frites", "Glace"]],
	["Boissons", ["Jus d'orange", "Eau"]],
	["Hygiène", ["Savon", "Dentifrice", "Papier toilette"]],
]

static var XF := Transform2D.IDENTITY  # repère de l'article en cours (unité : la hauteur d'un grand article)
static var PX := 1.0  # pixels pour une unité
static var W := 0.02  # épaisseur du contour (environ 1,3 pixel ; plus fin sur les tout petits dessins)


static func names() -> Array:
	var out := []
	for r in RAYONS:
		out.append_array(r[1])
	return out


static func draw(ci: CanvasItem, at: Vector2, px: float, nm: String) -> void:
	draw_xf(ci, Transform2D(0.0, Vector2(px, px), 0.0, at), nm)


## Même chose dans un repère quelconque xf (par exemple celui d'un client, tourné ou retourné) ;
## restore : le repère remis à la fin (celui où l'appelant dessinait).
static func draw_xf(ci: CanvasItem, xf: Transform2D, nm: String, restore := Transform2D.IDENTITY) -> void:
	XF = xf
	PX = maxf(0.001, absf(xf.determinant()) ** 0.5)
	W = clampf(1.3 / PX, 0.018, 0.08)
	ci.draw_set_transform_matrix(xf)
	match nm:
		"Pommes": _pommes(ci)
		"Bananes": _bananes(ci)
		"Fraises": _fraises(ci)
		"Framboises": _framboises(ci)
		"Figues": _figues(ci)
		"Citrons": _citrons(ci)
		"Ananas": _ananas(ci)
		"Pastèque": _pasteque(ci)
		"Raisin": _raisin(ci)
		"Tomates": _tomates(ci)
		"Carottes": _carottes(ci)
		"Salade": _salade(ci)
		"Brocoli": _brocoli(ci)
		"Champignons": _champignons(ci)
		"Fenouil": _fenouil(ci)
		"Lait": _lait(ci)
		"Beurre": _beurre(ci)
		"Yaourts": _yaourts(ci)
		"Fromage": _fromage(ci)
		"Œufs": _oeufs(ci)
		"Pain": _pain(ci)
		"Baguette": _baguette(ci)
		"Croissants": _croissants(ci)
		"Poulet": _poulet(ci)
		"Saumon": _saumon(ci)
		"Jambon": _jambon(ci)
		"Pizza": _pizza(ci)
		"Riz": _riz(ci)
		"Pâtes": _pates(ci)
		"Farine": _farine(ci)
		"Sucre": _sucre(ci)
		"Huile": _huile(ci)
		"Ketchup": _ketchup(ci)
		"Confiture": _confiture(ci)
		"Miel": _miel(ci)
		"Chocolat": _chocolat(ci)
		"Biscuits": _biscuits(ci)
		"Céréales": _cereales(ci)
		"Chips": _chips(ci)
		"Café": _cafe(ci)
		"Thé": _the(ci)
		"Frites": _frites(ci)
		"Glace": _glace(ci)
		"Jus d'orange": _jus(ci)
		"Eau": _eau(ci)
		"Savon": _savon(ci)
		"Dentifrice": _dentifrice(ci)
		"Papier toilette": _papier(ci)
		_:
			_S(ci, _rr(-0.22, -0.5, 0.22, 0.0, 0.04), Color.from_hsv(float(nm.hash() % 360) / 360.0, 0.55, 0.9))
	ci.draw_set_transform_matrix(restore)


# ---------- petites formes (repère local) ----------

static func _rr(x0: float, y0: float, x1: float, y1: float, r := 0.03) -> PackedVector2Array:
	return BipView.rr(Rect2(x0, y0, x1 - x0, y1 - y0), r)


static func _el(cx: float, cy: float, rx: float, ry: float, ang := 0.0, n := 36) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		p.append(Vector2(cx, cy) + Vector2(cos(a) * rx, sin(a) * ry).rotated(ang))
	return p


## arc d'ellipse de a0 à a1 (inclus)
static func _arc(cx: float, cy: float, rx: float, ry: float, a0: float, a1: float, n := 16) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / float(n))
		p.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	return p


## ellipse au bord ondulé (feuilles, salade)
static func _ruf(cx: float, cy: float, rx: float, ry: float, amp: float, k: int, ph := 0.0, n := 72) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		var f := 1.0 + amp * absf(sin(float(k) * a * 0.5 + ph))
		p.append(Vector2(cx + cos(a) * rx * f, cy + sin(a) * ry * f))
	return p


static func _S(ci: CanvasItem, pts: PackedVector2Array, col: Color, sh := 0.12) -> void:
	BipView.fill(ci, pts, col.lightened(sh), col.darkened(sh))
	BipView.loop(ci, pts, OUTL, W)


static func _G(ci: CanvasItem, pts: PackedVector2Array, top: Color, bot: Color) -> void:
	BipView.fill(ci, pts, top, bot)
	BipView.loop(ci, pts, OUTL, W)


static func _F(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	ci.draw_colored_polygon(pts, col)


static func _O(ci: CanvasItem, pts: PackedVector2Array, a := 1.0) -> void:
	BipView.loop(ci, pts, Color(OUTL, a), W)


static func _L(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float) -> void:
	ci.draw_polyline(pts, col, w, true)


## (draw_polyline : son anticrénelage reste fin quand le repère est agrandi, contrairement à draw_line
## et draw_circle, dont le flou s'agrandit avec l'échelle)
static func _seg(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	ci.draw_polyline(PackedVector2Array([a, b]), col, w, true)


## bâton à bouts ronds, avec contour
static func _stick(ci: CanvasItem, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var d := b - a
	var ang := atan2(d.y, d.x)
	var p := PackedVector2Array()
	for i in 9:
		var t := ang + PI * 0.5 + PI * float(i) / 8.0
		p.append(a + Vector2(cos(t), sin(t)) * w * 0.5)
	for i in 9:
		var t := ang - PI * 0.5 + PI * float(i) / 8.0
		p.append(b + Vector2(cos(t), sin(t)) * w * 0.5)
	_S(ci, p, col, 0.08)


static func _disc(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_S(ci, _el(c.x, c.y, r, r, 0.0, 24), col, 0.08)


static func _dot(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_colored_polygon(_el(c.x, c.y, r, r, 0.0, 14), col)


## des boules collées (brocoli, framboise) : un seul contour autour de l'ensemble
static func _blobs(ci: CanvasItem, cs: Array, rs: Array, cols: Array) -> void:
	for i in cs.size():
		var c: Vector2 = cs[i]
		var o := _el(c.x, c.y, float(rs[i]) + W * 0.5, float(rs[i]) + W * 0.5, 0.0, 24)
		ci.draw_colored_polygon(o, OUTL)
		BipView.loop(ci, o, OUTL, W * 0.6)
	for i in cs.size():
		var c: Vector2 = cs[i]
		var r := float(rs[i]) - W * 0.5
		BipView.fill(ci, _el(c.x, c.y, r, r, 0.0, 24), (cols[i] as Color).lightened(0.10), (cols[i] as Color).darkened(0.10))


## reflet blanc
static func _hl(ci: CanvasItem, pts: PackedVector2Array, w := 0.03, a := 0.6) -> void:
	ci.draw_polyline(pts, Color(1, 1, 1, a), w, true)


static func _star(c: Vector2, r1: float, r2: float, n: int, sy := 1.0, ang := -PI / 2.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 2 * n:
		var a := ang + PI * float(i) / float(n)
		var r := r1 if i % 2 == 0 else r2
		p.append(c + Vector2(cos(a) * r, sin(a) * r * sy))
	return p


## pour dessiner un morceau tourné : repère local déplacé de off et tourné de rot
static func _push(ci: CanvasItem, off: Vector2, rot: float) -> void:
	ci.draw_set_transform_matrix(XF * Transform2D(rot, off))


static func _pop(ci: CanvasItem) -> void:
	ci.draw_set_transform_matrix(XF)


## corde d'une droite (p0, direction d) dans une ellipse : [] si elle ne la coupe pas
static func _chord(c: Vector2, rx: float, ry: float, p0: Vector2, d: Vector2) -> PackedVector2Array:
	var q := p0 - c
	var A := (d.x / rx) * (d.x / rx) + (d.y / ry) * (d.y / ry)
	var B := 2.0 * (q.x * d.x / (rx * rx) + q.y * d.y / (ry * ry))
	var C := (q.x / rx) * (q.x / rx) + (q.y / ry) * (q.y / ry) - 1.0
	var disc := B * B - 4.0 * A * C
	if disc <= 0.0:
		return PackedVector2Array()
	var t1 := (-B - sqrt(disc)) / (2.0 * A)
	var t2 := (-B + sqrt(disc)) / (2.0 * A)
	return PackedVector2Array([p0 + d * t1, p0 + d * t2])


## une petite feuille (pointue aux deux bouts) de a vers b
static func _leaf(ci: CanvasItem, a: Vector2, b: Vector2, wid: float, col: Color, vein := true) -> void:
	var d := b - a
	var n := Vector2(-d.y, d.x).normalized()
	var p := PackedVector2Array()
	for i in 9:
		var t := float(i) / 8.0
		p.append(a + d * t + n * wid * sin(PI * t))
	for i in range(7, 0, -1):
		var t := float(i) / 8.0
		p.append(a + d * t - n * wid * sin(PI * t))
	_S(ci, p, col)
	if vein:
		_seg(ci, a + d * 0.1, a + d * 0.85, Color(col.darkened(0.35), 0.8), maxf(W * 0.7, wid * 0.12))


# ---------- fruits et légumes ----------

static func _apple(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var p := PackedVector2Array()
	for i in 40:
		var a := TAU * float(i) / 40.0
		var up := maxf(0.0, -sin(a))
		var dn := maxf(0.0, sin(a))
		var k := 1.0 - 0.17 * pow(up, 12.0) - 0.06 * pow(dn, 10.0)
		p.append(c + Vector2(cos(a) * r * 1.07 * k, sin(a) * r * k))
	var top := c + Vector2(0, -r * 0.80)
	_stick(ci, top + Vector2(0, r * 0.05), top + Vector2(r * 0.10, -r * 0.40), r * 0.09, Color("#7a4a22"))
	_S(ci, p, col)
	_leaf(ci, top + Vector2(r * 0.08, -r * 0.20), top + Vector2(r * 0.62, -r * 0.42), r * 0.16, Color("#5cb85c"))
	_hl(ci, _arc(c.x, c.y, r * 0.66, r * 0.66, PI * 1.10, PI * 1.38, 6), r * 0.14, 0.55)


static func _pommes(ci: CanvasItem) -> void:
	_apple(ci, Vector2(0.03, -0.44), 0.19, Color("#d6392f"))
	_apple(ci, Vector2(-0.18, -0.20), 0.20, Color("#e8463a"))
	_apple(ci, Vector2(0.20, -0.20), 0.20, Color("#ea4f3c"))


## une banane le long d'une courbe de Bézier, de la couronne c0 (où les bananes se rejoignent) à sa pointe c2
static func _banana(ci: CanvasItem, c0: Vector2, c1: Vector2, c2: Vector2, th: float, col: Color) -> void:
	var n := 22
	var up := PackedVector2Array()
	var dn := PackedVector2Array()
	var mid := PackedVector2Array()
	var sh := PackedVector2Array()
	var t0 := 0.14  # avant t0 : la queue (dessinée à part)
	for i in n + 1:
		var t := lerpf(t0, 1.0, float(i) / float(n))
		var q := c0 * (1.0 - t) * (1.0 - t) + c1 * 2.0 * t * (1.0 - t) + c2 * t * t
		var d := (c1 - c0) * 2.0 * (1.0 - t) + (c2 - c1) * 2.0 * t
		var nm := Vector2(-d.y, d.x).normalized()
		if nm.y > 0.0:
			nm = -nm  # vers le haut
		var u := (t - t0) / (1.0 - t0)
		var w := th * (0.30 + 0.70 * pow(sin(PI * clampf(u * 0.92 + 0.04, 0.0, 1.0)), 0.55))
		if i == n:
			w = th * 0.18
		up.append(q + nm * w * 0.5)
		dn.append(q - nm * w * 0.5)
		if i >= 3 and i <= n - 3:
			mid.append(q + nm * w * 0.08)
			sh.append(q + nm * w * 0.30)
	var pts := up.duplicate()
	for i in range(n, -1, -1):
		pts.append(dn[i])
	_S(ci, pts, col, 0.10)
	_L(ci, mid, Color(col.darkened(0.28), 0.55), maxf(W * 0.8, th * 0.07))
	_hl(ci, sh, th * 0.12, 0.45)
	_dot(ci, (up[n] + dn[n]) * 0.5, th * 0.17, Color("#4a3018"))


static func _bananes(ci: CanvasItem) -> void:
	var crown := Vector2(0.36, -0.46)  # les trois bananes se rejoignent à la couronne, en haut à droite
	var bs := [[Vector2(-0.44, -0.44), Vector2(-0.02, -0.14), Color("#f7d23a")],
		[Vector2(-0.42, -0.25), Vector2(0.02, -0.02), Color("#fbdc45")],
		[Vector2(-0.32, -0.07), Vector2(0.08, 0.10), Color("#ffe35a")]]
	for b in bs:
		_banana(ci, crown, b[1], b[0], 0.15, b[2])
	for b in bs:  # les queues, par-dessus, qui se rejoignent
		var c1: Vector2 = b[1]
		var t := 0.16
		var q := crown * (1.0 - t) * (1.0 - t) + c1 * 2.0 * t * (1.0 - t) + (b[0] as Vector2) * t * t
		_stick(ci, q, crown, 0.05, Color("#c9b54a"))
	_stick(ci, crown, crown + Vector2(0.05, -0.10), 0.08, Color("#8b8f3c"))
	_dot(ci, crown + Vector2(0.05, -0.10), 0.032, Color("#4a3018"))


static func _berry(ci: CanvasItem, c: Vector2, s: float, ang := 0.0) -> void:
	var p := PackedVector2Array()
	for i in 28:
		var a := TAU * float(i) / 28.0
		var v := Vector2(cos(a), sin(a))
		var kx := 1.0 - 0.38 * maxf(0.0, v.y)
		var ky := 1.0 + 0.40 * maxf(0.0, v.y) - 0.12 * maxf(0.0, -v.y)
		p.append(c + Vector2(v.x * kx, v.y * ky).rotated(ang) * s)
	_S(ci, p, Color("#e8323c"))
	for d: Vector2 in [Vector2(-0.42, -0.15), Vector2(0.30, -0.28), Vector2(0.0, 0.20), Vector2(-0.30, 0.52), Vector2(0.34, 0.42), Vector2(0.02, -0.50), Vector2(-0.05, 0.85)]:
		_dot(ci, c + (d as Vector2).rotated(ang) * s, s * 0.075, Color("#ffe08a"))
	var cal := _star(c + Vector2(0, -0.86).rotated(ang) * s, s * 0.62, s * 0.20, 5, 0.55)
	_S(ci, cal, Color("#3e9a3e"))
	_hl(ci, _arc(c.x, c.y, s * 0.6, s * 0.6, PI * 1.05, PI * 1.35, 5), s * 0.12, 0.5)


static func _punnet(ci: CanvasItem, col: Color, clear: bool) -> void:
	var p := PackedVector2Array([Vector2(-0.34, -0.30), Vector2(0.34, -0.30), Vector2(0.28, 0.0), Vector2(-0.28, 0.0)])
	if clear:
		_F(ci, p, Color(1, 1, 1, 0.30))
		_O(ci, p)
		var band := PackedVector2Array([Vector2(-0.315, -0.18), Vector2(0.315, -0.18), Vector2(0.295, -0.07), Vector2(-0.295, -0.07)])
		_S(ci, band, col)
		_dot(ci, Vector2(0.0, -0.125), 0.035, Color.WHITE)
		_seg(ci, Vector2(-0.32, -0.27), Vector2(0.32, -0.27), Color(1, 1, 1, 0.6), W)
		return
	_S(ci, p, col)
	for k in 5:  # croisillons de la barquette
		var x := lerpf(-0.22, 0.22, float(k) / 4.0)
		_seg(ci, Vector2(x * 1.2, -0.28), Vector2(x, -0.02), Color(col.darkened(0.35), 0.9), maxf(W, 0.025))
	_seg(ci, Vector2(-0.31, -0.15), Vector2(0.31, -0.15), Color(col.darkened(0.35), 0.9), maxf(W, 0.025))
	_seg(ci, Vector2(-0.33, -0.27), Vector2(0.33, -0.27), Color(1, 1, 1, 0.35), maxf(W, 0.02))


static func _fraises(ci: CanvasItem) -> void:
	_berry(ci, Vector2(-0.12, -0.47), 0.10, -0.25)
	_berry(ci, Vector2(0.12, -0.48), 0.10, 0.30)
	_berry(ci, Vector2(-0.22, -0.35), 0.11, -0.40)
	_berry(ci, Vector2(0.0, -0.37), 0.12, 0.05)
	_berry(ci, Vector2(0.22, -0.35), 0.11, 0.45)
	_punnet(ci, Color("#43a047"), false)


static func _rasp(ci: CanvasItem, c: Vector2, s: float) -> void:
	var dr := []
	for row in [[-0.55, 3], [-0.05, 4], [0.45, 3], [0.85, 2]]:
		var n := int(row[1])
		for i in n:
			var x := (float(i) - float(n - 1) * 0.5) * 0.48 * (1.0 - 0.1 * float(row[0]))
			dr.append(c + Vector2(x, float(row[0])) * s)
	var r := s * 0.30
	var rs := []
	var cols := []
	for k in dr.size():
		rs.append(r)
		cols.append(Color("#d8245c") if k % 3 else Color("#e83a6e"))
	_blobs(ci, dr, rs, cols)
	for q in dr:
		_dot(ci, (q as Vector2) + Vector2(-r * 0.3, -r * 0.3), r * 0.28, Color(1, 1, 1, 0.45))


static func _framboises(ci: CanvasItem) -> void:
	_F(ci, PackedVector2Array([Vector2(-0.34, -0.30), Vector2(0.34, -0.30), Vector2(0.28, 0.0), Vector2(-0.28, 0.0)]), Color("#e9eef4"))
	_rasp(ci, Vector2(-0.11, -0.42), 0.10)
	_rasp(ci, Vector2(0.12, -0.43), 0.10)
	_rasp(ci, Vector2(-0.21, -0.30), 0.10)
	_rasp(ci, Vector2(0.01, -0.31), 0.11)
	_rasp(ci, Vector2(0.22, -0.30), 0.10)
	_punnet(ci, Color("#2f7fd6"), true)


static func _fig_pts(c: Vector2, r: float, ang: float, k := 1.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 32:
		var a := TAU * float(i) / 32.0
		var v := Vector2(cos(a), sin(a))
		var up := maxf(0.0, -v.y)
		var x := v.x * (1.0 - 0.58 * pow(up, 1.6))
		var y := v.y * (1.0 + 0.55 * pow(up, 2.2))
		p.append(c + Vector2(x, y).rotated(ang) * r * k)
	return p


static func _fig(ci: CanvasItem, c: Vector2, r: float, ang: float, col: Color) -> void:
	_stick(ci, c + Vector2(0, -1.50).rotated(ang) * r, c + Vector2(0, -1.80).rotated(ang) * r, r * 0.22, Color("#6d7a2e"))
	_S(ci, _fig_pts(c, r, ang), col)
	_hl(ci, _arc(c.x, c.y, r * 0.62, r * 0.62, PI * 1.05, PI * 1.40, 6), r * 0.16, 0.45)
	_dot(ci, c + Vector2(0.02, 0.55).rotated(ang) * r, r * 0.07, Color(col.darkened(0.4), 0.8))


static func _figues(ci: CanvasItem) -> void:
	_fig(ci, Vector2(0.15, -0.20), 0.18, 0.30, Color("#6e3f80"))
	_fig(ci, Vector2(-0.13, -0.19), 0.185, -0.22, Color("#7b4a8c"))


static func _lemon(ci: CanvasItem, c: Vector2, rx: float, ry: float, ang: float, col: Color) -> void:
	var p := PackedVector2Array()
	for i in 40:
		var a := TAU * float(i) / 40.0
		var k := 1.0 + 0.24 * pow(absf(cos(a)), 16.0)
		p.append(c + Vector2(cos(a) * rx * k, sin(a) * ry).rotated(ang))
	_S(ci, p, col)
	var h := PackedVector2Array()
	for i in 7:
		var a := lerpf(PI * 1.15, PI * 1.55, float(i) / 6.0)
		h.append(c + Vector2(cos(a) * rx * 0.62, sin(a) * ry * 0.55).rotated(ang))
	_hl(ci, h, ry * 0.18, 0.55)


static func _citrons(ci: CanvasItem) -> void:
	_leaf(ci, Vector2(0.20, -0.38), Vector2(0.44, -0.54), 0.06, Color("#4caf50"))
	_lemon(ci, Vector2(0.10, -0.30), 0.19, 0.135, -0.25, Color("#f6d32d"))
	_lemon(ci, Vector2(-0.10, -0.14), 0.20, 0.14, 0.12, Color("#ffde3a"))


static func _ananas(ci: CanvasItem) -> void:
	var base := Vector2(0, -0.56)
	var leaves := [[-0.75, 0.24, 0.05], [0.75, 0.24, 0.05], [-0.45, 0.34, 0.055], [0.45, 0.34, 0.055], [-0.18, 0.42, 0.055], [0.20, 0.40, 0.055], [0.0, 0.46, 0.06]]
	var k := 0
	for lf in leaves:
		var a := float(lf[0])
		var tip := base + Vector2(sin(a), -cos(a)) * float(lf[1])
		var n := Vector2(cos(a), sin(a)) * float(lf[2])
		_S(ci, PackedVector2Array([base - n, base + n, tip]), Color("#3f9b3f") if k % 2 == 0 else Color("#5cbf4f"))
		k += 1
	var c := Vector2(0, -0.30)
	_S(ci, _el(0, -0.30, 0.23, 0.30), Color("#f5b335"))
	var lc := Color("#a8640e")
	for i in range(-6, 7):
		var p0 := Vector2(float(i) * 0.085, -0.30)
		for d: Vector2 in [Vector2(0.62, 1.0), Vector2(-0.62, 1.0)]:
			var ch := _chord(c, 0.215, 0.285, p0, (d as Vector2).normalized())
			if ch.size() == 2:
				_seg(ci, ch[0], ch[1], Color(lc, 0.75), maxf(W * 0.8, 0.012))
	for i in range(-2, 3):
		for j in range(-3, 4):
			var q := c + Vector2(float(i) * 0.085 + (0.0425 if j % 2 else 0.0), float(j) * 0.068)
			if pow((q.x - c.x) / 0.19, 2) + pow((q.y - c.y) / 0.26, 2) < 1.0:
				_dot(ci, q, 0.012, Color("#7a4608"))
	_hl(ci, _arc(0, -0.30, 0.16, 0.22, PI * 1.08, PI * 1.38, 6), 0.03, 0.4)


static func _pasteque(ci: CanvasItem) -> void:
	# couchée, la queue à gauche : les rayures vont d'un bout à l'autre (de la queue au bout opposé)
	var cx := 0.0
	var cy := -0.27
	var rx := 0.44
	var ry := 0.27
	_S(ci, _el(cx, cy, rx, ry), Color("#6cbf55"), 0.10)
	for k in range(-2, 3):  # rayures foncées, en dents de scie
		var y0 := float(k) * 0.105
		var st := PackedVector2Array()
		for i in 29:
			var v := lerpf(-0.86, 0.86, float(i) / 28.0)
			var sq := sqrt(1.0 - v * v)
			st.append(Vector2(cx + v * rx, cy + (y0 + (0.013 if i % 2 else -0.013)) * sq))
		_L(ci, st, Color("#2b7a33"), 0.04)
	BipView.loop(ci, _el(cx, cy, rx, ry), OUTL, W)
	_stick(ci, Vector2(cx - rx + 0.01, cy - 0.01), Vector2(cx - rx - 0.04, cy - 0.06), 0.03, Color("#7a6a2a"))
	_hl(ci, _arc(cx, cy, 0.33, 0.19, PI * 1.12, PI * 1.40, 6), 0.035, 0.4)


static func _raisin(ci: CanvasItem) -> void:
	_leaf(ci, Vector2(0.06, -0.76), Vector2(0.36, -0.82), 0.10, Color("#5cb85c"))
	_stick(ci, Vector2(0.0, -0.66), Vector2(0.06, -0.86), 0.035, Color("#7a5230"))
	var rows := [4, 4, 3, 3, 2, 1]
	var r := 0.072
	for i in rows.size():
		var n: int = rows[i]
		var y := -0.62 + 0.11 * float(i)
		for j in n:
			var x := (float(j) - float(n - 1) * 0.5) * 0.135 + (0.02 if i % 2 else -0.01)
			var col := Color("#7d4fc6") if (i + j) % 3 else Color("#6a3fb0")
			_S(ci, _el(x, y, r, r, 0.0, 20), col)
			_dot(ci, Vector2(x - r * 0.35, y - r * 0.35), r * 0.22, Color(1, 1, 1, 0.6))


static func _tomato(ci: CanvasItem, c: Vector2, r: float) -> void:
	_S(ci, _ruf(c.x, c.y, r * 1.08, r * 0.86, 0.035, 5), Color("#e8392b"))
	_hl(ci, _arc(c.x, c.y, r * 0.68, r * 0.55, PI * 1.12, PI * 1.40, 6), r * 0.16, 0.5)
	var top := c + Vector2(0, -r * 0.76)
	_S(ci, _star(top, r * 0.50, r * 0.16, 5, 0.5), Color("#3c9a3c"))
	_stick(ci, top, top + Vector2(0.01, -r * 0.28), r * 0.09, Color("#3c8a3c"))


static func _tomates(ci: CanvasItem) -> void:
	_tomato(ci, Vector2(0.01, -0.39), 0.17)
	_tomato(ci, Vector2(-0.18, -0.155), 0.18)
	_tomato(ci, Vector2(0.19, -0.155), 0.18)


static func _carrot(ci: CanvasItem, A: Vector2, B: Vector2, h: float) -> void:
	var d := (B - A).normalized()
	var n := Vector2(-d.y, d.x)
	for lf in [[-0.55, 0.20], [-0.15, 0.24], [0.25, 0.19]]:  # fanes, côté du gros bout
		var dir := (-d).rotated(float(lf[0]))
		_leaf(ci, A - d * h * 0.6, A - d * h * 0.6 + dir * float(lf[1]), 0.035, Color("#4caf50"), false)
	var p := PackedVector2Array()
	var m := 14
	for i in m + 1:
		var t := float(i) / float(m)
		p.append(A.lerp(B, t) + n * h * pow(1.0 - t, 0.75))
	for i in range(m - 1, -1, -1):
		var t := float(i) / float(m)
		p.append(A.lerp(B, t) - n * h * pow(1.0 - t, 0.75))
	for i in range(1, 8):  # bout arrondi
		var a := float(i) / 8.0 * PI
		p.append(A + (-n * cos(a) - d * sin(a)) * h)
	_S(ci, p, Color("#f57c1f"))
	for t: float in [0.22, 0.42, 0.62]:
		var q := A.lerp(B, t)
		var hh := h * pow(1.0 - t, 0.75)
		_seg(ci, q + n * hh * 0.85, q + n * hh * 0.1, Color("#b8520c"), maxf(W * 0.8, 0.012))
	_hl(ci, PackedVector2Array([A.lerp(B, 0.1) - n * h * 0.45, A.lerp(B, 0.55) - n * h * 0.2]), h * 0.18, 0.45)


static func _carottes(ci: CanvasItem) -> void:
	_carrot(ci, Vector2(0.24, -0.27), Vector2(-0.40, -0.19), 0.085)
	_carrot(ci, Vector2(0.20, -0.10), Vector2(-0.46, -0.03), 0.09)


static func _salade(ci: CanvasItem) -> void:
	_S(ci, _ruf(0.0, -0.30, 0.40, 0.28, 0.06, 11), Color("#5e9e34"), 0.08)
	_S(ci, _ruf(-0.05, -0.26, 0.32, 0.24, 0.07, 9, 1.0), Color("#7fbf45"), 0.08)
	_S(ci, _ruf(0.05, -0.22, 0.26, 0.20, 0.08, 7, 2.0), Color("#9fd35a"), 0.08)
	_S(ci, _ruf(0.02, -0.30, 0.13, 0.10, 0.10, 6), Color("#d6ef9a"), 0.06)
	for a: float in [0.3, 1.3, 2.4, 2.9]:
		var q0 := Vector2(0.02, -0.28) + Vector2(cos(a), sin(a) * 0.7) * 0.10
		var q1 := Vector2(0.02, -0.28) + Vector2(cos(a), sin(a) * 0.7) * 0.24
		_seg(ci, q0, q1, Color(1, 1, 0.9, 0.55), maxf(W, 0.018))


static func _brocoli(ci: CanvasItem) -> void:
	_S(ci, PackedVector2Array([Vector2(-0.07, 0.0), Vector2(0.07, 0.0), Vector2(0.06, -0.20), Vector2(0.18, -0.34), Vector2(0.10, -0.37), Vector2(0.0, -0.25), Vector2(-0.10, -0.37), Vector2(-0.18, -0.34), Vector2(-0.06, -0.20)]), Color("#a5d16b"))
	var fl := [[-0.24, -0.44, 0.14], [0.24, -0.44, 0.14], [-0.12, -0.60, 0.16], [0.12, -0.61, 0.16], [0.0, -0.46, 0.15], [0.0, -0.72, 0.12]]
	var cs := []
	var rs := []
	var cols := []
	for f in fl:
		cs.append(Vector2(f[0], f[1]))
		rs.append(float(f[2]))
		cols.append(Color("#3f8f39") if cs.size() % 2 else Color("#4a9e40"))
	_blobs(ci, cs, rs, cols)
	for i in cs.size():
		var c: Vector2 = cs[i]
		var r: float = rs[i]
		_dot(ci, c + Vector2(-r * 0.25, -r * 0.25), r * 0.5, Color(0.42, 0.72, 0.34, 0.7))
		for d: Vector2 in [Vector2(0.4, 0.3), Vector2(-0.45, 0.25), Vector2(0.1, -0.5), Vector2(0.5, -0.2)]:
			_dot(ci, c + d * r, r * 0.13, Color("#2e6f2a"))


static func _mushroom(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, sw: float) -> void:
	_S(ci, _rr(cx - sw, cy - 0.02, cx + sw, 0.0, sw * 0.5), Color("#f1e7d3"), 0.08)
	var cap := _arc(cx, cy, rx, ry, PI, TAU, 20)
	var under := _arc(cx, cy, rx, ry * 0.18, 0.0, PI, 10)
	cap.append_array(under.slice(1, under.size() - 1))
	_S(ci, cap, Color("#cfa775"), 0.10)
	_F(ci, _arc(cx, cy, rx * 0.88, ry * 0.12, 0.0, PI, 10), Color("#8c6a44"))
	_hl(ci, _arc(cx, cy, rx * 0.70, ry * 0.68, PI * 1.12, PI * 1.38, 6), ry * 0.14, 0.5)


static func _champignons(ci: CanvasItem) -> void:
	_mushroom(ci, -0.10, -0.26, 0.25, 0.22, 0.08)
	_mushroom(ci, 0.21, -0.16, 0.16, 0.14, 0.055)


static func _fenouil(ci: CanvasItem) -> void:
	var st := [[Vector2(-0.06, -0.40), Vector2(-0.18, -0.76)], [Vector2(0.0, -0.40), Vector2(0.0, -0.84)], [Vector2(0.06, -0.40), Vector2(0.18, -0.74)]]
	for s in st:
		_stick(ci, s[0], s[1], 0.06, Color("#a8d06a"))
		var tip: Vector2 = s[1]
		for a: float in [-1.1, -0.6, -0.1, 0.4, 0.9]:  # feuillage plumeux
			var q := tip + Vector2(sin(a), -cos(a)) * 0.10
			_seg(ci, tip, q, Color("#2f7d32"), maxf(W * 1.2, 0.02))
			_seg(ci, tip.lerp(q, 0.5), tip.lerp(q, 0.5) + Vector2(sin(a + 0.6), -cos(a + 0.6)) * 0.05, Color("#2f7d32"), maxf(W, 0.016))
	var bulb := PackedVector2Array([Vector2(-0.09, -0.44), Vector2(-0.21, -0.35), Vector2(-0.30, -0.22), Vector2(-0.29, -0.09), Vector2(-0.20, -0.01), Vector2(0.20, -0.01), Vector2(0.29, -0.09), Vector2(0.30, -0.22), Vector2(0.21, -0.35), Vector2(0.09, -0.44)])
	_G(ci, bulb, Color("#f3f8e2"), Color("#cfe3a0"))
	for d in [-1.0, 1.0]:
		_L(ci, PackedVector2Array([Vector2(d * 0.04, -0.42), Vector2(d * 0.14, -0.30), Vector2(d * 0.17, -0.14), Vector2(d * 0.12, -0.02)]), Color("#a9c86e"), maxf(W, 0.02))
	_hl(ci, PackedVector2Array([Vector2(-0.22, -0.28), Vector2(-0.24, -0.14)]), 0.03, 0.7)


# ---------- crèmerie ----------

static func _lait(ci: CanvasItem) -> void:
	_S(ci, _rr(-0.19, -0.97, 0.19, -0.89, 0.01), Color("#3d86d6"))
	_S(ci, PackedVector2Array([Vector2(-0.24, -0.76), Vector2(0.24, -0.76), Vector2(0.18, -0.90), Vector2(-0.18, -0.90)]), Color("#4a90d9"))
	_G(ci, _rr(-0.24, -0.77, 0.24, 0.0, 0.02), Color("#ffffff"), Color("#dfe6ef"))
	_S(ci, _rr(-0.24, -0.50, 0.24, -0.20, 0.0), Color("#4a90d9"), 0.08)
	var drop := _arc(0.0, -0.31, 0.07, 0.07, -0.15, PI + 0.15, 12)
	drop.append(Vector2(0.0, -0.45))
	_F(ci, drop, Color.WHITE)
	for q in [[-0.14, -0.66, 0.05, 0.035], [0.12, -0.60, 0.04, 0.03], [0.03, -0.70, 0.03, 0.022]]:
		_F(ci, _el(q[0], q[1], q[2], q[3], 0.3, 14), Color("#2a2f3a"))
	_hl(ci, PackedVector2Array([Vector2(-0.18, -0.70), Vector2(-0.18, -0.56)]), 0.03, 0.8)


static func _beurre(ci: CanvasItem) -> void:
	_S(ci, PackedVector2Array([Vector2(-0.40, -0.28), Vector2(0.40, -0.28), Vector2(0.47, -0.38), Vector2(-0.33, -0.38)]), Color("#fff1c0"), 0.05)
	_S(ci, PackedVector2Array([Vector2(0.40, -0.28), Vector2(0.47, -0.38), Vector2(0.47, -0.10), Vector2(0.40, 0.0)]), Color("#efd27c"), 0.05)
	_S(ci, _rr(-0.40, -0.28, 0.40, 0.0, 0.0), Color("#ffe6a0"), 0.06)
	var wf := PackedVector2Array([Vector2(-0.40, -0.28), Vector2(0.10, -0.28), Vector2(0.125, -0.21), Vector2(0.095, -0.14), Vector2(0.125, -0.07), Vector2(0.10, 0.0), Vector2(-0.40, 0.0)])
	_G(ci, wf, Color("#ffffff"), Color("#e9ebf0"))
	_G(ci, PackedVector2Array([Vector2(-0.40, -0.28), Vector2(0.10, -0.28), Vector2(0.17, -0.38), Vector2(-0.33, -0.38)]), Color("#ffffff"), Color("#f2f4f7"))
	_S(ci, _rr(-0.34, -0.22, 0.04, -0.06, 0.02), Color("#2f6fc0"), 0.08)
	_seg(ci, Vector2(-0.34, -0.11), Vector2(0.04, -0.11), Color("#f0c040"), 0.025)
	_S(ci, _star(Vector2(-0.15, -0.165), 0.035, 0.015, 5), Color("#ffd75a"), 0.0)


static func _pot(ci: CanvasItem, cx: float, col: Color) -> void:
	_G(ci, PackedVector2Array([Vector2(cx - 0.15, -0.42), Vector2(cx + 0.15, -0.42), Vector2(cx + 0.12, 0.0), Vector2(cx - 0.12, 0.0)]), Color("#ffffff"), Color("#dde3ea"))
	_S(ci, PackedVector2Array([Vector2(cx - 0.142, -0.32), Vector2(cx + 0.142, -0.32), Vector2(cx + 0.131, -0.15), Vector2(cx - 0.131, -0.15)]), col, 0.06)
	_berry(ci, Vector2(cx, -0.235), 0.045)
	_S(ci, _rr(cx - 0.165, -0.47, cx + 0.165, -0.415, 0.02), col.lightened(0.25), 0.1)
	_hl(ci, PackedVector2Array([Vector2(cx - 0.10, -0.40), Vector2(cx - 0.09, -0.34)]), 0.025, 0.8)


static func _yaourts(ci: CanvasItem) -> void:
	_pot(ci, -0.165, Color("#ec5f8f"))
	_pot(ci, 0.165, Color("#ec5f8f"))


static func _fromage(ci: CanvasItem) -> void:
	_S(ci, PackedVector2Array([Vector2(-0.42, -0.06), Vector2(0.38, -0.36), Vector2(0.46, -0.44), Vector2(-0.36, -0.12)]), Color("#ffe48a"), 0.05)
	_S(ci, PackedVector2Array([Vector2(0.38, 0.0), Vector2(0.46, -0.08), Vector2(0.46, -0.44), Vector2(0.38, -0.36)]), Color("#f2a42c"), 0.06)
	_S(ci, PackedVector2Array([Vector2(-0.42, 0.0), Vector2(0.38, 0.0), Vector2(0.38, -0.36), Vector2(-0.42, -0.06)]), Color("#ffd24a"), 0.08)
	for h in [[-0.20, -0.06, 0.045, 0.035], [0.05, -0.15, 0.06, 0.05], [0.24, -0.07, 0.04, 0.03], [0.26, -0.26, 0.035, 0.03], [-0.02, -0.04, 0.025, 0.02]]:
		BipView.fill(ci, _el(h[0], h[1], h[2], h[3], 0.0, 16), Color("#d99a1e"), Color("#efb93a"))
	_F(ci, _el(0.10, -0.31, 0.035, 0.012, -0.36, 12), Color("#e0a42a"))
	_F(ci, _el(-0.14, -0.20, 0.03, 0.01, -0.36, 12), Color("#e0a42a"))


static func _oeufs(ci: CanvasItem) -> void:
	# la boîte fermée : couvercle bombé (trois bosses) sur le plateau à alvéoles
	var lid := PackedVector2Array([Vector2(-0.43, -0.18), Vector2(-0.42, -0.36)])
	for i in 3:
		var x := -0.28 + 0.28 * float(i)
		lid.append_array(_arc(x, -0.36, 0.14, 0.09, PI, TAU, 10))
	lid.append(Vector2(0.43, -0.18))
	_S(ci, lid, Color("#c0a777"), 0.10)
	for x: float in [-0.14, 0.14]:
		_seg(ci, Vector2(x, -0.40), Vector2(x, -0.22), Color(0.45, 0.36, 0.2, 0.5), maxf(W, 0.016))
	var tray := PackedVector2Array([Vector2(-0.43, -0.19), Vector2(0.43, -0.19)])
	for i in range(2, -1, -1):
		var x := -0.28 + 0.28 * float(i)
		tray.append_array(_arc(x, -0.05, 0.14, 0.05, 0.0, PI, 8))
	_S(ci, tray, Color("#ad9165"), 0.08)
	_seg(ci, Vector2(-0.43, -0.19), Vector2(0.43, -0.19), OUTL, W * 1.4)
	_S(ci, _rr(-0.16, -0.40, 0.16, -0.24, 0.02), Color("#fff6e0"), 0.04)
	_S(ci, _el(0.0, -0.32, 0.04, 0.055, 0.0, 16), Color("#f1dcbc"), 0.06)
	_S(ci, _rr(-0.05, -0.20, 0.05, -0.12, 0.015), Color("#c0a777"), 0.08)  # languette de fermeture
	_hl(ci, _arc(-0.28, -0.36, 0.09, 0.05, PI * 1.15, PI * 1.45, 5), 0.025, 0.4)


# ---------- boulangerie ----------

static func _pain(ci: CanvasItem) -> void:
	var p := _arc(0.0, -0.06, 0.44, 0.46, PI, TAU, 28)
	p.append_array(_arc(0.0, -0.06, 0.44, 0.06, 0.0, PI, 10).slice(1, 10))
	_S(ci, p, Color("#d9934a"), 0.14)
	for s in [[-0.24, -0.26, -0.08, -0.40], [-0.06, -0.30, 0.10, -0.43], [0.12, -0.27, 0.27, -0.38]]:
		_seg(ci, Vector2(s[0], s[1]), Vector2(s[2], s[3]), Color("#8a4f1c"), 0.05)
		_seg(ci, Vector2(s[0], s[1]) + Vector2(0.01, -0.012), Vector2(s[2], s[3]) + Vector2(0.0, -0.012), Color("#f4cf8a"), 0.03)
	for d: Vector2 in [Vector2(-0.30, -0.18), Vector2(0.24, -0.16), Vector2(0.02, -0.46), Vector2(-0.14, -0.40)]:
		_dot(ci, d, 0.012, Color(1, 1, 1, 0.6))


static func _baguette(ci: CanvasItem) -> void:
	var A := Vector2(-0.62, -0.12)
	var B := Vector2(0.60, -0.34)
	var d := (B - A).normalized()
	var n := Vector2(-d.y, d.x)
	var L := (B - A).length()
	var p := PackedVector2Array()
	var m := 24
	for i in m + 1:
		var t := float(i) / float(m)
		p.append(A + d * L * t + n * 0.105 * pow(sin(PI * (0.02 + 0.96 * t)), 0.35))
	for i in range(m, -1, -1):
		var t := float(i) / float(m)
		p.append(A + d * L * t - n * 0.105 * pow(sin(PI * (0.02 + 0.96 * t)), 0.35))
	_S(ci, p, Color("#dc9a4c"), 0.14)
	for t: float in [0.12, 0.27, 0.68, 0.84]:
		var q := A + d * L * t
		_seg(ci, q - d * 0.05 + n * 0.04, q + d * 0.05 - n * 0.045, Color("#8a4f1c"), 0.04)
		_seg(ci, q - d * 0.045 + n * 0.03, q + d * 0.045 - n * 0.05, Color("#f6d596"), 0.022)
	var w := PackedVector2Array()
	for t: float in [0.40, 0.58]:
		w.append(A + d * L * t + n * 0.13)
	for t: float in [0.58, 0.40]:
		w.append(A + d * L * t - n * 0.13)
	_G(ci, w, Color("#ffffff"), Color("#e8ecf1"))
	var qa := A + d * L * 0.49
	_seg(ci, qa + n * 0.12, qa - n * 0.12, Color("#2f7fd6"), 0.03)


static func _croissants(ci: CanvasItem) -> void:
	# les bosses le long d'un arc, bien serrées ; les cornes descendent jusqu'au tapis
	var lobes := []
	for k in [3, 2, 1, 0]:
		var a: float = [0.0, 0.36, 0.70, 1.00][k]
		var sz: Array = [[0.15, 0.165], [0.125, 0.14], [0.095, 0.105], [0.065, 0.06]][k]
		for sx: float in ([1.0] if k == 0 else [-1.0, 1.0]):
			lobes.append([Vector2(sx * 0.40 * sin(a), 0.135 - 0.40 * cos(a)), sz[0], sz[1], sx * a])
	for l in lobes:
		var c: Vector2 = l[0]
		_S(ci, _el(c.x, c.y, l[1], l[2], l[3], 26), Color("#e5a04a"), 0.14)
	var c0: Vector2 = lobes[lobes.size() - 1][0]
	_hl(ci, _arc(c0.x, c0.y, 0.09, 0.10, PI * 1.15, PI * 1.45, 5), 0.03, 0.5)


# ---------- boucherie, poissonnerie, traiteur ----------

static func _poulet(ci: CanvasItem) -> void:
	# poulet rôti vu de côté : le pilon à droite (os vers le haut), l'aile repliée à gauche
	_S(ci, PackedVector2Array([Vector2(-0.45, -0.10), Vector2(0.45, -0.10), Vector2(0.40, 0.0), Vector2(-0.40, 0.0)]), Color("#3b4250"), 0.1)
	var ang := 0.55
	var c := Vector2(0.20, -0.36)
	var tip := c + Vector2(0, -1.0).rotated(ang) * 0.21
	var b1 := c + Vector2(0, -1.0).rotated(ang) * 0.32
	_stick(ci, tip, b1, 0.045, Color("#f6f0e2"))
	var side := Vector2(1, 0).rotated(ang) * 0.03
	_disc(ci, b1 + side, 0.034, Color("#f6f0e2"))
	_disc(ci, b1 - side, 0.034, Color("#f6f0e2"))
	_S(ci, _el(0.0, -0.25, 0.37, 0.21, 0.0, 40), Color("#e19a45"), 0.14)
	_hl(ci, _arc(0.0, -0.25, 0.26, 0.14, PI * 1.15, PI * 1.45, 8), 0.04, 0.5)
	_S(ci, _fig_pts(c, 0.12, ang), Color("#d9893a"), 0.14)
	_hl(ci, PackedVector2Array([c + Vector2(-0.05, -0.02).rotated(ang), c + Vector2(-0.04, 0.06).rotated(ang)]), 0.024, 0.45)
	var wing := PackedVector2Array([Vector2(-0.02, -0.32), Vector2(-0.10, -0.38), Vector2(-0.22, -0.40), Vector2(-0.33, -0.36),
		Vector2(-0.30, -0.31), Vector2(-0.22, -0.28), Vector2(-0.27, -0.24), Vector2(-0.18, -0.20), Vector2(-0.06, -0.20), Vector2(0.02, -0.25)])
	_S(ci, wing, Color("#d6863a"), 0.14)
	_L(ci, PackedVector2Array([Vector2(-0.04, -0.27), Vector2(-0.14, -0.31), Vector2(-0.24, -0.34)]), Color(0.5, 0.25, 0.08, 0.55), maxf(W, 0.02))


static func _saumon(ci: CanvasItem) -> void:
	_S(ci, PackedVector2Array([Vector2(-0.45, -0.13), Vector2(0.45, -0.13), Vector2(0.41, 0.0), Vector2(-0.41, 0.0)]), Color("#f4f7fa"), 0.06)
	var f := PackedVector2Array([Vector2(-0.38, -0.11), Vector2(-0.35, -0.27), Vector2(-0.14, -0.37), Vector2(0.16, -0.37), Vector2(0.36, -0.27), Vector2(0.39, -0.11)])
	_S(ci, f, Color("#ff8a65"), 0.08)
	for i in 6:
		var x := -0.26 + 0.11 * float(i)
		_L(ci, PackedVector2Array([Vector2(x - 0.03, -0.12), Vector2(x + 0.01, -0.22), Vector2(x + 0.05, -0.33)]), Color("#ffd9c9"), maxf(W, 0.022))
	_seg(ci, Vector2(-0.45, -0.115), Vector2(0.45, -0.115), Color("#2f7fd6"), maxf(W, 0.022))
	_leaf(ci, Vector2(0.18, -0.36), Vector2(0.34, -0.47), 0.03, Color("#4caf50"), false)


static func _jambon(ci: CanvasItem) -> void:
	# un jambon à l'os, couché : la tranche coupée à gauche (le plus gros), qui s'effile vers l'os à droite
	var x0 := -0.30
	var x1 := 0.30
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in 21:
		var u := float(i) / 20.0
		var x := lerpf(x0, x1, u)
		top.append(Vector2(x, -0.44 - 0.03 * sin(PI * u * 0.8) + 0.25 * pow(u, 1.6)))
		bot.append(Vector2(x, -0.02 - 0.16 * pow(u, 2.0)))
	var body := top.duplicate()
	for i in range(20, -1, -1):
		body.append(bot[i])
	_stick(ci, Vector2(0.27, -0.20), Vector2(0.43, -0.25), 0.055, Color("#f6f0e2"))
	_disc(ci, Vector2(0.44, -0.28), 0.035, Color("#f6f0e2"))
	_disc(ci, Vector2(0.455, -0.225), 0.035, Color("#f6f0e2"))
	_S(ci, body, Color("#c9704f"), 0.14)  # la couenne dorée
	for i in 3:
		var x := -0.12 + 0.11 * float(i)
		var u := (x - x0) / (x1 - x0)
		var yt := -0.44 + 0.25 * pow(u, 1.6) + 0.04
		var yb := -0.02 - 0.16 * pow(u, 2.0) - 0.04
		_seg(ci, Vector2(x, yt), Vector2(x + 0.05, yb), Color(0.5, 0.22, 0.12, 0.35), maxf(W, 0.018))
	_S(ci, _el(-0.30, -0.24, 0.13, 0.24, 0.0, 32), Color("#f7f1e6"), 0.04)  # tranche : gras blanc, plus grande que le corps
	BipView.fill(ci, _el(-0.30, -0.24, 0.105, 0.20, 0.0, 32), Color("#f7a1ad"), Color("#e27688"))  # rose
	_disc(ci, Vector2(-0.29, -0.22), 0.028, Color("#f6f0e2"))
	_hl(ci, PackedVector2Array([Vector2(-0.08, -0.40), Vector2(0.12, -0.33)]), 0.035, 0.35)


static func _pizza(ci: CanvasItem) -> void:
	_S(ci, _el(0.0, -0.13, 0.45, 0.14, 0.0, 40), Color("#c4823a"), 0.08)
	_S(ci, _el(0.0, -0.19, 0.45, 0.14, 0.0, 40), Color("#e8a856"), 0.08)
	BipView.fill(ci, _el(0.0, -0.195, 0.385, 0.11, 0.0, 40), Color("#ffd75e"), Color("#f2bb3d"))
	for t in [[-0.20, -0.22, 0.07], [0.12, -0.15, 0.08], [0.16, -0.25, 0.05], [-0.06, -0.16, 0.05]]:
		_F(ci, _el(t[0], t[1], t[2], t[2] * 0.32, 0.0, 14), Color(0.86, 0.28, 0.18, 0.55))
	for pp in [[-0.24, -0.18], [-0.05, -0.25], [0.18, -0.20], [0.04, -0.14], [-0.15, -0.13], [0.27, -0.15]]:
		_S(ci, _el(pp[0], pp[1], 0.045, 0.017, 0.0, 14), Color("#c0392b"), 0.08)
	for b in [[-0.11, -0.21, 0.5], [0.10, -0.24, -0.4], [0.24, -0.23, 0.3]]:
		_F(ci, _el(b[0], b[1], 0.025, 0.009, b[2], 10), Color("#2e8b3a"))


# ---------- épicerie ----------

static func _riz(ci: CanvasItem) -> void:
	_G(ci, _rr(-0.27, -0.84, 0.27, 0.0, 0.02), Color("#fbf7ec"), Color("#e7decb"))
	_S(ci, _rr(-0.27, -0.84, 0.27, -0.68, 0.0), Color("#d9443a"), 0.08)
	_seg(ci, Vector2(-0.12, -0.48), Vector2(0.16, -0.36), OUTL, 0.03)
	_seg(ci, Vector2(-0.12, -0.48), Vector2(0.16, -0.36), Color("#9b6b3d"), 0.016)
	_seg(ci, Vector2(-0.06, -0.52), Vector2(0.20, -0.38), OUTL, 0.03)
	_seg(ci, Vector2(-0.06, -0.52), Vector2(0.20, -0.38), Color("#9b6b3d"), 0.016)
	_S(ci, _arc(0.0, -0.30, 0.15, 0.10, PI, TAU, 14), Color("#ffffff"), 0.04)
	var bowl := _arc(0.0, -0.30, 0.19, 0.14, 0.0, PI, 14)
	_S(ci, bowl, Color("#3b7dd8"), 0.08)
	_seg(ci, Vector2(-0.19, -0.30), Vector2(0.19, -0.30), OUTL, W)
	for d: Vector2 in [Vector2(-0.07, -0.34), Vector2(0.03, -0.37), Vector2(0.08, -0.33), Vector2(-0.02, -0.33)]:
		_F(ci, _el(d.x, d.y, 0.012, 0.006, 0.4, 8), Color("#d9d2c2"))


static func _pates(ci: CanvasItem) -> void:
	var bag := PackedVector2Array()
	for i in 9:
		bag.append(Vector2(-0.24 + 0.06 * float(i), -0.86 if i % 2 == 0 else -0.83))
	bag.append_array(_arc(0.0, -0.04, 0.24, 0.04, 0.0, PI, 8))
	_S(ci, bag, Color("#2f6fc0"), 0.08)
	_seg(ci, Vector2(-0.24, -0.79), Vector2(0.24, -0.79), Color(1, 1, 1, 0.35), maxf(W, 0.02))
	var win := _rr(-0.16, -0.64, 0.16, -0.16, 0.05)
	_S(ci, win, Color("#fff5d8"), 0.02)
	var pen := [[-0.08, -0.55, 0.6], [0.07, -0.56, -0.5], [-0.02, -0.44, 0.3], [-0.09, -0.32, -0.6], [0.08, -0.34, 0.5], [0.0, -0.23, -0.2]]
	for q in pen:
		var c := Vector2(q[0], q[1])
		var d := Vector2(cos(q[2]), sin(q[2])) * 0.055
		var n := Vector2(-d.y, d.x).normalized() * 0.022
		var pts := PackedVector2Array([c - d + n * 1.1, c + d + n * 0.8 + d * 0.15, c + d - n - d * 0.1, c - d - n * 0.9 - d * 0.15])
		_S(ci, pts, Color("#f3c44a"), 0.08)
		_seg(ci, c - d * 0.5 + n * 0.3, c + d * 0.5 + n * 0.3, Color(0.75, 0.5, 0.1, 0.6), maxf(W * 0.6, 0.008))
	_hl(ci, PackedVector2Array([Vector2(-0.19, -0.74), Vector2(-0.19, -0.12)]), 0.025, 0.35)


static func _wheat(ci: CanvasItem, base: Vector2, h: float, col: Color) -> void:
	_seg(ci, base, base + Vector2(0.0, -h), col.darkened(0.2), maxf(W, h * 0.05))
	for i in 4:
		var y := -h * (0.40 + 0.16 * float(i))
		for sx: float in [-1.0, 1.0]:
			_F(ci, _el(base.x + sx * h * 0.07, base.y + y, h * 0.05, h * 0.09, sx * 0.5, 10), col)
	_F(ci, _el(base.x, base.y - h * 1.02, h * 0.045, h * 0.08, 0.0, 10), col)


static func _farine(ci: CanvasItem) -> void:
	_S(ci, PackedVector2Array([Vector2(-0.26, -0.80), Vector2(0.26, -0.80), Vector2(0.22, -0.91), Vector2(-0.22, -0.91)]), Color("#e8e0cf"), 0.06)
	_G(ci, _rr(-0.26, -0.81, 0.26, 0.0, 0.03), Color("#fbf8f1"), Color("#e2d9c6"))
	_seg(ci, Vector2(-0.26, -0.74), Vector2(0.26, -0.74), Color(0.6, 0.55, 0.45, 0.6), maxf(W, 0.015))
	_S(ci, _rr(-0.26, -0.58, 0.26, -0.22, 0.0), Color("#3a6fc4"), 0.08)
	_wheat(ci, Vector2(-0.07, -0.26), 0.26, Color("#f2c14e"))
	_wheat(ci, Vector2(0.07, -0.26), 0.22, Color("#f2c14e"))
	for d: Vector2 in [Vector2(-0.14, -0.66), Vector2(0.12, -0.68), Vector2(0.0, -0.64)]:
		_dot(ci, d, 0.02, Color(1, 1, 1, 0.9))


static func _cube(ci: CanvasItem, x: float, y: float, s: float) -> void:
	_S(ci, PackedVector2Array([Vector2(x, y - s), Vector2(x + s, y - s), Vector2(x + s * 1.3, y - s * 1.25), Vector2(x + s * 0.3, y - s * 1.25)]), Color("#ffffff"), 0.02)
	_S(ci, PackedVector2Array([Vector2(x + s, y), Vector2(x + s, y - s), Vector2(x + s * 1.3, y - s * 1.25), Vector2(x + s * 1.3, y - s * 0.25)]), Color("#cfd8e4"), 0.03)
	_S(ci, _rr(x, y - s, x + s, y, 0.0), Color("#f2f5f9"), 0.03)


static func _sucre(ci: CanvasItem) -> void:
	_G(ci, _rr(-0.30, -0.50, 0.30, 0.0, 0.02), Color("#ffffff"), Color("#e1e9f3"))
	_S(ci, _rr(-0.30, -0.50, 0.30, -0.39, 0.0), Color("#2f6fc0"), 0.08)
	_cube(ci, -0.20, -0.07, 0.12)
	_cube(ci, -0.06, -0.07, 0.12)
	_cube(ci, -0.13, -0.22, 0.12)
	_S(ci, _star(Vector2(0.17, -0.27), 0.05, 0.018, 4), Color("#7fb8ec"), 0.0)


static func _bottle(top: float, neck: float, body_w: float, shoulder: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	p.append(Vector2(-neck, top))
	p.append(Vector2(-neck, top + 0.08))
	for i in 7:
		var t := float(i) / 6.0
		p.append(Vector2(-lerpf(neck, body_w, BipView.sm(t)), lerpf(top + 0.08, shoulder, t)))
	p.append_array(_arc(-body_w + 0.05, -0.05, 0.05, 0.05, PI, PI * 0.5, 4))
	p.append_array(_arc(body_w - 0.05, -0.05, 0.05, 0.05, PI * 0.5, 0.0, 4))
	for i in range(6, -1, -1):
		var t := float(i) / 6.0
		p.append(Vector2(lerpf(neck, body_w, BipView.sm(t)), lerpf(top + 0.08, shoulder, t)))
	p.append(Vector2(neck, top))
	return p


static func _huile(ci: CanvasItem) -> void:
	_S(ci, _rr(-0.075, -0.98, 0.075, -0.89, 0.02), Color("#d93a2e"), 0.1)
	_S(ci, _bottle(-0.90, 0.06, 0.17, -0.62), Color("#f2c929"), 0.12)
	_S(ci, _rr(-0.17, -0.46, 0.17, -0.18, 0.0), Color("#3e8e41"), 0.08)
	_leaf(ci, Vector2(-0.10, -0.30), Vector2(0.08, -0.40), 0.03, Color("#a5d16b"), false)
	_S(ci, _el(0.03, -0.27, 0.035, 0.05, 0.4, 14), Color("#3a5f1e"))
	_S(ci, _el(-0.04, -0.26, 0.03, 0.045, -0.3, 14), Color("#5d7f2a"))
	_hl(ci, PackedVector2Array([Vector2(-0.12, -0.58), Vector2(-0.12, -0.50)]), 0.03, 0.7)
	_hl(ci, PackedVector2Array([Vector2(-0.12, -0.14), Vector2(-0.12, -0.06)]), 0.03, 0.7)


static func _ketchup(ci: CanvasItem) -> void:
	_S(ci, PackedVector2Array([Vector2(-0.035, -0.82), Vector2(0.035, -0.82), Vector2(0.015, -0.90), Vector2(-0.015, -0.90)]), Color("#f4f4f4"), 0.04)
	_S(ci, _rr(-0.11, -0.83, 0.11, -0.70, 0.03), Color("#f7f7f7"), 0.06)
	var p := PackedVector2Array([Vector2(-0.10, -0.71), Vector2(0.10, -0.71)])
	p.append_array(_arc(0.10, -0.55, 0.11, 0.16, -PI * 0.5, 0.0, 6))
	p.append(Vector2(0.20, -0.05))
	p.append_array(_arc(0.15, -0.05, 0.05, 0.05, 0.0, PI * 0.5, 4))
	p.append_array(_arc(-0.15, -0.05, 0.05, 0.05, PI * 0.5, PI, 4))
	p.append(Vector2(-0.21, -0.55))
	p.append_array(_arc(-0.10, -0.55, 0.11, 0.16, PI, PI * 1.5, 6))
	_S(ci, p, Color("#e53935"), 0.12)
	_S(ci, _rr(-0.16, -0.42, 0.16, -0.17, 0.04), Color("#fffaf0"), 0.03)
	_tomato(ci, Vector2(0.0, -0.275), 0.075)
	_hl(ci, PackedVector2Array([Vector2(-0.15, -0.58), Vector2(-0.16, -0.48)]), 0.03, 0.6)


static func _confiture(ci: CanvasItem) -> void:
	_G(ci, _rr(-0.25, -0.64, 0.25, 0.0, 0.08), Color("#c22a45"), Color("#7a1226"))
	_S(ci, _rr(-0.17, -0.42, 0.17, -0.16, 0.06), Color("#fff3d6"), 0.04)
	_berry(ci, Vector2(0.0, -0.285), 0.06)
	_hl(ci, PackedVector2Array([Vector2(-0.19, -0.55), Vector2(-0.19, -0.12)]), 0.03, 0.45)
	var lid := PackedVector2Array([Vector2(-0.21, -0.81), Vector2(0.21, -0.81), Vector2(0.24, -0.72)])
	for i in 9:
		var x := lerpf(0.27, -0.27, float(i) / 8.0)
		lid.append(Vector2(x, -0.62 if i % 2 == 0 else -0.66))
	lid.append(Vector2(-0.24, -0.72))
	_S(ci, lid, Color("#ffffff"), 0.03)
	for j in 3:
		for i in 8:
			if (i + j) % 2 == 0:
				var x := -0.21 + 0.0525 * float(i)
				var y := -0.81 + 0.045 * float(j)
				_F(ci, PackedVector2Array([Vector2(x, y), Vector2(x + 0.0525, y), Vector2(x + 0.0525, y + 0.045), Vector2(x, y + 0.045)]), Color(0.85, 0.2, 0.2, 0.85))
	_O(ci, lid)
	_seg(ci, Vector2(-0.22, -0.69), Vector2(0.22, -0.69), OUTL, maxf(W * 1.6, 0.02))


static func _miel(ci: CanvasItem) -> void:
	_G(ci, _rr(-0.27, -0.57, 0.27, 0.0, 0.13), Color("#f8bf3a"), Color("#d4850c"))
	_S(ci, _rr(-0.22, -0.69, 0.22, -0.56, 0.03), Color("#8d5a2b"), 0.1)
	for dr in [[-0.13, 0.10], [0.02, 0.06], [0.14, 0.13]]:
		var x := float(dr[0])
		var y1 := -0.56 + float(dr[1])
		_seg(ci, Vector2(x, -0.57), Vector2(x, y1), OUTL, 0.05 + 2.0 * W)
		_dot(ci, Vector2(x, y1), 0.025 + W, OUTL)
		_seg(ci, Vector2(x, -0.575), Vector2(x, y1), Color("#e8a019"), 0.05)
		_dot(ci, Vector2(x, y1), 0.025, Color("#e8a019"))
	var hx := PackedVector2Array()
	for i in 6:
		var a := PI / 6.0 + PI / 3.0 * float(i)
		hx.append(Vector2(0.0, -0.24) + Vector2(cos(a), sin(a)) * 0.13)
	_S(ci, hx, Color("#fff3d0"), 0.03)
	_F(ci, _el(-0.035, -0.27, 0.03, 0.022, -0.5, 10), Color(1, 1, 1, 0.9))
	_F(ci, _el(0.01, -0.28, 0.03, 0.022, 0.5, 10), Color(1, 1, 1, 0.9))
	_S(ci, _el(-0.01, -0.225, 0.055, 0.035, 0.0, 16), Color("#f5c518"), 0.05)
	_seg(ci, Vector2(-0.025, -0.255), Vector2(-0.025, -0.195), OUTL, 0.014)
	_seg(ci, Vector2(0.01, -0.258), Vector2(0.01, -0.192), OUTL, 0.014)
	_hl(ci, PackedVector2Array([Vector2(-0.21, -0.42), Vector2(-0.21, -0.14)]), 0.03, 0.5)


static func _chocolat(ci: CanvasItem) -> void:
	_S(ci, _rr(-0.20, -0.88, 0.20, -0.48, 0.04), Color("#6b3a20"), 0.10)
	for i in 2:
		for j in 2:
			var x := -0.17 + 0.175 * float(i)
			var y := -0.85 + 0.17 * float(j)
			_G(ci, _rr(x, y, x + 0.155, y + 0.15, 0.02), Color("#86502e"), Color("#6a3a1e"))
			_seg(ci, Vector2(x + 0.02, y + 0.025), Vector2(x + 0.13, y + 0.025), Color(1, 0.85, 0.7, 0.35), 0.015)
	var foil := PackedVector2Array([Vector2(-0.20, -0.50)])
	for i in 9:
		foil.append(Vector2(-0.20 + 0.05 * float(i), -0.57 if i % 2 else -0.53))
	foil.append(Vector2(0.20, -0.46))
	foil.append(Vector2(-0.20, -0.46))
	_G(ci, foil, Color("#eef1f5"), Color("#b9c1cc"))
	_S(ci, _rr(-0.20, -0.48, 0.20, 0.0, 0.03), Color("#b8322a"), 0.10)
	_S(ci, _rr(-0.20, -0.30, 0.20, -0.21, 0.0), Color("#e8b33c"), 0.08)
	_hl(ci, PackedVector2Array([Vector2(-0.15, -0.42), Vector2(-0.15, -0.06)]), 0.025, 0.35)


static func _biscuits(ci: CanvasItem) -> void:
	for sx: float in [-1.0, 1.0]:  # bouts plissés
		var p := PackedVector2Array([Vector2(sx * 0.40, -0.33), Vector2(sx * 0.40, -0.01)])
		for i in 7:
			p.append(Vector2(sx * (0.47 if i % 2 == 0 else 0.44), -0.01 - 0.053 * float(i)))
		_S(ci, p, Color("#d9761a"), 0.08)
	_S(ci, _rr(-0.42, -0.34, 0.42, 0.0, 0.10), Color("#f08a24"), 0.10)
	_S(ci, _rr(-0.26, -0.29, 0.26, -0.05, 0.05), Color("#e9b45c"), 0.10)
	for i in 8:
		var x := -0.23 + 0.0657 * float(i)
		_seg(ci, Vector2(x, -0.28), Vector2(x, -0.06), Color("#9c6326"), maxf(W, 0.016))
		_seg(ci, Vector2(x + 0.015, -0.27), Vector2(x + 0.015, -0.07), Color(1, 0.95, 0.8, 0.45), maxf(W * 0.7, 0.01))
	_hl(ci, PackedVector2Array([Vector2(-0.34, -0.30), Vector2(0.34, -0.30)]), 0.02, 0.45)


static func _cereales(ci: CanvasItem) -> void:
	_G(ci, _rr(-0.30, -0.98, 0.30, 0.0, 0.02), Color("#ffd04d"), Color("#f2a51a"))
	_S(ci, _rr(-0.30, -0.98, 0.30, -0.84, 0.0), Color("#e53935"), 0.08)
	_S(ci, _star(Vector2(0.17, -0.70), 0.08, 0.045, 8), Color("#fff3a8"), 0.04)
	for f in [[-0.12, -0.42, 0.3], [-0.02, -0.46, -0.4], [0.09, -0.43, 0.6], [0.15, -0.40, -0.2], [-0.07, -0.39, -0.8], [0.04, -0.39, 0.1]]:
		_S(ci, _ruf(f[0], f[1], 0.045, 0.028, 0.15, 5, float(f[2])), Color("#e08a2e"), 0.1)
	_F(ci, _el(0.0, -0.36, 0.20, 0.035, 0.0, 24), Color("#ffffff"))
	_stick(ci, Vector2(0.10, -0.40), Vector2(0.26, -0.56), 0.025, Color("#c9d0da"))
	var bowl := _arc(0.0, -0.36, 0.22, 0.17, 0.0, PI, 16)
	_S(ci, bowl, Color("#3b7dd8"), 0.08)
	_seg(ci, Vector2(-0.22, -0.36), Vector2(0.22, -0.36), OUTL, W)
	_seg(ci, Vector2(-0.16, -0.27), Vector2(0.16, -0.27), Color(1, 1, 1, 0.5), 0.02)


static func _chips(ci: CanvasItem) -> void:
	var p := PackedVector2Array()
	for i in 11:
		p.append(Vector2(-0.30 + 0.06 * float(i), -0.84 if i % 2 == 0 else -0.80))
	p.append_array(_arc(0.30, -0.42, 0.04, 0.36, -PI * 0.5, PI * 0.5, 10))
	for i in 11:
		p.append(Vector2(0.30 - 0.06 * float(i), 0.0 if i % 2 == 0 else -0.04))
	p.append_array(_arc(-0.30, -0.42, 0.04, 0.36, PI * 0.5, PI * 1.5, 10))
	_S(ci, p, Color("#e53935"), 0.12)
	_seg(ci, Vector2(-0.29, -0.76), Vector2(0.29, -0.76), Color(0, 0, 0, 0.25), maxf(W, 0.015))
	_seg(ci, Vector2(-0.29, -0.08), Vector2(0.29, -0.08), Color(0, 0, 0, 0.25), maxf(W, 0.015))
	var wave := PackedVector2Array()
	for i in 13:
		var x := lerpf(-0.32, 0.32, float(i) / 12.0)
		wave.append(Vector2(x, -0.22 + 0.03 * sin(float(i) * 1.1)))
	_L(ci, wave, Color("#ffd54f"), 0.06)
	_S(ci, _ruf(0.0, -0.47, 0.15, 0.11, 0.06, 6), Color("#ffd75e"), 0.08)
	for d: Vector2 in [Vector2(-0.05, -0.49), Vector2(0.06, -0.45), Vector2(0.01, -0.52)]:
		_dot(ci, d, 0.012, Color("#d08a1e"))
	_hl(ci, PackedVector2Array([Vector2(-0.22, -0.70), Vector2(-0.24, -0.30)]), 0.03, 0.4)


static func _cafe(ci: CanvasItem) -> void:
	_S(ci, _rr(-0.20, -0.82, 0.20, -0.74, 0.01), Color("#2e1a10"), 0.1)
	_seg(ci, Vector2(-0.10, -0.81), Vector2(-0.10, -0.75), Color(1, 1, 1, 0.2), maxf(W, 0.012))
	_seg(ci, Vector2(0.08, -0.81), Vector2(0.08, -0.75), Color(1, 1, 1, 0.2), maxf(W, 0.012))
	_G(ci, _rr(-0.20, -0.75, 0.20, 0.0, 0.03), Color("#5a3624"), Color("#2e1a10"))
	_S(ci, _rr(-0.20, -0.52, 0.20, -0.20, 0.0), Color("#c0392b"), 0.08)
	_S(ci, _el(0.0, -0.36, 0.075, 0.105, 0.35, 20), Color("#7a4a2a"), 0.12)
	var cl := PackedVector2Array()
	for i in 7:
		var t := float(i) / 6.0
		cl.append(Vector2(0.0, -0.36) + Vector2(0.02 * sin(t * TAU), lerpf(-0.08, 0.08, t)).rotated(0.35))
	_L(ci, cl, OUTL, maxf(W, 0.016))
	_disc(ci, Vector2(0.0, -0.64), 0.03, Color("#e8b33c"))
	_hl(ci, PackedVector2Array([Vector2(-0.15, -0.70), Vector2(-0.15, -0.56)]), 0.025, 0.35)


static func _the(ci: CanvasItem) -> void:
	_G(ci, _rr(-0.32, -0.56, 0.32, 0.0, 0.03), Color("#46b578"), Color("#2b8452"))
	var cup := _arc(-0.04, -0.27, 0.13, 0.13, 0.0, PI, 12)
	_S(ci, cup, Color("#ffffff"), 0.04)
	_L(ci, _arc(0.10, -0.22, 0.045, 0.045, -PI * 0.5, PI * 0.5, 8), OUTL, 0.03)
	_L(ci, _arc(0.10, -0.22, 0.045, 0.045, -PI * 0.5, PI * 0.5, 8), Color.WHITE, 0.015)
	_seg(ci, Vector2(-0.19, -0.12), Vector2(0.12, -0.12), Color.WHITE, 0.025)
	for x: float in [-0.08, 0.0]:
		var st := PackedVector2Array()
		for i in 7:
			var t := float(i) / 6.0
			st.append(Vector2(x + 0.02 * sin(t * TAU), -0.32 - 0.14 * t))
		_L(ci, st, Color(1, 1, 1, 0.85), maxf(W, 0.018))


# ---------- surgelés ----------

static func _frites(ci: CanvasItem) -> void:
	var fr := [[-0.17, -0.70, -0.25], [-0.09, -0.80, -0.10], [0.0, -0.76, 0.05], [0.08, -0.84, 0.12], [0.16, -0.72, 0.25], [-0.04, -0.66, -0.05], [0.11, -0.64, 0.18], [-0.13, -0.60, -0.2]]
	for f in fr:
		var top := Vector2(f[0], f[1])
		var bot := top + Vector2(-sin(float(f[2])), 1.0) * 0.40
		_S(ci, PackedVector2Array([top + Vector2(-0.032, 0.0), top + Vector2(0.032, 0.0), bot + Vector2(0.032, 0.0), bot + Vector2(-0.032, 0.0)]), Color("#ffd447"), 0.08)
	var box := PackedVector2Array([Vector2(-0.30, -0.52), Vector2(-0.15, -0.46), Vector2(0.0, -0.44), Vector2(0.15, -0.46), Vector2(0.30, -0.52), Vector2(0.22, 0.0), Vector2(-0.22, 0.0)])
	_S(ci, box, Color("#e53935"), 0.12)
	_S(ci, _star(Vector2(0.0, -0.24), 0.10, 0.045, 5), Color("#ffd447"), 0.04)
	_hl(ci, PackedVector2Array([Vector2(-0.23, -0.44), Vector2(-0.17, -0.06)]), 0.025, 0.4)


static func _glace(ci: CanvasItem) -> void:
	_push(ci, Vector2(0.02, -0.17), 1.30)  # couché sur le tapis
	var cone := PackedVector2Array([Vector2(-0.15, -0.20), Vector2(0.15, -0.20), Vector2(0.0, 0.36)])
	_S(ci, cone, Color("#dca057"), 0.08)
	var sleeve := PackedVector2Array([Vector2(-0.125, -0.10), Vector2(0.125, -0.10), Vector2(0.0, 0.36)])
	_S(ci, sleeve, Color("#2f7fd6"), 0.08)
	_seg(ci, Vector2(-0.09, 0.02), Vector2(0.09, 0.02), Color(1, 1, 1, 0.8), 0.03)
	_seg(ci, Vector2(-0.07, -0.15), Vector2(-0.03, -0.11), Color(0.6, 0.35, 0.1, 0.7), maxf(W, 0.012))
	_seg(ci, Vector2(0.07, -0.15), Vector2(0.03, -0.11), Color(0.6, 0.35, 0.1, 0.7), maxf(W, 0.012))
	var sc := _arc(0.0, -0.33, 0.17, 0.17, PI * 0.9, PI * 2.1, 20)
	for i in 7:
		var x := lerpf(0.16, -0.16, float(i) / 6.0)
		sc.append(Vector2(x, -0.20 + (0.04 if i % 2 else 0.0)))
	_S(ci, sc, Color("#f58fb8"), 0.10)
	var dz := PackedVector2Array()
	for i in 9:
		var t := float(i) / 8.0
		dz.append(Vector2(lerpf(-0.12, 0.12, t), -0.40 + 0.035 * sin(t * TAU * 1.5)))
	_L(ci, dz, Color("#5a2e17"), 0.035)
	_stick(ci, Vector2(0.0, -0.50), Vector2(0.04, -0.58), 0.012, Color("#5b8a2e"))
	_disc(ci, Vector2(0.0, -0.50), 0.04, Color("#d9232e"))
	_hl(ci, _arc(0.0, -0.33, 0.11, 0.11, PI * 1.1, PI * 1.4, 5), 0.025, 0.55)
	_pop(ci)


# ---------- boissons ----------

static func _jus(ci: CanvasItem) -> void:
	_S(ci, _rr(-0.15, -0.88, -0.03, -0.79, 0.015), Color("#2e9e4f"), 0.1)
	_G(ci, _rr(-0.22, -0.80, 0.22, 0.0, 0.03), Color("#ffab2e"), Color("#ee7a0c"))
	_seg(ci, Vector2(-0.22, -0.72), Vector2(0.22, -0.72), Color(1, 1, 1, 0.5), maxf(W, 0.015))
	_disc(ci, Vector2(0.0, -0.38), 0.15, Color("#ffffff"))
	_dot(ci, Vector2(0.0, -0.38), 0.125, Color("#ffa21f"))
	for i in 8:
		var a := TAU * float(i) / 8.0
		_seg(ci, Vector2(0.0, -0.38), Vector2(0.0, -0.38) + Vector2(cos(a), sin(a)) * 0.12, Color(1, 0.95, 0.8, 0.9), maxf(W * 0.8, 0.012))
	_dot(ci, Vector2(0.0, -0.38), 0.02, Color("#fff3d0"))
	_leaf(ci, Vector2(0.08, -0.52), Vector2(0.20, -0.62), 0.03, Color("#4caf50"), false)
	_hl(ci, PackedVector2Array([Vector2(-0.17, -0.66), Vector2(-0.17, -0.10)]), 0.025, 0.4)


static func _eau(ci: CanvasItem) -> void:
	_S(ci, _rr(-0.08, -0.98, 0.08, -0.89, 0.02), Color("#1e88e5"), 0.1)
	var b := _bottle(-0.90, 0.07, 0.16, -0.66)
	BipView.fill(ci, b, Color(0.84, 0.93, 1.0, 0.95), Color(0.62, 0.81, 0.96, 0.95))
	_O(ci, b)
	for y: float in [-0.60, -0.10]:
		_seg(ci, Vector2(-0.16, y), Vector2(0.16, y), Color(0.3, 0.55, 0.8, 0.6), maxf(W, 0.015))
	_S(ci, _rr(-0.16, -0.46, 0.16, -0.22, 0.0), Color("#2a7ad6"), 0.08)
	_L(ci, PackedVector2Array([Vector2(-0.12, -0.26), Vector2(-0.05, -0.38), Vector2(0.0, -0.32), Vector2(0.05, -0.40), Vector2(0.12, -0.26)]), Color.WHITE, 0.025)
	_hl(ci, PackedVector2Array([Vector2(-0.11, -0.56), Vector2(-0.11, -0.14)]), 0.03, 0.75)


# ---------- hygiène ----------

static func _savon(ci: CanvasItem) -> void:
	_S(ci, _rr(-0.30, -0.26, 0.30, 0.0, 0.10), Color("#c4a1e6"), 0.12)
	BipView.loop(ci, _el(0.0, -0.13, 0.16, 0.06, 0.0, 24), Color(1, 1, 1, 0.65), maxf(W, 0.02))
	_hl(ci, PackedVector2Array([Vector2(-0.20, -0.22), Vector2(0.12, -0.22)]), 0.025, 0.55)


static func _dentifrice(ci: CanvasItem) -> void:
	var p := PackedVector2Array([Vector2(-0.40, -0.27), Vector2(0.24, -0.23)])
	p.append_array(_arc(0.24, -0.13, 0.06, 0.10, -PI * 0.5, PI * 0.5, 8))
	p.append(Vector2(-0.40, -0.01))
	_G(ci, p, Color("#ffffff"), Color("#dfe5ee"))
	_S(ci, PackedVector2Array([Vector2(-0.24, -0.264), Vector2(0.10, -0.24), Vector2(0.10, -0.02), Vector2(-0.24, -0.01)]), Color("#2f7fd6"), 0.08)
	_seg(ci, Vector2(-0.24, -0.08), Vector2(0.10, -0.08), Color("#e53935"), 0.03)
	_S(ci, _star(Vector2(-0.07, -0.16), 0.045, 0.018, 4), Color("#ffffff"), 0.0)
	_S(ci, _rr(0.29, -0.19, 0.42, -0.06, 0.02), Color("#e53935"), 0.08)
	for i in 3:
		_seg(ci, Vector2(0.32 + 0.035 * float(i), -0.18), Vector2(0.32 + 0.035 * float(i), -0.07), Color(0, 0, 0, 0.25), maxf(W * 0.7, 0.01))
	_S(ci, _rr(-0.47, -0.29, -0.39, 0.01, 0.0), Color("#e8ecf2"), 0.04)
	for i in 4:
		_seg(ci, Vector2(-0.46, -0.24 + 0.07 * float(i)), Vector2(-0.40, -0.24 + 0.07 * float(i)), Color(0, 0, 0, 0.3), maxf(W * 0.7, 0.01))


## un rouleau vu d'un peu au-dessus : bord du bas arrondi (et le dessus, avec le trou, pour la rangée du haut)
static func _roll(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, top: bool) -> void:
	var cx := (x0 + x1) * 0.5
	var rx := (x1 - x0) * 0.5
	var ry := 0.05
	var p := PackedVector2Array([Vector2(x0, y0 + ry), Vector2(x1, y0 + ry)])
	p.append_array(_arc(cx, y1 - ry, rx, ry, 0.0, PI, 14))
	_G(ci, p, Color("#ffffff"), Color("#dfe4ec"))
	if top:
		_S(ci, _el(cx, y0 + ry, rx, ry, 0.0, 28), Color("#f6f8fb"), 0.03)
		_F(ci, _el(cx, y0 + ry, 0.045, 0.018, 0.0, 16), Color("#b9a684"))


static func _papier(ci: CanvasItem) -> void:
	_roll(ci, -0.36, -0.41, -0.005, 0.0, false)
	_roll(ci, 0.005, -0.41, 0.36, 0.0, false)
	_roll(ci, -0.36, -0.82, -0.005, -0.38, true)
	_roll(ci, 0.005, -0.82, 0.36, -0.38, true)
	var band := _arc(0.0, -0.33, 0.36, 0.05, PI, 0.0, 20)  # bandeau de l'emballage, qui suit l'arrondi
	band.append_array(_arc(0.0, -0.17, 0.36, 0.05, 0.0, PI, 20))
	_S(ci, band, Color("#5aa9e6"), 0.08)
	for c in [[-0.07, -0.19, 0.04], [-0.015, -0.21, 0.05], [0.045, -0.19, 0.04]]:
		_dot(ci, Vector2(c[0], c[1]), float(c[2]), Color.WHITE)
	_hl(ci, PackedVector2Array([Vector2(-0.31, -0.72), Vector2(-0.31, -0.50)]), 0.025, 0.6)
