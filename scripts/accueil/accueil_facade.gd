extends "res://scripts/accueil/base_accueil.gd"
## Écran d'accueil « la façade » : la rue au petit matin, juste avant l'ouverture. L'enseigne
## s'allume lettre par lettre, le ciel s'éclaircit, les passants passent, trois clients attendent
## devant la grille. Derrière la vitrine, le robot nettoyeur finit son travail. Le menu est écrit à la
## craie sur l'ardoise posée sur le trottoir. « Nouvelle partie » : la grille remonte, les portes
## s'ouvrent, les clients entrent.

const TITLE := "ROBOTS EN RAYON"
const FONT_SANS_B := preload("res://fonts/DejaVuSans-Bold.ttf")
const FONT_SANS := preload("res://fonts/DejaVuSans.ttf")

const C_WALL := Color("#ece6da")
const C_SIGN := Color("#2f6fd1")
const C_BLUE := Color("#2f7fe0")
const C_BODY := Color("#f4f6fa")
const C_SCREEN := Color("#11213a")
const C_EYE := Color("#6fe8ff")
const PROD := [Color("#e85d4a"), Color("#f2b134"), Color("#4a90d9"), Color("#5cb85c"), Color("#9b59b6"),
	Color("#3fb6b0"), Color("#e86fa6")]

# géométrie (repère 1600 × 900)
const GROUND_Y := 700.0
const STORE := Rect2(120, 150, 1360, 550)
const WIN_L := Rect2(160, 374, 420, 276)
const DOOR := Rect2(652, 374, 296, 326)
const WIN_R := Rect2(1020, 374, 420, 276)
const BOARD := Rect2(1118, 452, 300, 336)  # l'ardoise (le menu)
const ITEM_H := 52.0
const PAPER := Vector2(380, 470)  # la liste de courses (repère du papier : coin en haut à gauche)
const INK := Color("#2a3f8f")  # encre du stylo bille
const PENCIL := Color("#8a8f99")
const WALK_U := 168.0  # taille d'une « case » pour les personnages du trottoir

var crowd_in  # personnages derrière la vitrine
var crowd  # personnages sur le trottoir
var _facade: Control
var _fg: Control
var _menu: Array = []
var hovered := -1
var chosen := -1
var chosen_t := 0.0
var open_t := -1.0  # moment où la grille commence à remonter
var _walkers: Array = []
var _queue: Array = []
var _cars: Array = []
var _sold_out_t := -10.0
var menu_style := "main"  # (essais) « ardoise » ou « main » (notre liste de courses, tenue à la main)
var _hov_t := 0.0  # moment où la ligne survolée a changé
var _last_hov := -1


func _ready() -> void:
	super._ready()
	crowd_in = add_crowd()
	crowd_in.host = self
	_facade = add_layer(_draw_facade)
	crowd = add_crowd()
	crowd.host = self
	_fg = add_layer(_draw_fg)
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	var outfits := _outfits(12, rng)
	for i in 5:  # passants
		_walkers.append({"x0": [100.0, 900.0, 300.0, 1500.0, 1200.0][i], "v": [82.0, -95.0, 70.0, -76.0, 88.0][i],
			"y": [796.0, 812.0, 726.0, 804.0, 790.0][i], "tenue": outfits[i], "look": rng.randi_range(0, 99),
			"items": 2 if i % 2 == 1 else 0, "phase": rng.randf() * 4.0, "shop": i == 2})
	for i in 3:  # la file d'attente devant la grille
		_queue.append({"tenue": outfits[6 + i], "look": rng.randi_range(0, 99), "phase": rng.randf() * 2.0})
	_build_menu()


func refresh(save_exists: bool) -> void:
	super.refresh(save_exists)
	_build_menu()
	chosen = -1
	hovered = -1
	open_t = -1.0


func _build_menu() -> void:
	_menu = [["Nouvelle partie", "new", true], ["Continuer", "load", has_save], ["Choisir un niveau", "level", true]]
	if not OS.has_feature("web"):
		_menu.append(["Quitter", "quit", true])


func _outfits(n: int, rng: RandomNumberGenerator) -> Array:
	var out := []
	var used := {}
	while out.size() < n:
		var tn := {"hs": rng.randi_range(0, 6), "hc": rng.randi_range(0, 6), "sk": rng.randi_range(0, 5), "ts": rng.randi_range(0, 3),
			"tc": rng.randi_range(0, 9), "bs": rng.randi_range(0, 2), "bc": rng.randi_range(0, 5), "ac": rng.randi_range(0, 7)}
		var key := [tn.tc, tn.hs]
		if used.has(key) or (used.size() < 10 and used.has(tn.tc)):
			continue
		used[key] = true
		used[tn.tc] = true
		out.append(tn)
	return out


## Heure du décor : le jour se lève (7 h → 8 h) pendant les vingt premières secondes.
func _hour() -> float:
	return 7.0 + clampf(t / 20.0, 0.0, 1.0)


## 0 la nuit (aube), 1 le matin.
func _day() -> float:
	return smooth((_hour() - 7.0) / 1.0)


# ---------------------------------------------------------------- animation

func _tick(_delta: float) -> void:
	if hovered != _last_hov:
		_last_hov = hovered
		_hov_t = t
	if chosen >= 0:
		var act: String = _menu[chosen][1]
		var opens := act == "new" or act == "load"
		var already := open_t >= 0.0 and open_t < chosen_t  # déjà ouvert (on revient d'une fenêtre de confirmation)
		if opens and open_t < 0.0 and t - chosen_t > 0.35:
			open_t = t
		var wait := 2.6 if opens and not already else 0.55
		if t - chosen_t > wait:
			chosen = -1
			match act:
				"new": new_game.emit()
				"load": load_game.emit()
				"level": choose_level.emit()
				"quit": quit_game.emit()
	# voitures
	if _cars.is_empty() or (t > float(_cars[-1].t0) + 7.5 and _cars.size() < 3):
		var k := _cars.size() + int(t)
		_cars.append({"t0": t, "col": PROD[k % PROD.size()], "dir": -1 if k % 2 == 0 else 1, "v": 300.0 + 60.0 * h01(k, 1)})
	_cars = _cars.filter(func(c): return t - float(c.t0) < 9.0)
	# personnages
	var ppl := []
	for w in _walkers:
		var span := 2400.0
		var x: float = fposmod(float(w.x0) + float(w.v) * t + 300.0, span) - 400.0
		var p := {"feet": Vector2(x, w.y), "u": WALK_U * (0.96 + 0.08 * (float(w.y) - 726.0) / 86.0), "tenue": w.tenue,
			"look": w.look, "face": 1 if float(w.v) > 0.0 else -1, "moving": true, "vert": 0, "items": w.items, "inside": false,
			"phase": w.phase, "pace": 1.7}
		if w.shop:  # elle s'arrête devant la vitrine de gauche, de dos, puis repart
			var cyc := fposmod(t + 3.0, 16.0)
			if cyc < 4.0:
				p.feet = Vector2(WIN_L.get_center().x + 30.0, 726.0)
				p.moving = false
				p.vert = -1
			else:
				p.feet.x = fposmod(WIN_L.get_center().x + 30.0 + float(w.v) * (cyc - 4.0) + 400.0, span) - 400.0
				p.feet.y = 726.0
		ppl.append(p)
	# la file d'attente : elle entre quand la grille est levée (on la voit ensuite par la porte, dedans)
	var inside := []
	var qx := [DOOR.get_center().x, DOOR.get_center().x + 102.0, DOOR.get_center().x + 196.0]
	var qy := [724.0, 736.0, 748.0]
	for i in 3:
		var q: Dictionary = _queue[i]
		var p := {"feet": Vector2(qx[i], qy[i]), "u": WALK_U, "tenue": q.tenue, "look": q.look, "face": -1, "moving": false,
			"vert": -1 if i == 0 else 0, "items": 0, "inside": false, "phase": q.phase, "pace": 1.7}
		if open_t >= 0.0:
			var go := t - open_t - 1.0 - 0.5 * i  # chacun son tour
			if go > 0.0:
				var cx := DOOR.get_center().x
				p.moving = true
				if go < 0.6:  # il rejoint l'axe de la porte
					var fx := go / 0.6
					p.feet = Vector2(lerpf(qx[i], cx, fx), lerpf(qy[i], 722.0, fx))
				elif go < 1.2:  # il passe la porte (de dos)
					p.vert = -1
					p.feet = Vector2(cx, lerpf(722.0, 676.0, (go - 0.6) / 0.6))
				else:  # dans le magasin : il s'éloigne, puis part dans une allée (caché par le mur)
					var g2 := go - 1.2
					var dir := -1.0 if i % 2 == 0 else 1.0
					p.vert = -1 if g2 < 0.5 else 0
					p.face = int(dir)
					p.feet = Vector2(cx + (dir * maxf(0.0, g2 - 0.5) * 210.0), lerpf(676.0, 640.0, minf(1.0, g2 / 0.5)))
					if absf(p.feet.x - cx) > DOOR.size.x / 2.0 + 60.0:
						continue
				if p.feet.y < GROUND_Y - 2.0:  # passé le seuil : dessiné derrière la façade, un peu plus petit
					p.inside = true  # comme dans le jeu : en entrant, on prend un caddie ou un panier
					p.cart = i != 1
					p.u = WALK_U * lerpf(1.0, 0.86, clampf((GROUND_Y - float(p.feet.y)) / 60.0, 0.0, 1.0))
					inside.append(p)
					continue
		ppl.append(p)
	ppl.sort_custom(func(a, b): return a.feet.y < b.feet.y)
	crowd.people = ppl
	# derrière la vitrine de droite : une employée range un rayon (de dos)
	inside.append({"feet": Vector2(1330, 640), "u": 176.0, "tenue": {"hs": 5, "hc": 1, "sk": 2, "ts": 0, "tc": 9, "bs": 0, "bc": 0, "ac": 0},
		"look": 3, "face": 1, "moving": false, "vert": -1, "inside": true, "hold": false, "tint": Color(0.92, 0.93, 0.98)})
	inside.sort_custom(func(a, b): return a.feet.y < b.feet.y)
	crowd_in.people = inside


func _item_rect(i: int) -> Rect2:
	return Rect2(BOARD.position.x + 18, BOARD.position.y + 82 + i * ITEM_H, BOARD.size.x - 36, ITEM_H)


func _item_at(v: Vector2) -> int:
	if menu_style != "ardoise":
		var lp := _paper_xform().affine_inverse() * v
		for i in _menu.size():
			if _list_item_rect(i).has_point(lp):
				return i
		return -1
	for i in _menu.size():
		if _item_rect(i).has_point(v):
			return i
	return -1


func _gui_input(ev: InputEvent) -> void:
	if chosen >= 0:
		return
	if ev is InputEventMouseMotion:
		hovered = _item_at(to_virtual(ev.position))
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovered >= 0 and _menu[hovered][2] else Control.CURSOR_ARROW
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var i := _item_at(to_virtual(ev.position))
		if i >= 0:
			_choose(i)


func _unhandled_key_input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or chosen >= 0 or not ev.is_pressed():
		return
	var n := _menu.size()
	if ev.is_action("ui_down"):
		hovered = (hovered + 1) % n
	elif ev.is_action("ui_up"):
		hovered = (hovered - 1 + n) % n if hovered >= 0 else n - 1
	elif ev.is_action("ui_accept") and hovered >= 0:
		_choose(hovered)


func _choose(i: int) -> void:
	if not _menu[i][2]:
		_sold_out_t = t
		return
	chosen = i
	chosen_t = t


# ---------------------------------------------------------------- dessin : ciel, ville, intérieur

func _draw() -> void:
	_update_frame()
	begin(self)
	var d := _day()
	# ciel
	var top := Color("#26335f").lerp(Color("#8ec3ee"), d)
	var mid := Color("#8b6c9c").lerp(Color("#c4e0f5"), d)
	var hor := Color("#f7b089").lerp(Color("#fde8c6"), d)
	draw_rect(Rect2(-400, -400, VW + 800, 392), top)
	vgrad(self, Rect2(-400, -10, VW + 800, 260), top, mid)
	vgrad(self, Rect2(-400, 250, VW + 800, 300), mid, hor)
	# soleil qui se lève, à droite
	var sun := Vector2(1380, lerpf(470.0, 250.0, d))
	glow(self, sun, 260, Color("#ffd89a", 0.9), 8)
	disc(self, sun, 52, Color("#ffe7a8"), 0.0)
	# étoiles qui s'effacent
	if d < 0.6:
		for k in 30:
			var sp := Vector2(h01(k, 1) * 1600.0, h01(k, 2) * 220.0)
			draw_circle(sp, 1.6 + h01(k, 3) * 1.4, Color(1, 1, 1, (0.6 - d) * (0.6 + 0.4 * sin(t * 2.0 + k))))
	# nuages qui passent
	for k in 5:
		var cx := fposmod(h01(k, 7) * 2000.0 + t * (10.0 + 6.0 * k), 2200.0) - 300.0
		var cy := 70.0 + 50.0 * k * 0.8
		var cc := Color("#f6d9d2").lerp(Color("#ffffff"), d)
		cc.a = 0.85
		for j in 4:
			draw_circle(Vector2(cx + j * 34 - 50, cy - (12.0 if j % 2 == 1 else 0.0)), 30.0 + 6.0 * (j % 2), cc)
	# immeubles au loin (deux plans)
	_draw_city(d)


func _draw_city(d: float) -> void:
	var far := Color("#6d6a9a").lerp(Color("#a9bfd6"), d)
	var near := Color("#4b4a6e").lerp(Color("#8ea4bd"), d)
	for plan in 2:
		var col: Color = far if plan == 0 else near
		var x := -300.0
		var k := plan * 50
		while x < VW + 300.0:
			var w := 110.0 + 120.0 * h01(k, 11 + plan)
			var hgt := (190.0 if plan == 0 else 140.0) + 170.0 * h01(k, 13 + plan)
			var top := 560.0 - hgt
			draw_rect(Rect2(x, top, w, 300), col)
			if h01(k, 17) < 0.35:  # un toit pointu
				draw_colored_polygon(PackedVector2Array([Vector2(x - 6, top), Vector2(x + w + 6, top), Vector2(x + w / 2.0, top - 50)]), col)
			elif h01(k, 19) < 0.4:  # une antenne
				draw_line(Vector2(x + w * 0.7, top), Vector2(x + w * 0.7, top - 40), col, 4.0)
			# fenêtres : allumées à l'aube, éteintes peu à peu
			if plan == 1:
				var wy := top + 22.0
				var row := 0
				while wy < 520.0:
					var wx := x + 16.0
					var colk := 0
					while wx < x + w - 24.0:
						var lit := h01(k * 31 + row, colk) > 0.35 + 0.6 * d
						draw_rect(Rect2(wx, wy, 16, 22), Color("#ffd98a") if lit else col.darkened(0.12))
						wx += 30.0
						colk += 1
					wy += 40.0
					row += 1
			x += w + 8.0
			k += 1
	# arbres entre les immeubles et le magasin
	for k in 8:
		var tx := -60.0 + k * 240.0 + 60.0 * h01(k, 23)
		var tc := Color("#3f6b55").lerp(Color("#5d9a6a"), d)
		draw_rect(Rect2(tx - 6, 470, 12, 90), Color("#5a4636"))
		draw_circle(Vector2(tx, 452), 54, tc)
		draw_circle(Vector2(tx - 34, 478), 38, tc.darkened(0.06))
		draw_circle(Vector2(tx + 36, 474), 40, tc.darkened(0.03))
	# intérieur du magasin, vu par les vitres et la porte
	_draw_interior()


func _draw_interior() -> void:
	var r := Rect2(STORE.position.x + 20, 360, STORE.size.x - 40, GROUND_Y - 360)
	vgrad(self, r, Color("#f6f0e2"), Color("#e8dfcb"))
	# néons du plafond
	for k in 6:
		box(self, Rect2(r.position.x + 40 + k * 220, 382, 150, 10), Color("#fffbea"), 5, 0.0)
	# rayonnages du fond
	for ux in 6:
		var x0 := r.position.x + ux * 225.0
		draw_rect(Rect2(x0, 400, 8, 196), Color("#c9ced8"))
	for sy in [452.0, 516.0, 580.0]:
		draw_rect(Rect2(r.position.x, sy, r.size.x, 7), Color("#b9bec8"))
		var x := r.position.x + 6.0
		var k := 0
		while x < r.end.x - 10.0:
			var w := 18.0 + 22.0 * h01(k, int(sy))
			var hgt := 26.0 + 26.0 * h01(k + 5, int(sy))
			var col: Color = PROD[(k * 3 + int(sy)) % PROD.size()]
			draw_rect(Rect2(x, sy - hgt, w, hgt), col)
			draw_rect(Rect2(x + 3, sy - hgt + 4, w - 6, 4), col.lightened(0.25))
			x += w + 4.0
			k += 1
	# sol (on le voit par les vitres, et par la porte jusqu'au seuil)
	vgrad(self, Rect2(r.position.x, 596, r.size.x, 104), Color("#efe8da"), Color("#ded3bd"))
	for k in 60:
		draw_circle(Vector2(r.position.x + h01(k, 5) * r.size.x, 600 + h01(k, 6) * 96), 2.0, PROD[k % PROD.size()].lerp(Color.WHITE, 0.4))
	# le robot nettoyeur, qui finit son travail derrière la vitrine de gauche
	var rx := WIN_L.position.x + 80.0 + (WIN_L.size.x - 160.0) * (0.5 + 0.5 * sin(t * 0.45))
	var face := 1.0 if cos(t * 0.45) > 0.0 else -1.0
	_draw_cleaner(Vector2(rx, 636), 160.0, face)
	# traînée propre et brillante derrière lui
	for k in 6:
		var px: float = rx - face * (30.0 + k * 22.0)
		draw_circle(Vector2(px, 632), 6.0 - k * 0.8, Color(1, 1, 1, 0.5 - k * 0.07))


## Le robot nettoyeur (comme dans le jeu), pieds en p, taille d'une case u.
func _draw_cleaner(p: Vector2, u: float, face: float) -> void:
	var T := _tmat() * Transform2D(0.0, Vector2(face * u, u), 0.0, p)
	draw_set_transform_matrix(_tmat() * Transform2D(0.0, Vector2(u, u * 0.3), 0.0, p))
	draw_circle(Vector2.ZERO, 0.32, Color(0, 0, 0, 0.2))
	draw_set_transform_matrix(T)
	var b := -absf(sin(t * 5.0)) * 0.012
	draw_set_transform_matrix(T * Transform2D(0.0, Vector2(0, b)))
	box(self, Rect2(-0.30, -0.16, 0.60, 0.16), Color("#2b2f3a"), 0.07, 0.014)
	for wx in [-0.18, 0.18]:
		draw_circle(Vector2(wx, -0.07), 0.065, Color("#3a3f4b"))
		draw_circle(Vector2(wx, -0.07), 0.025, Color("#9aa3b2"))
	box(self, Rect2(-0.28, -0.52, 0.56, 0.38), C_BODY, 0.10, 0.014)
	draw_rect(Rect2(-0.28, -0.30, 0.56, 0.10), C_BLUE)
	box(self, Rect2(-0.14, -0.82, 0.28, 0.30), C_BODY, 0.09, 0.014)
	box(self, Rect2(-0.10, -0.77, 0.20, 0.14), C_SCREEN, 0.045, 0.0)
	for ex in [-0.04, 0.03]:
		draw_arc(Vector2(ex, -0.69), 0.025, PI * 1.05, PI * 1.95, 6, C_EYE, 0.018)
	draw_circle(Vector2(0, -0.86), 0.07, Color("#ffb347", 0.25 + 0.15 * sin(t * 5.0)))
	draw_circle(Vector2(0, -0.86), 0.03, Color("#ffb347"))
	for k in 4:  # bulles de savon
		var a := float(k) * 1.6 + t * 2.4
		draw_arc(Vector2(cos(a) * 0.32, -0.06 - absf(sin(a * 1.3)) * 0.14), 0.035, 0, TAU, 10, Color(0.75, 0.9, 1.0, 0.9), 0.012)
	begin(self)


# ---------------------------------------------------------------- dessin : la façade

func _draw_facade(ci: Control) -> void:
	begin(ci)
	var d := _day()
	var s := STORE
	# mur, percé des vitrines et de la porte (dessiné en bandes autour des ouvertures)
	var wall := C_WALL.darkened(0.12 * (1.0 - d))
	ci.draw_rect(Rect2(s.position.x, s.position.y, s.size.x, WIN_L.position.y - s.position.y), wall)
	ci.draw_rect(Rect2(s.position.x, WIN_L.position.y, WIN_L.position.x - s.position.x, GROUND_Y - WIN_L.position.y), wall)
	ci.draw_rect(Rect2(WIN_L.end.x, WIN_L.position.y, DOOR.position.x - WIN_L.end.x, GROUND_Y - WIN_L.position.y), wall)
	ci.draw_rect(Rect2(DOOR.end.x, WIN_L.position.y, WIN_R.position.x - DOOR.end.x, GROUND_Y - WIN_L.position.y), wall)
	ci.draw_rect(Rect2(WIN_R.end.x, WIN_L.position.y, s.end.x - WIN_R.end.x, GROUND_Y - WIN_L.position.y), wall)
	ci.draw_rect(Rect2(WIN_L.position.x, WIN_L.end.y, WIN_L.size.x, GROUND_Y - WIN_L.end.y), wall)
	ci.draw_rect(Rect2(WIN_R.position.x, WIN_R.end.y, WIN_R.size.x, GROUND_Y - WIN_R.end.y), wall)
	# soubassement en pierre
	for wr in [WIN_L, WIN_R]:
		var b := Rect2(wr.position.x - 14, wr.end.y + 8, wr.size.x + 28, GROUND_Y - wr.end.y - 8)
		ci.draw_rect(b, Color("#b8b0a2").darkened(0.1 * (1.0 - d)))
		for k in 6:
			ci.draw_line(Vector2(b.position.x + k * 75 + 30, b.position.y), Vector2(b.position.x + k * 75 + 30, b.end.y), Color("#9d9587"), 2.0)
		ci.draw_line(Vector2(b.position.x, b.position.y + b.size.y / 2.0), Vector2(b.end.x, b.position.y + b.size.y / 2.0), Color("#9d9587"), 2.0)
	ci.draw_rect(Rect2(s.position.x, s.position.y, s.size.x, s.size.y), Color(0, 0, 0, 0), false, 3.0)
	ci.draw_polyline(PackedVector2Array([Vector2(s.position.x, GROUND_Y), s.position, Vector2(s.end.x, s.position.y), Vector2(s.end.x, GROUND_Y)]), OUTL, 3.0)
	# corniche
	box(ci, Rect2(s.position.x - 16, s.position.y - 18, s.size.x + 32, 24), Color("#d4ccbd"), 6, 3.0)
	# l'enseigne
	_draw_sign(ci)
	# l'auvent rayé
	_draw_awning(ci)
	# vitrines
	for wr in [WIN_L, WIN_R]:
		_draw_window(ci, wr)
	_draw_posters(ci)
	# porte (et sa grille)
	_draw_door(ci)
	# trottoir, bordure, rue
	_draw_street(ci)


func _draw_sign(ci: Control) -> void:
	var r := Rect2(STORE.position.x + 60, STORE.position.y + 22, STORE.size.x - 120, 118)
	box(ci, Rect2(r.position.x, r.position.y + 6, r.size.x, r.size.y), Color(0, 0, 0, 0.25), 18, 0.0)
	box(ci, r, C_SIGN, 18, 3.5)
	box(ci, Rect2(r.position.x + 10, r.position.y + 10, r.size.x - 20, 14), Color(1, 1, 1, 0.10), 7, 0.0)
	# logo : la tête du robot nettoyeur
	var lc := Vector2(r.position.x + 92, r.get_center().y + 4)
	ci.draw_line(lc + Vector2(0, -44), lc + Vector2(0, -60), OUTL, 6.0)
	disc(ci, lc + Vector2(0, -64), 9, Color("#ffb347"), 2.5)
	box(ci, Rect2(lc.x - 46, lc.y - 44, 92, 80), C_BODY, 24, 3.0)
	box(ci, Rect2(lc.x - 34, lc.y - 32, 68, 50), C_SCREEN, 14, 0.0)
	var happy := chosen >= 0 or hovered >= 0
	for side in [-1.0, 1.0]:
		var e := lc + Vector2(side * 15, -8)
		if happy:
			ci.draw_arc(e + Vector2(0, 4), 9, PI * 1.1, PI * 1.9, 8, C_EYE, 5.0)
		else:
			box(ci, Rect2(e.x - 7, e.y - 10, 14, 20), C_EYE, 7, 0.0)
	# lettres qui s'allument une à une (avec un petit clignotement), puis restent allumées
	var sz := 74.0
	var x := r.position.x + 170.0
	var y := r.get_center().y + 27.0
	var font := FONT_SANS_B
	for k in TITLE.length():
		var ch := TITLE[k]
		var on := _letter_on(k)
		var w := text_width(ch, sz, font)
		if ch != " ":
			var col := Color("#fffdf3") if on else Color("#9db5dd")
			if on:
				glow(ci, Vector2(x + w / 2.0, y - 26), 70, Color("#fff4c8", 0.45 * (1.0 - 0.7 * _day())), 4)
			# relief (lettres en caisson), contour sombre, puis la lettre
			for e in 4:
				text(ci, Vector2(x + 1.5 * e, y + 2.0 * e + 2.0), ch, sz, Color("#1c3f7d"), font)
			for o in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3)]:
				text(ci, Vector2(x, y) + o, ch, sz, OUTL, font)
			text(ci, Vector2(x, y), ch, sz, col, font)
		x += w + 3.0


func _letter_on(k: int) -> bool:
	var t0 := 0.4 + 0.09 * k
	var u := t - t0
	if chosen >= 0 and _menu[chosen][1] == "quit":
		return false  # on ferme : l'enseigne s'éteint
	if u < 0.0:
		return false
	if u < 0.22:
		return int(u * 40.0) % 3 != 1
	if k == 9 and fposmod(t, 9.0) < 0.15:  # une lettre fatiguée qui clignote parfois
		return false
	return true


func _draw_awning(ci: Control) -> void:
	var y0 := STORE.position.y + 160.0
	var y1 := y0 + 52.0
	var x0 := STORE.position.x + 20.0
	var x1 := STORE.end.x - 20.0
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x0 + 10, y0 + 56), Vector2(x1 - 10, y0 + 56), Vector2(x1 - 10, y0 + 76), Vector2(x0 + 10, y0 + 76)]),
		Color(0, 0, 0, 0.12))
	var n := 22
	var w := (x1 - x0) / float(n)
	for k in n:
		var col := C_BLUE if k % 2 == 0 else Color("#f4f6fa")
		var a := x0 + k * w
		ci.draw_colored_polygon(PackedVector2Array([Vector2(a + 8, y0), Vector2(a + w + 8, y0), Vector2(a + w, y1), Vector2(a, y1)]), col)
		# festons
		ci.draw_colored_polygon(PackedVector2Array([Vector2(a, y1), Vector2(a + w, y1), Vector2(a + w / 2.0, y1 + 16)]), col)
		ci.draw_polyline(PackedVector2Array([Vector2(a, y1), Vector2(a + w / 2.0, y1 + 16), Vector2(a + w, y1)]), OUTL, 2.5)
	ci.draw_line(Vector2(x0 + 8, y0), Vector2(x1 + 8, y0), OUTL, 3.0)
	ci.draw_line(Vector2(x0, y1), Vector2(x0 + 8, y0), OUTL, 3.0)
	ci.draw_line(Vector2(x1, y1), Vector2(x1 + 8, y0), OUTL, 3.0)
	ci.draw_rect(Rect2(x0, y0 + 4, x1 - x0, 8), Color(0, 0, 0, 0.10))


func _draw_window(ci: Control, r: Rect2) -> void:
	# vitre : un léger voile bleuté, des reflets en biais
	ci.draw_rect(r, Color(0.65, 0.8, 0.95, 0.16))
	for k in 3:
		var x := r.position.x + 40.0 + k * 150.0 + fposmod(t * 6.0, 40.0)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x, r.position.y), Vector2(x + 46, r.position.y),
			Vector2(x - 70, r.end.y), Vector2(x - 116, r.end.y)]), Color(1, 1, 1, 0.10))
	# cadre en aluminium, montant du milieu
	ci.draw_rect(r, Color("#5b6272"), false, 10.0)
	ci.draw_line(Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y), Color("#5b6272"), 8.0)
	ci.draw_rect(Rect2(r.position.x - 5, r.position.y - 5, r.size.x + 10, r.size.y + 10), OUTL, false, 2.5)
	# appui de fenêtre
	box(ci, Rect2(r.position.x - 18, r.end.y + 2, r.size.x + 36, 14), Color("#d4ccbd"), 4, 2.5)


func _draw_posters(ci: Control) -> void:
	# vitrine de gauche : affiche « PROMO »
	var p := Rect2(WIN_L.position.x + 24, WIN_L.position.y + 22, 140, 170)
	box(ci, p, Color("#ffde59"), 6, 2.5)
	text(ci, p.position + Vector2(70, 50), "PROMO", 30, Color("#d63c32"), FONT_SANS_B, HORIZONTAL_ALIGNMENT_CENTER)
	text(ci, p.position + Vector2(70, 108), "-20%", 48, Color("#23262e"), FONT_SANS_B, HORIZONTAL_ALIGNMENT_CENTER)
	text(ci, p.position + Vector2(70, 146), "sur les", 17, Color("#23262e"), FONT_SANS, HORIZONTAL_ALIGNMENT_CENTER)
	text(ci, p.position + Vector2(70, 164), "fraises", 17, Color("#23262e"), FONT_SANS_B, HORIZONTAL_ALIGNMENT_CENTER)
	# étiquette étoilée
	var st := Vector2(WIN_L.end.x - 70, WIN_L.position.y + 70)
	var pts := PackedVector2Array()
	for k in 24:
		var a := float(k) / 24.0 * TAU + t * 0.2
		pts.append(st + Vector2(cos(a), sin(a)) * (44.0 if k % 2 == 0 else 34.0))
	poly(ci, pts, Color("#e85d4a"), 2.5)
	text(ci, st + Vector2(0, -4), "NOUVEAU", 12, Color.WHITE, FONT_SANS_B, HORIZONTAL_ALIGNMENT_CENTER)
	text(ci, st + Vector2(0, 14), "robots", 14, Color.WHITE, FONT_SANS_B, HORIZONTAL_ALIGNMENT_CENTER)
	# vitrine de droite : horaires, suspendus
	var h := Rect2(WIN_R.position.x + 26, WIN_R.position.y + 10, 150, 50)
	ci.draw_line(Vector2(h.position.x + 30, WIN_R.position.y + 6), Vector2(h.position.x + 30, h.position.y), Color("#5b6272"), 2.0)
	ci.draw_line(Vector2(h.end.x - 30, WIN_R.position.y + 6), Vector2(h.end.x - 30, h.position.y), Color("#5b6272"), 2.0)
	box(ci, h, Color("#fffdf6"), 8, 2.5)
	var open := open_t >= 0.0 and t - open_t > 0.9
	text(ci, h.position + Vector2(75, 25), "OUVERT" if open else "FERMÉ", 22, Color("#2f9e55") if open else Color("#d63c32"), FONT_SANS_B,
		HORIZONTAL_ALIGNMENT_CENTER)
	text(ci, h.position + Vector2(75, 43), "8 h – 20 h", 14, Color("#23262e"), FONT_SANS, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_door(ci: Control) -> void:
	var r := DOOR
	var open := 0.0  # grille : 0 baissée, 1 levée
	var slide := 0.0  # portes : 0 fermées, 1 ouvertes
	if open_t >= 0.0:
		open = ease_out((t - open_t) / 0.9)
		slide = smooth((t - open_t - 0.75) / 0.5)
	# portes vitrées coulissantes (on voit l'intérieur à travers)
	var half := r.size.x / 2.0
	for side in [-1.0, 1.0]:
		var px: float = r.get_center().x + side * (half / 2.0 + slide * half * 0.82) - half / 2.0
		var pr := Rect2(px + 6, r.position.y + 8, half - 12, r.size.y - 10)
		ci.draw_rect(pr, Color(0.65, 0.8, 0.95, 0.18))
		ci.draw_rect(pr, Color("#5b6272"), false, 8.0)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(pr.position.x + 20, pr.position.y + 10), Vector2(pr.position.x + 50, pr.position.y + 10),
			Vector2(pr.position.x + 10, pr.end.y - 10), Vector2(pr.position.x - 20, pr.end.y - 10)]), Color(1, 1, 1, 0.12))
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, r.size.y), OUTL, false, 3.0)
	# bandeau « ENTRÉE » et voyant
	box(ci, Rect2(r.position.x + 70, r.position.y + 140, r.size.x - 140, 30), Color("#fffdf6", 0.9 * (1.0 - slide)), 6, 0.0)
	text(ci, Vector2(r.get_center().x, r.position.y + 162), "ENTRÉE", 18, Color(C_BLUE, 1.0 - slide), FONT_SANS_B, HORIZONTAL_ALIGNMENT_CENTER)
	var lit := open_t >= 0.0 and t - open_t > 0.9
	var lc := Vector2(r.end.x + 26, r.position.y + 120)
	box(ci, Rect2(lc.x - 13, lc.y - 13, 26, 26), Color("#3a3f4b"), 6, 2.5)
	var lcol := Color("#3ddc6a") if lit else Color("#ff4a3d")
	glow(ci, lc, 34, Color(lcol, 0.8), 4)
	ci.draw_circle(lc, 7, lcol)
	# coffre de la grille, au-dessus de la porte
	box(ci, Rect2(r.position.x - 10, r.position.y - 20, r.size.x + 20, 26), Color("#9aa1ad"), 5, 2.5)
	# grille (rideau à lames) : elle remonte quand le magasin ouvre
	var gh := (r.size.y) * (1.0 - open)
	if gh > 2.0:
		var g := Rect2(r.position.x + 2, r.position.y + 4, r.size.x - 4, gh)
		ci.draw_rect(g, Color("#b9bec8"))
		var y := g.position.y + 14.0
		while y < g.end.y:
			ci.draw_line(Vector2(g.position.x, y), Vector2(g.end.x, y), Color("#8d939e"), 3.0)
			ci.draw_line(Vector2(g.position.x, y + 3), Vector2(g.end.x, y + 3), Color("#d3d7de"), 2.0)
			y += 16.0
		ci.draw_rect(Rect2(g.position.x, g.end.y - 12, g.size.x, 12), Color("#6b7280"))
		ci.draw_rect(Rect2(g.get_center().x - 16, g.end.y - 10, 32, 6), Color("#3a3f4b"))
		ci.draw_rect(g, OUTL, false, 2.5)


func _draw_street(ci: Control) -> void:
	var d := _day()
	# trottoir
	var side := Color("#cfc7ba").lerp(Color("#ddd6ca"), d)
	ci.draw_rect(Rect2(-400, GROUND_Y, VW + 800, 132), side)
	for k in 30:  # dalles
		var x := -400.0 + k * 90.0
		ci.draw_line(Vector2(x, GROUND_Y), Vector2(x - 40, GROUND_Y + 132), side.darkened(0.08), 2.0)
	ci.draw_line(Vector2(-400, GROUND_Y + 60), Vector2(VW + 400, GROUND_Y + 60), side.darkened(0.06), 2.0)
	ci.draw_line(Vector2(-400, GROUND_Y), Vector2(VW + 400, GROUND_Y), OUTL, 3.0)
	# bordure et rue
	ci.draw_rect(Rect2(-400, GROUND_Y + 132, VW + 800, 16), Color("#a9a294"))
	ci.draw_line(Vector2(-400, GROUND_Y + 132), Vector2(VW + 400, GROUND_Y + 132), OUTL, 2.5)
	vgrad(ci, Rect2(-400, GROUND_Y + 148, VW + 800, 80), Color("#4a4e5a").lerp(Color("#5b606c"), d), Color("#3b3f4a"))
	ci.draw_rect(Rect2(-400, GROUND_Y + 226, VW + 800, 400), Color("#3b3f4a"))
	var k2 := 0
	while k2 < 14:
		ci.draw_rect(Rect2(-300 + k2 * 160, GROUND_Y + 186, 80, 7), Color("#e8e2d2", 0.7))
		k2 += 1
	# abri à caddies (sur la gauche du trottoir), avec une rangée de caddies emboîtés
	var ab := Rect2(-30, 560, 190, 160)
	ci.draw_line(Vector2(ab.position.x + 10, ab.position.y + 20), Vector2(ab.position.x + 10, ab.end.y), Color("#5b6272"), 6.0)
	ci.draw_line(Vector2(ab.end.x - 10, ab.position.y + 20), Vector2(ab.end.x - 10, ab.end.y), Color("#5b6272"), 6.0)
	box(ci, Rect2(ab.position.x - 10, ab.position.y, ab.size.x + 20, 26), C_SIGN, 6, 2.5)
	text(ci, Vector2(ab.get_center().x, ab.position.y + 19), "CADDIES", 15, Color.WHITE, FONT_SANS_B, HORIZONTAL_ALIGNMENT_CENTER)
	for k in 4:
		var cx := ab.position.x + 30.0 + k * 26.0
		var bas := PackedVector2Array([Vector2(cx, 640), Vector2(cx + 90, 640), Vector2(cx + 80, 690), Vector2(cx + 10, 690)])
		ci.draw_colored_polygon(bas, Color(0.79, 0.82, 0.86, 0.35))
		var loop := bas.duplicate()
		loop.append(bas[0])
		ci.draw_polyline(loop, Color("#6d7888"), 2.5)
		ci.draw_line(Vector2(cx - 6, 632), Vector2(cx + 4, 640), Color("#d63c32"), 6.0)
		ci.draw_circle(Vector2(cx + 16, 704), 6, Color("#333333"))
		ci.draw_circle(Vector2(cx + 76, 704), 6, Color("#333333"))
	# pot de fleurs près de la porte
	var pc := Vector2(DOOR.position.x - 44, GROUND_Y)
	poly(ci, PackedVector2Array([pc + Vector2(-26, 0), pc + Vector2(26, 0), pc + Vector2(32, -48), pc + Vector2(-32, -48)]), Color("#c96f45"), 2.5)
	for k in 5:
		var a := -PI / 2.0 + (k - 2) * 0.45
		disc(ci, pc + Vector2(0, -60) + Vector2(cos(a), sin(a)) * 26, 20, Color("#4f9a55"), 2.0)
	for k in 3:
		disc(ci, pc + Vector2(-14 + k * 14, -86 + (k % 2) * 10), 7, [Color("#e86fa6"), Color("#f2b134"), Color("#e85d4a")][k], 1.5)


# ---------------------------------------------------------------- dessin : premier plan

func _draw_fg(ci: Control) -> void:
	begin(ci)
	var d := _day()
	# voitures qui passent dans la rue
	for c in _cars:
		var u: float = (t - float(c.t0)) * float(c.v)
		var x: float = -260.0 + u if int(c.dir) > 0 else VW + 260.0 - u
		_car(ci, Vector2(x, GROUND_Y + 196), int(c.dir), c.col)
	# lampadaire (allumé à l'aube)
	var lp := Vector2(1520, GROUND_Y + 40)
	ci.draw_line(lp, lp + Vector2(0, -430), OUTL, 12.0)
	ci.draw_line(lp, lp + Vector2(0, -430), Color("#4b5160"), 8.0)
	ci.draw_line(lp + Vector2(0, -430), lp + Vector2(-60, -446), Color("#4b5160"), 8.0)
	box(ci, Rect2(lp.x - 96, lp.y - 456, 64, 22), Color("#3a3f4b"), 8, 2.5)
	if d < 0.85:
		var a := 1.0 - d / 0.85
		glow(ci, Vector2(lp.x - 64, lp.y - 430), 160, Color("#ffd98a", 0.8 * a), 7)
		box(ci, Rect2(lp.x - 90, lp.y - 438, 52, 10), Color("#fff1c2"), 4, 0.0)
	# pigeons qui picorent sur le trottoir (ils s'envolent quand le magasin ouvre)
	for k in 2:
		_pigeon(ci, k)
	# le menu : l'ardoise, ou notre liste de courses (tenue à la main)
	match menu_style:
		"ardoise":
			_draw_board(ci)
		"main":
			_draw_list(ci)

	# pénombre de l'aube, qui se dissipe
	if d < 1.0:
		ci.draw_rect(Rect2(-400, -400, VW + 800, VH + 800), Color(0.10, 0.12, 0.30, 0.22 * (1.0 - d)))
	# vignettage léger
	var dark := Color(0.05, 0.04, 0.08, 0.28)
	var clear := Color(0.05, 0.04, 0.08, 0.0)
	ci.draw_polygon(PackedVector2Array([Vector2(-400, 0), Vector2(110, 0), Vector2(110, VH), Vector2(-400, VH)]), PackedColorArray([dark, clear, clear, dark]))
	ci.draw_polygon(PackedVector2Array([Vector2(VW - 110, 0), Vector2(VW + 400, 0), Vector2(VW + 400, VH), Vector2(VW - 110, VH)]),
		PackedColorArray([clear, dark, dark, clear]))


func _pigeon(ci: Control, k: int) -> void:
	var base := Vector2(470.0 + k * 58.0, 822.0 - k * 6.0)
	var fly := -1.0
	if open_t >= 0.0:
		fly = t - open_t - 0.2 - 0.15 * k
	var p := base
	var flap := 0.0
	var face := 1.0 if k == 0 else -1.0
	if fly > 0.0:
		p += Vector2(face * 260.0 * fly, -340.0 * fly - 120.0 * fly * fly)
		flap = sin(t * 38.0)
		if p.y < -60.0:
			return
	var T := _tmat() * Transform2D(0.0, Vector2(face, 1.0), 0.0, p)
	if fly <= 0.0:  # ombre
		ci.draw_set_transform_matrix(T * Transform2D(0.0, Vector2(1.0, 0.3), 0.0, Vector2.ZERO))
		ci.draw_circle(Vector2.ZERO, 20, Color(0, 0, 0, 0.18))
	ci.draw_set_transform_matrix(T)
	var peck := 0.0 if fly > 0.0 else maxf(0.0, sin(t * 5.0 + k * 2.0)) * 10.0
	var body := Color("#8d93a3")
	ci.draw_line(Vector2(-4, -4), Vector2(-4, 0), Color("#e07a5f"), 3.0)
	ci.draw_line(Vector2(4, -4), Vector2(4, 0), Color("#e07a5f"), 3.0)
	poly(ci, PackedVector2Array([Vector2(-26, -14), Vector2(-14, -22), Vector2(10, -24), Vector2(18, -14), Vector2(8, -4), Vector2(-14, -6)]), body, 2.0)
	if fly > 0.0:  # ailes qui battent
		for side in [-1.0, 1.0]:
			poly(ci, PackedVector2Array([Vector2(-8, -18), Vector2(6, -18), Vector2(-4 + 6 * side, -18 - 26 * flap * side)]), body.darkened(0.15), 2.0)
	else:
		poly(ci, PackedVector2Array([Vector2(-12, -18), Vector2(6, -20), Vector2(-4, -10)]), body.darkened(0.15), 1.5)
	var hc := Vector2(18, -26 + peck)
	disc(ci, hc, 8, Color("#6b7385"), 2.0)
	ci.draw_arc(hc + Vector2(-4, 6), 6, 0, PI, 6, Color("#5fae8c"), 3.0)
	ci.draw_circle(hc + Vector2(3, -2), 1.8, OUTL)
	poly(ci, PackedVector2Array([hc + Vector2(7, -1), hc + Vector2(14, 2), hc + Vector2(7, 3)]), Color("#e8c07a"), 1.0)
	begin(ci)


func _car(ci: Control, p: Vector2, dir: int, col: Color) -> void:
	var T := _tmat() * Transform2D(0.0, Vector2(float(dir), 1.0), 0.0, p)
	ci.draw_set_transform_matrix(T)
	ci.draw_set_transform_matrix(T * Transform2D(0.0, Vector2(1.0, 0.18), 0.0, Vector2(0, 6)))
	ci.draw_circle(Vector2.ZERO, 120, Color(0, 0, 0, 0.25))
	ci.draw_set_transform_matrix(T)
	box(ci, Rect2(-120, -78, 240, 62), col, 26, 3.0)
	poly(ci, PackedVector2Array([Vector2(-70, -78), Vector2(50, -78), Vector2(20, -122), Vector2(-50, -122)]), col.lightened(0.05), 3.0)
	poly(ci, PackedVector2Array([Vector2(-58, -82), Vector2(-8, -82), Vector2(-8, -114), Vector2(-42, -114)]), Color("#cfe6f5"), 2.0)
	poly(ci, PackedVector2Array([Vector2(2, -82), Vector2(44, -82), Vector2(18, -114), Vector2(2, -114)]), Color("#cfe6f5"), 2.0)
	disc(ci, Vector2(112, -52), 8, Color("#fff1c2"), 2.0)
	ci.draw_rect(Rect2(-122, -48, 10, 12), Color("#e85d4a"))
	for wx in [-72.0, 72.0]:
		disc(ci, Vector2(wx, -16), 24, Color("#2b2f3a"), 3.0)
		disc(ci, Vector2(wx, -16), 10, Color("#9aa3b2"), 0.0)
		var a := t * 12.0
		ci.draw_line(Vector2(wx, -16) + Vector2(cos(a), sin(a)) * 9, Vector2(wx, -16) - Vector2(cos(a), sin(a)) * 9, Color("#6b7280"), 3.0)
	begin(ci)


func _draw_board(ci: Control) -> void:
	var b := BOARD
	# pieds du chevalet
	ci.draw_line(Vector2(b.position.x + 30, b.end.y - 20), Vector2(b.position.x + 4, b.end.y + 66), Color("#6b4a26"), 14.0)
	ci.draw_line(Vector2(b.end.x - 30, b.end.y - 20), Vector2(b.end.x - 4, b.end.y + 66), Color("#6b4a26"), 14.0)
	ci.draw_set_transform_matrix(_tmat() * Transform2D(0.0, Vector2(1.0, 0.25), 0.0, Vector2(b.get_center().x, b.end.y + 68)))
	ci.draw_circle(Vector2.ZERO, 170, Color(0, 0, 0, 0.22))
	begin(ci)
	box(ci, Rect2(b.position.x - 14, b.position.y - 14, b.size.x + 28, b.size.y + 28), Color("#9a6b3c"), 12, 3.0)
	box(ci, b, Color("#26332d"), 6, 2.5)
	# traces de craie effacée
	for k in 5:
		ci.draw_line(b.position + Vector2(30 + k * 50, 40 + 30 * h01(k, 3)), b.position + Vector2(80 + k * 44, 70 + 40 * h01(k, 4)),
			Color(1, 1, 1, 0.04), 18.0)
	var chalk := Color("#f3efe4")
	text(ci, Vector2(b.get_center().x, b.position.y + 52), "Au menu", 32, Color(chalk, 0.95), FONT_SANS_B, HORIZONTAL_ALIGNMENT_CENTER)
	ci.draw_line(Vector2(b.get_center().x - 70, b.position.y + 64), Vector2(b.get_center().x + 70, b.position.y + 62), Color(chalk, 0.6), 2.5)
	for i in _menu.size():
		var r := _item_rect(i)
		var act: bool = _menu[i][2]
		var hi := i == hovered or i == chosen
		var col := Color(chalk, 0.95 if act else 0.4)
		if not act and t - _sold_out_t < 0.4:
			col = Color("#ff9a8a")
		var y := r.position.y + 34.0
		var label: String = _menu[i][0]
		text(ci, Vector2(r.position.x + 30, y), label, 25, col, FONT_SANS)
		text(ci, Vector2(r.position.x + 30.8, y + 0.6), label, 25, Color(chalk, 0.25 if act else 0.1), FONT_SANS)
		if not act:  # rayé à la craie
			ci.draw_line(Vector2(r.position.x + 26, y - 9), Vector2(r.position.x + 34 + text_width(label, 25, FONT_SANS), y - 7), Color(chalk, 0.55), 2.5)
		if hi:
			var f := 1.0 if i != chosen else 0.6 + 0.4 * sin((t - chosen_t) * 24.0)
			ci.draw_line(Vector2(r.position.x + 4, y - 9), Vector2(r.position.x + 20, y - 9), Color("#ffd166", f), 4.0)
			ci.draw_line(Vector2(r.position.x + 13, y - 16), Vector2(r.position.x + 21, y - 9), Color("#ffd166", f), 4.0)
			ci.draw_line(Vector2(r.position.x + 13, y - 2), Vector2(r.position.x + 21, y - 9), Color("#ffd166", f), 4.0)
			var w := text_width(label, 25, FONT_SANS)
			var grow := 1.0 if i == chosen else ease_out(fposmod(t, 100.0) * 6.0)
			ci.draw_line(Vector2(r.position.x + 30, y + 8), Vector2(r.position.x + 30 + w * grow, y + 6), Color("#ffd166", f), 3.0)
	# petit dessin à la craie : le robot nettoyeur
	var dc := Vector2(b.end.x - 40, b.end.y - 26)
	ci.draw_rect(Rect2(dc.x - 18, dc.y - 14, 36, 22), Color(chalk, 0.0))
	ci.draw_polyline(rr_pts(Rect2(dc.x - 18, dc.y - 14, 36, 22), 6), Color(chalk, 0.7), 2.0, true)
	ci.draw_polyline(rr_pts(Rect2(dc.x - 10, dc.y - 32, 20, 18), 5), Color(chalk, 0.7), 2.0, true)
	ci.draw_circle(dc + Vector2(-9, 10), 4, Color(chalk, 0.7))
	ci.draw_circle(dc + Vector2(9, 10), 4, Color(chalk, 0.7))



# ---------------------------------------------------------------- le menu : notre liste de courses

## Repère du papier → repère virtuel : la liste se balance un peu dans notre main (on respire), puis
## on la baisse quand on entre dans le magasin.
func _paper_xform() -> Transform2D:
	var lower := 0.0
	if chosen >= 0 and (_menu[chosen][1] == "new" or _menu[chosen][1] == "load"):
		var x := clampf((t - chosen_t - 0.8) / 0.9, 0.0, 1.0)
		lower = x * x * 760.0
	return Transform2D(-0.06 + 0.012 * sin(t * 1.3), Vector2(1090, 372 + 5.0 * sin(t * 0.9) + lower))


func _list_item_rect(i: int) -> Rect2:
	return Rect2(40, 98 + i * 58, 320, 56)


## Contour du papier, déchiré en haut (arraché d'un bloc-notes).
func _paper_pts(off: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 24
	for k in n + 1:
		pts.append(off + Vector2(PAPER.x * k / n, 4.0 * h01(k, 11) + (3.0 if k % 2 == 0 else 0.0)))
	pts.append(off + PAPER)
	pts.append(off + Vector2(0, PAPER.y))
	return pts


## Écriture au stylo, un peu penchée, dans le repère du papier T.
func _ink(ci: Control, T: Transform2D, pos: Vector2, s: String, sz: float, col: Color, bold := false) -> void:
	_local = T * Transform2D(0.0, Vector2.ONE, -0.18, pos)
	text(ci, Vector2.ZERO, s, sz, col, FONT_SANS_B if bold else FONT_SANS)
	_local = T
	begin(ci)


func _draw_list(ci: Control) -> void:
	var T := _paper_xform()
	_local = T
	begin(ci)
	_draw_hand(ci, false)  # la main, derrière le papier
	_local = T
	begin(ci)
	ci.draw_colored_polygon(_paper_pts(Vector2(10, 12)), Color(0, 0, 0, 0.22))
	var pts := _paper_pts(Vector2.ZERO)
	ci.draw_colored_polygon(pts, Color("#fbf8ef"))
	for k in range(3, 16):  # lignes du bloc
		ci.draw_line(Vector2(0, 29.0 * k + 8.0), Vector2(PAPER.x, 29.0 * k + 8.0), Color("#9cc3e6", 0.5), 1.5)
	ci.draw_line(Vector2(48, 10), Vector2(48, PAPER.y), Color("#e88a8a", 0.6), 1.5)
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, OUTL, 2.0, true)
	_ink(ci, T, Vector2(64, 66), "Liste de courses", 28, INK, true)
	ci.draw_polyline(PackedVector2Array([Vector2(60, 77), Vector2(124, 81), Vector2(194, 76), Vector2(266, 80), Vector2(310, 77)]), Color(INK, 0.8), 2.5, true)
	for i in _menu.size():
		var r := _list_item_rect(i)
		var y := r.position.y + 40.0
		var act: bool = _menu[i][2]
		var label: String = _menu[i][0]
		var shake := 0.0
		var col := INK if act else Color(PENCIL, 0.7)
		if not act and t - _sold_out_t < 0.4:
			col = Color("#d63c32")
			shake = sin((t - _sold_out_t) * 60.0) * 3.0
		# case à cocher, tracée à la main
		var b := Vector2(62 + shake, y - 25)
		ci.draw_polyline(PackedVector2Array([b + Vector2(1, 0), b + Vector2(26, 2), b + Vector2(25, 27), b + Vector2(-1, 26), b + Vector2(1, -1)]), Color(col, 0.9), 2.2, true)
		_ink(ci, T, Vector2(104 + shake, y), label, 25, col)
		if not act:  # rien à reprendre : un petit trait au crayon dans la case
			ci.draw_line(b + Vector2(7, 14), b + Vector2(19, 13), Color(PENCIL, 0.8), 2.5)
		var hi := i == hovered or i == chosen
		if hi and act:  # coche au stylo rouge, tracée d'un geste
			var f := ease_out((t - (chosen_t if i == chosen and i != _last_hov else _hov_t)) * 5.0)
			if i == chosen:
				f = 1.0
			var c0 := b + Vector2(4, 12)
			var c1 := b + Vector2(12, 24)
			var c2 := b + Vector2(34, -10)
			var red := Color("#d63c32")
			if f < 0.35:
				ci.draw_line(c0, c0.lerp(c1, f / 0.35), red, 4.0, true)
			else:
				ci.draw_line(c0, c1, red, 4.0, true)
				ci.draw_line(c1, c1.lerp(c2, (f - 0.35) / 0.65), red, 4.0, true)
		if i == chosen:  # et on barre la ligne
			var g := ease_out((t - chosen_t - 0.15) / 0.35)
			if g > 0.0:
				var w := text_width(label, 25, FONT_SANS) + 16.0
				ci.draw_line(Vector2(98, y - 9), Vector2(98 + w * g, y - 11), Color(INK, 0.9), 3.0, true)
	# en bas : une ligne qui n'a rien à voir, au crayon, et le petit robot dessiné au stylo
	var yb := _list_item_rect(_menu.size()).position.y + 34.0
	_ink(ci, T, Vector2(104, yb), "+ du lait !", 22, Color(PENCIL, 0.85))
	var dc := Vector2(PAPER.x - 56, PAPER.y - 78)
	ci.draw_polyline(rr_pts(Rect2(dc.x - 20, dc.y - 12, 40, 24), 7), Color(INK, 0.75), 2.0, true)
	ci.draw_polyline(rr_pts(Rect2(dc.x - 12, dc.y - 32, 24, 20), 6), Color(INK, 0.75), 2.0, true)
	ci.draw_circle(dc + Vector2(-5, -22), 2.2, Color(INK, 0.75))
	ci.draw_circle(dc + Vector2(5, -22), 2.2, Color(INK, 0.75))
	ci.draw_circle(dc + Vector2(-11, 14), 4, Color(INK, 0.75))
	ci.draw_circle(dc + Vector2(11, 14), 4, Color(INK, 0.75))
	_draw_hand(ci, true)  # le pouce, devant
	_local = Transform2D.IDENTITY
	begin(ci)


## Ellipse pleine avec contour.
func _ell(ci: Control, c: Vector2, rx: float, ry: float, fill: Color, w := 2.5) -> void:
	var pts := PackedVector2Array()
	for k in 28:
		var a := TAU * k / 28.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	poly(ci, pts, fill, w)


const SKIN_ME := Color("#e7b48f")
const SLEEVE_ME := Color("#4f7fc4")


## Courbe lisse (Catmull-Rom) passant par les points, fermée.
static func spline(pts: Array, seg := 8) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var p0: Vector2 = pts[(i - 1 + n) % n]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[(i + 1) % n]
		var p3: Vector2 = pts[(i + 2) % n]
		for k in seg:
			var u := float(k) / seg
			var u2 := u * u
			var u3 := u2 * u
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3))
	return out


## Notre main gauche, qui tient la liste par le coin en bas à gauche (repère du papier) : la manche
## et la main derrière le papier, puis le pouce posé devant.
func _draw_hand(ci: Control, front: bool) -> void:
	var y0 := PAPER.y
	if not front:
		# la manche (le poignet sort d'un revers), puis la main : fine, elle s'élargit vers le haut ;
		# les doigts sont derrière le papier, seul le bord de l'index dépasse à gauche
		poly(ci, spline([Vector2(-62, y0 + 104), Vector2(-8, y0 + 96), Vector2(58, y0 + 102), Vector2(80, y0 + 190),
			Vector2(90, y0 + 420), Vector2(-120, y0 + 420), Vector2(-96, y0 + 190)], 6), SLEEVE_ME, 2.5)
		poly(ci, spline([Vector2(-34, y0 + 92), Vector2(-40, y0 + 52), Vector2(-36, y0 + 10), Vector2(-22, y0 - 26),
			Vector2(-4, y0 - 40), Vector2(30, y0 - 20), Vector2(52, y0 + 30), Vector2(48, y0 + 86), Vector2(8, y0 + 104)], 8), SKIN_ME, 2.5)
		poly(ci, spline([Vector2(-66, y0 + 96), Vector2(-6, y0 + 86), Vector2(62, y0 + 92), Vector2(66, y0 + 122),
			Vector2(-4, y0 + 118), Vector2(-70, y0 + 126)], 6), SLEEVE_ME.lightened(0.18), 2.5)
		ci.draw_polyline(PackedVector2Array([Vector2(-30, y0 - 6), Vector2(-22, y0 + 14), Vector2(-10, y0 + 26)]), Color(OUTL, 0.3), 2.0, true)
		return
	var th := [Vector2(12, y0 + 58), Vector2(22, y0 + 14), Vector2(42, y0 - 22), Vector2(62, y0 - 42), Vector2(84, y0 - 40),
		Vector2(90, y0 - 22), Vector2(78, y0 + 4), Vector2(64, y0 + 38), Vector2(58, y0 + 66)]
	poly(ci, spline(th), SKIN_ME, 2.5)
	ci.draw_polyline(PackedVector2Array([Vector2(72, y0 + 14), Vector2(80, y0 - 6), Vector2(86, y0 - 22)]), SKIN_ME.darkened(0.12), 5.0, true)
	poly(ci, spline([Vector2(66, y0 - 34), Vector2(78, y0 - 38), Vector2(84, y0 - 28), Vector2(76, y0 - 18), Vector2(64, y0 - 22)], 5), SKIN_ME.lightened(0.3), 1.5)
