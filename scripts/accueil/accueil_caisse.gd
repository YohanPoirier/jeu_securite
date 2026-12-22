extends "res://scripts/accueil/base_accueil.gd"
## Écran d'accueil « la caisse » : gros plan sur une caisse du magasin. À gauche, la tête du caissier
## robot (ses yeux suivent la souris, clignent, regardent les articles qu'on scanne) ; au milieu, le
## tapis roulant qui amène des articles au scanner, puis dans le sac ; au-dessus, l'afficheur ; à
## droite, l'imprimante de caisse d'où sort le ticket : ses lignes sont le menu.

const TITLE := "PY MARKET"

# couleurs (celles du jeu)
const C_WALL := Color("#efe7d6")
const C_CEIL := Color("#ddd3c0")
const C_BODY := Color("#f4f6fa")
const C_BLUE := Color("#2f7fe0")
const C_SCREEN := Color("#11213a")
const C_EYE := Color("#6fe8ff")
const C_BEACON := Color("#ffb347")
const C_COUNTER := Color("#d9dce2")
const C_FRONT := Color("#3c4a66")
const C_RUBBER := Color("#2a2e37")
const C_PAPER := Color("#fffdf6")
const C_INK := Color("#23262e")
const PROD := [Color("#e85d4a"), Color("#f2b134"), Color("#4a90d9"), Color("#5cb85c"), Color("#9b59b6"),
	Color("#3fb6b0"), Color("#e86fa6")]

# géométrie (repère 1600 × 900)
const HEAD_C := Vector2(272, 300)
const COUNTER_Y := 600.0
const BELT := Rect2(575, 612, 660, 40)
const SCAN := Rect2(478, 612, 88, 40)
const SCAN_X := 522.0
const BAG := Rect2(318, 520, 128, 120)
const PRINTER := Rect2(1262, 532, 296, 108)
const TICKET_W := 262.0
const SLOT_Y := 540.0
const LINE_H := 25.0
const BELT_SPEED := 92.0

# articles : nom (pour l'afficheur), prix, sorte de dessin
const ITEMS := [["POMME", "0,45", "pomme"], ["LAIT", "1,09", "brique"], ["PETITS POIS", "0,89", "boite"],
	["CEREALES", "2,79", "cereales"], ["EAU", "0,55", "bouteille"], ["BANANES", "1,49", "bananes"],
	["BAGUETTE", "1,10", "baguette"], ["CONFITURE", "2,35", "pot"], ["TOMATE", "0,30", "tomate"],
	["JUS D'ORANGE", "1,99", "brique"], ["SARDINES", "1,25", "boite"], ["SODA", "0,99", "canette"]]

const LED_FONT := {
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"], "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
	"C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."], "D": ["###..", "#..#.", "#...#", "#...#", "#...#", "#..#.", "###.."],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"], "F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
	"G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".####"], "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"I": [".###.", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."], "J": ["..###", "...#.", "...#.", "...#.", "...#.", "#..#.", ".##.."],
	"K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"], "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
	"M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"], "N": ["#...#", "#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#"],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."], "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
	"Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"], "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
	"S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."], "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."], "V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
	"W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "#.#.#", ".#.#."], "X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
	"Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."], "Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
	"0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."], "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
	"2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"], "3": ["#####", "...#.", "..#..", "...#.", "....#", "#...#", ".###."],
	"4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."], "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
	"6": ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."], "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
	"8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."], "9": [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."],
	",": ["...", "...", "...", "...", ".##", "..#", ".#."], ".": ["..", "..", "..", "..", "..", "##", "##"],
	"!": ["#", "#", "#", "#", "#", ".", "#"], ":": ["..", "##", "##", "..", "##", "##", ".."], "'": ["#", "#", ".", ".", ".", ".", "."],
	"-": [".....", ".....", ".....", ".###.", ".....", ".....", "....."], " ": ["...", "...", "...", "...", "...", "...", "..."],
	"€": ["..###", ".#...", "####.", ".#...", "####.", ".#...", "..###"], "(": ["..#", ".#.", "#..", "#..", "#..", ".#.", "..#"],
	")": ["#..", ".#.", "..#", "..#", "..#", ".#.", "#.."], "\"": ["#.#", "#.#", "...", "...", "...", "...", "..."],
	">": ["#...", ".#..", "..#.", "...#", "..#.", ".#..", "#..."], "_": [".....", ".....", ".....", ".....", ".....", ".....", "#####"],
}

var crowd  # personnages au fond, dans l'allée (flous)
var _front: Control
var _menu: Array = []  # [libellé, action, actif]
var hovered := -1
var selected := -1  # clavier
var chosen := -1  # ligne cliquée (animation de sortie)
var chosen_t := 0.0
var _lines_y: Array = []  # ordonnées (dans le ticket) des lignes du menu
var ticket_h := 0.0
var print_t0 := 0.35  # début de l'impression du ticket
var _items: Array = []  # articles sur le tapis : {k, x, scanned, bag_t}
var _next_item := 1.0
var _item_n := 0
var _led_msg := ""
var _led_until := 0.0
var _bips: Array = []  # {x, t0, price}
# yeux
var eye := Vector2.ZERO  # décalage actuel
var eye_target := Vector2(0, 0)
var _idle_target := Vector2(800, 380)
var _next_idle := 0.5
var _blink_at := 1.6
var _blink2 := false
var _mouse_seen := -10.0
var _mouse_v := Vector2(800, 450)
var _hand_bump := 0.0
var _bg_people: Array = []
var _bubble := ""
var _poke_t := -10.0
var _dark := 0.0
var _torn := false  # le ticket est parti (jusqu'au prochain retour à l'accueil)
var _torn_t := 0.0
var _bubble_t := 0.0


func _ready() -> void:
	super._ready()
	crowd = add_crowd()
	crowd.host = self
	_front = add_layer(_draw_front)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var outfits := _outfits(8, rng)
	for i in 7:
		_bg_people.append({"x0": rng.randf_range(-200, 1800), "v": rng.randf_range(28, 46) * (1 if i % 2 == 0 else -1),
			"y": rng.randf_range(612, 640), "tenue": outfits[i], "look": rng.randi_range(0, 99),
			"cart": rng.randf() < 0.55, "phase": rng.randf() * 3.0, "pause_ph": rng.randf() * TAU})
	_build_menu()
	for k in 3:  # quelques articles déjà sur le tapis
		_items.append({"k": (ITEMS.size() - 3 + k) % ITEMS.size(), "x": 690.0 + 205.0 * k, "scanned": false, "bag_t": -1.0, "t0": -9.0})
	_next_item = 1.4


func refresh(save_exists: bool) -> void:
	super.refresh(save_exists)
	_build_menu()
	chosen = -1
	hovered = -1
	print_t0 = t + 0.3  # un nouveau ticket s'imprime
	_torn = false


func _build_menu() -> void:
	_menu = [["NOUVELLE PARTIE", "new", true], ["CONTINUER", "load", has_save], ["CHOISIR UN NIVEAU", "level", true]]
	if not OS.has_feature("web"):
		_menu.append(["QUITTER", "quit", true])


## Tenues tirées comme dans le jeu (mêmes nombres de choix), sans sosies.
func _outfits(n: int, rng: RandomNumberGenerator) -> Array:
	var out := []
	var used := {}
	while out.size() < n:
		var tn := {"hs": rng.randi_range(0, 6), "hc": rng.randi_range(0, 6), "sk": rng.randi_range(0, 5), "ts": rng.randi_range(0, 3),
			"tc": rng.randi_range(0, 9), "bs": rng.randi_range(0, 2), "bc": rng.randi_range(0, 5), "ac": rng.randi_range(0, 7)}
		if used.has(tn.tc):
			continue
		used[tn.tc] = true
		out.append(tn)
	return out


# ---------------------------------------------------------------- animation

func _tick(delta: float) -> void:
	# toujours là après avoir détaché le ticket (une fenêtre de confirmation s'est ouverte, puis on l'a
	# fermée) : un nouveau ticket s'imprime
	if _torn and t - _torn_t > 1.2:
		_torn = false
		print_t0 = t
	# le ticket s'imprime au début
	var full := _ticket_full_h()
	ticket_h = full * clampf((t - print_t0) / 2.6, 0.0, 1.0)
	# articles sur le tapis
	if t >= _next_item:
		var sep := _item_n % 6 == 5
		_items.append({"k": -1 if sep else (_item_n - _item_n / 6) % ITEMS.size(), "x": BELT.end.x - 70.0, "scanned": false,
			"bag_t": -1.0, "t0": t})
		_item_n += 1
		_next_item = t + 2.15
	for it in _items:
		if it.bag_t < 0.0:
			it.x -= BELT_SPEED * delta
			if int(it.k) < 0:  # la barre « client suivant » : le robot la reprend au bout du tapis
				if it.x <= BELT.position.x + 60.0:
					it.bag_t = t
					_hand_bump = t
				continue
			if not it.scanned and it.x <= SCAN_X:
				it.scanned = true
				_bips.append({"x": SCAN_X, "t0": t, "price": ITEMS[it.k][1]})
				_led_msg = "%s  %s €" % [ITEMS[it.k][0], ITEMS[it.k][1]]
				_led_until = t + 1.9
				_hand_bump = t
			if it.x <= BAG.get_center().x + 6.0:
				it.bag_t = t
				it["slot"] = _item_n % 4
	# dans le sac : les articles restent (on en garde quatre, qui dépassent du sac)
	var in_bag := _items.filter(func(it): return it.bag_t >= 0.0 and int(it.k) >= 0)
	while in_bag.size() > 4:
		_items.erase(in_bag.pop_front())
	_items = _items.filter(func(it): return it.bag_t < 0.0 or int(it.k) >= 0 or t - it.bag_t < 0.6)
	_bips = _bips.filter(func(b): return t - b.t0 < 1.1)
	# où regardent les yeux
	var mv := to_virtual(get_local_mouse_position())
	if mv.distance_to(_mouse_v) > 2.0:
		_mouse_seen = t
		_mouse_v = mv
	var target: Vector2
	var scanning := _items.filter(func(it): return it.scanned and it.bag_t < 0.0 and it.x > BAG.end.x - 20.0)
	if chosen >= 0:
		target = _line_pos(chosen)
	elif hovered >= 0:
		target = _line_pos(hovered)
	elif not scanning.is_empty() and t - _hand_bump < 0.9:
		target = Vector2(scanning[0].x, 600)
	elif t - _mouse_seen < 2.5:
		target = _mouse_v
	else:
		if t >= _next_idle:
			var r := h01(int(t * 10.0), 3)
			_idle_target = [Vector2(900, 650), Vector2(1400, 300), Vector2(560, 620), Vector2(700, 120), Vector2(1100, 640),
				Vector2(200, 700)][int(r * 6.0) % 6]
			_next_idle = t + 1.2 + 1.6 * h01(int(t * 7.0), 5)
		target = _idle_target
	var d := target - (HEAD_C + Vector2(0, _head_bob()))
	eye_target = Vector2(clampf(d.x * 0.045, -30.0, 30.0), clampf(d.y * 0.045, -19.0, 19.0))
	eye = eye.lerp(eye_target, 1.0 - exp(-delta * 14.0))
	# clignements
	if t >= _blink_at + 0.18:
		_blink2 = h01(int(t * 13.0), 9) < 0.25
		_blink_at = t + (0.25 if _blink2 else 2.4 + 2.6 * h01(int(t * 11.0), 2))
	# bulle du robot
	var wanted := ""
	if chosen >= 0:
		wanted = ["C'est parti !", "On reprend !", "Quel rayon ?", "À bientôt !"][_menu_index(_menu[chosen][1])]
	elif hovered >= 0:
		wanted = ["Une nouvelle journée ?", "On reprend où on en était ?", "Choisis ton niveau !", "Déjà ?"][_menu_index(_menu[hovered][1])]
		if not _menu[hovered][2]:
			wanted = "Rien à reprendre…"
	elif t > print_t0 + 0.55 and t < print_t0 + 3.2:
		wanted = "Bonjour !"
	if t - _poke_t < 1.6 and chosen < 0 and hovered < 0:
		wanted = _bubble
	if wanted != _bubble:
		_bubble = wanted
		_bubble_t = t
	# sortie
	var tears: bool = chosen >= 0 and (_menu[chosen][1] == "new" or _menu[chosen][1] == "load")
	if chosen >= 0 and t - chosen_t > (1.05 if tears else 0.6):
		var act: String = _menu[chosen][1]
		chosen = -1
		_torn = tears
		_torn_t = t
		match act:
			"new": new_game.emit()
			"load": load_game.emit()
			"level": choose_level.emit()
			"quit": quit_game.emit()
	# personnages au fond
	var ppl := []
	for p in _bg_people:
		var span := 2100.0
		var x: float = fposmod(p.x0 + p.v * t + 200.0, span) - 250.0
		var stop := sin(t * 0.35 + p.pause_ph) > 0.82  # ils s'arrêtent parfois devant un rayon
		if stop:
			x = fposmod(p.x0 + p.v * (t - fposmod(t * 0.35 + p.pause_ph, TAU) / 0.35) + 200.0, span) - 250.0
		ppl.append({"feet": Vector2(x, p.y + 6.0), "u": 126.0, "tenue": p.tenue, "look": p.look, "face": 1 if p.v > 0 else -1,
			"moving": not stop, "vert": -1 if stop else 0, "cart": p.cart, "inside": true, "phase": p.phase, "pace": 1.3,
			"tint": Color(0.93, 0.92, 0.9)})
	ppl.sort_custom(func(a, b): return a.feet.y < b.feet.y)
	crowd.people = ppl


## Néon i allumé (1) ou éteint (0) : au début, chacun clignote puis reste allumé.
func _neon_on(i: int) -> float:
	var t0 := 0.15 + 0.35 * i
	var u := t - t0
	if u < 0.0:
		return 0.0
	if u < 0.28:
		return 1.0 if int(u * 30.0) % 3 != 1 else 0.0
	return 1.0


func _menu_index(act: String) -> int:
	return ["new", "load", "level", "quit"].find(act)


func _head_bob() -> float:
	return sin(t * 1.7) * 3.0


# ---------------------------------------------------------------- ticket : géométrie

func _ticket_x() -> float:
	return PRINTER.get_center().x - TICKET_W / 2.0


func _ticket_full_h() -> float:
	var lay := _ticket_layout()
	return float(lay[lay.size() - 1].y)


## Haut du ticket (repère virtuel) : il sort de la fente de l'imprimante.
func _ticket_top() -> float:
	return SLOT_Y - ticket_h


func _line_pos(i: int) -> Vector2:
	if i < 0 or i >= _lines_y.size():
		return Vector2(1400, 300)
	return Vector2(_ticket_x() + TICKET_W * 0.45, _ticket_top() + float(_lines_y[i]) - 7.0)


func _line_at(v: Vector2) -> int:
	if ticket_h < _ticket_full_h() - 1.0:
		return -1
	var x0 := _ticket_x()
	if v.x < x0 or v.x > x0 + TICKET_W:
		return -1
	for i in _lines_y.size():
		var y := _ticket_top() + float(_lines_y[i])
		if v.y >= y - LINE_H + 5.0 and v.y < y + 7.0:
			return i
	return -1


func _gui_input(ev: InputEvent) -> void:
	if chosen >= 0:
		return
	if ev is InputEventMouseMotion:
		hovered = _line_at(to_virtual(ev.position))
		if hovered >= 0:
			selected = -1
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovered >= 0 and _menu[hovered][2] else Control.CURSOR_ARROW
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var i := _line_at(to_virtual(ev.position))
		if i >= 0:
			_choose(i)
		elif ticket_h < _ticket_full_h():
			print_t0 = minf(print_t0, t - 2.6)  # un clic pendant l'impression : on va au bout
		elif to_virtual(ev.position).distance_to(HEAD_C) < 170.0:  # on tapote le robot
			_bubble = ["Bip boop !", "Hé, ça chatouille !", "Je compte sur toi.", "J'adore les listes.", "print(\"Coucou\")"][int(t * 7.0) % 5]
			_bubble_t = t
			_blink_at = t
			_poke_t = t


func _unhandled_key_input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or chosen >= 0 or not ev.is_pressed():
		return
	var n := _menu.size()
	if ev.is_action("ui_down"):
		selected = (maxi(selected, hovered) + 1) % n
		hovered = selected
	elif ev.is_action("ui_up"):
		selected = (maxi(selected, hovered) - 1 + n) % n if maxi(selected, hovered) >= 0 else n - 1
		hovered = selected
	elif ev.is_action("ui_accept") and hovered >= 0:
		_choose(hovered)


func _choose(i: int) -> void:
	if not _menu[i][2]:
		_bubble = "Rien à reprendre…"
		_bubble_t = t
		return
	chosen = i
	chosen_t = t


# ---------------------------------------------------------------- dessin : le fond

func _draw() -> void:
	_update_frame()
	begin(self)
	# mur et plafond
	vgrad(self, Rect2(-400, 0, VW + 800, 620), Color("#f3ecdc"), Color("#e6dcc7"))
	draw_rect(Rect2(-400, -400, VW + 800, 474), C_CEIL)
	draw_rect(Rect2(-400, 72, VW + 800, 5), Color("#cbbfa8"))
	for k in range(-1, 7):  # dalles du plafond
		draw_line(Vector2(k * 280 + 60, 0), Vector2(k * 280 + 60, 72), Color("#cfc5b1"), 2.0)
	# néons : ils s'allument l'un après l'autre à l'ouverture (avec un petit clignotement)
	var li := 0
	for lx in [120.0, 640.0, 1160.0]:
		var on := _neon_on(li)
		if on > 0.5:
			draw_rect(Rect2(lx - 30, 26, 380, 54), Color(1.0, 0.98, 0.88, 0.10))
		box(self, Rect2(lx, 34, 320, 20), Color("#fffbea") if on > 0.5 else Color("#c9c3b4"), 8, 2.0, Color("#bdb39f"))
		li += 1
	# rayonnages du fond (flous : pas de contour, couleurs fondues dans le mur)
	var haze := Color("#e9e1cf")
	for ux in range(-1, 8):
		var x0 := float(ux) * 250.0 - 40.0
		draw_rect(Rect2(x0, 150, 10, 470), haze.darkened(0.18))
	for sy in [210.0, 300.0, 390.0, 480.0, 570.0]:
		draw_rect(Rect2(-400, sy, VW + 800, 9), haze.darkened(0.16))
		var k := 0
		var x := -380.0
		while x < VW + 380.0:
			var w := 26.0 + 30.0 * h01(k, int(sy))
			var hgt := 34.0 + 36.0 * h01(k + 7, int(sy))
			var col: Color = PROD[(k * 3 + int(sy / 90.0)) % PROD.size()]
			col = col.lerp(haze, 0.58)
			draw_rect(Rect2(x, sy - hgt, w, hgt), col)
			draw_rect(Rect2(x + 3, sy - hgt + 6, w - 6, 5), col.lightened(0.18))
			x += w + 6.0 + 10.0 * h01(k + 3, int(sy))
			k += 1


# ---------------------------------------------------------------- dessin : le premier plan

func _draw_front(ci: Control) -> void:
	begin(ci)
	# voile : le fond (rayons, personnages) reste un peu flou derrière la caisse
	ci.draw_rect(Rect2(-400, 77, VW + 800, 560), Color(0.94, 0.91, 0.85, 0.42))
	# pénombre tant que les néons ne sont pas tous allumés
	var lit := (_neon_on(0) + _neon_on(1) + _neon_on(2)) / 3.0
	if lit < 1.0:
		_dark = 0.45 * (1.0 - lit)
	else:
		_dark = 0.0
	_draw_led_display(ci)
	_draw_robot(ci)
	_draw_counter(ci)
	_draw_items(ci)
	_draw_printer_and_ticket(ci)
	_draw_cart_fg(ci)
	if _dark > 0.0:
		ci.draw_rect(Rect2(-400, -400, VW + 800, VH + 800), Color(0.04, 0.05, 0.1, _dark))
	_draw_bubble(ci)
	_draw_vignette(ci)


# --- l'afficheur client (points lumineux), suspendu au plafond
func _draw_led_display(ci: Control) -> void:
	var r := Rect2(690, 118, 470, 92)
	for cx in [r.position.x + 60, r.end.x - 60]:
		ci.draw_line(Vector2(cx, 74), Vector2(cx, r.position.y), Color("#7d776a"), 3.0)
	box(ci, r, Color("#30343e"), 16, 3.0)
	# numéro de la caisse, allumé (caisse ouverte)
	var lc := Vector2(r.end.x + 36, r.get_center().y)
	ci.draw_line(lc + Vector2(-38, 0), lc + Vector2(-22, 0), OUTL, 8.0)
	glow(ci, lc, 60, Color("#3ddc6a", 0.7), 5)
	disc(ci, lc, 30, Color("#3ddc6a"), 3.0)
	disc(ci, lc, 23, Color("#8ff0ad"), 0.0)
	text(ci, lc + Vector2(0, 12), "2", 34, Color("#0f3d1e"), FONT_MONO_B, HORIZONTAL_ALIGNMENT_CENTER)
	var scr := Rect2(r.position.x + 16, r.position.y + 14, r.size.x - 32, r.size.y - 28)
	box(ci, scr, Color("#0b0d0c"), 8, 0.0)
	var msg := "BIENVENUE A LA CAISSE 2   -   PROGRAMMEZ VOS ROBOTS EN PYTHON   -   >>> PRINT(\"BONJOUR\")   -   "
	var on := Color("#ffb347")
	var dot := 4.6
	var cols := int(scr.size.x / dot)
	var rows := 7
	var oy := scr.position.y + (scr.size.y - rows * dot) / 2.0
	var bits := []  # colonnes de points allumés
	var fixed := t < _led_until
	var s := _led_msg if fixed else msg
	var cyc := fposmod(t, 16.0)
	if not fixed and cyc < 5.0:  # le nom du jeu, fixe, de temps en temps
		fixed = true
		s = TITLE
	for ch in s:
		var g: Array = LED_FONT.get(ch, LED_FONT[" "])
		for gx in g[0].length():
			var colbits := []
			for gy in 7:
				colbits.append(g[gy][gx] == "#")
			bits.append(colbits)
		bits.append([false, false, false, false, false, false, false])
	var shift := 0
	if fixed and bits.size() > cols:  # trop long pour tenir : il défile aussi (avec un blanc entre deux passages)
		fixed = false
		for z in 18:
			bits.append([false, false, false, false, false, false, false])
	if fixed:
		shift = -maxi(0, (cols - bits.size()) / 2)
	else:
		shift = int(t * 22.0) % maxi(1, bits.size())
	for cxi in cols:
		var bi := cxi + shift
		var colbits: Array = []
		if fixed:
			colbits = bits[bi] if bi >= 0 and bi < bits.size() else []
		else:
			colbits = bits[bi % bits.size()]
		for gy in rows:
			var lit: bool = not colbits.is_empty() and colbits[gy]
			var p := Vector2(scr.position.x + (cxi + 0.5) * dot, oy + (gy + 0.5) * dot)
			if lit:
				ci.draw_circle(p, dot * 0.62, Color(on, 0.25))
				ci.draw_circle(p, dot * 0.36, on)
			else:
				ci.draw_circle(p, dot * 0.28, Color("#1e1a14"))
	# reflet
	ci.draw_colored_polygon(PackedVector2Array([scr.position + Vector2(20, 0), scr.position + Vector2(70, 0),
		scr.position + Vector2(40, scr.size.y), scr.position + Vector2(-10, scr.size.y)]), Color(1, 1, 1, 0.05))


# --- le caissier robot
func _draw_robot(ci: Control) -> void:
	var bob := _head_bob()
	var hov := hovered >= 0 or chosen >= 0
	# corps (le bas est caché par le comptoir)
	var body := Rect2(HEAD_C.x - 175, 452, 350, 260)
	box(ci, Rect2(HEAD_C.x - 42, 410 + bob * 0.5, 84, 60), Color("#c9ced8"), 14, 2.5)  # cou
	for k in 3:
		ci.draw_line(Vector2(HEAD_C.x - 40, 425 + k * 12 + bob * 0.5), Vector2(HEAD_C.x + 40, 425 + k * 12 + bob * 0.5), Color("#aab1bf"), 2.0)
	box(ci, body, C_BODY, 60, 3.0)
	ci.draw_rect(Rect2(body.position.x + 3, 520, body.size.x - 6, 26), C_BLUE)
	# badge
	box(ci, Rect2(HEAD_C.x + 34, 470, 112, 36), Color("#fffdf6"), 8, 2.0)
	ci.draw_rect(Rect2(HEAD_C.x + 34, 470, 112, 9), C_BLUE)
	text(ci, Vector2(HEAD_C.x + 90, 500), "ROBO", 17, C_INK, FONT_MONO_B, HORIZONTAL_ALIGNMENT_CENTER)
	# voyants sur la poitrine
	for k in 3:
		var on := fposmod(t * 2.0 - k * 0.33, 1.0) < 0.5
		disc(ci, Vector2(HEAD_C.x - 120 + k * 26, 489), 7, C_BLUE if on else C_BLUE.lerp(C_BODY, 0.6), 1.5)
	# bras le long du corps, mains posées sur le comptoir
	var bump := maxf(0.0, 1.0 - (t - _hand_bump) / 0.35) if t - _hand_bump >= 0.0 else 0.0
	for side in [-1.0, 1.0]:
		var sh := Vector2(HEAD_C.x + side * 165, 500)
		var hand := Vector2(HEAD_C.x + side * 150 + (40.0 if side > 0 else -10.0), 604 - (16.0 * sin(bump * PI) if side > 0 else 0.0))
		ci.draw_line(sh, hand + Vector2(0, -16), OUTL, 40.0)
		ci.draw_line(sh, hand + Vector2(0, -16), C_BODY, 34.0)
		disc(ci, sh, 22, Color("#c9ced8"), 2.5)
		box(ci, Rect2(hand.x - 30, hand.y - 26, 60, 34), Color("#e3e7ee"), 14, 2.5)
		ci.draw_line(hand + Vector2(-12, -2), hand + Vector2(-12, 8), Color("#aab1bf"), 2.0)
		ci.draw_line(hand + Vector2(2, -2), hand + Vector2(2, 8), Color("#aab1bf"), 2.0)
	# tête (un peu penchée vers ce qu'il regarde)
	var tilt := clampf(eye.x / 30.0, -1.0, 1.0) * 0.045
	var base := Transform2D(0.0, Vector2(_sc, _sc), 0.0, _off)
	var hc := HEAD_C + Vector2(0, bob)
	ci.draw_set_transform_matrix(base * Transform2D(tilt, hc) * Transform2D(0.0, -hc))
	# oreilles (haut-parleurs)
	for side in [-1.0, 1.0]:
		var ec := hc + Vector2(side * 176, 6)
		box(ci, Rect2(ec.x - 22, ec.y - 44, 44, 88), Color("#c9ced8"), 18, 2.5)
		disc(ci, ec, 15, C_BLUE, 2.0)
		disc(ci, ec, 6, C_BLUE.lightened(0.4), 0.0)
	# antenne et gyrophare
	ci.draw_line(hc + Vector2(0, -128), hc + Vector2(0, -176), OUTL, 7.0)
	ci.draw_line(hc + Vector2(0, -128), hc + Vector2(0, -176), Color("#aab1bf"), 4.0)
	var pulse := 0.6 + 0.4 * sin(t * 4.0)
	glow(ci, hc + Vector2(0, -184), 46.0 * (0.8 + 0.2 * pulse), Color(C_BEACON, 0.9 * pulse))
	disc(ci, hc + Vector2(0, -184), 15, C_BEACON, 2.5)
	ci.draw_circle(hc + Vector2(-4, -189), 4.5, Color(1, 1, 1, 0.75))
	# coque
	var shell := Rect2(hc.x - 160, hc.y - 132, 320, 256)
	box(ci, shell, C_BODY, 70, 3.5)
	ci.draw_rect(Rect2(shell.position.x + 40, shell.end.y - 30, shell.size.x - 80, 8), C_BLUE)
	ci.draw_colored_polygon(rr_pts(Rect2(shell.position.x + 22, shell.position.y + 14, 120, 26), 13), Color(1, 1, 1, 0.65))
	# écran
	var scr := Rect2(hc.x - 128, hc.y - 102, 256, 182)
	box(ci, scr, C_SCREEN, 48, 3.0)
	vgrad(ci, Rect2(scr.position.x + 30, scr.position.y + 6, scr.size.x - 60, 40), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.0))
	# yeux
	var boot := smooth((t - 0.15) / 0.45)
	if boot > 0.0:
		var blink := 1.0
		var since := t - _blink_at
		if since >= 0.0 and since < 0.18:
			blink = absf(since - 0.09) / 0.09
		var happy := hov or (t > 0.9 and t < 3.4 and hovered < 0)
		var ec := hc + Vector2(0, -12) + eye
		for side in [-1.0, 1.0]:
			var e := ec + Vector2(side * 52, 0)
			var col := Color(C_EYE, boot)
			glow(ci, e, 58, Color(C_EYE, 0.55 * boot), 5)
			if happy and blink > 0.6:
				ci.draw_arc(e + Vector2(0, 10), 26, PI * 1.12, PI * 1.88, 16, col, 11.0, true)
			else:
				var eh := 62.0 * maxf(blink, 0.08) * (0.4 + 0.6 * boot)
				ci.draw_colored_polygon(rr_pts(Rect2(e.x - 21, e.y - eh / 2.0, 42, eh), 21, 6), col)
				if eh > 30.0:
					ci.draw_circle(e + Vector2(-7, -eh * 0.22), 6.0, Color(1, 1, 1, 0.75 * boot))
		if happy:  # joues
			for side in [-1.0, 1.0]:
				ci.draw_circle(ec + Vector2(side * 92, 34), 13, Color("#ff7aa8", 0.35 * boot))
	begin(ci)


# --- le comptoir, le tapis, le scanner, le sac
func _draw_counter(ci: Control) -> void:
	# dessus du comptoir (vu un peu d'en haut), puis la façade
	vgrad(ci, Rect2(-400, COUNTER_Y, VW + 800, 64), Color("#e4e7ec"), Color("#c9cdd5"))
	ci.draw_rect(Rect2(-400, COUNTER_Y - 4, VW + 800, 6), Color("#f6f7fa"))
	ci.draw_line(Vector2(-400, COUNTER_Y + 64), Vector2(VW + 400, COUNTER_Y + 64), OUTL, 3.0)
	vgrad(ci, Rect2(-400, COUNTER_Y + 65, VW + 800, 260), C_FRONT, C_FRONT.darkened(0.35))
	ci.draw_rect(Rect2(-400, COUNTER_Y + 324, VW + 800, 400), C_FRONT.darkened(0.35))
	ci.draw_rect(Rect2(-400, COUNTER_Y + 92, VW + 800, 16), C_BLUE)
	ci.draw_rect(Rect2(-400, COUNTER_Y + 108, VW + 800, 3), C_BLUE.darkened(0.4))
	# sur la façade : le présentoir de friandises, et le numéro de la caisse
	text(ci, Vector2(652, 790), "CAISSE 2", 42, Color(1, 1, 1, 0.12), FONT_MONO_B)
	_draw_candy_rack(ci)
	# tapis roulant
	var b := BELT
	box(ci, Rect2(b.position.x - 8, b.position.y - 6, b.size.x + 16, b.size.y + 12), Color("#9aa1ad"), 10, 2.5)
	box(ci, b, C_RUBBER, 8, 0.0)
	var seam := 46.0
	var off := fposmod(-t * BELT_SPEED, seam)
	var x := b.position.x + off
	while x < b.end.x:
		ci.draw_line(Vector2(x, b.position.y + 3), Vector2(x - 6, b.end.y - 3), Color("#3a3f4b"), 3.0)
		x += seam
	ci.draw_rect(Rect2(b.position.x, b.position.y, b.size.x, 5), Color(1, 1, 1, 0.07))
	for rx in [b.position.x, b.end.x]:
		disc(ci, Vector2(rx, b.get_center().y), b.size.y / 2.0, Color("#b9bec8"), 2.5)
		ci.draw_circle(Vector2(rx, b.get_center().y), 6, Color("#6b7280"))
	# séparateur de commande posé sur le tapis
	# scanner encastré : vitre sombre, laser rouge
	var s := SCAN
	box(ci, Rect2(s.position.x - 6, s.position.y - 6, s.size.x + 12, s.size.y + 12), Color("#7d8594"), 8, 2.5)
	box(ci, s, Color("#14262b"), 6, 0.0)
	var flick := 0.75 + 0.25 * sin(t * 37.0)
	var hot := maxf(0.0, 1.0 - (t - _hand_bump) / 0.3) if t >= _hand_bump else 0.0
	var red := Color(1.0, 0.18, 0.15, 0.55 * flick + 0.45 * hot)
	ci.draw_line(Vector2(s.position.x + 8, s.position.y + 8), Vector2(s.end.x - 8, s.end.y - 8), red, 2.5)
	ci.draw_line(Vector2(s.position.x + 8, s.end.y - 8), Vector2(s.end.x - 8, s.position.y + 8), red, 2.5)
	ci.draw_line(Vector2(s.position.x + 6, s.get_center().y), Vector2(s.end.x - 6, s.get_center().y), red, 2.0)
	if hot > 0.0:
		ci.draw_rect(Rect2(s.position.x - 10, s.position.y - 60, s.size.x + 20, 60), Color(1.0, 0.2, 0.15, 0.10 * hot))
	# sac en papier (les articles y tombent)
	_draw_bag_back(ci)


func _draw_bag_back(ci: Control) -> void:
	var r := BAG
	poly(ci, PackedVector2Array([r.position + Vector2(-6, 0), Vector2(r.end.x + 6, r.position.y), Vector2(r.end.x - 4, r.end.y),
		Vector2(r.position.x + 4, r.end.y)]), Color("#b98a55"), 2.5)
	ci.draw_rect(Rect2(r.position.x - 2, r.position.y, r.size.x + 4, 12), Color("#a87a48"))


func _draw_bag_front(ci: Control) -> void:
	var r := BAG
	var fr := Rect2(r.position.x - 4, r.position.y + 26, r.size.x + 8, r.size.y - 26)
	poly(ci, PackedVector2Array([fr.position, Vector2(fr.end.x, fr.position.y), Vector2(fr.end.x - 5, fr.end.y), Vector2(fr.position.x + 5, fr.end.y)]),
		Color("#d4a76f"), 2.5)
	for k in 4:  # plis
		var x := fr.position.x + 18 + k * 28
		ci.draw_line(Vector2(x, fr.position.y + 8), Vector2(x + 2, fr.end.y - 6), Color("#c0935c"), 2.0)
	ci.draw_line(Vector2(fr.position.x, fr.position.y + 4), Vector2(fr.end.x, fr.position.y + 4), Color("#e8c293"), 3.0)
	text(ci, Vector2(fr.get_center().x, fr.position.y + 58), "MERCI", 18, Color("#8a5f30"), FONT_MONO_B, HORIZONTAL_ALIGNMENT_CENTER)


# --- les articles
func _draw_items(ci: Control) -> void:
	for it in _items:
		var p := Vector2(it.x, BELT.get_center().y + 8)
		if int(it.k) < 0:
			var since0: float = t - float(it.t0)
			var lift := 0.0
			var a := 1.0
			if since0 < 0.42:
				lift = 110.0 * (1.0 - pow(since0 / 0.42, 2.0))
			if it.bag_t >= 0.0:
				var f1: float = (t - float(it.bag_t)) / 0.6
				lift = 160.0 * ease_out(f1)
				a = 1.0 - f1
			_separator(ci, p - Vector2(0, lift), a)
			continue
		var k: Array = ITEMS[it.k]
		var sc := 1.0
		var since: float = t - float(it.t0)
		if since < 0.42:  # posé sur le tapis (par un client qu'on ne voit pas)
			var f0 := since / 0.42
			p.y -= 110.0 * (1.0 - f0 * f0)
		elif since < 0.9:
			p.y -= absf(sin((since - 0.42) * 13.0)) * 9.0 * (1.0 - (since - 0.42) / 0.48)
		var hop0 := BAG.end.x + 34.0
		if it.bag_t >= 0.0:  # dans le sac : il s'enfonce un peu, rangé à sa place
			var f: float = clampf((t - float(it.bag_t)) / 0.35, 0.0, 1.0)
			var slot: int = int(it.get("slot", 0))
			p.x = BAG.get_center().x + [-26.0, 22.0, -4.0, 30.0][slot % 4] * f
			p.y = BAG.end.y - 2.0 - 4.0 * f
			sc = 1.0 - 0.12 * f
		elif it.x < hop0:  # il saute dans le sac
			var u := clampf((hop0 - float(it.x)) / (hop0 - BAG.get_center().x), 0.0, 1.0)
			p.y -= 96.0 * sin(u * PI) + (p.y - BAG.end.y) * u
		_item(ci, k[2], p, sc, int(it.k))
	_draw_bag_front(ci)
	for bp in _bips:
		var f: float = (t - bp.t0) / 1.1
		var a := 1.0 - f
		var y := SCAN.position.y - 95 - 60.0 * ease_out(f)
		text(ci, Vector2(bp.x, y), "BIP !", 22, Color(0.85, 0.12, 0.10, a), FONT_MONO_B, HORIZONTAL_ALIGNMENT_CENTER)
		text(ci, Vector2(bp.x, y + 24), "%s €" % bp.price, 18, Color(0.16, 0.18, 0.24, a), FONT_MONO_B, HORIZONTAL_ALIGNMENT_CENTER)


## La barre « client suivant » posée en travers du tapis.
func _separator(ci: Control, p: Vector2, a: float) -> void:
	var col := Color("#f2b134", a)
	poly(ci, PackedVector2Array([p + Vector2(-110, 0), p + Vector2(110, 0), p + Vector2(96, -30), p + Vector2(-96, -30)]), col, 2.5, Color(OUTL, a))
	ci.draw_rect(Rect2(p.x - 96, p.y - 30, 192, 10), Color(1, 1, 1, 0.35 * a))
	text(ci, p + Vector2(0, -8), "CLIENT SUIVANT", 13, Color(C_INK, a), FONT_MONO_B, HORIZONTAL_ALIGNMENT_CENTER)


## Un article posé (p = milieu du bas), à l'échelle sc.
func _item(ci: Control, kind: String, p: Vector2, sc: float, k: int) -> void:
	var T := Transform2D(0.0, Vector2(_sc * sc, _sc * sc), 0.0, _off + p * _sc)
	# ombre
	ci.draw_set_transform_matrix(T * Transform2D(0.0, Vector2(1.0, 0.25), 0.0, Vector2.ZERO))
	ci.draw_circle(Vector2.ZERO, 38, Color(0, 0, 0, 0.22))
	ci.draw_set_transform_matrix(T)
	match kind:
		"pomme", "tomate":
			var col := Color("#e2483c") if kind == "pomme" else Color("#f05a3a")
			disc(ci, Vector2(0, -32), 32, col, 2.5)
			ci.draw_circle(Vector2(-11, -44), 8, Color(1, 1, 1, 0.45))
			if kind == "pomme":
				ci.draw_line(Vector2(0, -62), Vector2(3, -74), Color("#5a3d2b"), 4.0)
				poly(ci, PackedVector2Array([Vector2(4, -70), Vector2(22, -78), Vector2(14, -64)]), Color("#5cb85c"), 2.0)
			else:
				for a in 5:
					var an := -PI / 2.0 + (a - 2) * 0.5
					ci.draw_line(Vector2(0, -62), Vector2(0, -62) + Vector2(cos(an), sin(an)) * 12, Color("#3d8b3d"), 4.0)
		"brique":
			var col: Color = Color("#f4f6fa") if k == 1 else Color("#f2a23a")
			box(ci, Rect2(-30, -112, 60, 112), col, 4, 2.5)
			poly(ci, PackedVector2Array([Vector2(-30, -112), Vector2(30, -112), Vector2(18, -132), Vector2(-18, -132)]), col.darkened(0.08), 2.5)
			box(ci, Rect2(-24, -84, 48, 46), C_BLUE if k == 1 else Color("#e8582c"), 6, 0.0)
			text(ci, p + Vector2(0, -50) * sc, "LAIT" if k == 1 else "JUS", 15 * sc, Color.WHITE, FONT_MONO_B, HORIZONTAL_ALIGNMENT_CENTER)
			ci.draw_set_transform_matrix(T)
			disc(ci, Vector2(14, -122), 6, Color("#e85d4a") if k == 1 else Color("#5cb85c"), 1.5)
		"boite", "canette":
			var col: Color = PROD[k % PROD.size()]
			var hgt := 84.0 if kind == "boite" else 96.0
			var w := 62.0 if kind == "boite" else 50.0
			box(ci, Rect2(-w / 2, -hgt, w, hgt), Color("#c8ccd4"), 6, 2.5)
			ci.draw_rect(Rect2(-w / 2 + 2, -hgt + 16, w - 4, hgt - 30), col)
			ci.draw_rect(Rect2(-w / 2 + 2, -hgt + 16, 8, hgt - 30), col.lightened(0.25))
			ci.draw_set_transform_matrix(T * Transform2D(0.0, Vector2(1.0, 0.3), 0.0, Vector2(0, -hgt)))
			disc(ci, Vector2.ZERO, w / 2.0, Color("#dde1e7"), 2.5)
			ci.draw_set_transform_matrix(T)
			disc(ci, Vector2(0, -hgt * 0.5), 12, Color(1, 1, 1, 0.85), 0.0)
		"cereales":
			box(ci, Rect2(-42, -136, 84, 136), Color("#f2b134"), 5, 2.5)
			ci.draw_rect(Rect2(-40, -134, 18, 132), Color("#f6c65c"))
			disc(ci, Vector2(0, -78), 26, Color("#e85d4a"), 2.0)
			for a in 6:
				ci.draw_circle(Vector2(-14 + (a % 3) * 14, -84 + (a / 3) * 14), 5, Color("#ffe6a8"))
			box(ci, Rect2(-34, -126, 68, 22), Color("#4a90d9"), 5, 0.0)
		"bouteille":
			var glass := Color(0.62, 0.82, 0.95, 0.85)
			poly(ci, PackedVector2Array([Vector2(-22, 0), Vector2(22, 0), Vector2(22, -96), Vector2(10, -118), Vector2(10, -130),
				Vector2(-10, -130), Vector2(-10, -118), Vector2(-22, -96)]), glass, 2.5)
			box(ci, Rect2(-11, -142, 22, 14), C_BLUE, 4, 2.0)
			ci.draw_rect(Rect2(-21, -76, 42, 30), Color("#2f7fe0", 0.9))
			ci.draw_line(Vector2(-12, -20), Vector2(-12, -90), Color(1, 1, 1, 0.55), 5.0)
		"bananes":  # un régime de trois bananes, la queue en haut à gauche
			for a in 3:
				var o := Vector2(-4 + a * 6, -a * 10.0)
				var pts := PackedVector2Array()
				for q in 15:
					var u := float(q) / 14.0
					pts.append(o + Vector2(-40 + 82 * u, -16 - 30 * sin(u * PI * 0.85 + 0.25) + 8 * u))
				ci.draw_polyline(pts, OUTL, 25.0, true)
				ci.draw_polyline(pts, Color("#f7d348").darkened(0.06 * a), 19.0, true)
				ci.draw_polyline(pts.slice(3, 11), Color(1, 1, 1, 0.35), 4.0, true)
				ci.draw_circle(pts[14], 4.0, Color("#5a3d2b"))
			ci.draw_line(Vector2(-42, -22), Vector2(-54, -40), Color("#6b4a26"), 8.0)
		"baguette":
			ci.draw_set_transform_matrix(T * Transform2D(-0.06, Vector2.ZERO))
			box(ci, Rect2(-86, -38, 172, 34), Color("#d89a4e"), 17, 2.5)
			for a in 4:
				var x := -52 + a * 34
				ci.draw_line(Vector2(x, -32), Vector2(x + 20, -12), Color("#f3cf93"), 5.0)
			ci.draw_set_transform_matrix(T)
		"pot":
			box(ci, Rect2(-30, -78, 60, 78), Color(0.75, 0.22, 0.30, 0.95), 12, 2.5)
			box(ci, Rect2(-33, -94, 66, 20), Color("#e8e2d2"), 5, 2.5)
			for a in 4:
				ci.draw_line(Vector2(-30 + a * 20, -94), Vector2(-30 + a * 20, -74), Color("#d33b3b"), 3.0)
			box(ci, Rect2(-22, -58, 44, 30), Color("#fffdf6"), 4, 1.5)
			ci.draw_circle(Vector2(0, -43), 7, Color("#c0283c"))
	begin(ci)


# --- le présentoir de friandises, accroché à la façade du comptoir (côté client)
func _draw_candy_rack(ci: Control) -> void:
	var r := Rect2(54, 700, 560, 220)
	box(ci, r, Color("#2a3349"), 14, 3.0)
	ci.draw_rect(Rect2(r.position.x + 10, r.position.y + 10, r.size.x - 20, 6), Color(1, 1, 1, 0.05))
	var tiers := [772.0, 846.0, 920.0]
	var k := 0
	for ty in tiers:
		var x := r.position.x + 22.0
		while x < r.end.x - 40.0:
			var kind := k % 5
			var col: Color = PROD[(k * 2 + int(ty)) % PROD.size()].darkened(0.08)
			match kind:
				0, 3:  # barre de chocolat debout
					box(ci, Rect2(x, ty - 54, 30, 54), col, 4, 2.0)
					ci.draw_rect(Rect2(x + 2, ty - 54 + 2, 26, 9), Color("#d9dde4"))
					ci.draw_rect(Rect2(x + 2, ty - 30, 26, 8), col.lightened(0.35))
					x += 36.0
				1:  # paquet de chewing-gums
					box(ci, Rect2(x, ty - 36, 24, 36), col.lightened(0.15), 3, 2.0)
					ci.draw_line(Vector2(x + 4, ty - 26), Vector2(x + 20, ty - 26), Color.WHITE, 2.0)
					x += 30.0
				2:  # sucette
					ci.draw_line(Vector2(x + 13, ty), Vector2(x + 13, ty - 30), Color("#f4f6fa"), 3.0)
					disc(ci, Vector2(x + 13, ty - 42), 13, col, 2.0)
					ci.draw_arc(Vector2(x + 13, ty - 42), 7, 0, PI * 1.5, 10, Color(1, 1, 1, 0.7), 2.5)
					x += 30.0
				4:  # sachet de bonbons
					poly(ci, PackedVector2Array([Vector2(x, ty), Vector2(x + 40, ty), Vector2(x + 36, ty - 50), Vector2(x + 4, ty - 50)]), col, 2.0)
					for z in 5:
						ci.draw_line(Vector2(x + 4 + z * 8, ty - 50), Vector2(x + 8 + z * 8, ty - 56), OUTL, 2.0)
					disc(ci, Vector2(x + 20, ty - 26), 9, Color(1, 1, 1, 0.85), 0.0)
					x += 46.0
			k += 1
		# tablette en fil de fer + étiquettes de prix
		ci.draw_line(Vector2(r.position.x + 10, ty + 2), Vector2(r.end.x - 10, ty + 2), Color("#aab1bf"), 5.0)
		ci.draw_line(Vector2(r.position.x + 10, ty - 12), Vector2(r.end.x - 10, ty - 12), Color("#aab1bf", 0.6), 2.0)
		for px in range(int(r.position.x) + 60, int(r.end.x) - 40, 150):
			box(ci, Rect2(px, ty + 2, 34, 16), Color("#fffdf6"), 3, 1.5)
			ci.draw_rect(Rect2(px + 2, ty + 4, 30, 4), Color("#e85d4a"))
	# ombre du rebord du comptoir sur le présentoir
	vgrad(ci, Rect2(r.position.x, r.position.y, r.size.x, 40), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.0))


# --- au premier plan, un peu flou : le caddie du client (c'est nous), vu de derrière
func _draw_cart_fg(ci: Control) -> void:
	var grid := Color("#8d96a5", 0.9)
	# le panier s'éloigne vers le comptoir : bord du fond en haut, poignée (près de nous) en bas
	var far_l := Vector2(1010, 712)
	var far_r := Vector2(1590, 700)
	var near_l := Vector2(925, 842)
	var near_r := Vector2(1700, 826)
	ci.draw_colored_polygon(PackedVector2Array([far_l, far_r, near_r, near_l]), Color(0.42, 0.47, 0.56, 0.35))
	# paroi du fond (grillage)
	for k in 13:
		var f := float(k) / 12.0
		var a := far_l.lerp(far_r, f)
		ci.draw_line(a, a + Vector2(0, 46), grid, 3.0)
	ci.draw_line(far_l + Vector2(0, 46), far_r + Vector2(0, 46), grid, 3.0)
	ci.draw_line(far_l, far_r, Color("#a7b0bf"), 6.0)
	# les courses, posées au fond (pas de contour : un peu flou)
	var blur := 0.12
	ci.draw_rect(Rect2(1070, 690, 96, 140), Color("#e0b13e").lerp(Color("#3c4a66"), blur))
	ci.draw_rect(Rect2(1074, 694, 24, 132), Color("#efc964").lerp(Color("#3c4a66"), blur))
	ci.draw_circle(Vector2(1118, 752), 25, Color("#d0533f").lerp(Color("#3c4a66"), blur))
	ci.draw_rect(Rect2(1196, 660, 46, 172), Color(0.55, 0.75, 0.9).lerp(Color("#3c4a66"), blur))
	ci.draw_rect(Rect2(1206, 644, 26, 18), Color("#2a64b8"))
	ci.draw_rect(Rect2(1270, 716, 128, 116), Color("#4f9a55").lerp(Color("#3c4a66"), blur))
	ci.draw_rect(Rect2(1278, 728, 112, 24), Color("#e9ecef", 0.7))
	ci.draw_circle(Vector2(1452, 760), 33, Color("#f2cf55").lerp(Color("#3c4a66"), blur))
	ci.draw_circle(Vector2(1510, 772), 30, Color("#e86fa6").lerp(Color("#3c4a66"), blur))
	# parois latérales et paroi de devant (sous la poignée)
	for k in 14:
		var f := float(k) / 13.0
		var a := near_l.lerp(near_r, f)
		ci.draw_line(a, a + Vector2(0, 90), grid, 4.0)
	ci.draw_line(far_l, near_l, Color("#a7b0bf"), 6.0)
	ci.draw_line(far_r, near_r, Color("#a7b0bf"), 6.0)
	for k in 3:
		var f := float(k + 1) / 4.0
		ci.draw_line(far_l.lerp(near_l, f), far_r.lerp(near_r, f), Color(grid, 0.5), 3.0)
	ci.draw_line(near_l, near_r, Color("#a7b0bf"), 7.0)
	# poignée en plastique rouge, au plus près de nous
	var h0 := near_l + Vector2(-10, 30)
	var h1 := near_r + Vector2(0, 30)
	ci.draw_line(near_l + Vector2(30, 0), h0 + Vector2(30, 0), Color("#8d96a5"), 8.0)
	ci.draw_line(near_r + Vector2(-60, 0), h1 + Vector2(-60, 0), Color("#8d96a5"), 8.0)
	ci.draw_line(h0, h1, Color("#7a1f1a"), 34.0)
	ci.draw_line(h0, h1, Color("#d63c32"), 27.0)
	ci.draw_line(h0 + Vector2(0, -8), h1 + Vector2(0, -8), Color(1, 1, 1, 0.28), 5.0)
	# près de nous : dans l'ombre
	var d := Color(0.04, 0.05, 0.09, 0.0)
	ci.draw_polygon(PackedVector2Array([Vector2(880, 640), Vector2(1720, 640), Vector2(1720, 905), Vector2(880, 905)]),
		PackedColorArray([d, d, Color(d, 0.4), Color(d, 0.4)]))


# --- l'imprimante et le ticket (le menu)
func _draw_printer_and_ticket(ci: Control) -> void:
	var tx := _ticket_x()
	var top := _ticket_top()
	var printing := ticket_h < _ticket_full_h() - 0.5
	var jitter := sin(t * 90.0) * 0.8 if printing else 0.0
	# le ticket (dessiné avant l'imprimante : il sort de la fente)
	if _torn:
		return _draw_printer(ci, tx, false, 0.0)
	var tear: bool = chosen >= 0 and (_menu[chosen][1] == "new" or _menu[chosen][1] == "load")
	if tear and t - chosen_t > 0.4:  # le robot détache le ticket : il s'envole
		var f := (t - chosen_t - 0.4) / 0.6
		var piv := Vector2(tx + TICKET_W / 2.0, top + ticket_h / 2.0)
		_local = Transform2D(0.0, Vector2(0, -900.0 * f * f)) * Transform2D(0.25 * f, piv) * Transform2D(0.0, -piv)
		begin(ci)
	if ticket_h > 1.0:
		var r := Rect2(tx + jitter, top, TICKET_W, ticket_h)
		var tooth := minf(6.0, ticket_h * 0.4)  # (le ticket qui commence à sortir : dents moins hautes que lui)
		# ombre portée sur le mur
		ci.draw_colored_polygon(PackedVector2Array([r.position + Vector2(14, 16), Vector2(r.end.x + 14, r.position.y + 16),
			Vector2(r.end.x + 8, r.end.y), Vector2(r.position.x + 8, r.end.y)]), Color(0, 0, 0, 0.10))
		# papier, bord du haut dentelé (déchiré)
		var pts := PackedVector2Array()
		pts.append(Vector2(r.position.x, r.end.y))
		var n := 22
		for k in n + 1:
			var x := r.position.x + r.size.x * float(k) / float(n)
			pts.append(Vector2(x, r.position.y + (tooth if k % 2 == 1 else 0.0)))
		pts.append(r.end)
		ci.draw_colored_polygon(pts, C_PAPER)
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, Color("#c9c1ad"), 1.5, true)
		# léger bombé du papier (ombre sur un bord)
		if r.size.y > 8.0:
			ci.draw_rect(Rect2(r.end.x - 14, r.position.y + 8, 14, r.size.y - 8), Color(0, 0, 0, 0.04))
			ci.draw_rect(Rect2(r.position.x, r.position.y + 8, 8, r.size.y - 8), Color(1, 1, 1, 0.6))
		_draw_ticket_text(ci, r.position.x, top)
	_local = Transform2D.IDENTITY
	begin(ci)
	_draw_printer(ci, tx, printing, jitter)


func _draw_printer(ci: Control, tx: float, printing: bool, jitter: float) -> void:
	var p := PRINTER
	ci.draw_set_transform_matrix(Transform2D(0.0, Vector2(_sc, _sc), 0.0, _off + Vector2(0, jitter * 0.6) * _sc))
	box(ci, Rect2(p.position.x - 8, p.end.y - 14, p.size.x + 16, 22), Color("#23262e"), 8, 2.5)
	box(ci, p, Color("#3a3f4b"), 22, 3.0)
	box(ci, Rect2(p.position.x + 10, p.position.y + 8, p.size.x - 20, 30), Color("#4a5060"), 12, 0.0)
	box(ci, Rect2(tx - 8, SLOT_Y - 6, TICKET_W + 16, 12), Color("#101216"), 5, 0.0)
	# lame de coupe
	ci.draw_line(Vector2(tx - 6, SLOT_Y - 8), Vector2(tx + TICKET_W + 6, SLOT_Y - 8), Color("#8a919e"), 2.0)
	# grille d'aération et voyant
	for k in 5:
		ci.draw_line(Vector2(p.position.x + 30 + k * 16, p.position.y + 62), Vector2(p.position.x + 30 + k * 16, p.position.y + 88),
			Color("#2a2e37"), 5.0)
	var led_on := (fposmod(t * 6.0, 1.0) < 0.5) if printing else true
	var led_col := Color("#3ddc6a") if led_on else Color("#1d5c31")
	if led_on:
		glow(ci, Vector2(p.end.x - 34, p.position.y + 74), 22, Color(led_col, 0.8), 4)
	disc(ci, Vector2(p.end.x - 34, p.position.y + 74), 7, led_col, 2.0)
	text(ci, Vector2(p.end.x - 120, p.position.y + 80), "PRINT", 13, Color("#9aa1ad"), FONT_MONO_B)
	begin(ci)


## Lignes du ticket, de haut en bas : {s, sz, font, kind, y (ligne de base, depuis le haut du papier)}.
## kind : "logo", "titre", "centre", "texte", "sep", "menu" (avec i), "total", "code".
func _ticket_layout() -> Array:
	var out := []
	var st := {"y": 22.0}  # (un dictionnaire : la fonction ci-dessous le modifie)
	var add := func(kind: String, s: String, sz: float, bold: bool, h: float, extra := {}):
		var d := {"kind": kind, "s": s, "sz": sz, "font": FONT_MONO_B if bold else FONT_MONO, "y": float(st.y) + h - 6.0}
		d.merge(extra)
		out.append(d)
		st.y = float(st.y) + h
	add.call("logo", "", 0, false, 62.0)
	add.call("titre", "PY MARKET", 34, true, 40.0)
	add.call("centre", "SUPERMARCHÉ · CAISSE 2", 13, false, 24.0)
	var dt := Time.get_datetime_dict_from_system()
	add.call("centre", "%02d/%02d/%04d   %02d:%02d   #0042" % [dt.day, dt.month, dt.year, dt.hour, dt.minute], 13, false, 20.0)
	add.call("sep", "", 13, false, 20.0)
	for i in _menu.size():
		add.call("menu", _menu[i][0], 15, true, LINE_H, {"i": i})
	add.call("sep", "", 13, false, 20.0)
	add.call("total", "TOTAL", 16, true, 26.0)
	add.call("texte", "PAYÉ EN : PYTHON 3", 13, false, 20.0)
	add.call("texte", ">>> print(\"Merci !\")", 13, false, 20.0)
	add.call("texte", "Merci !", 13, false, 20.0)
	add.call("code", "", 13, false, 70.0)
	out.append({"kind": "fin", "y": float(st.y) + 6.0})
	return out


func _draw_ticket_text(ci: Control, x0: float, top: float) -> void:
	var m := 18.0
	_lines_y.clear()
	for ln in _ticket_layout():
		var kind: String = ln.kind
		if kind == "fin":
			continue
		var base_y: float = ln.y
		if kind == "menu":
			_lines_y.append(base_y)
		if base_y > ticket_h - 2.0:  # pas encore sorti de l'imprimante
			continue
		var yy := top + base_y
		var s: String = ln.s
		var sz: float = ln.sz
		var font: Font = ln.font
		match kind:
			"logo":  # petite tête de robot, imprimée
				var c := Vector2(x0 + TICKET_W / 2.0, yy - 22)
				ci.draw_line(c + Vector2(0, -24), c + Vector2(0, -32), C_INK, 3.0)
				ci.draw_circle(c + Vector2(0, -34), 4, C_INK)
				box(ci, Rect2(c.x - 30, c.y - 24, 60, 44), C_PAPER, 14, 3.0, C_INK)
				box(ci, Rect2(c.x - 21, c.y - 16, 42, 28), C_INK, 9, 0.0)
				for side in [-1.0, 1.0]:
					ci.draw_arc(c + Vector2(side * 9, 1), 5, PI * 1.1, PI * 1.9, 8, C_PAPER, 3.0)
			"titre":
				text(ci, Vector2(x0 + TICKET_W / 2.0, yy), s, sz, C_INK, font, HORIZONTAL_ALIGNMENT_CENTER)
			"centre":
				text(ci, Vector2(x0 + TICKET_W / 2.0, yy), s, sz, C_INK, font, HORIZONTAL_ALIGNMENT_CENTER)
			"texte":
				text(ci, Vector2(x0 + m, yy), s, sz, C_INK, font)
			"sep":
				var dx := x0 + m
				while dx < x0 + TICKET_W - m:
					ci.draw_line(Vector2(dx, yy - 5), Vector2(dx + 6, yy - 5), Color("#9a9384"), 1.5)
					dx += 10.0
			"total":
				text(ci, Vector2(x0 + m, yy), s, sz, C_INK, font)
				text(ci, Vector2(x0 + TICKET_W - m, yy), "0,00 €", sz, C_INK, font, HORIZONTAL_ALIGNMENT_RIGHT)
			"code":  # code-barres
				var bx := x0 + 34.0
				var k := 0
				while bx < x0 + TICKET_W - 34.0:
					var bw := 2.0 + 3.0 * floorf(h01(k, 42) * 3.0)
					if k % 2 == 0:
						ci.draw_rect(Rect2(bx, yy - 56, bw, 42), C_INK)
					bx += bw + 1.5
					k += 1
				text(ci, Vector2(x0 + TICKET_W / 2.0, yy), "3 760042 000420", 11, C_INK, FONT_MONO, HORIZONTAL_ALIGNMENT_CENTER)
			"menu":
				var i: int = ln.i
				var act: bool = _menu[i][2]
				var hi := i == hovered or i == chosen
				if hi:
					var fl := 1.0
					if i == chosen:
						fl = 0.5 + 0.5 * sin((t - chosen_t) * 30.0)
					box(ci, Rect2(x0 + 8, yy - LINE_H + 5, TICKET_W - 16, LINE_H + 2), Color(0.18, 0.5, 0.88, 0.16 * fl + 0.06), 5, 0.0)
					text(ci, Vector2(x0 + 10, yy), "▸", sz, C_BLUE, FONT_MONO_B)
				var col := C_INK if act else Color("#a59f92")
				text(ci, Vector2(x0 + m + 6, yy), s, sz, col, font)
				text(ci, Vector2(x0 + TICKET_W - m, yy), "1 x" if act else "---", 13, col, FONT_MONO, HORIZONTAL_ALIGNMENT_RIGHT)
				if not act:
					ci.draw_line(Vector2(x0 + m + 4, yy - 6), Vector2(x0 + m + 8 + text_width(s, sz, font), yy - 6), col, 1.5)
				if i == chosen:  # tampon « OK »
					var f := ease_out((t - chosen_t) / 0.25)
					var sc := 2.0 - f
					var c := Vector2(x0 + TICKET_W - 72, yy - 8)
					ci.draw_set_transform_matrix(_tmat() * Transform2D(-0.25, Vector2(sc, sc), 0.0, c))
					ci.draw_arc(Vector2.ZERO, 22, 0, TAU, 24, Color(0.85, 0.15, 0.15, 0.8 * f), 3.5, true)
					_restore(ci)
					text(ci, c + Vector2(0, 6), "OK", 16, Color(0.85, 0.15, 0.15, 0.85 * f), FONT_MONO_B, HORIZONTAL_ALIGNMENT_CENTER)


# --- la bulle du robot
func _draw_bubble(ci: Control) -> void:
	if _bubble == "":
		return
	var a := smooth((t - _bubble_t) / 0.15)
	var sz := 22.0
	var w := text_width(_bubble, sz, FONT_MONO_B) + 44.0
	var c := Vector2(HEAD_C.x + 214 + w / 2.0, 292 + _head_bob())
	var r := Rect2(c.x - w / 2.0, c.y - 30, w, 58)
	var col := Color(1, 1, 1, a)
	var line := Color(OUTL, a)
	poly(ci, PackedVector2Array([Vector2(r.position.x + 6, r.position.y + 18), Vector2(r.position.x - 34, r.position.y + 44),
		Vector2(r.position.x + 6, r.position.y + 40)]), col, 3.0, line)
	box(ci, r, col, 22, 3.0, line)
	ci.draw_rect(Rect2(r.position.x, r.position.y + 15, 10, 28), col)
	text(ci, Vector2(c.x, c.y + 8), _bubble, sz, Color(C_INK, a), FONT_MONO_B, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_vignette(ci: Control) -> void:
	var dark := Color(0.05, 0.04, 0.08, 0.32)
	var clear := Color(0.05, 0.04, 0.08, 0.0)
	var L := -400.0
	var R := VW + 400.0
	ci.draw_polygon(PackedVector2Array([Vector2(L, -10), Vector2(R, -10), Vector2(R, 140), Vector2(L, 140)]),
		PackedColorArray([dark, dark, clear, clear]))
	ci.draw_rect(Rect2(L, -400, R - L, 390), dark)
	ci.draw_polygon(PackedVector2Array([Vector2(L, 760), Vector2(R, 760), Vector2(R, VH + 10), Vector2(L, VH + 10)]),
		PackedColorArray([clear, clear, dark, dark]))
	ci.draw_rect(Rect2(L, VH + 10, R - L, 400), dark)
	ci.draw_polygon(PackedVector2Array([Vector2(L, 0), Vector2(120, 0), Vector2(120, VH), Vector2(L, VH)]),
		PackedColorArray([dark, clear, clear, dark]))
	ci.draw_polygon(PackedVector2Array([Vector2(VW - 120, 0), Vector2(R, 0), Vector2(R, VH), Vector2(VW - 120, VH)]),
		PackedColorArray([clear, dark, dark, clear]))
