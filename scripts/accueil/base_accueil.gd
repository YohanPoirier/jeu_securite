extends Control
## Base commune des écrans d'accueil : une scène dessinée dans un repère virtuel de 1600 × 900,
## agrandi pour tenir dans la fenêtre (le décor est dessiné plus large et plus haut : il remplit les
## bords quand la fenêtre n'a pas les mêmes proportions), les signaux du menu, et des
## outils de dessin (rectangles arrondis avec contour, texte net à toutes les tailles).

signal new_game
signal load_game
signal choose_level
signal quit_game

const VW := 1600.0
const VH := 900.0
const OUTL := Color(0.10, 0.11, 0.15)

const Foule = preload("res://scripts/accueil/foule.gd")
const FONT_MONO := preload("res://fonts/DejaVuSansMono.ttf")
const FONT_MONO_B := preload("res://fonts/DejaVuSansMono-Bold.ttf")

var t := 0.0  # horloge de l'écran (secondes)
var has_save := false
var _sc := 1.0  # échelle virtuel → écran
var _off := Vector2.ZERO  # position du repère virtuel à l'écran
var _local := Transform2D.IDENTITY  # transformation en cours (repère virtuel), par exemple un ticket qui s'envole


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


## Bouton « Charger » (ou « Continuer ») utilisable s'il y a une partie enregistrée.
func refresh(save_exists: bool) -> void:
	has_save = save_exists


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	_update_frame()
	_tick(delta)
	queue_redraw()
	for ch in get_children():
		if ch is CanvasItem:
			ch.queue_redraw()


## À redéfinir : l'animation (appelée à chaque image).
func _tick(_delta: float) -> void:
	pass


func _update_frame() -> void:
	_sc = minf(size.x / VW, size.y / VH)  # tout le décor tient à l'écran ; il déborde en dehors si besoin
	_off = (size - Vector2(VW, VH) * _sc) / 2.0


## Point de l'écran → repère virtuel (pour la souris).
func to_virtual(p: Vector2) -> Vector2:
	return (p - _off) / _sc


func to_screen(p: Vector2) -> Vector2:
	return _off + p * _sc


## Calque de dessin supplémentaire (dessiné par-dessus les précédents), relié à une méthode.
func add_layer(cb: Callable) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(cb.bind(c))
	add_child(c)
	return c


## Calque de personnages (dessinés comme dans le jeu).
func add_crowd() -> Control:
	var f = Foule.new()
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(f)
	return f


# ---------- outils de dessin (sur le calque ci, en coordonnées virtuelles) ----------

func _tmat() -> Transform2D:
	return Transform2D(0.0, Vector2(_sc, _sc), 0.0, _off) * _local


func begin(ci: CanvasItem) -> void:
	ci.draw_set_transform_matrix(_tmat())


func _restore(ci: CanvasItem) -> void:
	begin(ci)


static func rr_pts(r: Rect2, radius: float, seg := 5) -> PackedVector2Array:
	var rad := minf(radius, minf(r.size.x, r.size.y) * 0.499)  # (pas tout à fait la moitié : pas de points en double)
	var pts := PackedVector2Array()
	if rad <= 0.0:
		return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var cs := [[Vector2(r.end.x - rad, r.position.y + rad), -PI / 2.0], [Vector2(r.end.x - rad, r.end.y - rad), 0.0],
		[Vector2(r.position.x + rad, r.end.y - rad), PI / 2.0], [Vector2(r.position.x + rad, r.position.y + rad), PI]]
	for cc in cs:
		for k in seg + 1:
			var a: float = cc[1] + k * (PI / 2.0) / seg
			pts.append(cc[0] + Vector2(cos(a), sin(a)) * rad)
	return pts


## Rectangle arrondi, avec contour sombre (w = 0 : sans contour).
func box(ci: CanvasItem, r: Rect2, fill: Color, radius: float, w := 2.5, line := OUTL) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var pts := rr_pts(r, radius)
	ci.draw_colored_polygon(pts, fill)
	if w > 0.0:
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, line, w, true)


func poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color, w := 2.5, line := OUTL) -> void:
	ci.draw_colored_polygon(pts, fill)
	if w > 0.0:
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, line, w, true)


func disc(ci: CanvasItem, c: Vector2, r: float, fill: Color, w := 2.5, line := OUTL) -> void:
	ci.draw_circle(c, r, fill)
	if w > 0.0:
		ci.draw_arc(c, r, 0, TAU, maxi(16, int(r * 1.5)), line, w, true)


## Texte net : dessiné à la taille réelle de l'écran (pas agrandi après coup). pos = ligne de base.
func text(ci: CanvasItem, pos: Vector2, s: String, sz: float, col: Color, font: Font = null,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f: Font = font if font != null else ThemeDB.fallback_font
	if absf(_local.get_rotation()) > 0.001 or absf(_local.get_scale().x - 1.0) > 0.001:
		# repère tourné ou agrandi : on dessine le texte dans ce repère (un peu moins net)
		begin(ci)
		var p2 := pos
		if align != HORIZONTAL_ALIGNMENT_LEFT and width <= 0.0:
			var tw2 := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(1, int(sz))).x
			p2.x -= tw2 * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 1.0)
			ci.draw_string(f, p2, s, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(1, int(sz)), col)
		else:
			ci.draw_string(f, p2, s, align, width, maxi(1, int(sz)), col)
		return
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var p := to_screen(_local * pos)
	var w := width * _sc if width > 0.0 else -1.0
	if align != HORIZONTAL_ALIGNMENT_LEFT and w < 0.0:
		var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(1, int(sz * _sc))).x
		p.x -= tw * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 1.0)
		ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(1, int(sz * _sc)), col)
	else:
		ci.draw_string(f, p, s, align, w, maxi(1, int(sz * _sc)), col)
	begin(ci)


func text_width(s: String, sz: float, font: Font = null) -> float:
	var f: Font = font if font != null else ThemeDB.fallback_font
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(1, int(sz * _sc))).x / _sc


## Dégradé vertical (rectangle), de c0 en haut à c1 en bas.
func vgrad(ci: CanvasItem, r: Rect2, c0: Color, c1: Color) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([c0, c0, c1, c1]))


## Lueur ronde (disques concentriques de plus en plus transparents).
func glow(ci: CanvasItem, c: Vector2, r: float, col: Color, steps := 6) -> void:
	for k in steps:
		var f := 1.0 - float(k) / float(steps)
		ci.draw_circle(c, r * f, Color(col, col.a * 0.22 * (1.0 - f * 0.6)))


static func ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


static func smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## Petit bruit déterministe dans [0, 1[.
static func h01(a: int, b := 0) -> float:
	var x := (a * 73856093) ^ (b * 19349663)
	x = (x ^ (x >> 13)) * 1274126177
	return float(absi(x) % 10007) / 10007.0
