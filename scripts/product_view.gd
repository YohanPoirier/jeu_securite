extends RefCounted
## Les produits du magasin, dessinés de face (sur le tapis de caisse, dans les planches de catalogue).
##   draw(ci, at, px, nom) : at = milieu du bas de l'article à l'écran ; px = pixels pour une unité,
##   une unité étant la hauteur d'un grand article (brique de lait, boîte de céréales).
## Repère local : x vers la droite, y vers le bas, le bas de l'article en y = 0 (il monte vers y < 0).

const BipView = preload("res://scripts/bip_view.gd")
const OUTL := Color(0.10, 0.11, 0.15)

## Les produits, rangés par rayon (ordre des planches).
const RAYONS := [
	["Fruits", ["Pommes", "Bananes", "Fraises", "Framboises", "Figues", "Citrons", "Ananas", "Pastèque",
		"Raisin", "Kiwis", "Mangue", "Litchis", "Grenade", "Fruit du dragon", "Noix de coco",
		"Poires", "Cerises", "Physalis", "Ramboutans", "Melon"]],
	["Légumes", ["Tomates", "Carottes", "Salade", "Brocoli", "Champignons", "Fenouil", "Avocats", "Artichaut",
		"Aubergine", "Potiron", "Radis", "Chou romanesco", "Asperges", "Poivrons", "Poireaux", "Maïs",
		"Choux de Bruxelles", "Gingembre"]],
	["Crèmerie", ["Lait", "Beurre", "Yaourts", "Fromage", "Camembert", "Œufs", "Flan", "Crème fraîche", "Œufs de caille"]],
	["Boulangerie, pâtisserie", ["Pain", "Baguette", "Croissants", "Fougasse", "Brioche", "Macarons", "Canelés", "Bretzel", "Pain d'épices"]],
	["Boucherie, poissonnerie, traiteur", ["Poulet", "Saumon", "Jambon", "Saucisson", "Escargots", "Huîtres", "Sushis", "Pizza",
		"Homard", "Caviar", "Crevettes", "Foie gras"]],
	["Épicerie", ["Riz", "Pâtes", "Farine", "Sucre", "Huile", "Ketchup", "Cornichons", "Olives", "Sardines", "Confiture",
		"Miel", "Sirop d'érable", "Chocolat", "Biscuits", "Céréales", "Chips", "Guimauves", "Calissons", "Café", "Thé",
		"Moutarde", "Nouilles", "Lentilles", "Sauce soja", "Truffe", "Safran"]],
	["Fêtes", ["Bûche de Noël", "Galette des rois", "Papillotes", "Œuf en chocolat", "Marrons glacés"]],
	["Surgelés", ["Frites", "Glace", "Glaçons", "Poisson pané"]],
	["Boissons", ["Jus d'orange", "Eau", "Limonade", "Sirop de menthe"]],
	["Hygiène, maison", ["Savon", "Dentifrice", "Papier toilette", "Bougies", "Piles", "Brosse à dents"]],
]

static var XF := Transform2D.IDENTITY  # repère de l'article en cours (unité : la hauteur d'un grand article)
static var PX := 1.0  # pixels pour une unité
static var W := 0.02  # épaisseur du contour (environ 1,3 pixel ; plus fin sur les tout petits dessins)


static func names() -> Array:
	var out := []
	for r in RAYONS:
		out.append_array(r[1])
	return out


static func draw(ci: CanvasItem, at: Vector2, px: float, nm: String, rot := 0.0) -> void:
	draw_xf(ci, Transform2D(0.0, Vector2(px, px), 0.0, at), nm, Transform2D.IDENTITY, rot)


## Même chose dans un repère quelconque xf (par exemple celui d'un client, tourné ou retourné) ;
## restore : le repère remis à la fin (celui où l'appelant dessinait).
static func draw_xf(ci: CanvasItem, xf: Transform2D, nm: String, restore := Transform2D.IDENTITY, rot := 0.0) -> void:
	XF = xf
	ROT = clampf(rot, 0.0, 1.0)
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
		"Kiwis": _kiwis(ci)
		"Mangue": _mangue(ci)
		"Litchis": _litchis(ci)
		"Grenade": _grenade(ci)
		"Fruit du dragon": _pitaya(ci)
		"Noix de coco": _coco(ci)
		"Avocats": _avocats(ci)
		"Artichaut": _artichaut(ci)
		"Aubergine": _aubergine(ci)
		"Potiron": _potiron(ci)
		"Radis": _radis(ci)
		"Chou romanesco": _chou_romanesco(ci)
		"Asperges": _asperges(ci)
		"Camembert": _camembert(ci)
		"Flan": _flan(ci)
		"Fougasse": _fougasse(ci)
		"Brioche": _brioche(ci)
		"Macarons": _macarons(ci)
		"Saucisson": _saucisson(ci)
		"Escargots": _escargots(ci)
		"Huîtres": _huitres(ci)
		"Sushis": _sushis(ci)
		"Cornichons": _cornichons(ci)
		"Olives": _olives(ci)
		"Sardines": _sardines(ci)
		"Sirop d'érable": _sirop(ci)
		"Guimauves": _guimauves(ci)
		"Calissons": _calissons(ci)
		"Bûche de Noël": _buche(ci)
		"Galette des rois": _galette(ci)
		"Papillotes": _papillotes(ci)
		"Limonade": _limonade(ci)
		"Bougies": _bougies(ci)
		"Piles": _piles(ci)
		"Poires": _poires(ci)
		"Cerises": _cerises(ci)
		"Physalis": _physalis(ci)
		"Ramboutans": _ramboutans(ci)
		"Melon": _melon(ci)
		"Poivrons": _poivrons(ci)
		"Poireaux": _poireaux(ci)
		"Maïs": _mais(ci)
		"Choux de Bruxelles": _choux_bruxelles(ci)
		"Gingembre": _gingembre(ci)
		"Crème fraîche": _creme(ci)
		"Œufs de caille": _oeufs_caille(ci)
		"Canelés": _caneles(ci)
		"Bretzel": _bretzel(ci)
		"Pain d'épices": _pain_epices(ci)
		"Homard": _homard(ci)
		"Caviar": _caviar(ci)
		"Crevettes": _crevettes(ci)
		"Foie gras": _foie_gras(ci)
		"Moutarde": _moutarde(ci)
		"Nouilles": _nouilles(ci)
		"Lentilles": _lentilles(ci)
		"Sauce soja": _sauce_soja(ci)
		"Truffe": _truffe(ci)
		"Safran": _safran(ci)
		"Œuf en chocolat": _oeuf_chocolat(ci)
		"Marrons glacés": _marrons_glaces(ci)
		"Glaçons": _glacons(ci)
		"Poisson pané": _poisson_pane(ci)
		"Sirop de menthe": _sirop_menthe(ci)
		"Brosse à dents": _brosse_dents(ci)
		_:
			_S(ci, _rr(-0.22, -0.5, 0.22, 0.0, 0.04), Color.from_hsv(float(nm.hash() % 360) / 360.0, 0.55, 0.9))
	ROT = 0.0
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


static var ROT := 0.0  # 0 : frais ; 1 : pourri (les couleurs virent au brun-olive)


static func _tc(c: Color) -> Color:
	if ROT <= 0.0 or c == OUTL:
		return c
	var r := Color(c.r * 0.42 + 0.17, c.g * 0.40 + 0.14, c.b * 0.22 + 0.06, c.a)
	return c.lerp(r, ROT)


static func _fill(ci: CanvasItem, pts: PackedVector2Array, top: Color, bot: Color) -> void:
	BipView.fill(ci, pts, _tc(top), _tc(bot))


static func _loop(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float) -> void:
	BipView.loop(ci, pts, _tc(col), w)


static func _S(ci: CanvasItem, pts: PackedVector2Array, col: Color, sh := 0.12) -> void:
	_fill(ci, pts, col.lightened(sh), col.darkened(sh))
	_loop(ci, pts, OUTL, W)


static func _G(ci: CanvasItem, pts: PackedVector2Array, top: Color, bot: Color) -> void:
	_fill(ci, pts, top, bot)
	_loop(ci, pts, OUTL, W)


static func _F(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	ci.draw_colored_polygon(pts, _tc(col))


static func _O(ci: CanvasItem, pts: PackedVector2Array, a := 1.0) -> void:
	_loop(ci, pts, Color(OUTL, a), W)


static func _L(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float) -> void:
	ci.draw_polyline(pts, _tc(col), w, true)


## (draw_polyline : son anticrénelage reste fin quand le repère est agrandi, contrairement à draw_line
## et draw_circle, dont le flou s'agrandit avec l'échelle)
static func _seg(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	ci.draw_polyline(PackedVector2Array([a, b]), _tc(col), w, true)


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
	ci.draw_colored_polygon(_el(c.x, c.y, r, r, 0.0, 14), _tc(col))


## des boules collées (brocoli, framboise) : un seul contour autour de l'ensemble
static func _blobs(ci: CanvasItem, cs: Array, rs: Array, cols: Array) -> void:
	for i in cs.size():
		var c: Vector2 = cs[i]
		var o := _el(c.x, c.y, float(rs[i]) + W * 0.5, float(rs[i]) + W * 0.5, 0.0, 24)
		ci.draw_colored_polygon(o, OUTL)
		_loop(ci, o, OUTL, W * 0.6)
	for i in cs.size():
		var c: Vector2 = cs[i]
		var r := float(rs[i]) - W * 0.5
		_fill(ci, _el(c.x, c.y, r, r, 0.0, 24), (cols[i] as Color).lightened(0.10), (cols[i] as Color).darkened(0.10))


## reflet blanc
static func _hl(ci: CanvasItem, pts: PackedVector2Array, w := 0.03, a := 0.6) -> void:
	ci.draw_polyline(pts, Color(1, 1, 1, a * (1.0 - 0.75 * ROT)), w, true)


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
	_loop(ci, _el(cx, cy, rx, ry), OUTL, W)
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
		_fill(ci, _el(h[0], h[1], h[2], h[3], 0.0, 16), Color("#d99a1e"), Color("#efb93a"))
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
	_fill(ci, _el(-0.30, -0.24, 0.105, 0.20, 0.0, 32), Color("#f7a1ad"), Color("#e27688"))  # rose
	_disc(ci, Vector2(-0.29, -0.22), 0.028, Color("#f6f0e2"))
	_hl(ci, PackedVector2Array([Vector2(-0.08, -0.40), Vector2(0.12, -0.33)]), 0.035, 0.35)


static func _pizza(ci: CanvasItem) -> void:
	_S(ci, _el(0.0, -0.13, 0.45, 0.14, 0.0, 40), Color("#c4823a"), 0.08)
	_S(ci, _el(0.0, -0.19, 0.45, 0.14, 0.0, 40), Color("#e8a856"), 0.08)
	_fill(ci, _el(0.0, -0.195, 0.385, 0.11, 0.0, 40), Color("#ffd75e"), Color("#f2bb3d"))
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
	_fill(ci, b, Color(0.84, 0.93, 1.0, 0.95), Color(0.62, 0.81, 0.96, 0.95))
	_O(ci, b)
	for y: float in [-0.60, -0.10]:
		_seg(ci, Vector2(-0.16, y), Vector2(0.16, y), Color(0.3, 0.55, 0.8, 0.6), maxf(W, 0.015))
	_S(ci, _rr(-0.16, -0.46, 0.16, -0.22, 0.0), Color("#2a7ad6"), 0.08)
	_L(ci, PackedVector2Array([Vector2(-0.12, -0.26), Vector2(-0.05, -0.38), Vector2(0.0, -0.32), Vector2(0.05, -0.40), Vector2(0.12, -0.26)]), Color.WHITE, 0.025)
	_hl(ci, PackedVector2Array([Vector2(-0.11, -0.56), Vector2(-0.11, -0.14)]), 0.03, 0.75)


# ---------- hygiène ----------

static func _savon(ci: CanvasItem) -> void:
	_S(ci, _rr(-0.30, -0.26, 0.30, 0.0, 0.10), Color("#c4a1e6"), 0.12)
	_loop(ci, _el(0.0, -0.13, 0.16, 0.06, 0.0, 24), Color(1, 1, 1, 0.65), maxf(W, 0.02))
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


# ---------- deuxième fournée : des produits plus originaux ----------

static func _rot(pts: PackedVector2Array, c: Vector2, ang: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in pts:
		out.append(c + (q - c).rotated(ang))
	return out


## petit lambeau pointu (écailles du fruit du dragon) : rose à la base, vert au bout
static func _flap(ci: CanvasItem, base: Vector2, tip: Vector2, w: float) -> void:
	var d := tip - base
	var n := Vector2(-d.y, d.x).normalized() * w
	_S(ci, PackedVector2Array([base - n, base + d * 0.5 - n * 0.7, tip, base + d * 0.5 + n * 0.7, base + n]), Color("#ef5fa0"), 0.08)
	_S(ci, PackedVector2Array([base + d * 0.55 - n * 0.6, tip, base + d * 0.55 + n * 0.6]), Color("#8cc63f"), 0.08)


## un kiwi entier, couché : peau brune duveteuse
static func _kiwi(ci: CanvasItem, c: Vector2, rx: float, ry: float, ang: float) -> void:
	_S(ci, _rot(_ruf(c.x, c.y, rx, ry, 0.018, 34), c, ang), Color("#8a6a3a"), 0.12)
	for d: Vector2 in [Vector2(-0.5, -0.3), Vector2(0.1, -0.5), Vector2(0.5, -0.1), Vector2(-0.2, 0.3), Vector2(0.3, 0.4), Vector2(-0.7, 0.1), Vector2(0.65, -0.45)]:
		_dot(ci, c + Vector2(d.x * rx, d.y * ry).rotated(ang), ry * 0.06, Color("#b5946a"))
	_dot(ci, c + Vector2(rx * 0.97, 0.0).rotated(ang), ry * 0.12, Color("#4a3418"))
	_hl(ci, _rot(_arc(c.x, c.y, rx * 0.70, ry * 0.62, PI * 1.12, PI * 1.42, 6), c, ang), ry * 0.14, 0.35)


static func _kiwis(ci: CanvasItem) -> void:
	_kiwi(ci, Vector2(0.02, -0.32), 0.18, 0.13, -0.10)
	_kiwi(ci, Vector2(-0.15, -0.13), 0.19, 0.135, 0.12)
	_kiwi(ci, Vector2(0.18, -0.13), 0.18, 0.13, -0.18)


static func _mangue(ci: CanvasItem) -> void:
	var p := PackedVector2Array()
	for i in 40:
		var a := TAU * float(i) / 40.0
		var v := Vector2(cos(a), sin(a))
		var k := 1.0 + 0.18 * maxf(0.0, -v.x) * maxf(0.0, v.y)  # plus ventrue en bas à gauche
		p.append(Vector2(0.0, -0.21) + Vector2(v.x * 0.31, v.y * 0.20 * k).rotated(-0.28))
	_stick(ci, Vector2(0.25, -0.35), Vector2(0.29, -0.43), 0.035, Color("#6b4a22"))
	_fill(ci, p, Color("#ee4f3a"), Color("#f7c548"))
	_loop(ci, p, OUTL, W)
	_leaf(ci, Vector2(0.28, -0.42), Vector2(0.47, -0.52), 0.05, Color("#4caf50"))
	_hl(ci, _arc(-0.02, -0.24, 0.20, 0.11, PI * 1.12, PI * 1.42, 7), 0.035, 0.5)


## un litchi : une coque écailleuse (petites pointes en losange), rose tirant sur le brun, un peu en cœur
static func _lychee(ci: CanvasItem, c: Vector2, r: float) -> void:
	var p := PackedVector2Array()
	for i in 40:
		var a := TAU * float(i) / 40.0
		var v := Vector2(cos(a), sin(a))
		var k := 1.0 + 0.022 * float(i % 2) - 0.07 * maxf(0.0, -v.y) * absf(v.x)
		p.append(c + Vector2(v.x * 0.96, v.y * 1.05) * r * k)
	_fill(ci, p, Color("#dc7470"), Color("#a04a40"))
	for row in 4:  # les écailles
		for col in 5:
			var q := c + Vector2((float(col) - 2.0 + 0.5 * float(row % 2)) * r * 0.38, (float(row) - 1.5) * r * 0.42)
			if (q - c).length() > r * 0.80:
				continue
			_L(ci, PackedVector2Array([q + Vector2(-r * 0.13, 0.0), q + Vector2(0.0, -r * 0.11), q + Vector2(r * 0.13, 0.0)]), Color(0.45, 0.10, 0.15, 0.55), maxf(W * 0.7, r * 0.04))
			_dot(ci, q + Vector2(0.0, -r * 0.09), r * 0.045, Color(0.98, 0.78, 0.55, 0.65))
	_O(ci, p)
	_hl(ci, _arc(c.x, c.y, r * 0.62, r * 0.62, PI * 1.10, PI * 1.38, 5), r * 0.12, 0.45)


static func _litchis(ci: CanvasItem) -> void:
	# une grappe de cinq sur sa branchette de bois, sans feuille : rien à voir avec des cerises
	var top := Vector2(0.02, -0.66)
	var tw := Color("#7a5230")
	var fruits := [[Vector2(-0.03, -0.44), 0.10], [Vector2(-0.20, -0.30), 0.11], [Vector2(0.17, -0.31), 0.105], [Vector2(-0.10, -0.12), 0.12], [Vector2(0.11, -0.11), 0.12]]
	_stick(ci, top + Vector2(-0.03, -0.06), top, 0.024, tw)
	for e in fruits:
		var c: Vector2 = e[0]
		var mid := top.lerp(c, 0.45) + Vector2(0.0, -0.02)
		_stick(ci, top, mid, 0.018, tw)
		_stick(ci, mid, c + Vector2(0.0, -float(e[1]) * 0.9), 0.014, tw)
	for e in fruits:
		_lychee(ci, e[0], e[1])


static func _grenade(ci: CanvasItem) -> void:
	var crown := PackedVector2Array([Vector2(-0.08, -0.43), Vector2(-0.10, -0.55), Vector2(-0.05, -0.50), Vector2(-0.03, -0.58), Vector2(0.0, -0.51),
		Vector2(0.03, -0.58), Vector2(0.05, -0.50), Vector2(0.10, -0.55), Vector2(0.08, -0.43)])
	_S(ci, crown, Color("#a3222e"), 0.10)
	_S(ci, _ruf(0.0, -0.24, 0.25, 0.235, 0.025, 6), Color("#c62f3a"), 0.12)
	_hl(ci, _arc(0.0, -0.24, 0.17, 0.16, PI * 1.10, PI * 1.40, 7), 0.04, 0.5)
	for d: Vector2 in [Vector2(0.10, -0.10), Vector2(0.16, -0.30), Vector2(-0.12, -0.06)]:
		_F(ci, _el(d.x, d.y, 0.02, 0.012, 0.4, 10), Color(0.55, 0.1, 0.15, 0.5))


static func _pitaya(ci: CanvasItem) -> void:
	var c := Vector2(0.0, -0.28)
	for a: float in [-0.55, -0.18, 0.18, 0.55]:  # touffe du haut
		var d := Vector2(sin(a), -cos(a))
		_flap(ci, c + d * 0.18, c + d * 0.38, 0.05)
	_S(ci, _el(c.x, c.y, 0.21, 0.27, 0.0, 36), Color("#e8418f"), 0.12)
	_hl(ci, _arc(c.x, c.y, 0.14, 0.19, PI * 1.10, PI * 1.38, 6), 0.035, 0.45)
	for f in [[Vector2(-0.17, -0.12), Vector2(-0.31, -0.19)], [Vector2(-0.19, -0.31), Vector2(-0.33, -0.40)], [Vector2(0.17, -0.14), Vector2(0.31, -0.21)],
			[Vector2(0.19, -0.33), Vector2(0.32, -0.43)], [Vector2(-0.06, -0.18), Vector2(-0.11, -0.33)], [Vector2(0.07, -0.08), Vector2(0.11, -0.22)],
			[Vector2(0.05, -0.36), Vector2(0.08, -0.50)]]:
		_flap(ci, f[0], f[1], 0.045)


static func _coco(ci: CanvasItem) -> void:
	var c := Vector2(0.0, -0.22)
	_S(ci, _ruf(c.x, c.y, 0.25, 0.22, 0.03, 26), Color("#7a4f2c"), 0.12)
	for i in 16:  # fibres
		var a := TAU * float(i) / 16.0 + 0.3
		var q := c + Vector2(cos(a) * 0.15, sin(a) * 0.13)
		_seg(ci, q, q + Vector2(cos(a + 1.2), sin(a + 1.2)) * 0.06, Color("#a57a4c"), maxf(W, 0.016))
	for d: Vector2 in [Vector2(-0.05, -0.33), Vector2(0.05, -0.33), Vector2(0.0, -0.26)]:  # les trois « yeux »
		_dot(ci, d, 0.026, Color("#3a2414"))
	_hl(ci, _arc(c.x, c.y, 0.17, 0.15, PI * 1.10, PI * 1.36, 6), 0.035, 0.3)


## un avocat entier : en poire, peau sombre et granuleuse
static func _avocado(ci: CanvasItem, c: Vector2, r: float, ang: float, col: Color) -> void:
	_stick(ci, c + Vector2(0, -1.50).rotated(ang) * r, c + Vector2(0, -1.72).rotated(ang) * r, r * 0.14, Color("#6b4a22"))
	_S(ci, _fig_pts(c, r, ang), col, 0.12)
	for d: Vector2 in [Vector2(-0.4, 0.1), Vector2(0.3, -0.2), Vector2(0.1, 0.5), Vector2(-0.2, -0.6), Vector2(0.45, 0.35), Vector2(-0.5, 0.55), Vector2(0.05, -0.15)]:
		_dot(ci, c + (d * r).rotated(ang), r * 0.05, Color(col.lightened(0.25), 0.8))
	_hl(ci, _arc(c.x, c.y, r * 0.62, r * 0.62, PI * 1.08, PI * 1.38, 6), r * 0.13, 0.4)


static func _avocats(ci: CanvasItem) -> void:
	_avocado(ci, Vector2(0.15, -0.19), 0.18, 0.25, Color("#4f7a2c"))
	_avocado(ci, Vector2(-0.13, -0.20), 0.19, -0.22, Color("#33502a"))


static func _artichaut(ci: CanvasItem) -> void:
	_S(ci, _rr(-0.045, -0.10, 0.045, 0.0, 0.01), Color("#8aa04a"), 0.08)
	var rows := [[-0.57, 2, 0.07], [-0.49, 3, 0.12], [-0.40, 4, 0.18], [-0.30, 5, 0.22], [-0.20, 4, 0.21], [-0.11, 5, 0.17]]
	for row in rows:  # du haut (derrière) vers le bas (devant)
		var y := float(row[0])
		var n := int(row[1])
		var hw := float(row[2])
		for i in n:
			var x := 0.0 if n == 1 else lerpf(-hw, hw, float(i) / float(n - 1))
			var sw := 0.065
			var p := PackedVector2Array([Vector2(x - sw, y + 0.07), Vector2(x - sw * 1.05, y + 0.01), Vector2(x - sw * 0.5, y - 0.06), Vector2(x, y - 0.09),
				Vector2(x + sw * 0.5, y - 0.06), Vector2(x + sw * 1.05, y + 0.01), Vector2(x + sw, y + 0.07)])
			_G(ci, p, Color("#8f7aa6"), Color("#6f9a3c"))
	_hl(ci, PackedVector2Array([Vector2(-0.12, -0.38), Vector2(-0.15, -0.24)]), 0.03, 0.35)


static func _aubergine(ci: CanvasItem) -> void:
	var p := PackedVector2Array()
	for i in 44:
		var a := TAU * float(i) / 44.0
		var v := Vector2(cos(a), sin(a))
		var k := 1.0 - 0.45 * pow(maxf(0.0, v.x), 1.5)  # s'affine vers la queue, à droite
		p.append(Vector2(-0.04 + v.x * 0.34, -0.17 + v.y * 0.17 * k))
	_S(ci, p, Color("#5b2a6e"), 0.14)
	_hl(ci, _arc(-0.08, -0.19, 0.22, 0.10, PI * 1.12, PI * 1.45, 8), 0.04, 0.55)
	_stick(ci, Vector2(0.30, -0.18), Vector2(0.42, -0.24), 0.04, Color("#5f8a2e"))
	_S(ci, _rot(_star(Vector2(0.27, -0.18), 0.10, 0.04, 5, 0.75), Vector2(0.27, -0.18), PI / 2.0), Color("#4f8f2e"), 0.10)


static func _potiron(ci: CanvasItem) -> void:
	_stick(ci, Vector2(0.0, -0.46), Vector2(0.05, -0.60), 0.075, Color("#6d7a2e"))
	for sg in [[0.24, 0.16, 0.22, Color("#e47a14")], [-0.24, 0.16, 0.22, Color("#e47a14")], [0.12, 0.17, 0.245, Color("#f08a1e")],
			[-0.12, 0.17, 0.245, Color("#f08a1e")], [0.0, 0.16, 0.255, Color("#f59a2a")]]:
		_S(ci, _el(float(sg[0]), -0.255, float(sg[1]), float(sg[2]), 0.0, 30), sg[3], 0.12)
	_hl(ci, _arc(0.0, -0.255, 0.09, 0.17, PI * 1.10, PI * 1.40, 6), 0.035, 0.45)


static func _radish(ci: CanvasItem, c: Vector2, r: float, ang: float) -> void:
	var top := c + Vector2(0, -r * 0.9).rotated(ang)
	_leaf(ci, top, top + Vector2(-0.10, -0.30).rotated(ang * 0.5), 0.05, Color("#4caf50"))
	_leaf(ci, top, top + Vector2(0.09, -0.34).rotated(ang * 0.5), 0.05, Color("#5cbf4f"))
	var tip := c + Vector2(0, 1.55 * r).rotated(ang)
	_seg(ci, tip, tip + Vector2(0, 0.05).rotated(ang), Color("#d8cbb6"), maxf(W, 0.012))
	_S(ci, _fig_pts(c, r, ang + PI), Color("#e0315a"), 0.10)
	_F(ci, _fig_pts(c + Vector2(0, 0.95 * r).rotated(ang), r * 0.40, ang + PI), Color("#fbf3f3"))
	_hl(ci, _arc(c.x, c.y, r * 0.6, r * 0.6, PI * 1.10, PI * 1.40, 5), r * 0.14, 0.5)


static func _radis(ci: CanvasItem) -> void:
	_radish(ci, Vector2(-0.16, -0.17), 0.10, -0.30)
	_radish(ci, Vector2(0.16, -0.17), 0.10, 0.30)
	_radish(ci, Vector2(0.0, -0.16), 0.105, 0.0)


static func _chou_romanesco(ci: CanvasItem) -> void:
	for sx: float in [-1.0, 1.0]:
		_leaf(ci, Vector2(sx * 0.10, -0.06), Vector2(sx * 0.42, -0.14), 0.07, Color("#4f8f2e"))
	var rows := [[-0.58, 1, 0.0, 0.07], [-0.49, 2, 0.06, 0.085], [-0.39, 3, 0.12, 0.095], [-0.28, 4, 0.18, 0.10], [-0.16, 5, 0.24, 0.10]]
	for row in rows:
		var y := float(row[0])
		var n := int(row[1])
		for i in n:
			var x := 0.0 if n == 1 else lerpf(-float(row[2]), float(row[2]), float(i) / float(n - 1))
			var w := float(row[3])
			var p := PackedVector2Array([Vector2(x - w * 0.6, y + w * 0.75)])
			p.append_array(_arc(x, y + w * 0.75, w * 0.6, w * 0.25, PI, 0.0, 8).slice(1))
			p.append(Vector2(x + w * 0.6, y + w * 0.75))
			p.append(Vector2(x + w * 0.12, y - w * 0.40))
			p.append(Vector2(x, y - w * 0.62))
			p.append(Vector2(x - w * 0.12, y - w * 0.40))
			_G(ci, p, Color("#cbe86a"), Color("#86b832"))
			_dot(ci, Vector2(x - w * 0.15, y), w * 0.10, Color(1, 1, 0.85, 0.5))


static func _asperges(ci: CanvasItem) -> void:
	var xs := [-0.15, 0.15, -0.09, 0.09, -0.03, 0.03]
	for x0 in xs:
		var x := float(x0)
		var b := Vector2(x, -0.02)
		var t := Vector2(x * 1.35, -0.86 + absf(x) * 0.35)
		_stick(ci, b, t, 0.062, Color("#78b244"))
		for k in 3:
			var q := b.lerp(t, 0.35 + 0.18 * float(k))
			_seg(ci, q, q + Vector2(0.025 * signf(x + 0.001), -0.03), Color("#4f7f2a"), maxf(W, 0.014))
		var d := (t - b).normalized()
		_S(ci, _fig_pts(t + d * 0.01, 0.042, atan2(d.x, -d.y)), Color("#6a7f3c"), 0.12)
	_S(ci, _rr(-0.21, -0.34, 0.21, -0.25, 0.02), Color("#7a4fc2"), 0.10)
	_S(ci, _rr(-0.08, -0.33, 0.08, -0.26, 0.01), Color("#ffffff"), 0.04)


# ---------- crèmerie, boulangerie : la suite ----------

static func _camembert(ci: CanvasItem) -> void:
	var cy := -0.30
	var side := PackedVector2Array([Vector2(-0.34, cy), Vector2(0.34, cy)])
	side.append_array(_arc(0.0, -0.06, 0.34, 0.06, 0.0, PI, 20))
	_G(ci, side, Color("#efd6a2"), Color("#d6b47a"))
	for k in 3:
		_L(ci, _arc(0.0, -0.10 - 0.055 * float(k), 0.335, 0.06, PI * 0.08, PI * 0.92, 16), Color(0.6, 0.45, 0.25, 0.4), maxf(W * 0.8, 0.012))
	_S(ci, _el(0.0, cy, 0.34, 0.10, 0.0, 40), Color("#f3dfb0"), 0.04)
	_F(ci, _el(0.0, cy, 0.27, 0.075, 0.0, 36), Color("#c9302c"))
	_F(ci, _el(0.0, cy, 0.235, 0.060, 0.0, 36), Color("#fff6e2"))
	_seg(ci, Vector2(-0.12, cy - 0.012), Vector2(0.12, cy - 0.012), Color("#2f5fb0"), 0.02)
	_seg(ci, Vector2(-0.08, cy + 0.02), Vector2(0.08, cy + 0.02), Color("#2f5fb0"), 0.014)


static func _flan(ci: CanvasItem) -> void:
	_S(ci, _el(0.0, -0.04, 0.37, 0.055, 0.0, 36), Color("#f4f6f9"), 0.04)
	var body := PackedVector2Array([Vector2(-0.25, -0.05), Vector2(-0.18, -0.40), Vector2(0.18, -0.40), Vector2(0.25, -0.05)])
	_S(ci, body, Color("#f6d26b"), 0.10)
	var car := PackedVector2Array([Vector2(-0.18, -0.40), Vector2(0.18, -0.40), Vector2(0.195, -0.33), Vector2(0.16, -0.30), Vector2(0.14, -0.22),
		Vector2(0.11, -0.30), Vector2(0.04, -0.31), Vector2(0.0, -0.26), Vector2(-0.04, -0.32), Vector2(-0.10, -0.31), Vector2(-0.13, -0.24),
		Vector2(-0.16, -0.31), Vector2(-0.195, -0.33)])
	_G(ci, car, Color("#b8641c"), Color("#8a4512"))
	_F(ci, _el(0.0, -0.40, 0.18, 0.025, 0.0, 24), Color("#c97a2c"))
	_hl(ci, PackedVector2Array([Vector2(-0.17, -0.25), Vector2(-0.21, -0.09)]), 0.03, 0.5)


static func _fougasse(ci: CanvasItem) -> void:
	var p := _fig_pts(Vector2(0.0, -0.25), 0.25, 0.0)
	for i in p.size():
		p[i] = Vector2(p[i].x * 1.35, p[i].y)
	_S(ci, p, Color("#e0a14f"), 0.14)
	var hole := Color("#7d4a1e")
	_F(ci, _el(0.0, -0.30, 0.022, 0.16, 0.0, 16), hole)
	for y: float in [-0.40, -0.27, -0.14]:
		for sx: float in [-1.0, 1.0]:
			_F(ci, _el(sx * 0.14, y, 0.075, 0.022, -sx * 0.55, 16), hole)
	for d: Vector2 in [Vector2(-0.22, -0.20), Vector2(0.08, -0.46), Vector2(0.20, -0.08), Vector2(-0.06, -0.08), Vector2(0.24, -0.30)]:
		_dot(ci, d, 0.013, Color("#3e7d2a"))
	_hl(ci, _arc(0.0, -0.25, 0.22, 0.18, PI * 1.12, PI * 1.40, 6), 0.03, 0.4)


static func _brioche(ci: CanvasItem) -> void:
	var p := PackedVector2Array([Vector2(-0.22, 0.0)])
	for i in 31:
		var a := lerpf(PI * 1.02, PI * 1.98, float(i) / 30.0)
		var f := 1.0 + 0.06 * absf(sin(a * 5.0))
		p.append(Vector2(cos(a) * 0.31 * f, -0.10 + sin(a) * 0.24 * f))
	p.append(Vector2(0.22, 0.0))
	_G(ci, p, Color("#efae52"), Color("#b86a1e"))
	for x: float in [-0.16, -0.06, 0.05, 0.15]:
		_L(ci, PackedVector2Array([Vector2(x * 0.75, -0.01), Vector2(x * 1.05, -0.14), Vector2(x * 1.1, -0.24)]), Color(0.5, 0.25, 0.05, 0.4), maxf(W, 0.016))
	_S(ci, _el(0.0, -0.39, 0.12, 0.11, 0.0, 28), Color("#e39a3e"), 0.16)
	_hl(ci, _arc(0.0, -0.39, 0.07, 0.065, PI * 1.12, PI * 1.45, 5), 0.025, 0.65)
	_hl(ci, _arc(0.0, -0.10, 0.22, 0.16, PI * 1.15, PI * 1.40, 6), 0.03, 0.45)


static func _macaron(ci: CanvasItem, c: Vector2, col: Color, cream: Color) -> void:
	_S(ci, _rr(c.x - 0.15, c.y - 0.055, c.x + 0.15, c.y, 0.025), col, 0.10)
	_S(ci, _rr(c.x - 0.135, c.y - 0.085, c.x + 0.135, c.y - 0.05, 0.015), cream, 0.05)
	var top := _arc(c.x, c.y - 0.085, 0.15, 0.07, PI, TAU, 16)
	_S(ci, top, col, 0.10)
	for i in 9:  # la collerette
		_dot(ci, Vector2(c.x - 0.12 + 0.03 * float(i), c.y - 0.09), 0.009, Color(col.darkened(0.25), 0.7))
	_hl(ci, _arc(c.x, c.y - 0.085, 0.10, 0.045, PI * 1.15, PI * 1.45, 5), 0.02, 0.55)


static func _macarons(ci: CanvasItem) -> void:
	_macaron(ci, Vector2(0.0, 0.0), Color("#f48fb1"), Color("#fff3e0"))
	_macaron(ci, Vector2(-0.02, -0.17), Color("#a8d38a"), Color("#f6f9e9"))
	_macaron(ci, Vector2(0.02, -0.34), Color("#7b4a2e"), Color("#4a2a18"))


# ---------- boucherie, poissonnerie, traiteur : la suite ----------

## un saucisson sec entier : un peu courbé et bosselé, les bouts pincés et ficelés,
## la fleur blanche poudreuse et quelques tours de ficelle, une boucle pour le pendre
static func _saucisson(ci: CanvasItem) -> void:
	var n := 28
	var ctr := []
	var wid := []
	for i in n + 1:
		var t := float(i) / float(n)
		ctr.append(Vector2(lerpf(-0.40, 0.40, t), -0.13 - 0.045 * sin(PI * t)))
		wid.append(0.115 * pow(sin(PI * (0.015 + 0.97 * t)), 0.32) * (1.0 + 0.035 * sin(t * 23.0)))
	var up := PackedVector2Array()
	var dn := PackedVector2Array()
	for i in n + 1:
		var c: Vector2 = ctr[i]
		var d: Vector2 = (ctr[mini(i + 1, n)] - ctr[maxi(i - 1, 0)]).normalized()
		var nm := Vector2(d.y, -d.x)
		up.append(c + nm * float(wid[i]))
		dn.append(c - nm * float(wid[i]))
	var body := up.duplicate()
	for i in range(n, -1, -1):
		body.append(dn[i])
	_fill(ci, body, Color("#8c3a2e"), Color("#5e231c"))
	# la fleur : un voile blanc poudreux, plus dense sur le dessus
	var veil := up.duplicate()
	for i in range(n, -1, -1):
		veil.append((ctr[i] as Vector2).lerp(dn[i], 0.25))
	_F(ci, veil, Color(0.93, 0.90, 0.86, 0.22))
	for b in [[0.10, 0.55, 0.050, 0.030], [0.22, 0.25, 0.045, 0.040], [0.33, 0.60, 0.060, 0.032], [0.46, 0.30, 0.050, 0.045],
			[0.57, 0.62, 0.055, 0.030], [0.68, 0.20, 0.045, 0.040], [0.80, 0.55, 0.050, 0.032], [0.15, -0.2, 0.040, 0.030],
			[0.40, -0.35, 0.050, 0.030], [0.62, -0.15, 0.045, 0.030], [0.86, 0.0, 0.035, 0.030], [0.28, 0.85, 0.050, 0.020], [0.74, 0.85, 0.050, 0.020]]:
		var k := int(float(b[0]) * float(n))
		var c: Vector2 = ctr[k]
		var q := c + Vector2(0, -float(wid[k]) * float(b[1]))
		_F(ci, _el(q.x, q.y, float(b[2]), float(b[3]), 0.2, 14), Color(0.94, 0.92, 0.88, 0.32))
	for i in range(2, n - 1, 3):
		var c: Vector2 = ctr[i]
		_dot(ci, c + Vector2(0.01, -float(wid[i]) * 0.3), 0.008, Color(1, 1, 1, 0.6))
	_loop(ci, body, OUTL, W)
	var twine := Color("#efe4c8")
	for t in [0.25, 0.50, 0.75]:  # les tours de ficelle
		var k := int(t * float(n))
		_L(ci, PackedVector2Array([up[k] + Vector2(-0.006, 0.0), (up[k] + dn[k]) * 0.5 + Vector2(0.012, 0.0), dn[k] + Vector2(0.004, 0.0)]), OUTL, maxf(W * 2.2, 0.028))
		_L(ci, PackedVector2Array([up[k] + Vector2(-0.006, 0.0), (up[k] + dn[k]) * 0.5 + Vector2(0.012, 0.0), dn[k] + Vector2(0.004, 0.0)]), twine, maxf(W * 1.0, 0.014))
	var l0: Vector2 = ctr[0]
	var l1: Vector2 = ctr[n]
	_S(ci, _el(l0.x - 0.012, l0.y, 0.022, 0.026, 0.0, 12), twine, 0.06)  # nœud de gauche
	_S(ci, _el(l1.x + 0.012, l1.y, 0.022, 0.026, 0.0, 12), twine, 0.06)  # nœud de droite et sa boucle
	var loop_pts := PackedVector2Array()
	for i in 15:
		var a := lerpf(PI * 0.85, PI * 2.15, float(i) / 14.0)
		loop_pts.append(l1 + Vector2(0.065, -0.045) + Vector2(cos(a) * 0.05, sin(a) * 0.06))
	_L(ci, loop_pts, OUTL, maxf(W * 2.2, 0.026))
	_L(ci, loop_pts, twine, maxf(W, 0.013))
	var hl := PackedVector2Array()
	for i in range(4, n - 4):
		hl.append((ctr[i] as Vector2).lerp(up[i], 0.55))
	_hl(ci, hl, 0.025, 0.25)


static func _escargot(ci: CanvasItem, c: Vector2, r: float) -> void:
	_S(ci, _el(c.x, c.y, r, r * 0.92, 0.0, 28), Color("#b9824d"), 0.12)
	var sp := PackedVector2Array()
	for i in 41:
		var t := float(i) / 40.0
		var a := -0.6 + t * 3.3 * PI
		var rr := r * (0.82 - 0.72 * t)
		sp.append(c + Vector2(cos(a) * rr, sin(a) * rr * 0.92))
	_L(ci, sp, Color("#6e4420"), maxf(W, r * 0.08))
	var o := c + Vector2(r * 0.55, r * 0.40)
	_S(ci, _el(o.x, o.y, r * 0.48, r * 0.36, -0.5, 20), Color("#9fd05a"), 0.10)
	for d: Vector2 in [Vector2(-0.2, -0.1), Vector2(0.15, 0.1), Vector2(0.0, -0.25)]:
		_dot(ci, o + d * r, r * 0.08, Color("#3e7d2a"))


static func _escargots(ci: CanvasItem) -> void:
	_S(ci, _el(0.0, -0.06, 0.44, 0.07, 0.0, 40), Color("#f4f6f9"), 0.04)
	_escargot(ci, Vector2(0.02, -0.24), 0.13)
	_escargot(ci, Vector2(-0.24, -0.16), 0.12)
	_escargot(ci, Vector2(0.24, -0.15), 0.12)


## une huître fermée : coquille rugueuse aux couches ondulées
static func _oyster(ci: CanvasItem, c: Vector2, rx: float, ry: float, ang: float) -> void:
	_S(ci, _rot(_ruf(c.x, c.y, rx, ry, 0.08, 9), c, ang), Color("#9a9c8e"), 0.14)
	for k in 2:
		var f := 0.72 - 0.26 * float(k)
		_loop(ci, _rot(_ruf(c.x + rx * 0.10 * float(k + 1), c.y, rx * f, ry * f, 0.10, 7, float(k)), c, ang), Color(0.35, 0.36, 0.3, 0.55), maxf(W, 0.014))
	_dot(ci, c + Vector2(-rx * 0.45, -ry * 0.35).rotated(ang), ry * 0.10, Color(1, 1, 1, 0.5))


static func _huitres(ci: CanvasItem) -> void:
	# une bourriche : petit panier en lattes de bois, les huîtres fermées sur des algues
	for sx: float in [-1.0, 1.0]:
		_leaf(ci, Vector2(sx * 0.20, -0.30), Vector2(sx * 0.40, -0.40), 0.035, Color("#4f8f3a"), false)
	_oyster(ci, Vector2(0.02, -0.38), 0.17, 0.09, 0.15)
	_oyster(ci, Vector2(-0.16, -0.32), 0.18, 0.095, -0.20)
	_oyster(ci, Vector2(0.18, -0.31), 0.17, 0.09, 0.25)
	var bk := PackedVector2Array([Vector2(-0.38, -0.28), Vector2(0.38, -0.28), Vector2(0.33, 0.0), Vector2(-0.33, 0.0)])
	_S(ci, bk, Color("#dcb57a"), 0.10)
	for i in 6:
		var x := lerpf(-0.30, 0.30, float(i) / 5.0)
		_seg(ci, Vector2(x * 1.08, -0.27), Vector2(x, -0.01), Color(0.5, 0.33, 0.15, 0.5), maxf(W, 0.016))
	_seg(ci, Vector2(-0.36, -0.15), Vector2(0.36, -0.15), Color(0.5, 0.33, 0.15, 0.5), maxf(W, 0.016))
	_S(ci, _rr(-0.39, -0.31, 0.39, -0.27, 0.01), Color("#c99a5a"), 0.08)


static func _sushis(ci: CanvasItem) -> void:
	# la barquette fermée : fond noir, couvercle transparent
	_S(ci, PackedVector2Array([Vector2(-0.44, -0.07), Vector2(0.44, -0.07), Vector2(0.48, -0.13), Vector2(-0.40, -0.13)]), Color("#3a3f48"), 0.06)
	_S(ci, _rr(-0.44, -0.07, 0.44, 0.0, 0.0), Color("#23272f"), 0.08)
	_F(ci, PackedVector2Array([Vector2(-0.43, -0.12), Vector2(-0.30, -0.115), Vector2(-0.28, -0.135), Vector2(-0.36, -0.15)]), Color("#4caf50"))
	for n in [[-0.24, Color("#ff8a65"), true], [0.02, Color("#ffd54f"), false]]:  # deux nigiris : saumon, omelette
		var x := float(n[0])
		_S(ci, _rr(x - 0.12, -0.24, x + 0.12, -0.11, 0.06), Color("#fbfbf6"), 0.04)
		var top := PackedVector2Array([Vector2(x - 0.15, -0.21), Vector2(x - 0.08, -0.30), Vector2(x + 0.10, -0.30), Vector2(x + 0.15, -0.22), Vector2(x + 0.08, -0.19), Vector2(x - 0.10, -0.19)])
		_S(ci, top, n[1], 0.08)
		if n[2]:
			for k in 4:
				var xx := x - 0.07 + 0.05 * float(k)
				_seg(ci, Vector2(xx - 0.02, -0.20), Vector2(xx + 0.02, -0.29), Color("#ffd9c9"), maxf(W, 0.016))
		else:
			_S(ci, _rr(x - 0.025, -0.31, x + 0.025, -0.11, 0.0), Color("#1f2f26"), 0.04)
	var mx := 0.28
	var side := PackedVector2Array([Vector2(mx - 0.10, -0.29), Vector2(mx + 0.10, -0.29)])
	side.append_array(_arc(mx, -0.13, 0.10, 0.035, 0.0, PI, 12))
	_S(ci, side, Color("#1f3a2a"), 0.06)
	_S(ci, _el(mx, -0.29, 0.10, 0.035, 0.0, 24), Color("#fbfbf6"), 0.03)
	_F(ci, _el(mx, -0.29, 0.04, 0.015, 0.0, 14), Color("#ff8a65"))
	_dot(ci, Vector2(mx + 0.015, -0.293), 0.009, Color("#6cbf55"))
	var lid := _rr(-0.46, -0.40, 0.46, -0.08, 0.06)
	_F(ci, lid, Color(0.85, 0.93, 1.0, 0.22))
	_loop(ci, lid, Color(OUTL, 0.75), W)
	_hl(ci, PackedVector2Array([Vector2(-0.38, -0.36), Vector2(0.20, -0.36)]), 0.02, 0.7)
	_S(ci, _rr(0.18, -0.30, 0.40, -0.20, 0.01), Color("#ff8f1f"), 0.06)  # l'étiquette
	_seg(ci, Vector2(0.21, -0.25), Vector2(0.36, -0.25), Color.WHITE, 0.014)


# ---------- épicerie : la suite ----------

static func _cornichons(ci: CanvasItem) -> void:
	var jar := _rr(-0.22, -0.70, 0.22, 0.0, 0.06)
	_fill(ci, jar, Color(0.82, 0.90, 0.64, 1.0), Color(0.62, 0.77, 0.45, 1.0))
	for g in [[-0.11, -0.52], [0.0, -0.56], [0.11, -0.50], [-0.11, -0.20], [0.0, -0.17], [0.11, -0.21]]:
		var c := Vector2(g[0], g[1])
		_S(ci, _ruf(c.x, c.y, 0.045, 0.14, 0.06, 10), Color("#5f8f2e"), 0.10)
		_dot(ci, c + Vector2(-0.012, -0.05), 0.01, Color("#9cc85a"))
	_hl(ci, PackedVector2Array([Vector2(-0.18, -0.62), Vector2(-0.18, -0.08)]), 0.03, 0.55)
	_O(ci, jar)
	_S(ci, _rr(-0.22, -0.43, 0.22, -0.27, 0.0), Color("#ffffff"), 0.03)
	_S(ci, _ruf(0.0, -0.35, 0.09, 0.028, 0.08, 10), Color("#5f8f2e"), 0.10)
	_S(ci, _rr(-0.20, -0.80, 0.20, -0.70, 0.02), Color("#d9b23c"), 0.12)
	for k in 5:
		_seg(ci, Vector2(-0.16 + 0.08 * float(k), -0.79), Vector2(-0.16 + 0.08 * float(k), -0.71), Color(0.5, 0.35, 0.05, 0.5), maxf(W * 0.7, 0.01))


static func _olives(ci: CanvasItem) -> void:
	var jar := _rr(-0.26, -0.54, 0.26, 0.0, 0.08)
	_fill(ci, jar, Color("#c9c58a"), Color("#a4a060"))
	for row in 3:
		for i in 4:
			var x := -0.16 + 0.105 * float(i) + (0.05 if row % 2 else 0.0)
			var y := -0.44 + 0.15 * float(row)
			if x > 0.20:
				continue
			_S(ci, _el(x, y, 0.055, 0.065, 0.0, 18), Color("#7c8a2a"), 0.12)
			_dot(ci, Vector2(x, y), 0.02, Color("#d9343a"))
	_hl(ci, PackedVector2Array([Vector2(-0.21, -0.46), Vector2(-0.21, -0.10)]), 0.03, 0.5)
	_O(ci, jar)
	_S(ci, _rr(-0.26, -0.32, 0.26, -0.18, 0.0), Color("#2e7d32"), 0.08)
	_leaf(ci, Vector2(-0.10, -0.25), Vector2(0.08, -0.27), 0.025, Color("#a5d16b"), false)
	_S(ci, _el(0.12, -0.25, 0.03, 0.035, 0.0, 12), Color("#2a2f1a"), 0.1)
	_S(ci, _rr(-0.23, -0.62, 0.23, -0.53, 0.02), Color("#d9343a"), 0.12)


static func _sardines(ci: CanvasItem) -> void:
	# la boîte fermée, vue un peu de dessus : couvercle imprimé et anneau d'ouverture
	var top := PackedVector2Array([Vector2(-0.42, -0.08), Vector2(0.36, -0.08), Vector2(0.44, -0.30), Vector2(-0.34, -0.30)])
	_G(ci, top, Color("#eef1f4"), Color("#c9d0d8"))
	var lab := PackedVector2Array([Vector2(-0.36, -0.10), Vector2(0.24, -0.10), Vector2(0.31, -0.28), Vector2(-0.29, -0.28)])
	_S(ci, lab, Color("#2f6fc0"), 0.08)
	var y := -0.19
	var x := -0.24
	var body := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		body.append(Vector2(x + 0.40 * t + 0.03 * (1.0 - t), y - 0.035 * sin(PI * t) - 0.004))
	for i in range(12, -1, -1):
		var t := float(i) / 12.0
		body.append(Vector2(x + 0.40 * t + 0.03 * (1.0 - t), y + 0.03 * sin(PI * t) + 0.004))
	_G(ci, body, Color("#aebdd0"), Color("#eef2f6"))
	_S(ci, PackedVector2Array([Vector2(x + 0.42, y), Vector2(x + 0.50, y - 0.035), Vector2(x + 0.49, y + 0.035)]), Color("#9fb0c6"), 0.05)
	_dot(ci, Vector2(x + 0.07, y - 0.006), 0.008, OUTL)
	_loop(ci, _el(0.36, -0.19, 0.045, 0.03, -0.3, 18), Color("#8d95a3"), maxf(W * 1.8, 0.02))
	_S(ci, _rr(-0.42, -0.08, 0.36, 0.0, 0.02), Color("#c4cbd3"), 0.10)
	_S(ci, PackedVector2Array([Vector2(0.36, 0.0), Vector2(0.44, -0.22), Vector2(0.44, -0.30), Vector2(0.36, -0.08)]), Color("#aab3bd"), 0.06)
	_seg(ci, Vector2(-0.40, -0.04), Vector2(0.34, -0.04), Color(1, 1, 1, 0.5), maxf(W, 0.012))


static func _maple_leaf(c: Vector2, s: float) -> PackedVector2Array:
	var half := [Vector2(0.0, -1.0), Vector2(0.13, -0.72), Vector2(0.36, -0.82), Vector2(0.30, -0.50), Vector2(0.62, -0.56), Vector2(0.50, -0.28),
		Vector2(0.62, -0.16), Vector2(0.24, 0.04), Vector2(0.10, 0.14), Vector2(0.04, 0.16), Vector2(0.04, 0.40)]
	var p := PackedVector2Array()
	for q in half:
		p.append(c + (q as Vector2) * s)
	for i in range(half.size() - 1, -1, -1):
		var q: Vector2 = half[i]
		p.append(c + Vector2(-q.x, q.y) * s)
	return p


static func _sirop(ci: CanvasItem) -> void:
	_L(ci, _arc(0.10, -0.66, 0.08, 0.09, -PI * 0.5, PI * 0.5, 12), OUTL, 0.055)
	_L(ci, _arc(0.10, -0.66, 0.08, 0.09, -PI * 0.5, PI * 0.5, 12), Color("#d08a2a"), 0.028)
	_S(ci, _rr(-0.06, -0.95, 0.06, -0.86, 0.02), Color("#4a2a18"), 0.10)
	_S(ci, _bottle(-0.87, 0.055, 0.20, -0.56), Color("#c8781a"), 0.14)
	_S(ci, _el(0.0, -0.30, 0.15, 0.13, 0.0, 30), Color("#fff6e4"), 0.03)
	_S(ci, _maple_leaf(Vector2(0.0, -0.31), 0.10), Color("#d9232e"), 0.08)
	_hl(ci, PackedVector2Array([Vector2(-0.15, -0.50), Vector2(-0.16, -0.10)]), 0.03, 0.45)


static func _mallow(ci: CanvasItem, c: Vector2, col: Color) -> void:
	var side := PackedVector2Array([Vector2(c.x - 0.08, c.y - 0.12), Vector2(c.x + 0.08, c.y - 0.12)])
	side.append_array(_arc(c.x, c.y - 0.03, 0.08, 0.03, 0.0, PI, 10))
	_S(ci, side, col, 0.06)
	_S(ci, _el(c.x, c.y - 0.12, 0.08, 0.03, 0.0, 20), col.lightened(0.12), 0.03)


static func _guimauves(ci: CanvasItem) -> void:
	var pink := Color("#f6b0c6")
	var white := Color("#f8f6f2")
	_mallow(ci, Vector2(-0.17, 0.0), pink)
	_mallow(ci, Vector2(0.0, 0.0), white)
	_mallow(ci, Vector2(0.17, 0.0), pink)
	_mallow(ci, Vector2(-0.085, -0.135), white)
	_mallow(ci, Vector2(0.085, -0.135), pink)
	_mallow(ci, Vector2(0.0, -0.27), white)


static func _calisson(ci: CanvasItem, c: Vector2, s: float) -> void:
	# en navette (bouts pointus, côtés bombés), vu un peu de dessus : glaçage blanc, pâte d'amande jaune pâle
	var up := PackedVector2Array()
	var dn := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16.0
		var x := c.x + lerpf(-s, s, t)
		var bul := pow(sin(PI * (0.03 + 0.94 * t)), 0.75)
		up.append(Vector2(x, c.y - s * 0.30 * bul))
		dn.append(Vector2(x, c.y + s * 0.30 * bul))
	var th := Vector2(0, 0.05)
	var side := dn.duplicate()
	for i in range(16, -1, -1):
		side.append(dn[i] + th)
	_S(ci, side, Color("#ead79a"), 0.06)
	var wafer := PackedVector2Array()
	for i in 17:
		wafer.append(dn[i] + th * 0.8)
	_L(ci, wafer, Color(1, 1, 1, 0.85), maxf(W, 0.012))
	var top := up.duplicate()
	for i in range(16, -1, -1):
		top.append(dn[i])
	_S(ci, top, Color("#fbfbf7"), 0.03)


static func _calissons(ci: CanvasItem) -> void:
	_calisson(ci, Vector2(0.0, -0.27), 0.20)
	_calisson(ci, Vector2(-0.16, -0.12), 0.20)
	_calisson(ci, Vector2(0.17, -0.11), 0.20)


# ---------- fêtes ----------

static func _buche(ci: CanvasItem) -> void:
	_S(ci, PackedVector2Array([Vector2(-0.46, -0.05), Vector2(0.46, -0.05), Vector2(0.50, -0.10), Vector2(-0.42, -0.10)]), Color("#f0c64a"), 0.06)
	_S(ci, _rr(-0.46, -0.05, 0.46, 0.0, 0.0), Color("#d9a92e"), 0.08)
	var lg := PackedVector2Array([Vector2(-0.30, -0.42), Vector2(0.30, -0.42)])
	lg.append_array(_arc(0.30, -0.255, 0.09, 0.165, -PI * 0.5, PI * 0.5, 10))
	lg.append(Vector2(-0.30, -0.09))
	_S(ci, lg, Color("#6b3a20"), 0.14)
	for k in 4:  # l'écorce
		var y := -0.37 + 0.075 * float(k)
		var wv := PackedVector2Array()
		for i in 11:
			var t := float(i) / 10.0
			wv.append(Vector2(lerpf(-0.24, 0.34, t), y + 0.012 * sin(t * 9.0 + float(k))))
		_L(ci, wv, Color("#4a2614"), maxf(W, 0.018))
	_S(ci, _el(-0.30, -0.255, 0.085, 0.165, 0.0, 30), Color("#f6e7c8"), 0.04)
	var sp := PackedVector2Array()
	for i in 31:
		var t := float(i) / 30.0
		var a := t * 3.0 * TAU
		sp.append(Vector2(-0.30 + cos(a) * 0.075 * (1.0 - t), -0.255 + sin(a) * 0.15 * (1.0 - t)))
	_L(ci, sp, Color("#6b3a20"), maxf(W, 0.022))
	_leaf(ci, Vector2(0.02, -0.43), Vector2(-0.12, -0.52), 0.04, Color("#2e7d32"))
	_leaf(ci, Vector2(0.04, -0.43), Vector2(0.18, -0.52), 0.04, Color("#2e7d32"))
	for d: Vector2 in [Vector2(0.0, -0.45), Vector2(0.05, -0.47), Vector2(0.03, -0.42)]:
		_disc(ci, d, 0.022, Color("#d9232e"))
	_S(ci, _rr(0.205, -0.48, 0.235, -0.42, 0.01), Color("#f4efe6"), 0.04)  # champignon en meringue
	_S(ci, _arc(0.22, -0.48, 0.05, 0.04, PI, TAU, 10), Color("#f4efe6"), 0.04)
	for d: Vector2 in [Vector2(-0.16, -0.40), Vector2(0.12, -0.38), Vector2(-0.05, -0.39), Vector2(0.26, -0.36)]:
		_dot(ci, d, 0.012, Color(1, 1, 1, 0.9))


static func _galette(ci: CanvasItem) -> void:
	var crown := PackedVector2Array([Vector2(-0.24, -0.16), Vector2(-0.24, -0.44), Vector2(-0.16, -0.34), Vector2(-0.08, -0.47), Vector2(0.0, -0.35),
		Vector2(0.08, -0.47), Vector2(0.16, -0.34), Vector2(0.24, -0.44), Vector2(0.24, -0.16)])
	_S(ci, crown, Color("#f2c94c"), 0.10)
	for d in [[-0.08, -0.30, Color("#d9232e")], [0.08, -0.30, Color("#2f7fd6")], [0.0, -0.27, Color("#2e9e4f")]]:
		_disc(ci, Vector2(d[0], d[1]), 0.022, d[2])
	_S(ci, _el(0.0, -0.09, 0.43, 0.09, 0.0, 44), Color("#c9842e"), 0.08)
	var c := Vector2(0.0, -0.14)
	_S(ci, _el(c.x, c.y, 0.43, 0.09, 0.0, 44), Color("#e9a94a"), 0.10)
	for i in range(-5, 6):
		var p0 := Vector2(float(i) * 0.08, c.y)
		for d: Vector2 in [Vector2(1.0, 0.35), Vector2(-1.0, 0.35)]:
			var ch := _chord(c, 0.38, 0.072, p0, d.normalized())
			if ch.size() == 2:
				_seg(ci, ch[0], ch[1], Color(0.6, 0.35, 0.1, 0.55), maxf(W * 0.8, 0.012))
	_hl(ci, _arc(c.x, c.y, 0.30, 0.06, PI * 1.15, PI * 1.45, 8), 0.025, 0.5)


static func _papillote(ci: CanvasItem, c: Vector2, col: Color, ang: float) -> void:
	for sx: float in [-1.0, 1.0]:
		var fan := PackedVector2Array([c + Vector2(sx * 0.08, -0.02), c + Vector2(sx * 0.20, -0.075), c + Vector2(sx * 0.22, 0.0),
			c + Vector2(sx * 0.20, 0.075), c + Vector2(sx * 0.08, 0.02)])
		_S(ci, _rot(fan, c, ang), col.lightened(0.15), 0.08)
		for k in 3:
			var y := -0.05 + 0.05 * float(k)
			_seg(ci, c + Vector2(sx * 0.10, y * 0.3).rotated(ang), c + Vector2(sx * 0.20, y).rotated(ang), Color(col.darkened(0.3), 0.7), maxf(W * 0.8, 0.012))
	_S(ci, _el(c.x, c.y, 0.10, 0.065, ang, 24), col, 0.16)
	_dot(ci, c + Vector2(-0.03, -0.025).rotated(ang), 0.018, Color(1, 1, 1, 0.8))


static func _papillotes(ci: CanvasItem) -> void:
	_papillote(ci, Vector2(0.02, -0.21), Color("#e9b93a"), 0.10)
	_papillote(ci, Vector2(-0.13, -0.08), Color("#d9232e"), -0.18)
	_papillote(ci, Vector2(0.15, -0.08), Color("#2e9e4f"), 0.22)


# ---------- boissons, maison : la suite ----------

static func _limonade(ci: CanvasItem) -> void:
	var b := _bottle(-0.88, 0.06, 0.17, -0.58)
	_fill(ci, b, Color(0.97, 0.98, 0.82, 0.95), Color(0.86, 0.91, 0.62, 0.95))
	_O(ci, b)
	for d in [[-0.08, -0.52, 0.018], [0.06, -0.62, 0.014], [0.09, -0.14, 0.02], [-0.10, -0.12, 0.014], [0.0, -0.70, 0.012]]:
		_loop(ci, _el(d[0], d[1], d[2], d[2], 0.0, 12), Color(1, 1, 1, 0.9), maxf(W * 0.7, 0.01))
	_S(ci, _rr(-0.17, -0.42, 0.17, -0.20, 0.0), Color("#2f7fd6"), 0.08)
	_lemon(ci, Vector2(0.0, -0.31), 0.075, 0.05, 0.0, Color("#ffde3a"))
	_seg(ci, Vector2(-0.06, -0.86), Vector2(-0.075, -0.95), Color("#8d95a3"), maxf(W, 0.016))
	_seg(ci, Vector2(0.06, -0.86), Vector2(0.075, -0.95), Color("#8d95a3"), maxf(W, 0.016))
	_S(ci, _rr(-0.06, -0.99, 0.06, -0.92, 0.025), Color("#f4f4f4"), 0.06)
	_S(ci, _rr(-0.03, -0.93, 0.03, -0.90, 0.01), Color("#d9343a"), 0.05)
	_hl(ci, PackedVector2Array([Vector2(-0.12, -0.56), Vector2(-0.12, -0.46)]), 0.03, 0.7)


static func _candle(ci: CanvasItem, x0: float, x1: float, top: float, col: Color) -> void:
	var cx := (x0 + x1) * 0.5
	_seg(ci, Vector2(cx, top + 0.005), Vector2(cx + 0.008, top - 0.045), OUTL, maxf(W * 1.2, 0.016))  # mèche (éteinte, jamais allumée)
	_S(ci, _rr(x0, top, x1, 0.0, 0.012), col, 0.10)
	_F(ci, _el(cx, top + 0.006, (x1 - x0) * 0.42, 0.012, 0.0, 16), col.lightened(0.2))
	_hl(ci, PackedVector2Array([Vector2(x0 + 0.03, top + 0.04), Vector2(x0 + 0.03, -0.03)]), 0.022, 0.45)


static func _bougies(ci: CanvasItem) -> void:
	_candle(ci, -0.31, -0.13, -0.66, Color("#f7f3ea"))
	_candle(ci, -0.09, 0.09, -0.46, Color("#d9343a"))
	_candle(ci, 0.13, 0.31, -0.32, Color("#f2e3c0"))
	_S(ci, _rr(-0.33, -0.20, 0.33, -0.10, 0.0), Color("#e9b93a"), 0.08)  # le ruban qui les tient ensemble
	_S(ci, _el(0.0, -0.15, 0.04, 0.035, 0.0, 14), Color("#d9a92e"), 0.08)


static func _piles(ci: CanvasItem) -> void:
	_S(ci, _rr(-0.32, -0.76, 0.32, 0.0, 0.03), Color("#2f6fc0"), 0.10)
	_F(ci, _rr(-0.06, -0.72, 0.06, -0.68, 0.02), Color("#f6f4ef"))
	for cx: float in [-0.21, -0.07, 0.07, 0.21]:
		_S(ci, _rr(cx - 0.025, -0.63, cx + 0.025, -0.58, 0.008), Color("#d5dbe2"), 0.08)
		_S(ci, _rr(cx - 0.062, -0.59, cx + 0.062, -0.05, 0.015), Color("#2a2d34"), 0.12)
		_S(ci, _rr(cx - 0.062, -0.59, cx + 0.062, -0.45, 0.0), Color("#f39c12"), 0.10)
		_seg(ci, Vector2(cx - 0.025, -0.52), Vector2(cx + 0.025, -0.52), Color.WHITE, 0.014)
		_seg(ci, Vector2(cx, -0.545), Vector2(cx, -0.495), Color.WHITE, 0.014)
		_hl(ci, PackedVector2Array([Vector2(cx - 0.035, -0.42), Vector2(cx - 0.035, -0.10)]), 0.016, 0.35)


# ---------- troisième fournée : encore des produits originaux ----------

## courbe lissée passant par les points (Catmull-Rom), pour les tracés épais (bretzel, crevettes)
static func _smooth_pts(pts: Array, n := 6) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, pts.size() - 1)]
		for k in n:
			var t := float(k) / float(n)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(pts[pts.size() - 1])
	return out


## un tracé épais (avec contour) le long d'une courbe
## un tracé épais (avec contour) le long d'une courbe : un ruban en polygone (net à toutes les tailles)
static func _rope(ci: CanvasItem, pts: PackedVector2Array, w: float, col: Color) -> void:
	var lft := PackedVector2Array()
	var rgt := PackedVector2Array()
	for i in pts.size():
		var a: Vector2 = pts[maxi(i - 1, 0)]
		var b: Vector2 = pts[mini(i + 1, pts.size() - 1)]
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x) * w * 0.5
		lft.append(pts[i] + n)
		rgt.append(pts[i] - n)
	var poly := lft.duplicate()
	var e: Vector2 = pts[pts.size() - 1]
	var de: Vector2 = (e - pts[pts.size() - 2]).normalized()
	for k in range(1, 6):  # bout arrondi
		var a := PI * float(k) / 6.0
		poly.append(e + (Vector2(-de.y, de.x) * cos(a) + de * sin(a)) * w * 0.5)
	for i in range(rgt.size() - 1, -1, -1):
		poly.append(rgt[i])
	var s0: Vector2 = pts[0]
	var d0: Vector2 = (pts[1] - s0).normalized()
	for k in range(1, 6):
		var a := PI * float(k) / 6.0
		poly.append(s0 + (Vector2(d0.y, -d0.x) * cos(a) - d0 * sin(a)) * w * 0.5)
	_S(ci, poly, col, 0.12)
	var hl := PackedVector2Array()
	for i in pts.size():
		hl.append(pts[i].lerp(lft[i], 0.5))
	_hl(ci, hl, w * 0.18, 0.35)


# ---------- fruits ----------

static func _pear_pts(c: Vector2, r: float, ang: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 44:
		var a := TAU * float(i) / 44.0
		var v := Vector2(cos(a), sin(a))
		var up := BipView.sm(clampf((-v.y + 0.15) / 1.15, 0.0, 1.0))
		var y := v.y * (1.0 + 0.95 * up) if v.y < 0.0 else v.y
		p.append(c + Vector2(v.x * (1.0 - 0.50 * up), y).rotated(ang) * r)
	return p


static func _pear(ci: CanvasItem, c: Vector2, r: float, ang: float, col: Color) -> void:
	var top := c + Vector2(0, -1.92).rotated(ang) * r
	_stick(ci, top + Vector2(0, 0.02).rotated(ang), top + Vector2(0.03, -0.11).rotated(ang), 0.024, Color("#6b4a22"))
	_S(ci, _pear_pts(c, r, ang), col, 0.12)
	_F(ci, _el(c.x + r * 0.35, c.y - r * 0.15, r * 0.34, r * 0.30, ang, 20), Color(0.95, 0.45, 0.30, 0.22))
	for d: Vector2 in [Vector2(-0.4, 0.2), Vector2(0.3, -0.5), Vector2(0.1, 0.5), Vector2(-0.2, -1.1), Vector2(0.45, 0.25)]:
		_dot(ci, c + (d * r).rotated(ang), r * 0.035, Color(0.45, 0.35, 0.15, 0.6))
	_hl(ci, PackedVector2Array([c + Vector2(-0.55, -0.1).rotated(ang) * r, c + Vector2(-0.40, -0.9).rotated(ang) * r]), r * 0.13, 0.5)


static func _poires(ci: CanvasItem) -> void:
	_pear(ci, Vector2(0.14, -0.17), 0.17, 0.30, Color("#c6d24a"))
	_pear(ci, Vector2(-0.12, -0.17), 0.17, -0.12, Color("#dccf4a"))


static func _cerises(ci: CanvasItem) -> void:
	var j := Vector2(0.06, -0.74)
	var cs := [[Vector2(0.02, -0.31), 0.12, Vector2(-0.02, 0.0)], [Vector2(-0.16, -0.14), 0.13, Vector2(-0.10, 0.0)], [Vector2(0.16, -0.13), 0.13, Vector2(0.10, 0.0)]]
	for e in cs:
		var c: Vector2 = e[0]
		var tp: Vector2 = c + Vector2(0, -float(e[1]) * 0.85)
		var mid: Vector2 = j.lerp(tp, 0.5) + (e[2] as Vector2)
		_rope(ci, _smooth_pts([j, mid, tp], 6), 0.022, Color("#7d8a35"))
	_leaf(ci, j + Vector2(0.0, 0.01), j + Vector2(0.24, -0.04), 0.06, Color("#4caf50"))
	for e in cs:
		var c: Vector2 = e[0]
		var r := float(e[1])
		_S(ci, _ruf(c.x, c.y, r * 1.04, r * 0.95, 0.04, 2, PI * 0.5), Color("#c8102e"), 0.16)
		_L(ci, _arc(c.x, c.y - r * 0.72, r * 0.22, r * 0.10, 0.0, PI, 6), Color(0.3, 0.0, 0.05, 0.6), maxf(W, 0.012))
		_dot(ci, c + Vector2(-r * 0.38, -r * 0.32), r * 0.20, Color(1, 1, 1, 0.75))


static func _husk(ci: CanvasItem, c: Vector2, r: float, ang: float) -> void:
	var p := PackedVector2Array()
	for i in 40:
		var a := TAU * float(i) / 40.0
		var k := 1.0 + 0.26 * pow(absf(sin(a)), 10.0)  # pointu en haut et en bas
		p.append(c + Vector2(cos(a) * r * 0.78, sin(a) * r * 1.05 * k).rotated(ang))
	_F(ci, _el(c.x, c.y + r * 0.10, r * 0.46, r * 0.46, 0.0, 20), Color(1.0, 0.60, 0.12, 0.55))
	_fill(ci, p, Color(0.95, 0.80, 0.52, 0.80), Color(0.82, 0.62, 0.34, 0.80))
	_F(ci, _el(c.x, c.y + r * 0.12, r * 0.42, r * 0.42, 0.0, 20), Color(1.0, 0.58, 0.10, 0.45))
	for f: float in [-0.55, 0.0, 0.55]:
		var rib := PackedVector2Array()
		for i in 9:
			var t := float(i) / 8.0
			var y := lerpf(-1.25, 1.25, t)
			rib.append(c + Vector2(f * r * 0.78 * sqrt(maxf(0.0, 1.0 - pow(y / 1.3, 2.0))), y * r).rotated(ang))
		_L(ci, rib, Color(0.65, 0.48, 0.22, 0.6), maxf(W * 0.8, 0.012))
	_O(ci, p)
	_stick(ci, c + Vector2(0, -r * 1.28).rotated(ang), c + Vector2(0.02, -r * 1.55).rotated(ang), 0.02, Color("#8a7a3a"))


static func _physalis(ci: CanvasItem) -> void:
	_husk(ci, Vector2(0.15, -0.17), 0.155, 0.35)
	_husk(ci, Vector2(-0.12, -0.18), 0.165, -0.25)


static func _rambutan(ci: CanvasItem, c: Vector2, r: float) -> void:
	for i in 26:  # les poils, recourbés, au bout vert
		var a := TAU * float(i) / 26.0 + 0.1
		var v := Vector2(cos(a), sin(a))
		var n := Vector2(-v.y, v.x)
		var hair := PackedVector2Array([c + v * r * 0.92, c + v * r * 1.18 + n * r * 0.06, c + v * r * 1.36 + n * r * 0.16])
		_L(ci, hair, OUTL, maxf(W * 1.6, r * 0.11))
		_L(ci, hair, Color("#d93a3a"), maxf(W * 0.8, r * 0.06))
		_dot(ci, hair[2], r * 0.045, Color("#9ac43a"))
	_S(ci, _el(c.x, c.y, r, r * 0.94, 0.0, 28), Color("#d42a3a"), 0.12)
	for i in 9:
		var a := float(i) * 2.4
		var q := c + Vector2(cos(a) * r * 0.55 * float(i % 3 + 1) / 3.0, sin(a) * r * 0.5 * float(i % 3 + 1) / 3.0)
		_seg(ci, q, q + Vector2(cos(a + 0.8), sin(a + 0.8)) * r * 0.18, Color(0.55, 0.05, 0.1, 0.7), maxf(W * 0.8, r * 0.04))
	_dot(ci, c + Vector2(-r * 0.36, -r * 0.34), r * 0.16, Color(1, 1, 1, 0.55))


static func _ramboutans(ci: CanvasItem) -> void:
	_rambutan(ci, Vector2(0.02, -0.38), 0.115)
	_rambutan(ci, Vector2(-0.16, -0.17), 0.125)
	_rambutan(ci, Vector2(0.17, -0.16), 0.125)


static func _melon(ci: CanvasItem) -> void:
	var c := Vector2(0.0, -0.27)
	var rx := 0.31
	var ry := 0.27
	_stick(ci, Vector2(0.0, -0.53), Vector2(0.03, -0.60), 0.035, Color("#8a6a2a"))
	_S(ci, _el(c.x, c.y, rx, ry, 0.0, 40), Color("#d4c27e"), 0.12)
	for i in range(-6, 7):  # le filet
		for d: Vector2 in [Vector2(0.75, 1.0), Vector2(-0.75, 1.0)]:
			var ch := _chord(c, rx - 0.01, ry - 0.01, Vector2(float(i) * 0.06, c.y), d.normalized())
			if ch.size() == 2:
				_seg(ci, ch[0], ch[1], Color(0.96, 0.92, 0.78, 0.85), maxf(W * 0.8, 0.012))
	for k in range(-3, 4):  # les côtes
		var x0 := float(k) * 0.085
		var st := PackedVector2Array()
		for i in 15:
			var v := lerpf(-0.94, 0.94, float(i) / 14.0)
			st.append(Vector2(c.x + x0 * sqrt(1.0 - v * v), c.y + v * ry))
		_L(ci, st, Color("#8f9d55"), 0.022)
	_O(ci, _el(c.x, c.y, rx, ry, 0.0, 40))
	_hl(ci, _arc(c.x, c.y, rx * 0.72, ry * 0.68, PI * 1.12, PI * 1.40, 6), 0.035, 0.35)


# ---------- légumes ----------

static func _pepper(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var p := PackedVector2Array()
	for i in 48:
		var a := TAU * float(i) / 48.0
		var v := Vector2(cos(a), sin(a))
		var f := 1.0 + 0.10 * cos(3.0 * (a - PI * 0.5)) * pow(maxf(0.0, v.y), 0.6) + 0.07 * maxf(0.0, -v.y)
		p.append(c + Vector2(v.x * rx * f, v.y * ry * f))
	_S(ci, p, col, 0.16)
	for sx: float in [-0.35, 0.35]:
		_L(ci, PackedVector2Array([c + Vector2(sx * rx * 0.7, -ry * 0.7), c + Vector2(sx * rx, 0.0), c + Vector2(sx * rx * 0.6, ry * 0.85)]), Color(col.darkened(0.3), 0.6), maxf(W, 0.016))
	_hl(ci, _arc(c.x, c.y, rx * 0.6, ry * 0.6, PI * 1.12, PI * 1.45, 6), rx * 0.18, 0.5)
	var top := c + Vector2(0, -ry * 0.98)
	_S(ci, _star(top, rx * 0.42, rx * 0.20, 5, 0.45), Color("#3d8b37"), 0.08)
	_stick(ci, top + Vector2(0, -0.005), top + Vector2(0.025, -0.07), 0.03, Color("#4a8a35"))


static func _poivrons(ci: CanvasItem) -> void:
	_pepper(ci, Vector2(0.01, -0.37), 0.14, 0.16, Color("#3a9a3a"))
	_pepper(ci, Vector2(-0.18, -0.18), 0.155, 0.175, Color("#d9232e"))
	_pepper(ci, Vector2(0.19, -0.18), 0.155, 0.175, Color("#f6c21a"))


static func _poireaux(ci: CanvasItem) -> void:
	# un seul poireau, couché en biais ; les feuilles larges et plates, coupées net au bout (comme en magasin)
	_push(ci, Vector2(0.0, -0.27), -0.24)
	var dk := Color("#2f6e3a")
	var md := Color("#3f8a46")
	var leaves := [
		[Vector2(-0.02, -0.068), Vector2(-0.02, -0.02), Vector2(0.44, -0.095), Vector2(0.43, -0.185), dk],
		[Vector2(-0.02, 0.02), Vector2(-0.02, 0.068), Vector2(0.42, 0.175), Vector2(0.44, 0.09), dk],
		[Vector2(-0.02, -0.045), Vector2(-0.02, 0.045), Vector2(0.50, 0.045), Vector2(0.49, -0.05), md]]
	for lf in leaves:
		var a: Vector2 = lf[0]
		var b: Vector2 = lf[1]
		var c: Vector2 = lf[2]
		var d: Vector2 = lf[3]
		var p := PackedVector2Array()
		for i in 7:  # le bord du haut, un peu bombé
			var t := float(i) / 6.0
			p.append(a.lerp(d, t) + Vector2(0, -0.012 * sin(PI * t)))
		p.append(d.lerp(c, 0.5) + Vector2(-0.012, 0))  # coupé net, à peine en V
		for i in 7:
			var t := 1.0 - float(i) / 6.0
			p.append(b.lerp(c, t) + Vector2(0, 0.012 * sin(PI * t)))
		_S(ci, p, lf[4], 0.10)
		_seg(ci, a.lerp(b, 0.5) + Vector2(0.06, 0), d.lerp(c, 0.5) + Vector2(-0.03, 0), Color(0.75, 0.9, 0.6, 0.45), maxf(W * 0.8, 0.012))
	var shaft := PackedVector2Array()
	shaft.append_array(_arc(-0.40, 0.0, 0.07, 0.078, PI * 0.5, PI * 1.5, 10))  # le bout arrondi, côté racines
	shaft.append(Vector2(0.02, -0.07))
	shaft.append(Vector2(0.02, 0.07))
	_G(ci, shaft, Color("#fbfcf4"), Color("#dfe6cf"))
	_F(ci, PackedVector2Array([Vector2(-0.16, -0.071), Vector2(0.02, -0.07), Vector2(0.02, 0.07), Vector2(-0.16, 0.071)]), Color(0.72, 0.86, 0.48, 0.75))
	_F(ci, PackedVector2Array([Vector2(-0.24, -0.072), Vector2(-0.16, -0.071), Vector2(-0.16, 0.071), Vector2(-0.24, 0.072)]), Color(0.80, 0.90, 0.60, 0.35))
	_O(ci, shaft)
	_hl(ci, PackedVector2Array([Vector2(-0.38, -0.035), Vector2(-0.02, -0.04)]), 0.018, 0.7)
	for k in 7:  # les racines, coupées court
		var a := (float(k) - 3.0) * 0.28
		_seg(ci, Vector2(-0.465, 0.0) + Vector2(0, (float(k) - 3.0) * 0.012), Vector2(-0.465, 0.0) + Vector2(-cos(a), sin(a)) * 0.05, Color("#cdbf9a"), maxf(W, 0.012))
	_pop(ci)


static func _mais(ci: CanvasItem) -> void:
	_push(ci, Vector2(0.02, 0.0), 0.22)
	for sx: float in [-1.0, 1.0]:  # feuilles du fond
		_S(ci, PackedVector2Array([Vector2(sx * 0.02, 0.0), Vector2(sx * 0.17, -0.30), Vector2(sx * 0.15, -0.70), Vector2(sx * 0.06, -0.40)]), Color("#5aa84a"), 0.10)
	var cob := PackedVector2Array([Vector2(-0.10, -0.04)])
	for i in 9:
		var t := float(i) / 8.0
		cob.append(Vector2(-lerpf(0.10, 0.07, t), lerpf(-0.04, -0.70, t)))
	cob.append_array(_arc(0.0, -0.70, 0.07, 0.08, PI, TAU, 8))
	for i in range(8, -1, -1):
		var t := float(i) / 8.0
		cob.append(Vector2(lerpf(0.10, 0.07, t), lerpf(-0.04, -0.70, t)))
	_S(ci, cob, Color("#f7c935"), 0.10)
	for row in 11:
		var y := -0.09 - 0.058 * float(row)
		var half := lerpf(0.09, 0.065, float(row) / 10.0)
		for col in 4:
			var x := lerpf(-half * 0.75, half * 0.75, float(col) / 3.0) + (0.012 if row % 2 else 0.0)
			_F(ci, _el(x, y, 0.02, 0.024, 0.0, 10), Color("#ffdf6a"))
			BipView.loop(ci, _el(x, y, 0.02, 0.024, 0.0, 10), Color(0.75, 0.52, 0.08, 0.7), maxf(W * 0.6, 0.008))
	for k in 4:  # les barbes
		var x0 := -0.03 + 0.02 * float(k)
		_L(ci, PackedVector2Array([Vector2(x0, -0.76), Vector2(x0 + 0.03, -0.84), Vector2(x0 - 0.01, -0.90)]), Color("#a8743c"), maxf(W, 0.012))
	for sx: float in [-1.0, 1.0]:  # feuilles de devant, qui enveloppent le bas de l'épi
		_S(ci, PackedVector2Array([Vector2(sx * 0.13, -0.02), Vector2(sx * 0.03, 0.0), Vector2(sx * 0.02, -0.20), Vector2(sx * 0.10, -0.50), Vector2(sx * 0.12, -0.25)]), Color("#6fbf52"), 0.12)
	_pop(ci)


static func _choux_bruxelles(ci: CanvasItem) -> void:
	# un filet de choux de Bruxelles, fermé en haut par une agrafe et une étiquette
	var c := Vector2(0.0, -0.25)
	var rows := [[-0.095, 4, 0.0], [-0.20, 4, 0.04], [-0.305, 3, 0.0], [-0.405, 2, 0.0]]
	var bag := PackedVector2Array()
	for i in 41:  # le contour du filet : rond en bas, qui se resserre vers le haut
		var a := PI * 0.5 + TAU * float(i) / 40.0
		var v := Vector2(cos(a), sin(a))
		var k := 1.0 - 0.45 * BipView.sm(clampf(-v.y - 0.2, 0.0, 1.0))
		bag.append(c + Vector2(v.x * 0.27 * k, v.y * 0.25 - 0.10 * maxf(0.0, -v.y)))
	_F(ci, bag, Color(0.25, 0.45, 0.15, 0.25))
	for rw in rows:  # du fond vers l'avant (les rangées du bas sont devant)
		pass
	for ri in range(rows.size() - 1, -1, -1):
		var rw: Array = rows[ri]
		var n: int = rw[1]
		for k in n:
			var x := (float(k) - float(n - 1) * 0.5) * 0.115 + float(rw[2])
			_sprout(ci, Vector2(x, float(rw[0])), 0.066, float(k + ri * 3))
	_sprout(ci, Vector2(0.0, -0.49), 0.058, 9.0)
	var net := Color(0.20, 0.42, 0.14, 0.85)
	for i in range(-6, 7):  # les mailles du filet
		for d: Vector2 in [Vector2(0.6, 1.0), Vector2(-0.6, 1.0)]:
			var ch := _chord(Vector2(0.0, -0.23), 0.265, 0.235, Vector2(float(i) * 0.075, -0.23), d.normalized())
			if ch.size() == 2:
				_seg(ci, ch[0], ch[1], net, maxf(W * 0.8, 0.011))
	for sx: float in [-1.0, -0.4, 0.4, 1.0]:  # le filet ramassé vers l'agrafe
		_seg(ci, Vector2(sx * 0.16, -0.44), Vector2(sx * 0.02, -0.60), net, maxf(W * 0.8, 0.011))
	_L(ci, bag, net, maxf(W, 0.014))
	_S(ci, _rr(-0.045, -0.63, 0.045, -0.585, 0.01), Color("#b9c0ca"), 0.10)  # l'agrafe
	_S(ci, PackedVector2Array([Vector2(-0.10, -0.70), Vector2(0.10, -0.70), Vector2(0.10, -0.625), Vector2(-0.10, -0.625)]), Color("#f6f1e2"), 0.04)  # l'étiquette
	_seg(ci, Vector2(-0.10, -0.68), Vector2(0.10, -0.68), Color("#c9302c"), 0.016)
	_sprout(ci, Vector2(0.0, -0.652), 0.017, 0.0)


static func _gingembre(ci: CanvasItem) -> void:
	var knobs := [[-0.04, -0.12, 0.22, 0.10, 0.10], [0.21, -0.17, 0.13, 0.075, -0.6], [-0.25, -0.17, 0.12, 0.075, 0.7], [0.04, -0.24, 0.085, 0.07, -1.2], [0.31, -0.08, 0.09, 0.055, 0.3]]
	for k in knobs:
		_F(ci, _el(k[0], k[1], float(k[2]) + W, float(k[3]) + W, k[4], 24), OUTL)
	for k in knobs:
		_fill(ci, _el(k[0], k[1], k[2], k[3], k[4], 24), Color("#e3c08a"), Color("#c49a5e"))
		for t: float in [-0.5, 0.0, 0.5]:  # les anneaux
			var c := Vector2(k[0], k[1]) + Vector2(t * float(k[2]), 0.0).rotated(float(k[4]))
			var n := Vector2(0.0, float(k[3]) * 0.8).rotated(float(k[4]))
			_seg(ci, c - n, c + n, Color(0.55, 0.38, 0.18, 0.5), maxf(W * 0.7, 0.01))
	_hl(ci, PackedVector2Array([Vector2(-0.18, -0.18), Vector2(0.06, -0.20)]), 0.025, 0.4)


# ---------- crèmerie ----------

static func _creme(ci: CanvasItem) -> void:
	_G(ci, PackedVector2Array([Vector2(-0.25, -0.44), Vector2(0.25, -0.44), Vector2(0.20, 0.0), Vector2(-0.20, 0.0)]), Color("#ffffff"), Color("#dfe5ed"))
	_S(ci, PackedVector2Array([Vector2(-0.24, -0.33), Vector2(0.24, -0.33), Vector2(0.225, -0.13), Vector2(-0.225, -0.13)]), Color("#2f6fc0"), 0.08)
	var sw := PackedVector2Array()
	for i in 16:
		var t := float(i) / 15.0
		sw.append(Vector2(-0.09 + 0.18 * t, -0.21 - 0.05 * sin(t * PI * 2.0) - 0.03 * t))
	_L(ci, sw, Color.WHITE, 0.035)
	_S(ci, _rr(-0.275, -0.49, 0.275, -0.425, 0.02), Color("#eef1f5"), 0.08)
	_seg(ci, Vector2(-0.25, -0.47), Vector2(0.25, -0.47), Color("#c9302c"), 0.014)
	_hl(ci, PackedVector2Array([Vector2(-0.19, -0.42), Vector2(-0.17, -0.36)]), 0.025, 0.8)


static func _oeufs_caille(ci: CanvasItem) -> void:
	# une petite boîte en plastique transparent : une seule coque pour toute la boîte, qui épouse la forme
	# des œufs (deux rangées de cinq), posée sur un rebord plat
	var xs := []
	for i in 5:
		xs.append(-0.18 + 0.09 * float(i))
	var edge := Color(0.55, 0.64, 0.74, 0.9)  # le plastique : des traits fins et clairs, pas le contour noir
	var thin := maxf(W * 0.45, 0.006)
	_F(ci, _rr(-0.235, -0.10, 0.235, -0.02, 0.015), Color(0.90, 0.94, 0.97, 0.9))  # le fond de la boîte
	for row in 2:
		for i in 5:
			var ry := 0.042 if row == 0 else 0.046
			_quail_egg(ci, Vector2(float(xs[i]), -0.155 + 0.065 * float(row)), ry * 0.76, ry, i + row * 5)
	# la coque : des bosses sur les œufs du fond, d'un seul tenant
	var lid := PackedVector2Array([Vector2(-0.232, -0.02), Vector2(-0.232, -0.150), Vector2(-0.229, -0.164)])
	for k in 41:  # (de creux en creux : les bouts de la coque sont arrondis, pas pointus)
		var x := lerpf(-0.225, 0.225, float(k) / 40.0)
		var f := absf(cos(PI * (x + 0.18) / 0.09))
		lid.append(Vector2(x, -0.168 - 0.036 * pow(f, 0.8)))
	lid.append(Vector2(0.229, -0.164))
	lid.append(Vector2(0.232, -0.150))
	lid.append(Vector2(0.232, -0.02))
	_F(ci, lid, Color(0.88, 0.94, 1.0, 0.22))
	for i in 5:  # les bosses des œufs de devant, à peine marquées
		_L(ci, _arc(float(xs[i]), -0.089, 0.038, 0.052, PI * 1.08, PI * 1.92, 8), Color(1, 1, 1, 0.6), thin)
	_loop(ci, lid, edge, thin)
	var top := PackedVector2Array()  # le reflet, sur les bosses du haut
	for k in 21:
		var x := lerpf(-0.21, 0.21, float(k) / 20.0)
		var f := absf(cos(PI * (x + 0.18) / 0.09))
		top.append(Vector2(x - 0.006, -0.168 - 0.036 * pow(f, 0.8) + 0.009))
	_L(ci, top, Color(1, 1, 1, 0.75), thin)
	var rim := _rr(-0.248, -0.02, 0.248, 0.0, 0.006)  # le rebord plat, mince
	_F(ci, rim, Color(0.86, 0.91, 0.95, 0.95))
	_loop(ci, rim, edge, thin)


# ---------- boulangerie, pâtisserie ----------

static func _canele(ci: CanvasItem, c: Vector2, r: float) -> void:
	# plus haut que large : un peu plus large en bas, cannelé, le dessus caramélisé presque noir
	var h := r * 2.15
	var rt := r * 0.84
	var body := PackedVector2Array()
	for i in 13:  # le bas, festonné par les cannelures
		var t := float(i) / 12.0
		body.append(Vector2(c.x - r + 2.0 * r * t, c.y + 0.010 * absf(sin(t * PI * 5.0))))
	body.append(Vector2(c.x + rt, c.y - h))
	body.append_array(_arc(c.x, c.y - h, rt, r * 0.24, 0.0, -PI, 12).slice(1, 12))
	body.append(Vector2(c.x - rt, c.y - h))
	_G(ci, body, Color("#8f4216"), Color("#4e1f08"))
	for k in 9:  # les cannelures
		var t := (float(k) + 0.5) / 9.0
		var xb := c.x - r + 2.0 * r * t
		var xt := c.x - rt + 2.0 * rt * t
		var shade := 0.5 + 0.4 * sin(t * PI)
		_seg(ci, Vector2(xb, c.y - 0.008), Vector2(xt, c.y - h + 0.012), Color(0.22, 0.07, 0.02, 0.65 * shade), maxf(W * 0.8, r * 0.055))
		if k % 2 == 0:
			_seg(ci, Vector2(xb + r * 0.07, c.y - 0.02), Vector2(xt + rt * 0.07, c.y - h + 0.02), Color(0.78, 0.40, 0.16, 0.35 * shade), maxf(W * 0.6, r * 0.03))
	_S(ci, _ruf(c.x, c.y - h, rt, r * 0.24, 0.12, 9, 0.0, 36), Color("#3a1606"), 0.12)  # le dessus
	_F(ci, _el(c.x, c.y - h + r * 0.02, rt * 0.55, r * 0.11, 0.0, 16), Color("#5c260b"))
	_hl(ci, PackedVector2Array([Vector2(c.x - r * 0.70, c.y - h * 0.86), Vector2(c.x - r * 0.80, c.y - h * 0.15)]), r * 0.09, 0.35)


static func _caneles(ci: CanvasItem) -> void:
	_canele(ci, Vector2(0.02, -0.11), 0.115)
	_canele(ci, Vector2(-0.15, 0.0), 0.125)
	_canele(ci, Vector2(0.18, 0.0), 0.125)


static func _bretzel(ci: CanvasItem) -> void:
	# un U dont les deux bouts sont croisés deux fois (la torsade, au milieu) puis rabattus sur le bas du U
	# (le « ventre », plus épais, fendu) : deux grands trous en haut, un petit en bas.
	var ctrl := [Vector2(-0.15, -0.095), Vector2(-0.10, -0.17), Vector2(0.0, -0.27), Vector2(0.065, -0.34), Vector2(0.0, -0.415),
		Vector2(-0.06, -0.48), Vector2(-0.14, -0.565), Vector2(-0.25, -0.59), Vector2(-0.345, -0.53), Vector2(-0.38, -0.41),
		Vector2(-0.355, -0.27), Vector2(-0.29, -0.15), Vector2(-0.16, -0.075), Vector2(0.0, -0.055), Vector2(0.16, -0.075),
		Vector2(0.29, -0.15), Vector2(0.355, -0.27), Vector2(0.38, -0.41), Vector2(0.345, -0.53), Vector2(0.25, -0.59),
		Vector2(0.14, -0.565), Vector2(0.06, -0.48), Vector2(0.0, -0.415), Vector2(-0.065, -0.34), Vector2(0.0, -0.27),
		Vector2(0.10, -0.17), Vector2(0.15, -0.095)]
	var cw := [0.062, 0.07, 0.074, 0.074, 0.074, 0.074, 0.076, 0.078, 0.08, 0.088, 0.10, 0.115, 0.128, 0.134, 0.128,
		0.115, 0.10, 0.088, 0.08, 0.078, 0.076, 0.074, 0.074, 0.074, 0.074, 0.07, 0.062]
	var N := 5
	var pts := _smooth_pts(ctrl, N)
	var ws := PackedFloat32Array()
	for i in pts.size():
		var f := float(i) / float(N)
		var k := mini(int(f), cw.size() - 2)
		ws.append(lerpf(cw[k], cw[k + 1], f - float(k)))
	var col := Color("#a2541c")
	var last := pts.size() - 1
	_tube(ci, pts, ws, col, 0, last, true, true)
	# le ventre fendu : la mie claire qui apparaît
	var crack := PackedVector2Array()
	for i in range(11 * N, 15 * N + 1):
		crack.append(pts[i] + Vector2(0, -ws[i] * 0.08))
	_L(ci, crack, Color("#e9c48a"), 0.024)
	_L(ci, crack.slice(2, crack.size() - 2), Color("#f6dfb4"), 0.010)
	# la torsade : en bas (deuxième croisement), c'est le bras gauche qui passe dessus ; on redessine aussi son bout,
	# rabattu sur le ventre
	_tube(ci, pts, ws, col, 0, int(2.7 * float(N)), true, false)
	_hl(ci, pts.slice(6 * N, 10 * N), 0.018, 0.35)
	_hl(ci, pts.slice(16 * N, 20 * N), 0.018, 0.35)
	# le gros sel, sur le dessus du boudin (pas sur les croisements)
	for k in 10:
		var f: float = [1.4, 6.0, 7.6, 9.2, 11.6, 13.0, 14.6, 17.0, 18.6, 20.2][k]
		var i := int(f * float(N))
		var d := (pts[mini(i + 1, last)] - pts[maxi(i - 1, 0)]).normalized()
		var nup := Vector2(-d.y, d.x)
		if nup.y > 0.0:
			nup = -nup
		var q: Vector2 = pts[i] + nup * ws[i] * 0.22
		var r := 0.008 + 0.003 * float(k % 3)
		_F(ci, _rot(PackedVector2Array([q + Vector2(-r, -r * 0.7), q + Vector2(r * 0.8, -r), q + Vector2(r, r * 0.6), q + Vector2(-r * 0.7, r)]), q, float(k) * 1.3), Color(1, 1, 1, 0.95))


static func _pain_epices(ci: CanvasItem) -> void:
	var loaf := PackedVector2Array([Vector2(-0.36, 0.0), Vector2(0.36, 0.0), Vector2(0.36, -0.22)])
	loaf.append_array(_arc(0.0, -0.22, 0.36, 0.09, 0.0, -PI, 16).slice(1, 16))
	loaf.append(Vector2(-0.36, -0.22))
	_G(ci, loaf, Color("#a8662a"), Color("#7a4418"))
	_F(ci, _arc(0.0, -0.22, 0.34, 0.08, PI, TAU, 16), Color("#6a3812"))
	_S(ci, _rr(-0.10, -0.31, 0.10, 0.0, 0.0), Color("#c9302c"), 0.08)
	_S(ci, _star(Vector2(0.0, -0.15), 0.06, 0.025, 8), Color("#e8b33c"), 0.05)
	_F(ci, loaf, Color(0.92, 0.96, 1.0, 0.16))  # le film
	_hl(ci, PackedVector2Array([Vector2(-0.30, -0.25), Vector2(-0.16, -0.29)]), 0.02, 0.8)
	_hl(ci, PackedVector2Array([Vector2(0.20, -0.20), Vector2(0.30, -0.08)]), 0.02, 0.6)
	for sx: float in [-1.0, 1.0]:  # les bouts du film, pincés
		_S(ci, PackedVector2Array([Vector2(sx * 0.36, -0.20), Vector2(sx * 0.42, -0.24), Vector2(sx * 0.42, -0.02), Vector2(sx * 0.36, -0.04)]), Color(0.92, 0.95, 1.0, 0.55), 0.0)


# ---------- boucherie, poissonnerie, traiteur ----------

static func _pincer(ci: CanvasItem, base: Vector2, tip: Vector2, w: float, col: Color) -> void:
	var d := (tip - base).normalized()
	var n := Vector2(-d.y, d.x)
	var L := (tip - base).length()
	var palm := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		palm.append(base + d * L * 0.40 + d * cos(a) * L * 0.40 + n * sin(a) * w)
	_S(ci, palm, col, 0.14)
	_S(ci, PackedVector2Array([base + d * L * 0.62 + n * w * 0.7, tip + n * w * 0.25, base + d * L * 0.78 + n * w * 0.05]), col, 0.12)
	_S(ci, PackedVector2Array([base + d * L * 0.62 - n * w * 0.6, tip - n * w * 0.35, base + d * L * 0.80 - n * w * 0.05]), col.darkened(0.08), 0.12)
	for k in 3:
		_dot(ci, base + d * L * (0.25 + 0.12 * float(k)) + n * w * 0.3, w * 0.12, Color(1, 0.8, 0.7, 0.6))


static func _homard(ci: CanvasItem) -> void:
	# de profil, cuit (rouge), une seule pince, tendue vers l'avant ; la queue un peu repliée en éventail
	var red := Color("#d9381e")
	var dk := red.darkened(0.18)
	for k in 2:  # les antennes, qui repartent vers l'arrière
		var an := _smooth_pts([Vector2(-0.235, -0.225), Vector2(-0.22, -0.34 - 0.04 * float(k)), Vector2(0.02, -0.48 - 0.05 * float(k)), Vector2(0.30, -0.47 - 0.07 * float(k)), Vector2(0.44, -0.40 - 0.08 * float(k))], 6)
		_thin(ci, an, 0.022, OUTL)
		_thin(ci, an, 0.011, red if k == 0 else dk)
	for k in 4:  # les pattes, articulées
		var x := -0.11 + 0.06 * float(k)
		var leg := PackedVector2Array([Vector2(x, -0.13), Vector2(x - 0.035, -0.07), Vector2(x - 0.015, 0.0)])
		_L(ci, leg, OUTL, 0.03)
		_L(ci, leg, dk if k % 2 else red, 0.016)
	var segs := [[0.10, -0.205, 0.060, 0.092], [0.165, -0.20, 0.056, 0.086], [0.225, -0.19, 0.052, 0.078], [0.28, -0.175, 0.048, 0.070], [0.325, -0.155, 0.044, 0.062]]
	# l'éventail de la queue
	var fc := Vector2(0.37, -0.13)
	for a: float in [0.35, 0.85, 1.35]:
		var tip := fc + Vector2(cos(a), sin(a)) * 0.11
		var nn := Vector2(-sin(a), cos(a)) * 0.035
		_S(ci, PackedVector2Array([fc + nn * 0.4, tip + nn, tip + (tip - fc).normalized() * 0.012, tip - nn, fc - nn * 0.4]), red.lightened(0.04), 0.12)
	for k in range(segs.size() - 1, -1, -1):  # la queue, de l'arrière vers l'avant
		var s: Array = segs[k]
		var c := Vector2(s[0], s[1])
		var p := PackedVector2Array()
		p.append_array(_arc(c.x, c.y, float(s[2]), float(s[3]), PI, TAU, 10))  # le dos, bombé
		p.append(Vector2(c.x + float(s[2]), c.y + float(s[3]) * 0.55))
		p.append(Vector2(c.x - float(s[2]), c.y + float(s[3]) * 0.60))
		_S(ci, p, red if k % 2 == 0 else red.lightened(0.05), 0.14)
		_dot(ci, c + Vector2(0.0, -float(s[3]) * 0.5), 0.011, Color(1, 0.78, 0.68, 0.75))
	var cara := PackedVector2Array()  # la carapace, qui finit en pointe vers l'avant (le rostre)
	for i in 25:
		var a := PI + 0.30 + (TAU - 0.60) * float(i) / 24.0
		cara.append(Vector2(-0.04, -0.20) + Vector2(cos(a) * 0.155, sin(a) * 0.095))
	cara.append(Vector2(-0.275, -0.215))
	_S(ci, cara, red, 0.14)
	_L(ci, _arc(-0.05, -0.20, 0.10, 0.065, PI * 1.05, PI * 1.85, 10), Color(0.55, 0.10, 0.05, 0.55), maxf(W, 0.012))  # le sillon
	for d: Vector2 in [Vector2(-0.10, -0.23), Vector2(-0.02, -0.25), Vector2(0.04, -0.22), Vector2(-0.06, -0.16)]:
		_dot(ci, d, 0.012, Color(1, 0.78, 0.68, 0.7))
	_stick(ci, Vector2(-0.18, -0.235), Vector2(-0.205, -0.265), 0.02, dk)  # l'œil, sur son pédoncule, à l'avant
	_dot(ci, Vector2(-0.207, -0.268), 0.017, OUTL)
	_dot(ci, Vector2(-0.212, -0.274), 0.005, Color(1, 1, 1, 0.8))
	# le bras et la pince, devant
	for k in 2:  # les petites antennes de devant
		_thin(ci, PackedVector2Array([Vector2(-0.25, -0.215), Vector2(-0.30, -0.26 - 0.03 * float(k)), Vector2(-0.33, -0.27 - 0.05 * float(k))]), 0.012, dk)
	_stick(ci, Vector2(-0.13, -0.135), Vector2(-0.19, -0.065), 0.05, dk)  # le bras, qui descend vers l'avant
	_stick(ci, Vector2(-0.19, -0.065), Vector2(-0.26, -0.085), 0.055, red)
	_claw_big(ci, Vector2(-0.25, -0.088), Vector2(-1.0, -0.06).normalized(), 0.28, 0.062, red)


static func _caviar(ci: CanvasItem) -> void:
	var side := PackedVector2Array([Vector2(-0.32, -0.20), Vector2(0.32, -0.20)])
	side.append_array(_arc(0.0, -0.06, 0.32, 0.07, 0.0, PI, 20))
	_G(ci, side, Color("#2a3b60"), Color("#141e36"))
	_L(ci, _arc(0.0, -0.075, 0.32, 0.07, 0.05, PI - 0.05, 20), Color("#e2b13c"), 0.02)
	_S(ci, _el(0.0, -0.20, 0.32, 0.08, 0.0, 40), Color("#e2b13c"), 0.10)
	_fill(ci, _el(0.0, -0.20, 0.28, 0.065, 0.0, 40), Color("#24345a"), Color("#16213d"))
	var fish := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		fish.append(Vector2(-0.16 + 0.30 * t, -0.20 - 0.022 * sin(PI * t)))
	for i in range(12, -1, -1):
		var t := float(i) / 12.0
		fish.append(Vector2(-0.16 + 0.30 * t, -0.20 + 0.016 * sin(PI * t)))
	_F(ci, fish, Color("#e2b13c"))
	_F(ci, PackedVector2Array([Vector2(0.13, -0.20), Vector2(0.19, -0.225), Vector2(0.19, -0.175)]), Color("#e2b13c"))
	_hl(ci, _arc(0.0, -0.20, 0.26, 0.055, PI * 1.15, PI * 1.45, 8), 0.012, 0.5)


## une crevette cuite, de profil, en C : un corps épais d'un seul tenant (les anneaux sont juste marqués),
## la tête en haut à gauche (rostre, œil, antennes), la queue repliée en bas avec son éventail.
## c : centre de la courbure, R : rayon moyen, flip : 1 tête à gauche, -1 à droite
static func _shrimp(ci: CanvasItem, c: Vector2, R: float, flip: float) -> void:
	var a0 := deg_to_rad(-160.0)  # la tête
	var a1 := deg_to_rad(115.0)  # le bout de la queue
	var P := func(a: float, rr: float) -> Vector2: return c + Vector2(cos(a) * flip, sin(a)) * rr
	var th := func(a: float) -> float: return R * lerpf(1.0, 0.42, pow(clampf((a - a0) / (a1 - a0), 0.0, 1.0), 1.3))
	var pink := Color("#ff8a63")
	var line := Color(0.78, 0.30, 0.18, 0.85)
	# les antennes, derrière
	var hd: Vector2 = P.call(a0, R + R * 0.25)
	for k in 2:
		var an := _smooth_pts([hd, hd + Vector2((-0.05 - 0.02 * float(k)) * flip, -0.05), hd + Vector2(0.03 * flip, -0.11 - 0.02 * float(k)), hd + Vector2((0.18 + 0.03 * float(k)) * flip, -0.12 + 0.03 * float(k))], 5)
		_thin(ci, an, maxf(W * 1.2, 0.010), Color("#d0502f"))
	# l'éventail de la queue, qui dépasse vers l'extérieur
	var tc: Vector2 = P.call(a1, R)
	var tang := Vector2(-sin(a1) * flip, cos(a1)).normalized()
	for sgn: float in [-0.55, 0.0, 0.55]:
		var d := tang.rotated(sgn * flip)
		var nn := Vector2(-d.y, d.x) * R * 0.20
		var fan := PackedVector2Array([tc + nn * 0.5, tc + d * R * 0.55 + nn, tc + d * R * 0.66, tc + d * R * 0.55 - nn, tc - nn * 0.5])
		_fill(ci, fan, Color("#ff8f6a"), Color("#e2502e"))
		_loop(ci, fan, OUTL, W)
	# le corps, d'un seul tenant
	var body := PackedVector2Array()
	var n := 28
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / float(n))
		body.append(P.call(a, R + float(th.call(a)) * 0.5))
	for i in range(6):  # le bout de la queue, arrondi
		var t := float(i + 1) / 7.0
		var a := a1 + 0.12 * sin(PI * t)
		body.append(P.call(a, R + float(th.call(a1)) * 0.5 * cos(PI * t)))
	for i in range(n, -1, -1):
		var a := lerpf(a0, a1, float(i) / float(n))
		body.append(P.call(a, R - float(th.call(a)) * 0.5))
	_fill(ci, body, pink.lightened(0.10), pink.darkened(0.08))
	# les anneaux, juste marqués
	for k in 6:
		var a := lerpf(deg_to_rad(-75.0), a1 - 0.15, float(k) / 5.0)
		var tt: float = th.call(a)
		_L(ci, PackedVector2Array([P.call(a + 0.05, R - tt * 0.46), P.call(a - 0.03, R), P.call(a + 0.02, R + tt * 0.48)]), line, maxf(W * 0.8, R * 0.05))
	var back := PackedVector2Array()  # le reflet sur le dos
	for i in 12:
		var a := lerpf(deg_to_rad(-110.0), deg_to_rad(40.0), float(i) / 11.0)
		back.append(P.call(a, R + float(th.call(a)) * 0.30))
	_L(ci, back, Color(1, 0.88, 0.80, 0.6), maxf(W * 0.8, R * 0.07))
	_loop(ci, body, OUTL, W)
	# la tête : un peu plus orangée, avec le rostre pointé vers l'avant
	var head := PackedVector2Array()
	var hb := deg_to_rad(-80.0)
	for i in 9:
		var a := lerpf(hb, a0, float(i) / 8.0)
		head.append(P.call(a, R + float(th.call(a)) * 0.56))
	var front: Vector2 = P.call(a0, R + R * 0.18)
	head.append(front + Vector2(-R * 0.70 * flip, -R * 0.20))  # le rostre
	head.append(P.call(a0 - 0.04, R - R * 0.05))
	for i in 9:
		var a := lerpf(a0, hb, float(i) / 8.0)
		head.append(P.call(a, R - float(th.call(a)) * 0.52))
	_fill(ci, head, Color("#ff9d76"), Color("#f06c46"))
	_loop(ci, head, OUTL, W)
	_L(ci, PackedVector2Array([P.call(hb + 0.02, R - float(th.call(hb)) * 0.5), P.call(hb - 0.06, R), P.call(hb + 0.02, R + float(th.call(hb)) * 0.55)]), line, maxf(W * 0.8, R * 0.05))
	for k in 3:  # les petites pattes, sous la tête
		var a := a0 + 0.35 + 0.22 * float(k)
		var base: Vector2 = P.call(a, R - float(th.call(a)) * 0.45)
		_seg(ci, base, base + (c - base).normalized() * R * 0.28 + Vector2(0, R * 0.08), Color("#e8603e"), maxf(W, R * 0.06))
	var eye: Vector2 = P.call(a0 + 0.20, R + R * 0.12)
	_dot(ci, eye, R * 0.12, OUTL)
	_dot(ci, eye + Vector2(-R * 0.035 * flip, -R * 0.035), R * 0.04, Color(1, 1, 1, 0.9))


static func _crevettes(ci: CanvasItem) -> void:
	# une barquette noire sous film, trois crevettes roses bien en vue
	var top := PackedVector2Array([Vector2(-0.42, -0.10), Vector2(0.36, -0.10), Vector2(0.45, -0.20), Vector2(-0.33, -0.20)])
	_S(ci, top, Color("#30343c"), 0.05)
	_shrimp(ci, Vector2(-0.23, -0.245), 0.080, 1.0)
	_shrimp(ci, Vector2(0.03, -0.255), 0.080, 1.0)
	_shrimp(ci, Vector2(0.29, -0.245), 0.080, 1.0)
	_S(ci, _rr(-0.42, -0.10, 0.36, 0.0, 0.0), Color("#24272e"), 0.05)  # le bord de devant
	_S(ci, PackedVector2Array([Vector2(0.36, 0.0), Vector2(0.45, -0.10), Vector2(0.45, -0.20), Vector2(0.36, -0.10)]), Color("#1a1c21"), 0.05)
	var film := PackedVector2Array([Vector2(-0.43, -0.10), Vector2(-0.41, -0.44), Vector2(0.43, -0.44), Vector2(0.46, -0.20), Vector2(0.36, -0.10)])
	_F(ci, film, Color(0.90, 0.95, 1.0, 0.10))
	_L(ci, PackedVector2Array([Vector2(-0.37, -0.40), Vector2(0.38, -0.41)]), Color(1, 1, 1, 0.55), maxf(W, 0.012))
	_L(ci, PackedVector2Array([Vector2(-0.38, -0.36), Vector2(-0.39, -0.14)]), Color(1, 1, 1, 0.45), maxf(W, 0.012))
	_S(ci, _rr(-0.12, -0.085, 0.12, -0.02, 0.008), Color("#f4f7fa"), 0.03)  # l'étiquette
	_seg(ci, Vector2(-0.10, -0.045), Vector2(0.10, -0.045), Color("#2f7fd6"), 0.016)


static func _foie_gras(ci: CanvasItem) -> void:
	var jar := _rr(-0.26, -0.42, 0.26, 0.0, 0.05)
	_F(ci, jar, Color(0.90, 0.95, 1.0, 0.45))
	_fill(ci, _rr(-0.23, -0.32, 0.23, -0.03, 0.03), Color("#f0d3b0"), Color("#d9a888"))
	_F(ci, _rr(-0.23, -0.37, 0.23, -0.31, 0.02), Color("#f6dd8a"))
	_O(ci, jar)
	_hl(ci, PackedVector2Array([Vector2(-0.21, -0.36), Vector2(-0.21, -0.06)]), 0.025, 0.6)
	var lid := _rr(-0.27, -0.53, 0.27, -0.42, 0.06)
	_F(ci, lid, Color(0.90, 0.95, 1.0, 0.5))
	_O(ci, lid)
	_S(ci, _rr(-0.27, -0.44, 0.27, -0.415, 0.0), Color("#f07a1e"), 0.06)  # le joint orange
	for sx: float in [-1.0, 1.0]:  # le fermoir
		_L(ci, PackedVector2Array([Vector2(sx * 0.10, -0.53), Vector2(sx * 0.12, -0.36), Vector2(sx * 0.05, -0.30)]), Color("#8d95a3"), 0.016)
	_S(ci, _el(0.0, -0.17, 0.12, 0.06, 0.0, 24), Color("#fff6e0"), 0.04)
	BipView.loop(ci, _el(0.0, -0.17, 0.10, 0.045, 0.0, 24), Color("#e2b13c"), maxf(W, 0.012))


# ---------- épicerie ----------

static func _moutarde(ci: CanvasItem) -> void:
	var jar := _rr(-0.20, -0.50, 0.20, 0.0, 0.07)
	_G(ci, jar, Color("#e8bf36"), Color("#c49518"))
	_S(ci, _rr(-0.20, -0.36, 0.20, -0.13, 0.0), Color("#fbf8ef"), 0.03)
	_seg(ci, Vector2(-0.20, -0.33), Vector2(0.20, -0.33), Color("#1d2433"), 0.025)
	_seg(ci, Vector2(-0.20, -0.16), Vector2(0.20, -0.16), Color("#1d2433"), 0.025)
	for d: Vector2 in [Vector2(-0.05, -0.25), Vector2(0.0, -0.22), Vector2(0.05, -0.25), Vector2(0.0, -0.28), Vector2(-0.025, -0.255), Vector2(0.025, -0.255)]:
		_dot(ci, d, 0.014, Color("#d9a51a"))
	_hl(ci, PackedVector2Array([Vector2(-0.15, -0.46), Vector2(-0.15, -0.40)]), 0.025, 0.6)
	_S(ci, _rr(-0.19, -0.60, 0.19, -0.49, 0.025), Color("#1d2433"), 0.10)
	_seg(ci, Vector2(-0.19, -0.585), Vector2(0.19, -0.585), Color("#e2b13c"), 0.016)


static func _nouilles(ci: CanvasItem) -> void:
	var cup := PackedVector2Array([Vector2(-0.25, -0.62), Vector2(0.25, -0.62), Vector2(0.18, 0.0), Vector2(-0.18, 0.0)])
	_G(ci, cup, Color("#ffffff"), Color("#dde3ea"))
	_S(ci, PackedVector2Array([Vector2(-0.25, -0.62), Vector2(0.25, -0.62), Vector2(0.235, -0.50), Vector2(-0.235, -0.50)]), Color("#d9232e"), 0.08)
	_S(ci, PackedVector2Array([Vector2(-0.19, -0.08), Vector2(0.19, -0.08), Vector2(0.18, 0.0), Vector2(-0.18, 0.0)]), Color("#d9232e"), 0.08)
	var bowl := _arc(0.0, -0.27, 0.13, 0.09, 0.0, PI, 12)
	for k in 3:
		var wv := PackedVector2Array()
		for i in 9:
			var t := float(i) / 8.0
			wv.append(Vector2(-0.10 + 0.20 * t, -0.29 - 0.018 * float(k) - 0.012 * sin(t * PI * 4.0)))
		_L(ci, wv, Color("#f2c14e"), 0.016)
	_S(ci, bowl, Color("#2f6fc0"), 0.08)
	_seg(ci, Vector2(-0.13, -0.27), Vector2(0.13, -0.27), OUTL, W)
	_seg(ci, Vector2(0.04, -0.44), Vector2(0.15, -0.30), Color("#9b6b3d"), 0.014)
	_seg(ci, Vector2(0.07, -0.45), Vector2(0.17, -0.31), Color("#9b6b3d"), 0.014)
	_S(ci, _rr(-0.27, -0.67, 0.27, -0.61, 0.02), Color("#d5dbe2"), 0.08)
	_S(ci, PackedVector2Array([Vector2(0.27, -0.66), Vector2(0.35, -0.69), Vector2(0.34, -0.63), Vector2(0.27, -0.62)]), Color("#d5dbe2"), 0.06)


static func _lentilles(ci: CanvasItem) -> void:
	# un sachet transparent de lentilles vertes, soudé en haut (crantage), une étiquette ovale au milieu
	var bag := PackedVector2Array()
	for i in 13:  # côté gauche, un peu bombé
		var t := float(i) / 12.0
		bag.append(Vector2(-0.215 - 0.025 * sin(PI * t), lerpf(-0.62, -0.02, t)))
	bag.append_array(_arc(0.0, -0.02, 0.215, 0.025, PI, 0.0, 10))
	for i in 13:
		var t := 1.0 - float(i) / 12.0
		bag.append(Vector2(0.215 + 0.025 * sin(PI * t), lerpf(-0.62, -0.02, t)))
	_fill(ci, bag, Color("#7d7c3c"), Color("#5b5a28"))
	var cols := [Color("#6e6d32"), Color("#8b8440"), Color("#5d6a2f"), Color("#7a6a34")]
	for row in 15:  # les lentilles, bien tassées
		for i in 7:
			var x := -0.19 + 0.063 * float(i) + (0.031 if row % 2 else 0.0)
			var y := -0.585 + 0.039 * float(row)
			if absf(x) > 0.215:
				continue
			var a := 0.5 * float((i * 3 + row * 5) % 7) - 1.5
			_F(ci, _el(x, y, 0.026, 0.017, a, 12), cols[(i + row * 2) % 4])
			_seg(ci, Vector2(x, y) + Vector2(-0.012, -0.006).rotated(a), Vector2(x, y) + Vector2(0.006, -0.010).rotated(a), Color(1, 1, 0.85, 0.45), maxf(W * 0.6, 0.006))
	_O(ci, bag)
	_hl(ci, PackedVector2Array([Vector2(-0.17, -0.56), Vector2(-0.18, -0.08)]), 0.03, 0.45)
	_S(ci, _rr(-0.215, -0.70, 0.215, -0.615, 0.008), Color("#2f6b3a"), 0.08)  # la soudure du haut
	for k in 13:
		var x := -0.20 + 0.0333 * float(k)
		_seg(ci, Vector2(x, -0.69), Vector2(x, -0.625), Color(0.12, 0.30, 0.16, 0.7), maxf(W * 0.6, 0.008))
	_F(ci, _el(0.0, -0.675, 0.022, 0.014, 0.0, 12), Color("#f4f1e8"))  # le trou pour l'accrocher
	_loop(ci, _el(0.0, -0.675, 0.022, 0.014, 0.0, 12), OUTL, W * 0.8)
	var lab := _rr(-0.14, -0.45, 0.14, -0.25, 0.03)  # l'étiquette
	_S(ci, lab, Color("#f6efd8"), 0.04)
	_loop(ci, _rr(-0.125, -0.435, 0.125, -0.265, 0.022), Color("#2f6b3a"), maxf(W, 0.010))
	for k in 3:
		var c := Vector2(-0.055 + 0.055 * float(k), -0.375)
		_S(ci, _el(c.x, c.y, 0.024, 0.016, -0.25 + 0.25 * float(k), 14), Color("#6e7a34"), 0.12)
	_S(ci, _rr(-0.10, -0.32, 0.10, -0.29, 0.008), Color("#2f6b3a"), 0.06)


static func _sauce_soja(ci: CanvasItem) -> void:
	_S(ci, PackedVector2Array([Vector2(-0.03, -0.90), Vector2(0.03, -0.90), Vector2(0.015, -0.97), Vector2(-0.015, -0.97)]), Color("#d9232e"), 0.06)
	_S(ci, _rr(-0.07, -0.91, 0.07, -0.82, 0.02), Color("#d9232e"), 0.10)
	_S(ci, _bottle(-0.83, 0.05, 0.15, -0.50), Color("#3a2114"), 0.14)
	_S(ci, _rr(-0.15, -0.38, 0.15, -0.14, 0.02), Color("#fbf8ef"), 0.03)
	# une cosse de soja sur l'étiquette
	var pod := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		pod.append(Vector2(-0.09 + 0.18 * t, -0.28 - 0.035 * sin(PI * t) + 0.03 * t))
	for i in range(12, -1, -1):
		var t := float(i) / 12.0
		pod.append(Vector2(-0.09 + 0.18 * t, -0.24 + 0.010 * sin(PI * t) + 0.03 * t))
	_S(ci, pod, Color("#8fb84a"), 0.08)
	for k in 3:
		_dot(ci, Vector2(-0.05 + 0.05 * float(k), -0.27 + 0.012 * float(k)), 0.016, Color("#c8e07a"))
	_seg(ci, Vector2(-0.12, -0.18), Vector2(0.12, -0.18), Color("#d9232e"), 0.02)
	_hl(ci, PackedVector2Array([Vector2(-0.11, -0.48), Vector2(-0.11, -0.42)]), 0.025, 0.6)
	_hl(ci, PackedVector2Array([Vector2(-0.11, -0.12), Vector2(-0.11, -0.05)]), 0.025, 0.5)


static func _truffe(ci: CanvasItem) -> void:
	var jar := _rr(-0.20, -0.36, 0.20, 0.0, 0.06)
	_F(ci, jar, Color(0.92, 0.96, 1.0, 0.45))
	_F(ci, _rr(-0.17, -0.06, 0.17, -0.02, 0.01), Color("#c9b18a"))
	var t := _ruf(0.0, -0.15, 0.115, 0.10, 0.06, 13)
	_S(ci, t, Color("#2a2420"), 0.12)
	for d: Vector2 in [Vector2(-0.05, -0.18), Vector2(0.04, -0.20), Vector2(0.0, -0.12), Vector2(0.06, -0.12), Vector2(-0.06, -0.11)]:
		_dot(ci, d, 0.012, Color("#4a403a"))
	_O(ci, jar)
	_hl(ci, PackedVector2Array([Vector2(-0.16, -0.30), Vector2(-0.16, -0.06)]), 0.025, 0.6)
	_S(ci, _rr(-0.19, -0.45, 0.19, -0.35, 0.025), Color("#e2b13c"), 0.12)


static func _safran(ci: CanvasItem) -> void:
	_S(ci, PackedVector2Array([Vector2(-0.15, -0.34), Vector2(0.15, -0.34), Vector2(0.20, -0.39), Vector2(-0.10, -0.39)]), Color("#d94a2a"), 0.06)
	_S(ci, PackedVector2Array([Vector2(0.15, 0.0), Vector2(0.20, -0.05), Vector2(0.20, -0.39), Vector2(0.15, -0.34)]), Color("#9a2a14"), 0.06)
	_S(ci, _rr(-0.15, -0.34, 0.15, 0.0, 0.0), Color("#c2391b"), 0.10)
	BipView.loop(ci, _rr(-0.13, -0.32, 0.13, -0.02, 0.0), Color("#e2b13c"), maxf(W, 0.012))
	for a: float in [-1.0, -0.33, 0.33, 1.0]:  # le crocus
		var c := Vector2(0.0, -0.17)
		_S(ci, _el(c.x + sin(a) * 0.045, c.y - cos(a) * 0.04, 0.03, 0.055, a, 14), Color("#8a5ac8"), 0.10)
	for a: float in [-0.4, 0.0, 0.4]:
		_seg(ci, Vector2(0.0, -0.15), Vector2(0.0, -0.15) + Vector2(sin(a), -cos(a)) * 0.09, Color("#ff3a1a"), 0.012)


# ---------- fêtes, surgelés, boissons, maison ----------

static func _oeuf_chocolat(ci: CanvasItem) -> void:
	var egg := PackedVector2Array()
	for i in 40:
		var a := TAU * float(i) / 40.0
		var v := Vector2(cos(a), sin(a))
		var k := 1.0 - 0.18 * maxf(0.0, -v.y)
		egg.append(Vector2(0.0, -0.29) + Vector2(v.x * 0.22 * k, v.y * 0.29))
	_S(ci, egg, Color("#5b3fa0"), 0.16)
	for k in 5:  # le motif doré du papier
		var y := -0.48 + 0.09 * float(k)
		var ch := _chord(Vector2(0.0, -0.29), 0.20, 0.27, Vector2(-0.2, y), Vector2(1.0, 0.25).normalized())
		if ch.size() == 2:
			_seg(ci, ch[0], ch[1], Color("#e2b13c"), maxf(W, 0.012))
	for d: Vector2 in [Vector2(-0.08, -0.40), Vector2(0.07, -0.30), Vector2(-0.10, -0.20), Vector2(0.09, -0.15), Vector2(0.0, -0.46)]:
		_dot(ci, d, 0.014, Color("#e2b13c"))
	_hl(ci, _arc(0.0, -0.29, 0.14, 0.20, PI * 1.12, PI * 1.40, 6), 0.03, 0.6)
	var bow := Vector2(0.0, -0.57)  # le nœud
	_S(ci, _el(bow.x - 0.06, bow.y - 0.02, 0.06, 0.035, -0.4, 16), Color("#d9232e"), 0.10)
	_S(ci, _el(bow.x + 0.06, bow.y - 0.02, 0.06, 0.035, 0.4, 16), Color("#d9232e"), 0.10)
	_S(ci, _el(bow.x, bow.y, 0.025, 0.025, 0.0, 12), Color("#b81c26"), 0.08)


static func _marrons_glaces(ci: CanvasItem) -> void:
	_S(ci, PackedVector2Array([Vector2(-0.36, -0.20), Vector2(0.36, -0.20), Vector2(0.43, -0.30), Vector2(-0.29, -0.30)]), Color("#8a2a36"), 0.06)
	_S(ci, PackedVector2Array([Vector2(0.36, -0.20), Vector2(0.43, -0.30), Vector2(0.43, -0.10), Vector2(0.36, 0.0)]), Color("#521620"), 0.06)
	_S(ci, _rr(-0.36, -0.20, 0.36, 0.0, 0.0), Color("#6e1f2a"), 0.10)
	BipView.loop(ci, _rr(-0.33, -0.18, 0.33, -0.02, 0.0), Color("#e2b13c"), maxf(W, 0.012))
	_S(ci, PackedVector2Array([Vector2(-0.07, -0.30), Vector2(0.0, -0.30), Vector2(-0.07, -0.20), Vector2(-0.14, -0.20)]), Color("#e2b13c"), 0.08)
	_S(ci, _el(0.12, -0.10, 0.09, 0.065, 0.0, 24), Color("#e2b13c"), 0.06)
	var nut := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		var k := 1.0 - 0.35 * maxf(0.0, -sin(a))
		nut.append(Vector2(0.12, -0.10) + Vector2(cos(a) * 0.05 * k, sin(a) * 0.045))
	_S(ci, nut, Color("#7a4418"), 0.18)
	_dot(ci, Vector2(0.105, -0.115), 0.01, Color(1, 1, 1, 0.8))


static func _glacons(ci: CanvasItem) -> void:
	var bag := PackedVector2Array()
	for i in 9:
		bag.append(Vector2(-0.26 + 0.065 * float(i), -0.74 if i % 2 == 0 else -0.71))
	bag.append_array(_arc(0.0, -0.06, 0.26, 0.06, 0.0, PI, 10))
	_fill(ci, bag, Color(0.88, 0.95, 1.0, 0.9), Color(0.75, 0.88, 0.98, 0.9))
	for c in [[-0.12, -0.16], [0.03, -0.14], [0.15, -0.18], [-0.06, -0.28], [0.10, -0.30], [-0.15, -0.38], [0.02, -0.42], [0.14, -0.44]]:
		var q := Vector2(c[0], c[1])
		_F(ci, _rr(q.x - 0.055, q.y - 0.05, q.x + 0.055, q.y + 0.05, 0.02), Color(0.80, 0.92, 1.0, 0.95))
		BipView.loop(ci, _rr(q.x - 0.055, q.y - 0.05, q.x + 0.055, q.y + 0.05, 0.02), Color(0.5, 0.72, 0.9, 0.9), maxf(W * 0.8, 0.01))
		_seg(ci, q + Vector2(-0.035, -0.03), q + Vector2(0.0, -0.035), Color(1, 1, 1, 0.9), maxf(W, 0.012))
	_S(ci, _rr(-0.26, -0.70, 0.26, -0.56, 0.0), Color("#2f7fd6"), 0.08)
	_S(ci, _star(Vector2(0.0, -0.63), 0.045, 0.018, 6), Color.WHITE, 0.0)
	_O(ci, bag)
	_hl(ci, PackedVector2Array([Vector2(-0.20, -0.52), Vector2(-0.21, -0.12)]), 0.025, 0.6)


static func _poisson_pane(ci: CanvasItem) -> void:
	# une boîte de bâtonnets surgelés : la mer en fond, un poisson, trois bâtonnets dorés, un flocon
	var X0 := -0.40
	var X1 := 0.36
	var H := 0.32
	var dz := Vector2(0.08, -0.07)
	_S(ci, PackedVector2Array([Vector2(X0, -H), Vector2(X1, -H), Vector2(X1, -H) + dz, Vector2(X0, -H) + dz]), Color("#5aa0e6"), 0.06)
	_S(ci, PackedVector2Array([Vector2(X1, 0.0), Vector2(X1, 0.0) + dz, Vector2(X1, -H) + dz, Vector2(X1, -H)]), Color("#15467f"), 0.06)
	var front := _rr(X0, -H, X1, 0.0, 0.0)
	_G(ci, front, Color("#2a7bd0"), Color("#174f92"))
	for k in 2:  # les vagues
		var wv := PackedVector2Array()
		for i in 17:
			var t := float(i) / 16.0
			wv.append(Vector2(lerpf(X0 + 0.02, X1 - 0.02, t), -0.045 - 0.04 * float(k) - 0.012 * sin(t * TAU * 3.0 + float(k))))
		_L(ci, wv, Color(1, 1, 1, 0.55 - 0.2 * float(k)), maxf(W, 0.014))
	var fish := PackedVector2Array()  # le poisson, en haut à gauche
	for i in 13:
		var a := PI * 0.15 + (TAU - PI * 0.30) * float(i) / 12.0
		fish.append(Vector2(-0.27, -0.235) + Vector2(cos(a) * 0.075, sin(a) * 0.042))
	fish.append(Vector2(-0.155, -0.272))  # la queue : pointe du haut, encoche, pointe du bas
	fish.append(Vector2(-0.172, -0.235))
	fish.append(Vector2(-0.155, -0.198))
	_S(ci, fish, Color("#ffffff"), 0.04)
	_dot(ci, Vector2(-0.315, -0.242), 0.009, OUTL)
	_fish_finger(ci, Vector2(0.06, -0.225), -0.10, false)
	_fish_finger(ci, Vector2(0.11, -0.155), -0.10, false)
	_fish_finger(ci, Vector2(0.03, -0.095), -0.10, true)
	_S(ci, _star(Vector2(0.29, -0.255), 0.034, 0.012, 6), Color.WHITE, 0.0)
	_seg(ci, Vector2(X0, -H) + dz * 0.0 + Vector2(0.02, -0.012), Vector2(X1, -H) + Vector2(0.04, -0.03), Color(1, 1, 1, 0.5), maxf(W, 0.012))


static func _sirop_menthe(ci: CanvasItem) -> void:
	_S(ci, _rr(-0.065, -0.97, 0.065, -0.87, 0.02), Color("#f4f4f4"), 0.06)
	var b := _bottle(-0.88, 0.055, 0.16, -0.62)
	_fill(ci, b, Color(0.30, 0.86, 0.48, 0.95), Color(0.12, 0.62, 0.30, 0.95))
	_O(ci, b)
	_S(ci, _rr(-0.16, -0.44, 0.16, -0.20, 0.0), Color("#fbf8ef"), 0.03)
	_leaf(ci, Vector2(-0.07, -0.26), Vector2(0.02, -0.40), 0.04, Color("#2e9e4f"))
	_leaf(ci, Vector2(0.06, -0.26), Vector2(0.07, -0.40), 0.035, Color("#3fbf62"))
	_hl(ci, PackedVector2Array([Vector2(-0.12, -0.58), Vector2(-0.12, -0.48)]), 0.03, 0.7)
	_hl(ci, PackedVector2Array([Vector2(-0.12, -0.16), Vector2(-0.12, -0.06)]), 0.03, 0.6)


static func _brosse_dents(ci: CanvasItem) -> void:
	_S(ci, _rr(-0.20, -0.88, 0.20, 0.0, 0.03), Color("#2f7fd6"), 0.10)
	_F(ci, _el(0.0, -0.82, 0.03, 0.02, 0.0, 12), Color("#f6f4ef"))
	_S(ci, _rr(-0.035, -0.60, 0.035, -0.10, 0.03), Color("#f39c12"), 0.10)
	_S(ci, _rr(-0.022, -0.45, 0.022, -0.20, 0.02), Color("#ffffff"), 0.04)
	_S(ci, _rr(-0.028, -0.74, 0.028, -0.58, 0.015), Color("#f39c12"), 0.08)
	for k in 5:
		var y := -0.725 + 0.024 * float(k)
		_seg(ci, Vector2(-0.075, y), Vector2(-0.03, y), Color("#7fd0ff") if k % 2 else Color("#ffffff"), 0.016)
	BipView.loop(ci, _rr(-0.08, -0.74, -0.03, -0.62, 0.01), OUTL, W)
	var bub := _rr(-0.12, -0.79, 0.12, -0.06, 0.06)
	_F(ci, bub, Color(1, 1, 1, 0.22))
	_O(ci, bub)
	_hl(ci, PackedVector2Array([Vector2(-0.09, -0.72), Vector2(-0.09, -0.14)]), 0.02, 0.8)


## un boudin à épaisseur variable, dessiné par petits morceaux (remplissage puis contours des côtés) :
## ce qui est dessiné ensuite passe dessus, ce qui permet les croisements. Points pts[i0..i1], largeurs ws.
static func _tube(ci: CanvasItem, pts: PackedVector2Array, ws: PackedFloat32Array, col: Color, i0: int, i1: int, cap0: bool, cap1: bool) -> void:
	var lft := PackedVector2Array()
	var rgt := PackedVector2Array()
	for i in range(i0, i1 + 1):
		var a: Vector2 = pts[maxi(i - 1, 0)]
		var b: Vector2 = pts[mini(i + 1, pts.size() - 1)]
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x) * ws[i] * 0.5
		lft.append(pts[i] + n)
		rgt.append(pts[i] - n)
	var m := lft.size()
	var light := col
	var dark := col
	for k in range(0, m - 1, 3):  # le remplissage, par morceaux de 3 pas
		var e := mini(k + 3, m - 1)
		var q := PackedVector2Array()
		for i in range(k, e + 1):
			q.append(lft[i])
		for i in range(e, k - 1, -1):
			q.append(rgt[i])
		_fill(ci, q, light, dark)
		_L(ci, lft.slice(k, e + 1), OUTL, W)
		_L(ci, rgt.slice(k, e + 1), OUTL, W)
	for end in [[cap0, i0, i0 + 1], [cap1, i1, i1 - 1]]:  # les bouts arrondis
		if not end[0]:
			continue
		var i: int = end[1]
		var c: Vector2 = pts[i]
		var d: Vector2 = (c - pts[int(end[2])]).normalized()  # vers l'extérieur
		var n2 := Vector2(-d.y, d.x)
		var cap := PackedVector2Array()
		for k2 in 9:
			var a := PI * float(k2) / 8.0
			cap.append(c + (n2 * cos(a) + d * sin(a)) * ws[i] * 0.5)
		_fill(ci, cap, light, dark)
		_L(ci, cap, OUTL, W)


static func _sprout(ci: CanvasItem, c: Vector2, r: float, ph: float) -> void:
	_S(ci, _ruf(c.x, c.y, r, r * 0.94, 0.04, 6, ph), Color("#76ad3c"), 0.14)
	_L(ci, _arc(c.x - r * 0.15, c.y + r * 0.05, r * 0.70, r * 0.75, PI * 1.05 + ph * 0.1, PI * 1.75, 7), Color("#a9d066"), maxf(W * 0.8, r * 0.09))
	_L(ci, _arc(c.x + r * 0.25, c.y + r * 0.10, r * 0.55, r * 0.65, PI * 1.25, PI * 1.95, 6), Color("#4f8a2a"), maxf(W * 0.7, r * 0.07))
	_dot(ci, c + Vector2(-r * 0.35, -r * 0.35), r * 0.16, Color(1, 1, 1, 0.35))


static func _quail_egg(ci: CanvasItem, c: Vector2, rx: float, ry: float, seed_k: int) -> void:
	_fill(ci, _el(c.x, c.y, rx, ry, 0.0, 18), Color("#f3e8cf"), Color("#d9c7a2"))
	for k in 5:  # les grosses taches brunes
		var a := float(seed_k * 7 + k * 13) * 0.9
		var d := Vector2(cos(a) * rx * 0.55, sin(a * 1.3) * ry * 0.55)
		var r := rx * (0.22 + 0.10 * float((seed_k + k) % 3))
		_F(ci, _ruf(c.x + d.x, c.y + d.y, r, r * 0.8, 0.25, 3, a, 12), Color("#4a3020"))
	_loop(ci, _el(c.x, c.y, rx, ry, 0.0, 18), OUTL, W * 0.9)


static func _fish_finger(ci: CanvasItem, c: Vector2, ang: float, cut: bool) -> void:
	var p := _rot(_rr(c.x - 0.11, c.y - 0.035, c.x + 0.11, c.y + 0.035, 0.022), c, ang)
	_G(ci, p, Color("#f4b54e"), Color("#cf7f22"))
	for k in 9:  # la chapelure
		var d := Vector2(-0.09 + 0.022 * float(k), (0.016 if k % 2 else -0.012)).rotated(ang)
		_dot(ci, c + d, 0.007, Color(0.62, 0.34, 0.08, 0.7))
	if cut:  # l'un est coupé : on voit le poisson blanc
		_F(ci, _rot(_el(c.x + 0.10, c.y, 0.012, 0.027, 0.0, 12), c, ang), Color("#fbf6ec"))


## une grosse pince de homard : la paume, et deux doigts entrouverts (le doigt du haut est mobile)
## base : départ de la paume ; u : direction de la pince ; L : longueur totale ; w : demi-largeur de la paume
static func _claw_big(ci: CanvasItem, base: Vector2, u: Vector2, L: float, w: float, col: Color) -> void:
	var v := Vector2(u.y, -u.x)  # côté « haut »
	if v.y > 0.0:
		v = -v
	var P := func(a: float, b: float) -> Vector2: return base + u * a * L + v * b * w
	var lower := PackedVector2Array([P.call(0.50, -0.95), P.call(0.80, -0.80), P.call(1.0, -0.22), P.call(0.80, -0.02), P.call(0.52, -0.05)])
	var upper := PackedVector2Array([P.call(0.50, 0.12), P.call(0.80, 0.30), P.call(0.97, 0.62), P.call(0.80, 1.0), P.call(0.50, 0.95)])
	_S(ci, lower, col.darkened(0.06), 0.12)
	_S(ci, upper, col, 0.12)
	for t: float in [0.62, 0.72, 0.82]:  # les dents
		_dot(ci, P.call(t, 0.30 + (t - 0.6) * 0.6), w * 0.09, Color(1, 0.85, 0.75, 0.9))
		_dot(ci, P.call(t, -0.06), w * 0.09, Color(1, 0.85, 0.75, 0.9))
	var palm := PackedVector2Array()
	for i in 21:
		var a := TAU * float(i) / 20.0
		palm.append(P.call(0.30 + 0.30 * cos(a), sin(a) * (1.0 + 0.12 * cos(a))))
	_S(ci, palm, col, 0.14)
	for d: Vector2 in [Vector2(0.22, 0.35), Vector2(0.36, -0.30), Vector2(0.42, 0.40), Vector2(0.28, -0.05)]:
		_dot(ci, P.call(d.x, d.y), w * 0.11, Color(1, 0.78, 0.68, 0.75))
	_hl(ci, PackedVector2Array([P.call(0.12, 0.55), P.call(0.45, 0.62)]), w * 0.18, 0.4)


## un trait fin et net (antennes, moustaches) : un ruban rempli, effilé au bout, sans contour
static func _thin(ci: CanvasItem, pts: PackedVector2Array, w: float, col: Color, taper := true) -> void:
	var lft := PackedVector2Array()
	var rgt := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var a: Vector2 = pts[maxi(i - 1, 0)]
		var b: Vector2 = pts[mini(i + 1, n - 1)]
		var d := (b - a).normalized()
		var k := 1.0 - 0.7 * float(i) / float(n - 1) if taper else 1.0
		var nn := Vector2(-d.y, d.x) * w * 0.5 * k
		lft.append(pts[i] + nn)
		rgt.append(pts[i] - nn)
	for i in n - 1:
		_F(ci, PackedVector2Array([lft[i], lft[i + 1], rgt[i + 1], rgt[i]]), col)
