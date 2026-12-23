extends RefCounted
## Pollen, le drone du coin fruits et légumes : un quadricoptère tout rond, vu de face et un peu de dessus,
## avec un écran-visage, une antenne, deux patins, et sous le ventre un treuil et sa trappe : la pince
## descend chercher le cageot pourri, le remonte jusque dans le drone (il disparaît par la trappe), puis
## ressort avec des produits frais et les dépose.
##   draw(ci, P) ; P : "c" (centre du corps, à l'écran), "s" (taille d'une case en pixels), "t" (temps),
##   "tilt" (inclinaison en vol), "look" (Vector2, -1..1), "blink", "hs" (en panne),
##   "claw" : {"len" (longueur du fil, en cases ; négative : la pince est rentrée dans le drone),
##   "open" (0 fermée .. 1 ouverte), "item" (nom du produit tenu, "" si rien), "rot" (0 frais .. 1 pourri)},
##   "hatch" (0 trappe fermée .. 1 ouverte)
## Repère local : 1 = une case, origine au centre du corps, y vers le bas.

const BipView = preload("res://scripts/bip_view.gd")
const ProductView = preload("res://scripts/product_view.gd")
const OUTL := Color(0.10, 0.11, 0.15)
const WINCH_Y := 0.115  # le treuil, sous le ventre (au milieu)


static func _rr(x0: float, y0: float, x1: float, y1: float, r: float) -> PackedVector2Array:
	return BipView.rr(Rect2(x0, y0, x1 - x0, y1 - y0), r)


static func _el(cx: float, cy: float, rx: float, ry: float, n := 28) -> PackedVector2Array:
	return BipView.ell(Vector2(cx, cy), rx, ry, n)


static func _shape(ci: CanvasItem, pts: PackedVector2Array, top: Color, bot: Color, w: float) -> void:
	BipView.fill(ci, pts, top, bot)
	BipView.loop(ci, pts, OUTL, w)


static func _line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	ci.draw_polyline(PackedVector2Array([a, b]), col, w, true)


static func draw(ci: CanvasItem, P: Dictionary) -> void:
	var s: float = P.s
	var t: float = P.t
	var hs: bool = P.get("hs", false)
	var base := Transform2D(float(P.get("tilt", 0.0)), Vector2(s, s), 0.0, P.c)
	ci.draw_set_transform_matrix(base)
	var w := clampf(1.3 / s, 0.006, 0.04)  # contour : environ 1,3 pixel
	var white_t := Color("#ffffff") if not hs else Color("#c3c7cf")
	var white_b := Color("#dde3ec") if not hs else Color("#a9aeb8")
	var blue := Color("#2f7fd6") if not hs else Color("#7d8594")
	var dark := Color("#3a3f4b")
	var spin := 0.0 if hs else t * 31.0
	# --- les deux rotors du fond (plus petits, derrière le corps)
	for sx: float in [-1.0, 1.0]:
		_line(ci, Vector2(sx * 0.12, -0.07), Vector2(sx * 0.27, -0.135), dark, 0.030)
		_rotor(ci, Vector2(sx * 0.27, -0.15), 0.135, spin + sx * 0.8, w, hs, 0.75)
	# --- le fil et la pince (dessinés avant le corps : quand elle remonte tout en haut, la pince et ce
	# qu'elle tient rentrent dans le drone et disparaissent derrière la coque)
	var cl: Dictionary = P.get("claw", {})
	var L := float(cl.get("len", 0.0))
	var top := Vector2(0.0, WINCH_Y)
	var tip := top + Vector2(0, L + 0.035)
	if tip.y > top.y:
		_line(ci, top, tip, Color("#4a505c"), maxf(w * 0.9, 0.008))
	_claw(ci, tip, float(cl.get("open", 0.0)), String(cl.get("item", "")), float(cl.get("rot", 0.0)), base, w)
	# --- les patins
	for sx: float in [-1.0, 1.0]:
		_line(ci, Vector2(sx * 0.11, 0.08), Vector2(sx * 0.15, 0.175), Color("#8d95a3"), 0.022)
		_shape(ci, _rr(sx * 0.15 - 0.075, 0.165, sx * 0.15 + 0.075, 0.19, 0.012), Color("#c9d0da"), Color("#9aa3b2"), w)
	# --- le treuil et sa trappe
	_shape(ci, _rr(-0.06, 0.085, 0.06, WINCH_Y + 0.010, 0.014), Color("#5b6372"), Color("#3a3f4b"), w)
	# --- le corps : une coque ronde, blanche dessus, bande bleue dessous
	var body := _rr(-0.20, -0.105, 0.20, 0.105, 0.095)
	_shape(ci, body, white_t, white_b, w)
	var band := PackedVector2Array()
	for q in body:
		if q.y > 0.035:
			band.append(q)
	band.insert(0, Vector2(0.20, 0.035))
	band.append(Vector2(-0.20, 0.035))
	BipView.fill(ci, band, blue.lightened(0.1), blue.darkened(0.1))
	BipView.loop(ci, body, OUTL, w)
	var hatch := float(P.get("hatch", 0.0))
	if hatch > 0.01:  # la trappe s'ouvre sous le ventre : une fente sombre, qui avale (ou rend) les produits
		var hw := 0.055 * hatch
		var slot := _el(0.0, 0.098, hw, 0.016 * hatch + 0.004, 18)
		BipView.fill(ci, slot, Color("#0d1018"), Color("#262b36"))
		BipView.loop(ci, slot, OUTL, w * 0.8)
	ci.draw_polyline(BipView.ell(Vector2(-0.06, -0.06), 0.11, 0.035, 18).slice(9, 17), Color(1, 1, 1, 0.8), 0.016, true)
	# --- l'écran-visage
	_shape(ci, _rr(-0.135, -0.07, 0.135, 0.03, 0.045), Color("#26304a"), Color("#141a2a"), w)
	var look: Vector2 = P.get("look", Vector2.ZERO)
	var eye := Color("#6fe8ff") if not hs else Color("#5a6170")
	for sx: float in [-1.0, 1.0]:
		var ec := Vector2(sx * 0.052 + look.x * 0.022, -0.022 + look.y * 0.012)
		if hs:
			_line(ci, ec + Vector2(-0.018, -0.018), ec + Vector2(0.018, 0.018), Color("#ff6b6b"), 0.012)
			_line(ci, ec + Vector2(-0.018, 0.018), ec + Vector2(0.018, -0.018), Color("#ff6b6b"), 0.012)
		elif P.get("blink", false):
			_line(ci, ec + Vector2(-0.02, 0.0), ec + Vector2(0.02, 0.0), eye, 0.012)
		else:
			ci.draw_colored_polygon(_rr(ec.x - 0.019, ec.y - 0.026, ec.x + 0.019, ec.y + 0.026, 0.016), eye)
			ci.draw_colored_polygon(_el(ec.x - 0.006, ec.y - 0.011, 0.006, 0.007, 10), Color(1, 1, 1, 0.9))
	for sx: float in [-1.0, 1.0]:
		ci.draw_colored_polygon(_el(sx * 0.165, 0.0, 0.018, 0.012, 12), Color(1.0, 0.55, 0.6, 0.55))
	# --- l'antenne
	var led := Color("#4cd964") if not hs else Color("#ff4d4d")
	if not hs and fmod(t, 1.2) > 0.9:
		led = Color("#b8ffc8")
	_line(ci, Vector2(0.02, -0.10), Vector2(0.05, -0.175), Color("#8d95a3"), 0.014)
	ci.draw_colored_polygon(_el(0.05, -0.185, 0.026, 0.026, 14), Color(led, 0.3))
	_shape(ci, _el(0.05, -0.185, 0.015, 0.015, 14), led, led.darkened(0.2), w * 0.8)
	# --- les deux rotors de devant (bras, moteur, hélice)
	for sx: float in [-1.0, 1.0]:
		_line(ci, Vector2(sx * 0.17, -0.02), Vector2(sx * 0.34, -0.065), dark, 0.034)
		_line(ci, Vector2(sx * 0.17, -0.02), Vector2(sx * 0.34, -0.065), Color("#5b6372"), 0.018)
		_rotor(ci, Vector2(sx * 0.34, -0.085), 0.17, spin * 1.07 - sx * 0.5, w, hs, 1.0)
	if hs:  # un peu de fumée
		for j in 3:
			ci.draw_colored_polygon(_el(-0.02 + j * 0.04, -0.20 - j * 0.07, 0.035 + 0.012 * j, 0.03 + 0.01 * j, 14), Color(0.7, 0.7, 0.72, 0.55 - 0.15 * j))
	ci.draw_set_transform(Vector2.ZERO)


## Un moteur et son hélice qui tourne (vue presque de côté : un disque aplati, flou, et deux pales).
static func _rotor(ci: CanvasItem, c: Vector2, r: float, spin: float, w: float, hs: bool, depth: float) -> void:
	_shape(ci, _rr(c.x - 0.03, c.y + 0.004, c.x + 0.03, c.y + 0.04, 0.012), Color("#5b6372"), Color("#2b2f3a"), w)
	if not hs:
		ci.draw_colored_polygon(_el(c.x, c.y, r, r * 0.20, 30), Color(0.78, 0.84, 0.92, 0.30 * depth))
		BipView.loop(ci, _el(c.x, c.y, r, r * 0.20, 30), Color(0.55, 0.62, 0.72, 0.45 * depth), w * 0.7)
	for k in 2:
		var a := spin + PI * 0.5 * float(k)
		var dx := cos(a) * r
		var dy := sin(a) * r * 0.20
		var col := Color(0.20, 0.23, 0.30, 0.75 if hs else 0.55 * depth)
		_line(ci, c - Vector2(dx, dy), c + Vector2(dx, dy), col, 0.020)
	_shape(ci, _el(c.x, c.y, 0.018, 0.012, 12), Color("#c9d0da"), Color("#8d95a3"), w * 0.8)


## Une pince au bout de son fil : un moyeu, trois doigts (ouverts ou refermés), et ce qu'elle tient.
static func _claw(ci: CanvasItem, tip: Vector2, open: float, item: String, rot: float, base: Transform2D, w: float) -> void:
	if item != "":  # le produit tenu, juste sous le moyeu
		ProductView.draw_xf(ci, base * Transform2D(0.0, Vector2(0.19, 0.19), 0.0, tip + Vector2(0, 0.165)), item, base, rot)
	var spread := lerpf(0.010, 0.060, open)
	for sx: float in [-1.0, 0.0, 1.0]:
		var p0 := tip + Vector2(sx * 0.012, 0.012)
		var p1 := tip + Vector2(sx * (0.025 + spread), 0.045)
		var p2 := tip + Vector2(sx * (0.012 + spread * 0.55), 0.085 - 0.02 * open)
		if sx == 0.0:
			p1 = tip + Vector2(0.0, 0.05)
			p2 = tip + Vector2(0.0, 0.08)
			if open < 0.5:
				continue  # (le doigt du milieu, vu de face, n'est visible qu'ouvert)
		ci.draw_polyline(PackedVector2Array([p0, p1, p2]), OUTL, 0.026, true)
		ci.draw_polyline(PackedVector2Array([p0, p1, p2]), Color("#c9d0da"), 0.013, true)
	_shape(ci, _rr(tip.x - 0.03, tip.y - 0.012, tip.x + 0.03, tip.y + 0.022, 0.012), Color("#f39c12"), Color("#c97a06"), w)
