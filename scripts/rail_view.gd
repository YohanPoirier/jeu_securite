extends Control
## L'entrepôt vu de dessus, dessiné sur une grille de cases : pelouse et décor autour, murs, couloir
## (c'est le rail), petites salles pleines d'étagères, fenêtres, robots et intrus.
## La nuit est tombée : tout est assombri, sauf ce qu'éclaire la lampe de poche du vigile (un faisceau
## qui couvre la case devant lui) et la pelouse autour des lampadaires.
## Pour l'instant c'est purement graphique : la logique du jeu reste celle du rail (world.gd).
##
## Déplacement « au tour par tour » : pendant un tick, l'élément glisse vers sa nouvelle case
## sur la première partie du tick (MOVE_FRACTION), puis marque une pause jusqu'au tick suivant.
## Un clic sur un robot émet robot_clicked(id) : l'interface ouvre alors son éditeur.

signal robot_clicked(id: String)
signal background_clicked  # clic dans l'entrepôt, hors de tout robot
signal view_moved  # le joueur a déplacé la vue lui-même : la caméra automatique doit s'arrêter

var world = null
var alpha := 1.0  # avancement dans le tick courant, de 0 à 1
var hover := -1  # indice du robot survolé
var hover_cell := Vector2i(-999, -999)  # case survolée (niveaux avec ligne() et colonne() : on affiche ses coordonnées)
var inset_top := 0.0  # hauteur de la barre du haut (l'entrepôt se centre entre les deux barres)
var inset_bottom := 0.0
var inset_left := 0.0  # largeur masquée à gauche (éditeur) : la scène se centre dans l'espace restant
var inset_right := 0.0  # largeur masquée à droite (sorties)
var zoom := 1.0  # molette : zoom ; glisser : déplacer la scène
var pan := Vector2.ZERO
var follow_id := ""  # robot suivi par la caméra (vide = pas de suivi)
var _click_token := 0  # un clic sur le fond n'agit qu'après un court délai, pour laisser place au double-clic
var _returning := false  # la caméra revient doucement au centre après un suivi
var _press_pos := Vector2.ZERO
var _pressing := false
var _dragging := false

const MX := 2  # colonnes de pelouse de chaque côté de l'entrepôt
const MY := 1  # rangées de pelouse au-dessus et en dessous
const MOVE_FRACTION := 0.55  # part du tick consacrée au glissement ; le reste est la pause
# aux vitesses rapides, le robot glisse pendant tout le tick, à vitesse constante (pas d'à-coups)
var move_fraction := MOVE_FRACTION
var move_linear := false

const C_GRASS := Color(0.20, 0.38, 0.22)
const C_FLOOR := Color(0.43, 0.44, 0.48)
const C_TILE := Color(0.37, 0.38, 0.42)
const C_CORRIDOR := Color(0.54, 0.55, 0.59)
const C_WALL := Color(0.55, 0.42, 0.36)
const C_MORTAR := Color(0.38, 0.28, 0.25)
const C_DOOR := Color(0.85, 0.65, 0.20)
const C_ROBOT := Color(0.25, 0.60, 0.95)
const CRATES := [Color(0.65, 0.48, 0.30), Color(0.50, 0.58, 0.64), Color(0.72, 0.60, 0.34), Color(0.40, 0.55, 0.47)]

var _brain_tex: Texture2D = null
var _mask_world = null  # monde pour lequel le masque de l'intérieur (nuit) a été calculé
var _mask_tex: ImageTexture = null
var _night: ColorRect = null  # calque d'obscurité (shader) posé sur l'entrepôt
var _fg: Control = null  # calque des robots, au-dessus de la nuit
var _ci: CanvasItem = null  # surface sur laquelle on dessine (soi-même, ou _fg pour les robots)
var _hud_anim := false
var _hud: Control = null  # calque des noms et de la bulle de pensée, au-dessus de la nuit

const NIGHT_SHADER := """
shader_type canvas_item;
uniform sampler2D inside_tex : filter_nearest;  // une texture par case de la grille : blanc = intérieur de l'entrepôt
uniform vec2 grid_origin;    // coin haut-gauche de la grille (pixels)
uniform vec2 grid_px;        // taille de la grille (pixels)
uniform float out_alpha = 0.30;
uniform float in_alpha = 0.55;
uniform float cell = 48.0;
uniform int count = 0;       // nombre de lampes de poche
uniform vec2 pos[8];         // position de la lampe (pixels)
uniform vec2 dir[8];         // direction du faisceau (vecteur unitaire)
uniform vec2 body[8];        // centre du corps du robot (petit halo)
uniform int lamp_count = 0;  // lampadaires
uniform vec2 lamp[32];
varying vec2 vpos;
void vertex() { vpos = VERTEX; }
void fragment() {
	vec2 p = vpos;
	vec2 g = (p - grid_origin) / grid_px;
	bool inside = g.x >= 0.0 && g.x < 1.0 && g.y >= 0.0 && g.y < 1.0 && texture(inside_tex, g).r > 0.5;
	float a = inside ? in_alpha : out_alpha;
	float light = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= count) { break; }
		vec2 d = dir[i];
		vec2 q = p - pos[i];
		float along = dot(q, d);
		float across = abs(dot(q, vec2(-d.y, d.x)));
		float len = cell * 1.1;
		float t = clamp(along / len, 0.0, 1.0);
		float hw = mix(cell * 0.05, cell * 0.50, t);
		float cone = (1.0 - smoothstep(hw * 0.65, hw, across))
			* smoothstep(-cell * 0.03, cell * 0.04, along)
			* (1.0 - smoothstep(len * 0.80, len, along));
		light = max(light, cone * 0.92);
	}
	for (int j = 0; j < 32; j++) {
		if (j >= lamp_count) { break; }
		float g = 1.0 - smoothstep(0.0, cell * 2.5, length(p - lamp[j]));
		light = max(light, g * g * 0.75);
	}
	vec3 night = vec3(0.02, 0.03, 0.08);
	vec3 warm = vec3(1.0, 0.90, 0.58);
	COLOR = vec4(mix(night, warm, light), mix(a, 0.10, light));
}
"""


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # sol du magasin : texture répétée
	if static_only:
		set_process(false)
		return
	var sh := Shader.new()
	sh.code = NIGHT_SHADER
	_night = ColorRect.new()
	_night.set_anchors_preset(Control.PRESET_FULL_RECT)
	_night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_night.material = ShaderMaterial.new()
	_night.material.shader = sh
	add_child(_night)
	_fg = Control.new()  # les robots sont dessinés au-dessus de la nuit : le faisceau ne les éclaire pas
	_fg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fg.draw.connect(_draw_robots_fg)
	_fg.modulate = Color(0.58, 0.60, 0.70)  # assombri comme le reste de l'entrepôt, sans être éclairé par son propre faisceau
	add_child(_fg)
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	add_child(_hud)


## Géométrie de la grille, commune au dessin et aux clics. La case (x, y) du monde est dessinée
## en colonne ox + x, rangée oy + y ; la grille entoure l'entrepôt d'un peu de pelouse.
func _layout() -> Dictionary:
	var b := Rect2i(Vector2i(-1, -4), Vector2i(8, 9))  # sans monde : couloir droit de 6 cases
	if world != null:
		b = world.bounds
	var mx := MX
	var my := MY
	if world != null and world.store:
		return _store_layout()
	var cols := b.size.x + 2 * mx
	var rows := b.size.y + 2 * my
	var avail_w := size.x  # l'échelle ne dépend ni de l'éditeur ni des sorties : ouvrir un panneau ne dézoome pas
	var avail_h := size.y - inset_top - inset_bottom
	var cell: float = minf(avail_w / float(cols), avail_h / float(rows)) * zoom
	return {
		"cols": cols, "rows": rows, "cell": cell,
		"x0": (avail_w - cell * cols) / 2.0 + pan.x,
		"y0": inset_top + (avail_h - cell * rows) / 2.0 + pan.y,
		"ox": mx - b.position.x, "oy": my - b.position.y,
	}


## Magasin « plein écran » : la vue est cadrée sur l'intérieur du magasin (les murs font le cadre) ;
## on ne voit jamais l'extérieur. La case (x, y) du monde est en colonne ox + x, rangée oy + y.
const STORE_FRAME := 0.25  # marge (en cases) autour de l'intérieur, pour l'épaisseur des murs
const SIDEWALK_H := 1.55  # hauteur visible du trottoir sous la façade (en cases) : trottoir, bordure, un bout de rue
const FACADE_H := 1.6  # la rangée du mur du bas est dessinée comme une façade vue de face (plus haute qu'une case)


func _interior_bounds() -> Rect2i:
	var first := true
	var r := Rect2i()
	for p in world.cells:
		var kind: String = world.cells[p]
		if kind == "mur" or kind == "entree" or kind == "trottoir" or kind == "secours":
			continue
		if first:
			r = Rect2i(p, Vector2i.ONE)
			first = false
		else:
			r = r.merge(Rect2i(p, Vector2i.ONE))
	return r


func _store_layout() -> Dictionary:
	var b := _interior_bounds()
	var avail_w := size.x
	var avail_h := size.y - inset_top - inset_bottom
	var cw := float(b.size.x) + 2.0 * STORE_FRAME
	var ch := float(b.size.y) + STORE_FRAME + FACADE_H + SIDEWALK_H
	var cell: float = minf(avail_w / cw, avail_h / ch) * zoom
	return {
		"cols": b.size.x, "rows": b.size.y, "cell": cell,
		"x0": (avail_w - cell * b.size.x) / 2.0 + pan.x,
		"y0": inset_top + (avail_h - cell * ch) / 2.0 + cell * STORE_FRAME + pan.y,
		"ox": -b.position.x, "oy": -b.position.y,
	}


## Magasin : limite le déplacement de la vue pour que l'extérieur ne soit jamais visible ; si le magasin
## est plus petit que la place libre (entre l'éditeur et les sorties), il reste dedans.
func _store_pan_limits(p: Vector2) -> Vector2:
	var saved := pan
	pan = Vector2.ZERO
	var lay := _layout()
	pan = saved
	var cell: float = lay.cell
	var m := STORE_FRAME * cell
	var L: float = lay.x0 - m
	var R: float = lay.x0 + lay.cols * cell + m
	var T: float = lay.y0 - m
	var B: float = lay.y0 + lay.rows * cell + (FACADE_H + SIDEWALK_H) * cell
	var fl := inset_left
	var fr := size.x - inset_right
	var ft := inset_top
	var fb := size.y - inset_bottom
	var x1 := fl - L
	var x2 := fr - R
	var y1 := ft - T
	var y2 := fb - B
	return Vector2(clampf(p.x, minf(x1, x2), maxf(x1, x2)), clampf(p.y, minf(y1, y2), maxf(y1, y2)))


## Retour à la vue d'origine (zoom 1, scène centrée).
func reset_view() -> void:
	zoom = 1.0
	pan = Vector2.ZERO
	_returning = false
	queue_redraw()


## Caméra automatique : centre la vue sur ce robot (dans l'espace laissé libre par les panneaux) et le suit.
## Un id vide arrête le suivi ; la vue revient alors doucement au centre.
func set_follow(id: String) -> void:
	if id == "" and follow_id != "":
		_returning = true
	elif id != "":
		_returning = false
	follow_id = id
	set_process(follow_id != "" or _returning)


func _process(delta: float) -> void:
	if world == null:
		return
	var target := Vector2.ZERO
	if follow_id != "":
		var rb = null
		for r in world.robots:
			if r.id == follow_id:
				rb = r
		if rb == null:
			return
		var saved := pan
		pan = Vector2.ZERO
		var c0: Vector2 = _robot_center(_layout(), rb)  # position du robot si la vue n'était pas déplacée
		pan = saved
		var free := Vector2(inset_left + (size.x - inset_left - inset_right) / 2.0, inset_top + (size.y - inset_top - inset_bottom) / 2.0)
		target = free - c0
	elif not _returning:
		set_process(false)
		return
	if world.store:
		target = _store_pan_limits(target)
	var k := 1.0 - exp(-delta * 10.0)
	pan = pan.lerp(target, k)
	if follow_id == "" and pan.distance_to(target) < 0.5:
		pan = target
		_returning = false
		set_process(false)
	queue_redraw()


## Zoom autour d'un point de l'écran : la case sous le curseur ne bouge pas.
func _zoom_at(point: Vector2, factor: float) -> void:
	var lay := _layout()
	var new_zoom := clampf(zoom * factor, 0.4, 5.0)
	if is_equal_approx(new_zoom, zoom):
		return
	var u: Vector2 = (point - Vector2(lay.x0, lay.y0)) / float(lay.cell)  # point en cases
	zoom = new_zoom
	pan = Vector2.ZERO
	var base := _layout()
	pan = point - u * base.cell - Vector2(base.x0, base.y0)
	_clamp_pan()
	queue_redraw()


## La scène ne peut pas quitter complètement l'écran.
## Le joueur prend la main : la caméra automatique s'arrête et ne revient pas au centre.
func _manual_move() -> void:
	_returning = false
	if follow_id != "":
		follow_id = ""
		set_process(false)
		view_moved.emit()


func _clamp_pan() -> void:
	if world != null and world.store:
		pan = _store_pan_limits(pan)
		return
	var lay := _layout()
	var w: float = lay.cell * lay.cols
	var h: float = lay.cell * lay.rows
	var avail_w := size.x
	var avail_h := size.y - inset_top - inset_bottom
	var lim_x := (avail_w + w) / 2.0 - 40.0
	var lim_y := (avail_h + h) / 2.0 - 40.0
	pan = Vector2(clampf(pan.x, -lim_x, lim_x), clampf(pan.y, -lim_y, lim_y))


func _cell_rect(lay: Dictionary, col: int, row: int) -> Rect2:
	return Rect2(lay.x0 + col * lay.cell, lay.y0 + row * lay.cell, lay.cell, lay.cell)


## Position fluide (en cases) entre l'ancienne et la nouvelle case : glisse puis pause.
func _smooth(prev: int, pos: int) -> float:
	var u := clampf(alpha / move_fraction, 0.0, 1.0)
	if not move_linear:
		u = u * u * (3.0 - 2.0 * u)  # départ et arrivée en douceur
	return lerpf(float(prev), float(pos), u)


## Temps affiché, en ticks (continu) : l'état du tick courant est atteint à alpha = 1.
func _t_now() -> float:
	return float(world.tick_n - 1) + alpha


## Position affichée (en cases) d'un voleur : il marche en continu vers sa prochaine case pendant
## toute la durée de son pas, au lieu de sauter d'une case à l'autre.
func _thief_visual(it: Dictionary) -> Vector2:
	if it.state != "actif":
		return Vector2(it.x, it.ry)
	var t := _t_now()
	var per := float(it.periode)
	if t >= float(it.ws):
		var k := clampf((t - float(it.ws)) / per, 0.0, 1.0) if it.wt != it.wf else 0.0
		return Vector2(it.wf).lerp(Vector2(it.wt), k)
	var k2 := clampf((t - float(it.pws)) / per, 0.0, 1.0) if it.pwt != it.pwf else 1.0
	return Vector2(it.pwf).lerp(Vector2(it.pwt), k2)


## Est-il en train de marcher, à l'instant affiché ? (d'après le pas en cours ou le précédent, comme
## _thief_visual ; la case du monde, elle, change à mi-pas : on ne peut pas s'y fier pour les jambes)
func _walking_now(it: Dictionary) -> bool:
	var t := _t_now()
	var per := float(it.periode)
	if t >= float(it.ws):
		return it.wt != it.wf and t < float(it.ws) + per
	return it.pwt != it.pwf and t < float(it.pws) + per


## Case du marqueur d'un voleur : elle change quand il a fait la moitié du chemin (comme pour le jeu).
func _thief_cell(it: Dictionary) -> Vector2i:
	if it.state != "actif":
		return Vector2i(it.x, it.ry)
	var t := _t_now()
	var per := float(it.periode)
	if t >= float(it.ws):
		if it.wt == it.wf:
			return it.wf
		return it.wt if (t - float(it.ws)) / per >= 0.5 else it.wf
	if it.pwt == it.pwf:
		return it.pwt
	return it.pwt if (t - float(it.pws)) / per >= 0.5 else it.pwf


## Case du marqueur d'un robot : elle change à la moitié de son déplacement.
func _robot_cell(rb: Dictionary) -> Vector2i:
	if clampf(alpha / move_fraction, 0.0, 1.0) >= 0.5:
		return Vector2i(rb.pos, rb.ry)
	return Vector2i(rb.prev, rb.pry)


func _smooth_t() -> float:
	var u := clampf(alpha / move_fraction, 0.0, 1.0)
	return u if move_linear else u * u * (3.0 - 2.0 * u)


func _robot_center(lay: Dictionary, rb: Dictionary) -> Vector2:
	var col: float = lay.ox + _smooth(rb.prev, rb.pos)
	var row: float = lay.oy + _smooth(rb.pry, rb.ry)
	return Vector2(lay.x0 + (col + 0.5) * lay.cell, lay.y0 + (row + 0.5) * lay.cell)


## Plusieurs personnages sur une même case : on les range côte à côte, en plus petit.
## Retourne {clé -> {"off": décalage en cases, "sc": échelle}} ; clés « r<id> » (robots) et « t<n> » (intrus).
## Plusieurs personnages sur une même case : ils se superposent simplement (le robot, dessiné au-dessus,
## reste devant) ; ce sont les marqueurs de case qui signalent la présence de chacun.
func _slots() -> Dictionary:
	return {}


func _slot(slots: Dictionary, key: String) -> Dictionary:
	return slots.get(key, {"off": Vector2.ZERO, "sc": 1.0})


func _robot_pos(lay: Dictionary, rb: Dictionary, slots: Dictionary) -> Vector2:
	return _robot_center(lay, rb) + _slot(slots, "r" + str(rb.id)).off * lay.cell


func _robot_rect(lay: Dictionary, rb: Dictionary, slots := {}) -> Rect2:
	var sl: Dictionary = _slot(slots, "r" + str(rb.id))
	var s: float = lay.cell * 0.7 * sl.sc
	return Rect2(_robot_pos(lay, rb, slots) - Vector2(s, s) / 2.0, Vector2(s, s))


func _gui_input(event: InputEvent) -> void:
	if world == null:
		return
	var lay := _layout()
	var slots := _slots()
	if event is InputEventMouseMotion:
		if _pressing:
			if not _dragging and event.position.distance_to(_press_pos) > 5.0:
				_dragging = true
				_manual_move()
			if _dragging:
				pan += event.relative
				_clamp_pan()
				queue_redraw()
		if _coords_on():
			var hc := Vector2i(floori((event.position.x - lay.x0) / lay.cell) - int(lay.ox), floori((event.position.y - lay.y0) / lay.cell) - int(lay.oy))
			if hc != hover_cell:
				hover_cell = hc
				_hud.queue_redraw()
		var h := -1
		for i in world.robots.size():
			if _robot_rect(lay, world.robots[i], slots).grow(6.0).has_point(event.position):
				h = i
		if h != hover:
			hover = h
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if h >= 0 else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
		_zoom_at(event.position, 1.12)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
		_zoom_at(event.position, 1.0 / 1.12)
	elif event is InputEventMagnifyGesture:
		_zoom_at(event.position, event.factor)
	elif event is InputEventPanGesture:
		_manual_move()
		pan -= event.delta * 8.0
		_clamp_pan()
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_click_token += 1  # annule un clic sur le fond encore en attente (c'était le début d'un double-clic)
		for i in world.robots.size():
			if _robot_rect(lay, world.robots[i], slots).grow(6.0).has_point(event.position):
				robot_clicked.emit(world.robots[i].id)
				return
		if event.double_click:
			_manual_move()
			reset_view()
			return
		_pressing = true  # clic sur le fond : un simple clic ferme l'éditeur, un glissé déplace la scène
		_dragging = false
		_press_pos = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var simple_click := _pressing and not _dragging
		_pressing = false
		_dragging = false
		if simple_click:
			var token := _click_token
			await get_tree().create_timer(0.25).timeout
			if token == _click_token:
				background_clicked.emit()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		if event.pressed:
			_manual_move()
		_pressing = event.pressed
		_dragging = event.pressed
		_press_pos = event.position


# ---------- petits outils de dessin ----------

## Rectangle à coins arrondis (avec contour facultatif).
func _rr(r: Rect2, color: Color, radius: float, border := Color(0, 0, 0, 0), bw := 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(maxi(1, int(radius)))
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
		if color.a == 0.0:
			sb.draw_center = false
	(_ci if _ci != null else self).draw_style_box(sb, r)


## Nombre pseudo-aléatoire fixe pour une case : le décor ne change jamais d'une partie à l'autre.
func _hash(c: int, r: int) -> int:
	return absi((c * 73856093) ^ (r * 19349663) ^ 83492791) % 1000003


## La case (colonne, rangée) de la grille fait-elle partie de l'entrepôt (murs compris) ?
func _inside(lay: Dictionary, c: int, r: int) -> bool:
	return world != null and world.cells.has(Vector2i(c - lay.ox, r - lay.oy))


## Cases de pelouse où passent les voleurs pour arriver à une fenêtre : pas d'arbre dessus.
func _approach(lay: Dictionary) -> Dictionary:
	var out := {}
	if world != null:
		for w in world.windows:
			for k in range(1, world.START_OUT + 2):
				var p: Vector2i = w.pos + w.out * k
				out[Vector2i(lay.ox + p.x, lay.oy + p.y)] = true
	return out


# ---------- dessin ----------

var checkout_style := 1  # (essais) couleur de la façade des caisses
const CHECKOUT_COLS := [
	[Color("#34405a"), Color("#252c3d"), Color("#2f6fd1"), Color("#1b2130")],  # bleu nuit
	[Color("#e3e7ec"), Color("#c9ced6"), Color("#2f6fd1"), Color("#8d95a3")],  # gris clair, liseré bleu
	[Color("#5b8fd6"), Color("#4a7cc2"), Color("#f4f6fa"), Color("#2f5a9a")],  # bleu moyen, liseré blanc
	[Color("#f4f1ea"), Color("#e2ddd2"), Color("#e85d4a"), Color("#9a8f7d")],  # crème, liseré rouge
]
var ev_t := 0.0  # horloge des curiosités, en secondes réelles (avancée par main, même jeu arrêté)
var curios = null  # petits événements rares, purement décoratifs (scripts/curiosites.gd)
var static_only := false  # instance qui ne dessine que le décor fixe du magasin (voir _sync_static)
var _static: Control = null
var _static_key: Array = []
var _static_pan := Vector2.ZERO
var dbg_draw_us := 0  # (mesure) durée du dernier dessin, en microsecondes


func _draw() -> void:
	if static_only:
		if world != null:
			_draw_store_static(_layout())
		return
	var t_us := Time.get_ticks_usec()
	_draw_main()
	dbg_draw_us = Time.get_ticks_usec() - t_us


func _draw_main() -> void:
	var font := ThemeDB.fallback_font
	var lay := _layout()
	var lamps: Array = []
	var slots := _slots()
	var store := _is_store()
	_night.visible = not store
	if _static != null and not store:
		_static.visible = false
	_fg.modulate = Color.WHITE if store else Color(0.58, 0.60, 0.70)
	if store:
		if curios == null:
			curios = load("res://scripts/curiosites.gd").new(self)
		curios.update()
		_draw_store(lay)
		curios.draw(lay, "magasin")
		var cls: Array = world.clients.filter(func(cl): return cl.state == "actif" or (cl.state == "attente" and cl.get("file", false)))
		cls.sort_custom(func(a, b): return _thief_visual(a).y < _thief_visual(b).y)
		# ordre de dessin autour de la porte : ceux qui sont dedans (ils « remontent » de derrière la
		# façade), l'ouverture sombre, ceux qui passent la porte (assombris, masqués par la façade),
		# la façade, puis le trottoir et ceux qui y marchent (devant la façade)
		var door_row := float(world.sidewalk_y - 1)
		for cl in cls:
			if _thief_visual(cl).y < door_row:
				_draw_client(lay, cl)
		if world.evac:
			_draw_evac(lay)
		_draw_door_openings(lay)
		_draw_sidewalk(lay, true, false)  # le sol du trottoir d'abord : les pieds de ceux qui passent la porte y restent
		for cl in cls:
			var dy: float = _thief_visual(cl).y - door_row
			if dy >= 0.0 and dy < 0.999:
				_draw_client(lay, cl)
				_fade_in_door(lay, cl, dy)
		_draw_facade_front(lay)
		_draw_sidewalk(lay, false, true)
		curios.draw(lay, "facade")
		for cl in cls:
			if _thief_visual(cl).y - door_row >= 0.999:
				_draw_client(lay, cl)
		_draw_pigeons(lay)
		curios.draw(lay, "rue_fond")
		_draw_passersby(lay)
		curios.draw(lay, "rue")
		_draw_curb_decor(lay)
		_draw_price_bubbles(lay)
		curios.draw(lay, "dessus")
		_fg.queue_redraw()
		_hud.queue_redraw()
		return
	draw_rect(Rect2(Vector2.ZERO, size), C_GRASS)
	_draw_outside(lay, lamps)
	_draw_warehouse(lay, font)
	if world != null:
		for j in world.intruders.size():
			if world.intruders[j].state != "attente":
				_draw_thief(lay, world.intruders[j], _slot(slots, "t" + str(j)))
	_update_night(lay, lamps, slots)
	_fg.queue_redraw()
	_hud.queue_redraw()


func _draw_robots_fg() -> void:
	if world == null:
		return
	var lay := _layout()
	var slots := _slots()
	_ci = _fg
	for i in world.robots.size():
		if world.store and world.robots[i].get("caissier", false):
			_draw_bip_fg(lay, world.robots[i], i == hover)
		elif world.store and world.robots[i].get("camera", false):
			_draw_camera(lay, world.robots[i], i == hover)
		elif world.store and world.robots[i].get("drone", false):
			_draw_drone(lay, world.robots[i], i == hover)
		elif world.store and world.robots[i].get("trieuse", false):
			_draw_trieuse(lay, world.robots[i], i == hover)
		elif world.store and world.robots[i].get("centrale", false):
			_draw_centrale(lay, world.robots[i], i == hover)
		elif world.store:
			_draw_cleaner(lay, world.robots[i], i == hover)
		else:
			_draw_robot(lay, world.robots[i], i == hover, _slot(slots, "r" + str(world.robots[i].id)))
	if world.store and curios != null:
		curios.draw(lay, "robots")
	if world.store and world.evac and world.evac_alarme_t >= 0:
		_draw_gyrophare(lay)
	_ci = self


## Noms, « clic : programmer » et bulle de pensée : par-dessus la nuit, pour rester lisibles.
## Les niveaux où le robot a les capteurs ligne() et colonne() affichent les numéros de lignes (à gauche) et de colonnes (en haut),
## comme les indices de t[i][j] : origine en haut à gauche, les murs comptent.
func _coords_on() -> bool:
	return world != null and world.store and (Array(world.level.get("api", [])).has("ligne") or Array(world.level.get("api", [])).has("voisins"))


func _draw_coords(lay: Dictionary, font: Font) -> void:
	var b := _interior_bounds()
	var cell: float = lay.cell
	var fs := int(clampf(cell * 0.24, 10.0, 15.0))
	var ink := Color(1, 1, 1, 0.92)
	var bg := Color(0.10, 0.11, 0.15, 0.72)
	var hi := Color(1.0, 0.85, 0.35)
	for x in range(b.position.x, b.end.x):
		var cx: float = lay.x0 + (lay.ox + x + 0.5) * cell
		var t := str(x)
		var on: bool = x == hover_cell.x and _cell_in(b, hover_cell)
		var r := Rect2(cx - fs * 0.75, lay.y0 - fs * 0.62, fs * 1.5, fs * 1.15)
		_hud.draw_rect(r, Color(0.45, 0.32, 0.05, 0.85) if on else bg)
		_hud.draw_string(font, Vector2(r.position.x, r.position.y + fs * 0.92), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, hi if on else ink)
	for y in range(b.position.y, b.end.y):
		var cy: float = lay.y0 + (lay.oy + y + 0.5) * cell
		var on2: bool = y == hover_cell.y and _cell_in(b, hover_cell)
		var r2 := Rect2(lay.x0 - fs * 0.85, cy - fs * 0.58, fs * 1.5, fs * 1.15)
		_hud.draw_rect(r2, Color(0.45, 0.32, 0.05, 0.85) if on2 else bg)
		_hud.draw_string(font, Vector2(r2.position.x, r2.position.y + fs * 0.92), str(y), HORIZONTAL_ALIGNMENT_CENTER, r2.size.x, fs, hi if on2 else ink)
	if _cell_in(b, hover_cell):  # case survolée : cadre et « (i, j) »
		var rc := _cell_rect(lay, lay.ox + hover_cell.x, lay.oy + hover_cell.y)
		_hud.draw_rect(rc.grow(-1.5), Color(1.0, 0.85, 0.35, 0.95), false, 2.0)
		var label := "(%d, %d)" % [hover_cell.y, hover_cell.x]
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var lp := Vector2(rc.get_center().x - tw / 2.0 - 6, rc.position.y - 22)
		_hud.draw_style_box(_pill(), Rect2(lp, Vector2(tw + 12, 18)))
		_hud.draw_string(font, lp + Vector2(6, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, hi)


func _cell_in(b: Rect2i, c: Vector2i) -> bool:
	return b.has_point(c)


## Quatre petits coins autour d'une case.
## `only` : les coins à tracer (0 haut-gauche, 1 haut-droit, 2 bas-gauche, 3 bas-droit).
func _marker(rc: Rect2, col: Color, only := [0, 1, 2, 3]) -> void:
	var r := rc.grow(-3.0)
	var l := rc.size.x * 0.22
	var idx := -1
	for corner in [[r.position, Vector2(1, 0), Vector2(0, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(r.position.x, r.end.y), Vector2(1, 0), Vector2(0, -1)], [r.end, Vector2(-1, 0), Vector2(0, -1)]]:
		idx += 1
		if not only.has(idx):
			continue
		_hud.draw_line(corner[0], corner[0] + corner[1] * l, col, 2.0)
		_hud.draw_line(corner[0], corner[0] + corner[2] * l, col, 2.0)


func _draw_hud() -> void:
	if world == null:
		return
	var font := ThemeDB.fallback_font
	var lay := _layout()
	var cell: float = lay.cell
	var slots := _slots()
	if _coords_on():
		_draw_coords(lay, font)
	# marqueurs de case discrets (coins) : voleurs en rouge, robots en bleu ; ils changent de case à mi-chemin
	var rcells: Array = []
	for rb in world.robots:
		rcells.append(_robot_cell(rb) if not rb.hs else Vector2i(-999, -999))
	var tcells: Array = []
	for it in world.intruders:
		if it.state == "actif":
			tcells.append(_thief_cell(it))
	for tc in tcells:
		var only: Array = [0, 1, 2, 3] if not rcells.has(tc) else [0, 3]  # case partagée : voleur sur l'autre diagonale
		_marker(_cell_rect(lay, lay.ox + tc.x, lay.oy + tc.y), Color(1.0, 0.40, 0.32, 0.65 if only.size() < 4 else 0.50), only)
	for rc in rcells:
		if rc.x == -999:
			continue
		var shared: bool = tcells.has(rc)
		# case partagée avec un voleur : coins alternés (robot sur la diagonale haut-droit / bas-gauche)
		_marker(_cell_rect(lay, lay.ox + rc.x, lay.oy + rc.y), Color(0.45, 0.85, 1.0, 0.65 if shared else 0.50), [1, 2] if shared else [0, 1, 2, 3])
	# barre de progression au-dessus d'un voleur qui force une fenêtre ou crochète une porte
	for it in world.intruders:
		if it.state != "actif" or not (it.phase in ["force", "force_sortie", "crochete"]):
			continue
		var span := float(it.until - it.ws)
		var frac := clampf((_t_now() - float(it.ws)) / maxf(1.0, span), 0.0, 1.0)
		var vp := _thief_visual(it)
		var tc := Vector2(lay.x0 + (lay.ox + vp.x + 0.5) * cell, lay.y0 + (lay.oy + vp.y + 0.5) * cell)
		var bar := Rect2(tc + Vector2(-cell * 0.40, -cell * 0.78), Vector2(cell * 0.80, maxf(5.0, cell * 0.10)))
		_hud.draw_rect(bar.grow(1.5), Color(0.05, 0.05, 0.08, 0.85))
		_hud.draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color(1.0, 0.62, 0.18) if it.phase == "crochete" else Color(0.95, 0.35, 0.30))
		_hud.draw_rect(bar.grow(1.5), Color(1, 1, 1, 0.35), false, 1.0)
	for i in world.robots.size():
		var rb: Dictionary = world.robots[i]
		var sl: Dictionary = _slot(slots, "r" + str(rb.id))
		var c: Vector2 = _robot_pos(lay, rb, slots)
		var broken: bool = rb.hs
		if rb.get("trieuse", false):  # la tour est haute : son cerveau et son étiquette sont tout en haut
			c = Vector2(c.x, c.y + cell * 0.40 - float(world.tri_pile.size()) * TRI_CH * cell - cell * 0.30)
		if rb.vm.thinking and not broken:
			_draw_thinking(Rect2(c + Vector2(cell * 0.10, -cell * (0.75 + 0.4 * sl.sc)), Vector2(cell * 0.9, cell * 0.9) * sl.sc))
		var label := String(rb.nom) + (" (HS)" if broken else "")
		if world.store:  # sol clair : étiquette sur fond sombre, au-dessus du robot
			var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var lp := Vector2(c.x - tw / 2.0 - 6, c.y - cell * (1.04 if stain_view == "haut" else 0.78))
			if rb.get("caissier", false):  # sa tête est sur le portique : l'étiquette au-dessus
				lp = Vector2(c.x + cell * (PORTAL_X - 0.5) - tw / 2.0 - 6, c.y - cell * 0.78 - 20.0)
			elif rb.get("drone", false):  # il vole : l'étiquette au-dessus de ses hélices
				lp = Vector2(c.x - tw / 2.0 - 6, c.y - cell * (DRONE_UP + 0.30) - 18.0)
			_hud.draw_style_box(_pill(), Rect2(lp, Vector2(tw + 12, 18)))
			_hud.draw_string(font, lp + Vector2(6, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.55, 0.55) if broken else Color.WHITE)
			if i == hover:
				_hud.draw_string(font, Vector2(c.x - cell * 1.5, c.y + cell * 0.72), "clic : programmer",
					HORIZONTAL_ALIGNMENT_CENTER, cell * 3.0, 13, Color(0.10, 0.11, 0.15))
			continue
		_hud.draw_string(font, Vector2(c.x - cell, c.y + cell * (0.40 + 0.22 * sl.sc)), String(rb.nom) + (" (HS)" if broken else ""),
			HORIZONTAL_ALIGNMENT_CENTER, cell * 2.0, 13, Color(1.0, 0.55, 0.55) if broken else Color(1, 1, 1, 0.95))
		if i == hover:
			_hud.draw_string(font, Vector2(c.x - cell * 1.5, c.y - cell * 0.62), "clic : programmer",
				HORIZONTAL_ALIGNMENT_CENTER, cell * 3.0, 13, Color(1, 1, 1, 0.95))


## Pelouse, arbres, buissons et lampadaires autour de l'entrepôt (décor fixe, tiré de la position).
func _draw_outside(lay: Dictionary, lamps: Array) -> void:
	var cell: float = lay.cell
	var c_min: int = floori(-lay.x0 / cell) - 1
	var c_max: int = ceili((size.x - lay.x0) / cell) + 1
	var lane := _approach(lay)
	for r in range(-1, lay.rows + 1):
		for c in range(c_min, c_max + 1):
			if _inside(lay, c, r):
				continue
			var rc := _cell_rect(lay, c, r)
			var h := _hash(c, r)
			var ctr := rc.get_center()
			if lane.has(Vector2i(c, r)):
				h = 3  # chemin des voleurs : seulement de l'herbe
			if (r == 0 or r == lay.rows - 1) and posmod(c, 5) == 0 and not lane.has(Vector2i(c, r)):
				_draw_lamp(ctr, cell)
				lamps.append(ctr + Vector2(0, -cell * 0.42))
			elif h % 6 == 0:
				_draw_tree(ctr, cell, h)
			elif h % 6 == 1:
				_draw_bush(ctr, cell, h)
			elif h % 3 == 0:
				for j in 3:
					var p := rc.position + Vector2(cell * (0.2 + 0.3 * j), cell * (0.35 + 0.2 * ((h >> j) % 3)))
					draw_line(p, p + Vector2(-2, -5), C_GRASS.lightened(0.18), 1.5)
					draw_line(p, p + Vector2(2, -6), C_GRASS.lightened(0.12), 1.5)


func _draw_tree(ctr: Vector2, cell: float, h: int) -> void:
	var s := 0.8 + 0.25 * float(h % 3) / 2.0
	draw_set_transform(ctr + Vector2(0, cell * 0.30), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, cell * 0.36 * s, Color(0, 0, 0, 0.30))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_rr(Rect2(ctr + Vector2(-cell * 0.06, -cell * 0.02), Vector2(cell * 0.12, cell * 0.34)), Color(0.36, 0.25, 0.16), 2)
	var g := Color(0.12, 0.30, 0.16)
	draw_circle(ctr + Vector2(-cell * 0.16, -cell * 0.08) * s, cell * 0.26 * s, g)
	draw_circle(ctr + Vector2(cell * 0.16, -cell * 0.08) * s, cell * 0.26 * s, g.darkened(0.05))
	draw_circle(ctr + Vector2(0, -cell * 0.24) * s, cell * 0.28 * s, g.lightened(0.10))
	draw_circle(ctr + Vector2(-cell * 0.06, -cell * 0.30) * s, cell * 0.10 * s, g.lightened(0.25))


func _draw_bush(ctr: Vector2, cell: float, h: int) -> void:
	var g := Color(0.16, 0.34, 0.19)
	draw_circle(ctr + Vector2(-cell * 0.14, cell * 0.08), cell * 0.20, g)
	draw_circle(ctr + Vector2(cell * 0.14, cell * 0.08), cell * 0.19, g.darkened(0.06))
	draw_circle(ctr + Vector2(0, -cell * 0.04), cell * 0.22, g.lightened(0.08))
	if h % 4 == 0:  # quelques fleurs
		draw_circle(ctr + Vector2(cell * 0.06, -cell * 0.08), 2.5, Color(0.95, 0.85, 0.40))


func _draw_lamp(ctr: Vector2, cell: float) -> void:
	_rr(Rect2(ctr + Vector2(-cell * 0.14, cell * 0.30), Vector2(cell * 0.28, cell * 0.08)), Color(0.20, 0.20, 0.24), 2)
	draw_rect(Rect2(ctr + Vector2(-cell * 0.03, -cell * 0.38), Vector2(cell * 0.06, cell * 0.72)), Color(0.28, 0.28, 0.32))
	_rr(Rect2(ctr + Vector2(-cell * 0.13, -cell * 0.50), Vector2(cell * 0.26, cell * 0.14)), Color(0.22, 0.22, 0.26), 3)
	draw_circle(ctr + Vector2(0, -cell * 0.42), cell * 0.075, Color(1.0, 0.93, 0.60))


## L'entrepôt, dessiné case par case d'après la grille du monde : sols, seuils, étagères pleines
## de marchandises, murs et fenêtres.
func _draw_warehouse(lay: Dictionary, font: Font) -> void:
	if world == null:
		return
	for p in world.cells:
		var kind: String = world.cells[p]
		var rc := _cell_rect(lay, lay.ox + p.x, lay.oy + p.y)
		if kind == "couloir" or kind == "sol" or kind == "etagere":
			draw_rect(rc, C_FLOOR)
			draw_rect(rc, C_TILE, false, 1.0)
		elif kind == "seuil" or kind == "porte":
			# passage dans un mur : montants du côté des murs voisins
			var across: bool = world.cells.get(p + Vector2i(1, 0), "") == "mur" and world.cells.get(p + Vector2i(-1, 0), "") == "mur"
			_draw_doorway(rc, across)
			if kind == "porte":
				_draw_door(lay, p, rc, across)
	for p in world.shelves:
		_draw_shelf(_cell_rect(lay, lay.ox + p.x, lay.oy + p.y), lay.ox + p.x, lay.oy + p.y, world.taken.has(p))
	for p in world.cells:
		if world.cells[p] == "mur":
			_draw_wall(_cell_rect(lay, lay.ox + p.x, lay.oy + p.y))
	for i in world.windows.size():
		_draw_window(lay, i)


func _draw_wall(rc: Rect2) -> void:
	draw_rect(rc, C_WALL)
	var th := rc.size.y / 3.0
	for i in 3:
		var y := rc.position.y + th * i
		if i > 0:
			draw_line(Vector2(rc.position.x, y), Vector2(rc.end.x, y), C_MORTAR, 1.0)
		var x := rc.position.x + rc.size.x * (0.5 if i % 2 == 0 else 0.0)
		if i % 2 == 0:
			draw_line(Vector2(x, y), Vector2(x, y + th), C_MORTAR, 1.0)
	draw_rect(Rect2(rc.position, Vector2(rc.size.x, rc.size.y * 0.10)), C_WALL.lightened(0.20))
	draw_rect(rc, C_MORTAR.darkened(0.2), false, 1.0)


## Fenêtre (une case du mur extérieur), vue de dessus : cadre en bois et deux carreaux dans
## l'épaisseur du mur. Intacte, puis fissurée et secouée pendant qu'un voleur la force, enfin brisée :
## il ne reste que des pointes de verre dans le cadre, et des éclats sur le sol, à l'intérieur.
func _draw_window(lay: Dictionary, i: int) -> void:
	var w: Dictionary = world.windows[i]
	var p: Vector2i = w.pos
	var rc := _cell_rect(lay, lay.ox + p.x, lay.oy + p.y)
	var cell: float = lay.cell
	var vertical: bool = w.out.x != 0  # fenêtre dans un mur vertical (bout d'un couloir est-ouest)
	_draw_wall(rc)
	var forcing: bool = w.state == "force"
	var broken: bool = w.forced
	var shake := Vector2.ZERO
	if forcing:
		var t := Time.get_ticks_msec() / 45.0
		shake = Vector2(sin(t), cos(t * 1.3)) * cell * 0.015
	var long := cell * 0.86
	var thick := cell * 0.36
	var fr := Rect2(rc.get_center() - (Vector2(thick, long) if vertical else Vector2(long, thick)) / 2.0, Vector2(thick, long) if vertical else Vector2(long, thick))
	fr.position += shake
	# appui de fenêtre, côté dehors
	var out_v := Vector2(w.out)
	var sill_c := rc.get_center() + out_v * (thick / 2.0 + cell * 0.05)
	var sill := Rect2(sill_c - (Vector2(cell * 0.06, long * 0.95) if vertical else Vector2(long * 0.95, cell * 0.06)) / 2.0, Vector2(cell * 0.06, long * 0.95) if vertical else Vector2(long * 0.95, cell * 0.06))
	draw_rect(sill, Color(0.78, 0.76, 0.72))
	draw_rect(fr, Color(0.30, 0.23, 0.18))
	var bar := cell * 0.05
	var glass_col := Color(0.62, 0.82, 0.92)
	for k in 2:  # deux carreaux, séparés par une traverse
		var g: Rect2
		if vertical:
			var gh := (fr.size.y - 3.0 * bar) / 2.0
			g = Rect2(fr.position.x + bar, fr.position.y + bar + k * (gh + bar), fr.size.x - 2.0 * bar, gh)
		else:
			var gw := (fr.size.x - 3.0 * bar) / 2.0
			g = Rect2(fr.position.x + bar + k * (gw + bar), fr.position.y + bar, gw, fr.size.y - 2.0 * bar)
		if broken:
			draw_rect(g, Color(0.07, 0.09, 0.13))
			# pointes de verre restées dans le cadre, des deux côtés
			var h := _hash(p.x * 5 + k, p.y * 3)
			for j in 3:
				var f0 := float(j) / 3.0
				var f1 := float(j + 1) / 3.0
				for side in 2:
					var depth := (0.30 + 0.12 * float((h >> (j * 2 + side)) % 3))
					var a: Vector2
					var b2: Vector2
					var tip: Vector2
					if vertical:
						var x_edge := g.position.x if side == 0 else g.end.x
						var sgn := 1.0 if side == 0 else -1.0
						a = Vector2(x_edge, g.position.y + g.size.y * f0)
						b2 = Vector2(x_edge, g.position.y + g.size.y * f1)
						tip = Vector2(x_edge + sgn * g.size.x * depth, (a.y + b2.y) / 2.0)
					else:
						var y_edge := g.position.y if side == 0 else g.end.y
						var sgn2 := 1.0 if side == 0 else -1.0
						a = Vector2(g.position.x + g.size.x * f0, y_edge)
						b2 = Vector2(g.position.x + g.size.x * f1, y_edge)
						tip = Vector2((a.x + b2.x) / 2.0, y_edge + sgn2 * g.size.y * depth)
					draw_colored_polygon(PackedVector2Array([a, tip, b2]), glass_col)
		else:
			draw_rect(g, glass_col)
			# reflet
			draw_line(g.position + g.size * Vector2(0.2, 0.8), g.position + g.size * Vector2(0.8, 0.2), Color(1, 1, 1, 0.55), 1.5)
			if forcing:  # fissures en étoile
				var ctr := g.get_center()
				for j in 5:
					var ang := float(j) * TAU / 5.0 + 0.4
					var r1 := minf(g.size.x, g.size.y) * 0.55
					draw_line(ctr, ctr + Vector2(cos(ang), sin(ang)) * r1, Color(0.15, 0.20, 0.25, 0.9), 1.2)
	draw_rect(fr, Color(0.16, 0.12, 0.10), false, 1.5)
	if broken:  # éclats sur le sol, à l'intérieur, devant la fenêtre
		var inside_c := rc.get_center() - out_v * cell
		for j in 9:
			var h2 := _hash(p.x * 31 + j, p.y * 17 + j)
			var along := (float(h2 % 100) / 100.0 - 0.5) * cell * 0.8
			var depth2 := cell * (0.10 + 0.32 * float((h2 / 100) % 100) / 100.0)
			var c2 := inside_c + out_v * (cell * 0.5 - depth2) + (Vector2(0, along) if vertical else Vector2(along, 0))
			var r2 := cell * (0.025 + 0.02 * float((h2 / 7) % 3))
			var a0 := float(h2 % 628) / 100.0
			draw_colored_polygon(PackedVector2Array([c2 + Vector2(cos(a0), sin(a0)) * r2, c2 + Vector2(cos(a0 + 2.2), sin(a0 + 2.2)) * r2, c2 + Vector2(cos(a0 + 4.1), sin(a0 + 4.1)) * r2]), Color(0.75, 0.90, 0.97, 0.9))
	if forcing:
		queue_redraw()  # la fenêtre tremble tant qu'on la force


## Porte d'une salle, dans un passage : verrouillée (battant fermé et cadenas), en cours de crochetage
## (le cadenas tremble), puis ouverte (battant rabattu contre le montant).
func _draw_door(lay: Dictionary, p: Vector2i, rc: Rect2, across: bool) -> void:
	var st: String = world.doors[p].state
	var cell: float = lay.cell
	var wood := Color(0.50, 0.36, 0.24)
	var t := cell * 0.16
	if st == "ouverte":
		# battant ouvert, plaqué contre le montant de gauche (ou du haut), côté salle
		var r: Rect2
		if across:
			r = Rect2(rc.position.x + cell * 0.12, rc.position.y + cell * 0.06, t, cell * 0.80)
		else:
			r = Rect2(rc.position.x + cell * 0.06, rc.position.y + cell * 0.12, cell * 0.80, t)
		draw_rect(r, wood.darkened(0.15))
		draw_rect(r, Color(0.20, 0.14, 0.10), false, 1.0)
		return
	var slab := Rect2(rc.position.x + cell * 0.12, rc.get_center().y - t / 2.0, cell * 0.76, t) if across \
		else Rect2(rc.get_center().x - t / 2.0, rc.position.y + cell * 0.12, t, cell * 0.76)
	draw_rect(slab, wood)
	draw_rect(Rect2(slab.position, slab.size * (Vector2(1.0, 0.35) if across else Vector2(0.35, 1.0))), wood.lightened(0.18))
	draw_rect(slab, Color(0.20, 0.14, 0.10), false, 1.5)
	# cadenas au milieu du battant
	var c := slab.get_center()
	if st == "crochetage":
		var tt := Time.get_ticks_msec() / 70.0
		c += Vector2(sin(tt), cos(tt * 1.7)) * cell * 0.02
		queue_redraw()
	var body := Rect2(c - Vector2(cell * 0.09, cell * 0.05), Vector2(cell * 0.18, cell * 0.14))
	draw_arc(c + Vector2(0, -cell * 0.05), cell * 0.06, PI, TAU, 10, Color(0.75, 0.75, 0.80), 2.0)
	draw_rect(body, Color(0.95, 0.78, 0.25))
	draw_rect(body, Color(0.45, 0.32, 0.08), false, 1.0)
	draw_circle(body.get_center(), cell * 0.018, Color(0.25, 0.18, 0.05))


## Passage dans un mur : sol, avec les montants des murs voisins (à gauche et à droite si
## `across`, sinon en haut et en bas).
func _draw_doorway(rc: Rect2, across := true) -> void:
	draw_rect(rc, C_FLOOR)
	draw_rect(rc, C_TILE, false, 1.0)
	if across:
		draw_rect(Rect2(rc.position, Vector2(rc.size.x * 0.12, rc.size.y)), C_WALL.darkened(0.25))
		draw_rect(Rect2(rc.position + Vector2(rc.size.x * 0.88, 0), Vector2(rc.size.x * 0.12, rc.size.y)), C_WALL.darkened(0.25))
	else:
		draw_rect(Rect2(rc.position, Vector2(rc.size.x, rc.size.y * 0.12)), C_WALL.darkened(0.25))
		draw_rect(Rect2(rc.position + Vector2(0, rc.size.y * 0.88), Vector2(rc.size.x, rc.size.y * 0.12)), C_WALL.darkened(0.25))


## Une étagère (une case) : montants, deux niveaux, caisses et tonneaux.
func _draw_shelf(rc: Rect2, c: int, r: int, stolen := false) -> void:
	draw_rect(rc.grow(-1.0), Color(0.20, 0.21, 0.24))
	var half := rc.size.y / 2.0
	for lvl in 2:
		var y0 := rc.position.y + lvl * half
		draw_rect(Rect2(rc.position.x + 2.0, y0 + half - 4.0, rc.size.x - 4.0, 3.0), Color(0.50, 0.38, 0.26))
		if stolen and lvl == 1:  # un objet a été volé : l'étage du bas est vide
			continue
		var h := _hash(c * 7 + lvl, r * 3)
		var col: Color = CRATES[h % CRATES.size()]
		if h % 5 == 0:  # tonneau
			draw_circle(Vector2(rc.get_center().x, y0 + half * 0.52), half * 0.36, Color(0.35, 0.45, 0.60))
			draw_arc(Vector2(rc.get_center().x, y0 + half * 0.52), half * 0.36, 0.0, TAU, 20, Color(0.20, 0.28, 0.40), 2.0)
		else:
			var bw := rc.size.x * (0.34 if h % 2 == 0 else 0.42)
			_rr(Rect2(rc.position.x + 4.0, y0 + 4.0, bw, half - 9.0), col, 2)
			_rr(Rect2(rc.position.x + 4.0, y0 + 4.0, bw, 3.0), col.lightened(0.25), 1)
			var col2: Color = CRATES[(h / 3) % CRATES.size()]
			_rr(Rect2(rc.position.x + 8.0 + bw, y0 + 7.0, rc.size.x - bw - 13.0, half - 12.0), col2, 2)


# ---------- personnages ----------

## Léger rebond quand l'élément est en train de glisser vers sa case.
func _bob(prev: int, pos: int, cell: float) -> float:
	if prev == pos:
		return 0.0
	var u := clampf(alpha / move_fraction, 0.0, 1.0)
	if u >= 1.0:
		return 0.0
	return -absf(sin(u * PI * 2.0)) * cell * 0.04


## Le vigile : robot à casquette, visière lumineuse et lampe de poche tenue du côté où il regarde.
func _draw_robot(lay: Dictionary, rb: Dictionary, hovered: bool, slot := {"off": Vector2.ZERO, "sc": 1.0}) -> void:
	var u: float = lay.cell * 1.12 * slot.sc  # les personnages dépassent un peu de leur case
	var c: Vector2 = _robot_center(lay, rb) + slot.off * lay.cell
	var f: float = float(rb.facing)
	var broken: bool = rb.hs
	var b := _bob(rb.prev, rb.pos, u)
	var body_col := Color(0.38, 0.40, 0.44) if broken else C_ROBOT
	var head_col := Color(0.46, 0.48, 0.52) if broken else C_ROBOT.lightened(0.18)
	_ci.draw_set_transform(c + Vector2(0, u * 0.36), 0.0, Vector2(1.0, 0.3))
	_ci.draw_circle(Vector2.ZERO, u * 0.30, Color(0, 0, 0, 0.35))
	if rb.dir.y != 0:
		_draw_robot_vertical(c, u, b, float(rb.dir.y), broken, body_col, head_col, lay.cell)
		_robot_frame(c, u, broken, hovered)
		return
	_ci.draw_set_transform(c, 0.0, Vector2(f, 1.0))  # on dessine vers la droite ; f retourne le dessin
	# chenilles
	_rr(Rect2(-u * 0.27, u * 0.20 + b, u * 0.54, u * 0.16), Color(0.16, 0.17, 0.20), u * 0.07)
	for wx in [-0.18, 0.0, 0.18]:
		_ci.draw_circle(Vector2(u * wx, u * 0.28 + b), u * 0.04, Color(0.42, 0.44, 0.50))
	# bras du fond, corps, insigne
	_rr(Rect2(-u * 0.28, u * 0.01 + b, u * 0.07, u * 0.18), body_col.darkened(0.25), u * 0.03)
	_rr(Rect2(-u * 0.20, -u * 0.02 + b, u * 0.40, u * 0.26), body_col, u * 0.06)
	_rr(Rect2(-u * 0.18, -u * 0.015 + b, u * 0.36, u * 0.045), body_col.lightened(0.3), u * 0.02)
	_ci.draw_rect(Rect2(-u * 0.20, u * 0.17 + b, u * 0.40, u * 0.03), body_col.darkened(0.35))
	_ci.draw_circle(Vector2(0, u * 0.09 + b), u * 0.05, Color(0.95, 0.80, 0.25))
	# bras avant + lampe de poche
	_rr(Rect2(u * 0.19, u * 0.01 + b, u * 0.07, u * 0.15), body_col.darkened(0.12), u * 0.03)
	_rr(Rect2(u * 0.24, u * 0.04 + b, u * 0.17, u * 0.08), Color(0.18, 0.19, 0.22), u * 0.03)
	var lens := Color(0.30, 0.30, 0.30) if broken else Color(1.0, 0.95, 0.65)
	_ci.draw_rect(Rect2(u * 0.39, u * 0.035 + b, u * 0.03, u * 0.09), lens)
	# tête, visière et yeux
	_rr(Rect2(-u * 0.16, -u * 0.29 + b, u * 0.32, u * 0.26), head_col, u * 0.08)
	_rr(Rect2(-u * 0.10, -u * 0.25 + b, u * 0.25, u * 0.14), Color(0.07, 0.09, 0.15), u * 0.05)
	if broken:
		for ex in [0.0, 0.09]:
			var ec := Vector2(u * (ex + 0.02), -u * 0.18 + b)
			var d := u * 0.03
			_ci.draw_line(ec + Vector2(-d, -d), ec + Vector2(d, d), Color(0.95, 0.3, 0.3), 2.0)
			_ci.draw_line(ec + Vector2(-d, d), ec + Vector2(d, -d), Color(0.95, 0.3, 0.3), 2.0)
	else:
		_ci.draw_circle(Vector2(u * 0.02, -u * 0.18 + b), u * 0.03, Color(0.45, 0.92, 1.0))
		_ci.draw_circle(Vector2(u * 0.11, -u * 0.18 + b), u * 0.03, Color(0.45, 0.92, 1.0))
	# casquette de vigile
	_rr(Rect2(-u * 0.15, -u * 0.37 + b, u * 0.30, u * 0.10), Color(0.12, 0.16, 0.32), u * 0.04)
	_rr(Rect2(u * 0.05, -u * 0.30 + b, u * 0.19, u * 0.035), Color(0.09, 0.12, 0.25), u * 0.015)
	_ci.draw_circle(Vector2(0, -u * 0.33 + b), u * 0.025, Color(0.95, 0.80, 0.25))
	_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if broken:  # un peu de fumée
		for j in 3:
			_ci.draw_circle(c + Vector2(-u * 0.04 + j * u * 0.05, -u * 0.45 - j * u * 0.09), u * (0.04 + 0.01 * j), Color(0.7, 0.7, 0.7, 0.55 - 0.15 * j))
	_robot_frame(c, u, broken, hovered)


func _robot_frame(c: Vector2, u: float, broken: bool, hovered: bool) -> void:
	_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if broken:  # un peu de fumée
		for j in 3:
			_ci.draw_circle(c + Vector2(-u * 0.04 + j * u * 0.05, -u * 0.45 - j * u * 0.09), u * (0.04 + 0.01 * j), Color(0.7, 0.7, 0.7, 0.55 - 0.15 * j))
	_rr(Rect2(c - Vector2(u * 0.36, u * 0.44), Vector2(u * 0.72, u * 0.84)),
		Color(0, 0, 0, 0), u * 0.08, Color(0.95, 0.35, 0.35) if broken else Color(1, 1, 1, 0.85 if hovered else 0.0), 2 if (hovered or broken) else 0)


## Lampe du robot quand il regarde au nord (d = -1) ou au sud (d = +1) : elle est tenue côté droit du robot
## et tournée vers le milieu de la case devant lui. Retourne l'épaule, l'angle et le bout de la lampe
## (positions relatives au centre du robot, u = taille du dessin).
func _lamp_geom(d: float, u: float, cell: float) -> Dictionary:
	var sh := Vector2(0.24 * u if d < 0 else -0.24 * u, 0.02 * u)
	var theta := (Vector2(0.0, d * cell) - sh).angle() - Vector2(0.0, d).angle()
	var tip := sh + Vector2(0.0, d * 0.29 * u).rotated(theta)
	return {"sh": sh, "theta": theta, "tip": tip}


## Robot vu de dos (d = -1, il regarde vers le nord) ou de face (d = +1, vers le sud).
func _draw_robot_vertical(c: Vector2, u: float, b: float, d: float, broken: bool, body_col: Color, head_col: Color, cell: float) -> void:
	_ci.draw_set_transform(c, 0.0, Vector2.ONE)
	var dark := Color(0.16, 0.17, 0.20)
	var lens := Color(0.30, 0.30, 0.30) if broken else Color(1.0, 0.95, 0.65)
	# chenilles : deux bandes vues de dos / de face
	for sx in [-1.0, 1.0]:
		_rr(Rect2(u * (0.17 if sx > 0 else -0.27), u * 0.14 + b, u * 0.10, u * 0.24), dark, u * 0.05)
	var lg := _lamp_geom(d, u, cell)
	var lamp_x := u * 0.19 if d < 0 else -u * 0.29
	_rr(Rect2(lamp_x, u * 0.0 + b, u * 0.10, u * 0.16), body_col.darkened(0.12), u * 0.03)  # épaule
	# corps
	_rr(Rect2(-u * 0.20, -u * 0.02 + b, u * 0.40, u * 0.26), body_col, u * 0.06)
	_rr(Rect2(-u * 0.18, -u * 0.015 + b, u * 0.36, u * 0.045), body_col.lightened(0.3), u * 0.02)
	_ci.draw_rect(Rect2(-u * 0.20, u * 0.17 + b, u * 0.40, u * 0.03), body_col.darkened(0.35))
	if d > 0:
		_ci.draw_circle(Vector2(0, u * 0.09 + b), u * 0.05, Color(0.95, 0.80, 0.25))  # insigne visible de face
	else:
		_rr(Rect2(-u * 0.08, u * 0.04 + b, u * 0.16, u * 0.10), body_col.darkened(0.2), u * 0.03)  # bloc batterie dans le dos
	# bras et lampe : tendus vers l'avant, tournés vers le milieu de la case
	_ci.draw_set_transform(c + (lg.sh as Vector2) + Vector2(0, b), lg.theta, Vector2.ONE)
	var alen := 0.29
	_rr(Rect2(-u * 0.04, 0.0 if d > 0 else -u * alen, u * 0.08, u * alen), Color(0.18, 0.19, 0.22), u * 0.03)
	_ci.draw_rect(Rect2(-u * 0.05, u * (0.27 if d > 0 else -0.30), u * 0.10, u * 0.035), lens)
	_ci.draw_set_transform(c, 0.0, Vector2.ONE)
	# tête
	_rr(Rect2(-u * 0.16, -u * 0.29 + b, u * 0.32, u * 0.26), head_col, u * 0.08)
	if d > 0:
		_rr(Rect2(-u * 0.13, -u * 0.25 + b, u * 0.26, u * 0.14), Color(0.07, 0.09, 0.15), u * 0.05)
		for ex in [-0.06, 0.06]:
			if broken:
				var ec := Vector2(u * ex, -u * 0.18 + b)
				var k := u * 0.03
				_ci.draw_line(ec + Vector2(-k, -k), ec + Vector2(k, k), Color(0.95, 0.3, 0.3), 2.0)
				_ci.draw_line(ec + Vector2(-k, k), ec + Vector2(k, -k), Color(0.95, 0.3, 0.3), 2.0)
			else:
				_ci.draw_circle(Vector2(u * ex, -u * 0.18 + b), u * 0.03, Color(0.45, 0.92, 1.0))
	else:
		_rr(Rect2(-u * 0.10, -u * 0.17 + b, u * 0.20, u * 0.05), head_col.darkened(0.2), u * 0.02)  # nuque, pas de visage
	# casquette de vigile (visière vers l'avant)
	_rr(Rect2(-u * 0.15, -u * 0.37 + b, u * 0.30, u * 0.10), Color(0.12, 0.16, 0.32), u * 0.04)
	if d > 0:
		_rr(Rect2(-u * 0.12, -u * 0.29 + b, u * 0.24, u * 0.035), Color(0.09, 0.12, 0.25), u * 0.015)
	_ci.draw_circle(Vector2(0, -u * 0.33 + b), u * 0.025, Color(0.95, 0.80, 0.25))


## L'intrus : voleur à pull rayé et masque ; assommé, il est allongé avec des étoiles.
func _draw_thief(lay: Dictionary, it: Dictionary, slot := {"off": Vector2.ZERO, "sc": 1.0}) -> void:
	var u: float = lay.cell * 1.12 * slot.sc
	var cell: float = lay.cell
	var vp := _thief_visual(it)
	var c: Vector2 = Vector2(lay.x0 + (lay.ox + vp.x + 0.5) * cell, lay.y0 + (lay.oy + vp.y + 0.5) * cell) + slot.off * cell
	var f: float = float(it.face)
	var moving: bool = it.state == "actif" and _walking_now(it)
	var b := -absf(sin(_t_now() * PI * 0.7)) * u * 0.04 if moving else 0.0
	var down: bool = it.state == "arrete"
	draw_set_transform(c + Vector2(0, u * 0.34), 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, u * 0.26, Color(0, 0, 0, 0.35))
	if down:
		draw_set_transform(c + Vector2(0, u * 0.12), PI / 2.0 * f, Vector2.ONE)
	else:
		draw_set_transform(c, 0.0, Vector2(f, 1.0))
	# jambes, pull rayé, sac, tête, masque, bonnet
	_rr(Rect2(-u * 0.12, u * 0.18 + b, u * 0.09, u * 0.16), Color(0.15, 0.15, 0.2), u * 0.03)
	_rr(Rect2(u * 0.03, u * 0.18 + b, u * 0.09, u * 0.16), Color(0.15, 0.15, 0.2), u * 0.03)
	_rr(Rect2(-u * 0.20, -u * 0.04 + b, u * 0.14, u * 0.2), Color(0.55, 0.42, 0.25), u * 0.05)
	_rr(Rect2(-u * 0.15, -u * 0.04 + b, u * 0.30, u * 0.24), Color(0.93, 0.93, 0.95), u * 0.05)
	for sy in [0.0, 0.08, 0.16]:
		draw_rect(Rect2(-u * 0.15, u * (0.01 + sy) + b, u * 0.30, u * 0.035), Color(0.12, 0.12, 0.16))
	draw_circle(Vector2(0, -u * 0.14 + b), u * 0.13, Color(0.93, 0.78, 0.62))
	draw_rect(Rect2(-u * 0.13, -u * 0.17 + b, u * 0.26, u * 0.07), Color(0.08, 0.08, 0.1))
	draw_circle(Vector2(u * 0.04, -u * 0.135 + b), u * 0.015, Color.WHITE)
	draw_circle(Vector2(u * 0.09, -u * 0.135 + b), u * 0.015, Color.WHITE)
	draw_arc(Vector2(0, -u * 0.17 + b), u * 0.13, PI, TAU, 12, Color(0.25, 0.25, 0.30), u * 0.06)
	if it.loot:  # le butin : une caisse tenue devant lui
		_rr(Rect2(u * 0.10, u * 0.02 + b, u * 0.20, u * 0.17), Color(0.80, 0.60, 0.25), u * 0.02)
		draw_rect(Rect2(u * 0.10, u * 0.08 + b, u * 0.20, u * 0.025), Color(0.55, 0.38, 0.15))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if down:
		var t := Time.get_ticks_msec() / 400.0
		for j in 3:
			var a := t + j * TAU / 3.0
			draw_circle(c + Vector2(cos(a) * u * 0.22, -u * 0.12 + sin(a) * u * 0.06), u * 0.035, Color(1.0, 0.90, 0.30))


## La nuit : le calque d'obscurité (shader) reçoit la zone de l'entrepôt, les lampes de poche
## des vigiles (un faisceau sur la case devant eux) et les lampadaires.
func _update_night(lay: Dictionary, lamps: Array, slots: Dictionary) -> void:
	var cell: float = lay.cell
	var mat: ShaderMaterial = _night.material
	if world != _mask_world:  # masque de l'intérieur : une texture d'un pixel par case
		_mask_world = world
		var img := Image.create(lay.cols, lay.rows, false, Image.FORMAT_L8)
		if world != null:
			for p in world.cells:
				img.set_pixel(lay.ox + p.x, lay.oy + p.y, Color.WHITE)
		_mask_tex = ImageTexture.create_from_image(img)
		mat.set_shader_parameter("inside_tex", _mask_tex)
	mat.set_shader_parameter("grid_origin", Vector2(lay.x0, lay.y0))
	mat.set_shader_parameter("grid_px", Vector2(lay.cols, lay.rows) * cell)
	mat.set_shader_parameter("cell", cell)
	var pos := PackedVector2Array()
	var dirs := PackedVector2Array()
	var bodies := PackedVector2Array()
	if world != null:
		for rb in world.robots:
			if rb.hs or pos.size() >= 8:
				continue
			var c: Vector2 = _robot_pos(lay, rb, slots)
			var f := float(rb.facing)
			var d := Vector2(rb.dir)
			var sc: float = _slot(slots, "r" + str(rb.id)).sc
			var lamp_pos: Vector2
			if rb.dir.x != 0:
				lamp_pos = c + Vector2(float(rb.facing) * cell * 0.42, cell * 0.08) * sc
			else:  # la lampe est tournée : le faisceau part du bout de la lampe, dans son axe
				var u := cell * 1.12 * sc
				var lg := _lamp_geom(d.y, u, cell * sc)
				lamp_pos = c + (lg.tip as Vector2)
				d = Vector2(0.0, d.y).rotated(lg.theta)
			pos.append(lamp_pos)
			dirs.append(d)
			bodies.append(c)
	var n := pos.size()
	while pos.size() < 8:
		pos.append(Vector2.ZERO)
		dirs.append(Vector2.RIGHT)
		bodies.append(Vector2.ZERO)
	mat.set_shader_parameter("count", n)
	mat.set_shader_parameter("pos", pos)
	mat.set_shader_parameter("dir", dirs)
	mat.set_shader_parameter("body", bodies)
	var lp := PackedVector2Array()
	for l in lamps:
		if lp.size() < 32:
			lp.append(l)
	var ln := lp.size()
	while lp.size() < 32:
		lp.append(Vector2.ZERO)
	mat.set_shader_parameter("lamp_count", ln)
	mat.set_shader_parameter("lamp", lp)


## Nuage de la bulle de pensée (SVG) : affiché quand la réflexion prend le pas sur une action.
func _brain() -> Texture2D:
	if _brain_tex == null:
		var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 24 24"><circle cx="5.2" cy="10.2" r="4.0" fill="#1a1d27"/><circle cx="9.3" cy="7.2" r="4.699999999999999" fill="#1a1d27"/><circle cx="14.7" cy="7.2" r="4.699999999999999" fill="#1a1d27"/><circle cx="18.8" cy="10.2" r="4.0" fill="#1a1d27"/><circle cx="8.6" cy="12.8" r="3.8000000000000003" fill="#1a1d27"/><circle cx="15.4" cy="12.8" r="3.8000000000000003" fill="#1a1d27"/><circle cx="12" cy="11" r="4.8" fill="#1a1d27"/><circle cx="5.2" cy="18.6" r="1.8" fill="#1a1d27"/><circle cx="2.8" cy="21.6" r="1.2" fill="#1a1d27"/><circle cx="5.2" cy="10.2" r="3.4" fill="#f2f4f8"/><circle cx="9.3" cy="7.2" r="4.1" fill="#f2f4f8"/><circle cx="14.7" cy="7.2" r="4.1" fill="#f2f4f8"/><circle cx="18.8" cy="10.2" r="3.4" fill="#f2f4f8"/><circle cx="8.6" cy="12.8" r="3.2" fill="#f2f4f8"/><circle cx="15.4" cy="12.8" r="3.2" fill="#f2f4f8"/><circle cx="12" cy="11" r="4.2" fill="#f2f4f8"/><circle cx="5.2" cy="18.6" r="1.25" fill="#f2f4f8"/><circle cx="2.8" cy="21.6" r="0.7" fill="#f2f4f8"/></svg>"""
		var img := Image.new()
		img.load_svg_from_string(svg)
		_brain_tex = ImageTexture.create_from_image(img)
	return _brain_tex


## Bulle de pensée au-dessus d'un robot qui réfléchit : nuage et trois points qui s'allument l'un après l'autre.
func _draw_thinking(r: Rect2) -> void:
	_hud.draw_texture_rect(_brain(), r, false)
	var t := Time.get_ticks_msec() / 1000.0
	for j in 3:
		var phase := fposmod(t * 1.0 - j / 3.0, 1.0)  # un cycle par seconde
		var on := clampf(1.0 - absf(phase - 0.15) * 3.0, 0.0, 1.0)
		var col := Color(0.23, 0.26, 0.34).lerp(Color(0.72, 0.75, 0.82), 1.0 - on)
		_hud.draw_circle(r.position + Vector2((8.3 + 3.7 * j) / 24.0, 10.0 / 24.0) * r.size, r.size.x * 1.35 / 24.0, col)
	if not _hud_anim:  # animation : on redessine à l'image suivante tant que la bulle est affichée
		_hud_anim = true
		get_tree().process_frame.connect(func():
			_hud_anim = false
			_hud.queue_redraw(), CONNECT_ONE_SHOT)


# ---------- le magasin ----------

const OUTL := Color(0.10, 0.11, 0.15)
const PROD := [Color("#e85d4a"), Color("#f2b134"), Color("#4a90d9"), Color("#5cb85c"), Color("#9b59b6"),
	Color("#f07c3e"), Color("#e9e2c8"), Color("#3fb6b0"), Color("#d94f8a"), Color("#7a5230")]
const CONFETTI := [Color("#f4a6a0"), Color("#8fc9e8"), Color("#f6d27a"), Color("#9fd8b0"), Color("#c7b3e6"), Color("#f2b98a")]
const STAIN_COL := {
	"lait": [Color("#e9f1f8"), Color("#6fa6d6")], "jus": [Color("#f39a2b"), Color("#c96f12")],
	"soda": [Color("#6b3a1f"), Color("#4a2412")], "boue": [Color("#7a5b3a"), Color("#5a4029")],
	"confiture": [Color("#b3203a"), Color("#7d1426")],
}
const SHIRTS := [Color("#e85d4a"), Color("#3fb6b0"), Color("#9b59b6"), Color("#f2b134"), Color("#4a90d9"), Color("#5cb85c")]
const HAIRS := [Color("#3a2a1d"), Color("#c9a46a"), Color("#1d1d1d"), Color("#7a3f1e"), Color("#dddddd")]
const SKINS := [Color("#e7c3a0"), Color("#b07a55"), Color("#8d5a3b"), Color("#f0d0b0")]
# Tenues tirées au sort (world._assign_outfits, mêmes nombres de choix que OUTFIT_SIZES) :
# coiffures : court, long, chignon, bouclé, chauve, queue de cheval, en épis
const T_HAIR_COLS := [Color("#1d1d1d"), Color("#3a2a1d"), Color("#7a4a26"), Color("#c9a46a"), Color("#b5532a"), Color("#8f8f8f"), Color("#e4e0d8")]
const T_SKINS := [Color("#f3d6bb"), Color("#e7c3a0"), Color("#d2a07a"), Color("#b07a55"), Color("#8d5a3b"), Color("#5e3a26")]
# hauts : uni, rayé, col blanc, veste ouverte
const T_TOP_COLS := [Color("#e85d4a"), Color("#3fb6b0"), Color("#9b59b6"), Color("#f2b134"), Color("#4a90d9"),
	Color("#5cb85c"), Color("#e86fa6"), Color("#2c3e66"), Color("#8a6d4b"), Color("#f2f0ea")]
# bas : pantalon, short, jupe
const T_BOTTOM_COLS := [Color("#2d3445"), Color("#5a3d2b"), Color("#3e6fb5"), Color("#6b6f78"), Color("#7b2f3a"), Color("#c9b48a")]
# accessoires : rien, rien, lunettes, casquette, bonnet, écharpe, barbe, lunettes de soleil
const T_ACC := ["", "", "lunettes", "casquette", "bonnet", "echarpe", "barbe", "soleil"]


var _pill_sb: StyleBoxFlat = null


func _pill() -> StyleBoxFlat:
	if _pill_sb == null:
		_pill_sb = StyleBoxFlat.new()
		_pill_sb.bg_color = Color(0.05, 0.06, 0.09, 0.85)
		_pill_sb.set_corner_radius_all(5)
	return _pill_sb


func _cv() -> CanvasItem:
	return _ci if _ci != null else self


func _is_store() -> bool:
	return world != null and world.store


## ---- dehors : le trottoir devant le magasin, sa lumière selon l'heure, les passants ----

## Couleur de la lumière du dehors à l'heure h (aube rosée, plein jour, soir doré, nuit bleutée).
func _daylight(h: float) -> Color:
	var keys := [[5.0, Color(0.30, 0.33, 0.52)], [6.5, Color(0.62, 0.56, 0.75)], [7.5, Color(1.0, 0.82, 0.78)],
		[9.5, Color(1, 1, 1)], [16.5, Color(1, 1, 1)], [18.5, Color(1.0, 0.82, 0.58)], [20.0, Color(0.50, 0.50, 0.75)], [21.5, Color(0.30, 0.33, 0.52)]]
	if h <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if h <= keys[i][0]:
			var u: float = (h - keys[i - 1][0]) / (keys[i][0] - keys[i - 1][0])
			return (keys[i - 1][1] as Color).lerp(keys[i][1], u)
	return keys[keys.size() - 1][1]


func _hour_now() -> float:
	return world.heure(maxf(0.0, _t_now()))


func _lamps_on(h: float) -> bool:
	return h < 7.2 or h > 18.8


## Trottoir sous le mur du bas, sur toute la largeur, puis le bord de la route ; teinté par la lumière
## du moment ; réverbères (allumés à l'aube et le soir) ; passants.
func _draw_sidewalk(lay: Dictionary, ground := true, decor := true) -> void:
	var cell: float = lay.cell
	var light := _daylight(_hour_now())
	var y0: float = lay.y0 + (lay.rows + FACADE_H) * cell
	if ground:
		_draw_sidewalk_ground(lay, y0, light)
	if decor:
		_draw_sidewalk_decor(lay, y0, light)


const SW_CURB := 1.28  # (en cases, sous la façade) début de la bordure du trottoir
const STORE_NAME := "PY MARKET"


## Trottoir pavé de grandes dalles (deux rangées décalées, teintes un peu variées), ombre de la façade,
## bordure, caniveau et un bout de rue.
func _draw_sidewalk_ground(lay: Dictionary, y0: float, light: Color) -> void:
	var cell: float = lay.cell
	var cy := y0 + cell * SW_CURB
	draw_rect(Rect2(Vector2(-cell, y0), Vector2(size.x + 2.0 * cell, cy - y0)), Color("#d6d1c6") * light)
	var sw := cell * 0.80
	for row in 2:
		var ya := y0 + row * cell * 0.64
		var yb := minf(ya + cell * 0.64, cy)
		var off := fposmod(lay.x0 + (0.0 if row == 0 else sw * 0.5), sw) - sw
		var x := off
		var k := 0
		while x < size.x + sw:
			var tone := float(_hash(int(round((x - lay.x0) / sw)) + 31, row + 7) % 7) / 6.0
			draw_rect(Rect2(Vector2(x + 1, ya + 1), Vector2(sw - 2, yb - ya - 2)), Color("#d9d4ca").lerp(Color("#cdc7bb"), tone) * light)
			draw_line(Vector2(x, ya), Vector2(x, yb), Color("#bab4a8") * light, 1.0)
			x += sw
			k += 1
		draw_line(Vector2(-cell, yb), Vector2(size.x + cell, yb), Color("#bab4a8") * light, 1.0)
	# ombre portée de la façade et de l'auvent
	_vgrad(Rect2(Vector2(-cell, y0), Vector2(size.x + 2.0 * cell, cell * 0.16)), Color(0.15, 0.12, 0.08, 0.16), Color(0.15, 0.12, 0.08, 0.0))
	# bordure, caniveau, rue
	draw_rect(Rect2(Vector2(-cell, cy), Vector2(size.x + 2.0 * cell, cell * 0.06)), Color("#eae7e0") * light)
	draw_rect(Rect2(Vector2(-cell, cy + cell * 0.06), Vector2(size.x + 2.0 * cell, cell * 0.04)), Color("#a9a294") * light)
	draw_line(Vector2(-cell, cy), Vector2(size.x + cell, cy), Color(OUTL, 0.6), 1.0)
	draw_rect(Rect2(Vector2(-cell, cy + cell * 0.10), Vector2(size.x + 2.0 * cell, cell * 0.04)), Color("#6b6f78") * light)
	_vgrad(Rect2(Vector2(-cell, cy + cell * 0.14), Vector2(size.x + 2.0 * cell, cell * 0.6)), Color("#50545e") * light, Color("#3d4049") * light)
	var dx := fposmod(lay.x0, cell * 1.6) - cell * 1.6
	while dx < size.x:
		draw_rect(Rect2(Vector2(dx, cy + cell * 0.30), Vector2(cell * 0.8, cell * 0.035)), Color(Color("#e8e2d2") * light, 0.7))
		dx += cell * 1.6


## Le long de la bordure : réverbères (allumés à l'aube et le soir), poubelles ; contre la façade :
## pot de fleurs et abri à caddies près de l'entrée ; quelques pigeons qui s'écartent des passants.
func _draw_sidewalk_decor(lay: Dictionary, y0: float, light: Color) -> void:
	var cell: float = lay.cell
	var door_col := -999
	for p in world.cells:
		if world.cells[p] == "entree":
			door_col = p.x
	if door_col > -999:
		var dx: float = lay.x0 + (lay.ox + door_col) * cell
		# buis taillé en boule dans un bac, juste à droite de la porte, puis l'abri à caddies si la place est libre
		_planter_at(Vector2(dx + cell * 1.22, y0 + cell * 0.10), cell / 168.0 * 0.78, light)
		if _wall_free(door_col + 1) and _wall_free(door_col + 2):
			_draw_cart_corral(Rect2(Vector2(dx + cell * 1.45, y0 - cell * 0.62), Vector2(cell * 1.4, cell * 0.72)), cell, light)


## Au bord du trottoir (devant les passants) : réverbères, allumés à l'aube et le soir, et poubelles.
func _draw_curb_decor(lay: Dictionary) -> void:
	var cell: float = lay.cell
	var light := _daylight(_hour_now())
	var y0: float = lay.y0 + (lay.rows + FACADE_H) * cell
	var on := _lamps_on(_hour_now())
	var door_col := -999
	for p in world.cells:
		if world.cells[p] == "entree":
			door_col = p.x
	var c0: int = -lay.ox - 20
	var base_y := y0 + cell * (SW_CURB - 0.03)
	for c in range(c0, c0 + 60):
		var px: float = lay.x0 + (lay.ox + c + 0.5) * cell
		if px < -cell or px > size.x + cell or absi(c - door_col) <= 1:
			continue
		if posmod(c, 5) == 2:  # réverbère
			var b := Vector2(px, base_y)
			if on:
				draw_set_transform(b + Vector2(0, -cell * 0.05), 0.0, Vector2(1.0, 0.35))
				draw_circle(Vector2.ZERO, cell * 0.75, Color(1.0, 0.9, 0.55, 0.22))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var top := b + Vector2(0, -cell * 1.05)
			draw_line(b, top, OUTL, maxf(3.0, cell * 0.06))
			draw_line(b, top, Color("#4b5160") * light, maxf(2.0, cell * 0.04))
			draw_rect(Rect2(b + Vector2(-cell * 0.045, -cell * 0.08), Vector2(cell * 0.09, cell * 0.08)), Color("#3a3f4b") * light)
			var arm := top + Vector2(cell * 0.16, -cell * 0.03)
			draw_line(top, arm, Color("#4b5160") * light, maxf(2.0, cell * 0.035))
			var head := Rect2(arm + Vector2(-cell * 0.02, -cell * 0.02), Vector2(cell * 0.20, cell * 0.06))
			_box(head, Color("#3a3f4b") * light, cell * 0.02, true, 1.0)
			draw_rect(Rect2(head.position + Vector2(cell * 0.03, head.size.y), Vector2(cell * 0.14, cell * 0.02)), Color("#fff1c2") if on else Color("#9aa2b0") * light)
			if on:
				draw_texture_rect(_glow(), Rect2(head.get_center() - Vector2(cell * 0.4, cell * 0.25), Vector2(cell * 0.8, cell * 0.6)), false, Color(1.0, 0.85, 0.5, 0.45))
		elif posmod(c, 10) == 7:  # poubelle
			var bw := cell * 0.22
			var bin := Rect2(Vector2(px - bw / 2.0, base_y - cell * 0.30), Vector2(bw, cell * 0.30))
			_box(bin, Color("#3f8f5a") * light, cell * 0.03, true, 1.0)
			draw_rect(Rect2(bin.position + Vector2(cell * 0.03, cell * 0.06), Vector2(bw - cell * 0.06, cell * 0.03)), Color("#2f6e45") * light)
			_box(Rect2(bin.position - Vector2(cell * 0.015, cell * 0.04), Vector2(bw + cell * 0.03, cell * 0.05)), Color("#357a4c") * light, cell * 0.02, true, 1.0)


func _draw_pigeons(lay: Dictionary) -> void:
	var y0: float = lay.y0 + (lay.rows + FACADE_H) * lay.cell
	var light := _daylight(_hour_now())
	for k in 2:
		_draw_pigeon(lay, y0, k, light)


## Bac carré gris anthracite (un peu évasé) et buis taillé en boule ; pc : le milieu du bas du bac,
## k : l'échelle (le dessin fait 150 de haut pour k = 1). Le même que sur l'écran d'accueil.
func _planter_at(pc: Vector2, k: float, light: Color) -> void:
	var leaf := Color("#4f9a55") * light
	var dark := Color("#3c7d45") * light
	var hi := Color("#6cb86f") * light
	var w := maxf(1.0, 2.5 * k)
	var tufts := [[Vector2(0, -112), 40.0], [Vector2(-28, -88), 30.0], [Vector2(28, -88), 30.0], [Vector2(-16, -130), 22.0], [Vector2(18, -128), 22.0]]
	for tf in tufts:
		draw_circle(pc + (tf[0] as Vector2) * k, float(tf[1]) * k + w, OUTL)
	for tf in tufts:
		draw_circle(pc + (tf[0] as Vector2) * k, float(tf[1]) * k, leaf)
	draw_circle(pc + Vector2(0, -92) * k, 30.0 * k, dark)
	draw_circle(pc + Vector2(0, -116) * k, 30.0 * k, leaf)
	for hl in [[Vector2(-14, -128), 9.0], [Vector2(-30, -98), 7.0], [Vector2(8, -138), 6.0], [Vector2(22, -104), 6.0]]:
		draw_circle(pc + (hl[0] as Vector2) * k, float(hl[1]) * k, hi)
	var bac := PackedVector2Array([pc + Vector2(-30, 0) * k, pc + Vector2(30, 0) * k, pc + Vector2(36, -64) * k, pc + Vector2(-36, -64) * k])
	draw_colored_polygon(bac, Color("#3a4252") * light)
	bac.append(bac[0])
	draw_polyline(bac, OUTL, w)
	_box(Rect2(pc + Vector2(-40, -72) * k, Vector2(80, 12) * k), Color("#4b5466") * light, 3.0 * k, true, w)
	draw_line(pc + Vector2(-22, -56) * k, pc + Vector2(-19, -8) * k, Color(1, 1, 1, 0.12), 6.0 * k)


## Colonne de la façade sans porte ni vitrine (le mur entre la porte et la première vitrine).
func _wall_free(col: int) -> bool:
	if world.cells.get(Vector2i(col, world.sidewalk_y - 1), "") != "mur":
		return false
	for d in [-1, 1]:
		if world.cells.get(Vector2i(col + d, world.sidewalk_y - 1), "") == "entree":
			return true
	return not _has_window(col)


## Abri à caddies contre la façade : toit bleu « CADDIES », une rangée de caddies emboîtés.
func _draw_cart_corral(r: Rect2, cell: float, light: Color) -> void:
	var pole := Color("#5b6272") * light
	draw_line(Vector2(r.position.x + cell * 0.05, r.position.y + cell * 0.1), Vector2(r.position.x + cell * 0.05, r.end.y), pole, maxf(1.5, cell * 0.03))
	draw_line(Vector2(r.end.x - cell * 0.05, r.position.y + cell * 0.1), Vector2(r.end.x - cell * 0.05, r.end.y), pole, maxf(1.5, cell * 0.03))
	for k in 4:
		var cx := r.position.x + cell * 0.12 + k * cell * 0.17
		var top := r.position.y + cell * 0.38
		var bas := PackedVector2Array([Vector2(cx, top), Vector2(cx + cell * 0.55, top), Vector2(cx + cell * 0.49, top + cell * 0.24), Vector2(cx + cell * 0.06, top + cell * 0.24)])
		draw_colored_polygon(bas, Color(0.79, 0.82, 0.86, 0.35))
		var loop := bas.duplicate()
		loop.append(bas[0])
		draw_polyline(loop, Color("#6d7888") * light, maxf(1.0, cell * 0.015))
		draw_line(Vector2(cx - cell * 0.04, top - cell * 0.04), Vector2(cx + cell * 0.02, top), Color("#d63c32") * light, maxf(1.5, cell * 0.03))
		draw_circle(Vector2(cx + cell * 0.10, top + cell * 0.30), cell * 0.03, Color("#333333"))
		draw_circle(Vector2(cx + cell * 0.45, top + cell * 0.30), cell * 0.03, Color("#333333"))
	var roof := Rect2(r.position, Vector2(r.size.x, cell * 0.14))
	_box(roof, Color("#2f6fd1") * light, cell * 0.03, true, 1.0)
	var fs := int(clampf(cell * 0.09, 5, 20))
	if cell * 0.09 >= 5.5:
		draw_string(_font(true), Vector2(roof.position.x, roof.get_center().y + fs * 0.36), "CADDIES", HORIZONTAL_ALIGNMENT_CENTER, roof.size.x, fs, Color.WHITE)


## Abscisse (en cases) où se tient le pigeon k quand rien ne le dérange.
func pigeon_home(k: int) -> float:
	var span := float(world.sidewalk_x.y - world.sidewalk_x.x)
	return float(world.sidewalk_x.x) + span * (0.55 + 0.17 * k)


## Hauteur (en cases) de la corniche au-dessus du sol du pigeon k (là où il se pose quand il a peur).
func pigeon_perch_h(k: int) -> float:
	return 1.10 - 0.06 * k + FACADE_H


## Un pigeon qui picore près de la bordure ; il s'écarte en sautillant quand quelqu'un approche.
func _draw_pigeon(lay: Dictionary, y0: float, k: int, light: Color) -> void:
	var cell: float = lay.cell
	var hx := pigeon_home(k)  # position de repos (en cases)
	var gy := y0 + cell * (1.10 - 0.06 * k)
	var walkers: Array = []  # abscisses (en cases) des gens sur le trottoir
	var sspan := float(world.sidewalk_x.y - world.sidewalk_x.x + 8)
	for ps in world.passersby:
		var per := float(ps.per)
		var t := fposmod(deco_t - float(ps.t0), sspan * per * 1.6)
		var xs: float = float(world.sidewalk_x.x - 4) if ps.dir > 0 else float(world.sidewalk_x.y + 4)
		walkers.append(xs + float(ps.dir) * t / per)
	for cl in world.clients:
		if cl.state == "actif" and world.cells.get(_thief_cell(cl), "") == "trottoir":
			walkers.append(_thief_visual(cl).x + 0.5)
	var fx: Dictionary = {}
	if curios != null:
		walkers.append_array(curios.walker_xs())
		fx = curios.pigeon_fx(k, hx)
	if fx.has("off"):  # (curiosité) un chien arrive : il s'envole se poser sur la corniche, puis revient
		var po := Vector2(lay.x0 + (lay.ox + hx) * cell, gy) + (fx.off as Vector2) * cell
		var fl: bool = fx.flying
		_pigeon_at(po, cell, float(fx.face), fl, ev_t * 4.0 + k, light, false, not fl and not fx.get("perched", false))
		return
	# où il voudrait être : écarté des gens qui passent tout près (ou près des miettes de la dame)
	var push := 0.0
	for wx in walkers:
		var d: float = hx - float(wx)
		if absf(d) < 1.2:
			push += signf(d if d != 0.0 else 1.0) * (1.2 - absf(d)) * 0.9
	var target := hx + push
	if fx.has("dest"):  # (curiosité) ils vont picorer les miettes
		target = lerpf(hx + push, float(fx.dest), float(fx.g))
	# il y va par petits sauts (il ne glisse jamais)
	var w := _pigeon_hops(k, target)
	var face: float = w[2]
	if fx.has("dest") and float(w[1]) < 0.0:
		face = float(fx.face)
	var hf: float = w[1]
	var hop := sin(hf * PI) * cell * 0.06 if hf >= 0.0 else 0.0
	var p := Vector2(lay.x0 + (lay.ox + float(w[0])) * cell, gy)
	_pigeon_at(p - Vector2(0, hop), cell, face, false, deco_t + k * 2.0 / 3.0, light, hf < 0.0)


var _pg := {}  # (pigeons) k -> {x, t, hop: [début, de, à], face}
const PG_HOP_T := 0.16  # durée d'un saut (s)
const PG_HOP_MAX := 0.30  # longueur d'un saut (cases)


## Le pigeon k suit target par sauts de puce : [x, avancement du saut en cours (0 à 1, -1 s'il est
## posé), sens]. (État gardé d'une image à l'autre ; s'il n'a pas été dessiné depuis un moment, il est
## remis directement à sa place.)
func _pigeon_hops(k: int, target: float) -> Array:
	var now := deco_t
	var st: Dictionary = _pg.get(k, {})
	if st.is_empty() or now < float(st.t) or now - float(st.t) > 1.0:
		st = {"x": target, "t": now, "hop": [], "face": 1.0 if k == 0 else -1.0}
		_pg[k] = st
	st.t = now
	var hp: Array = st.hop
	if not hp.is_empty():
		var f := (now - float(hp[0])) / PG_HOP_T
		if f < 1.0:
			return [lerpf(float(hp[1]), float(hp[2]), f), f, st.face]
		st.x = float(hp[2])
		st.hop = []
	var d := target - float(st.x)
	if absf(d) > 0.12:
		var step := clampf(d, -PG_HOP_MAX, PG_HOP_MAX)
		st.hop = [now, float(st.x), float(st.x) + step]
		st.face = signf(step)
		return [float(st.x), 0.0, st.face]
	return [float(st.x), -1.0, st.face]


## Un pigeon (pieds en p) : posé (il picore si peck), ou en vol, les ailes qui battent.
func _pigeon_at(p: Vector2, cell: float, face: float, flying: bool, ph: float, light: Color, peck_on := true, shadow := true) -> void:
	var u := cell * 0.0045
	if not flying and shadow:
		draw_set_transform(p + Vector2(0, cell * 0.01), 0.0, Vector2(1.0, 0.3))
		draw_circle(Vector2.ZERO, cell * 0.08, Color(0, 0, 0, 0.16))
	draw_set_transform(p, 0.0, Vector2(face * u, u))
	var body := Color("#8d93a3") * light
	if not flying:
		draw_line(Vector2(-4, -4), Vector2(-4, 0), Color("#e07a5f"), 3.0)
		draw_line(Vector2(4, -4), Vector2(4, 0), Color("#e07a5f"), 3.0)
	var bp := PackedVector2Array([Vector2(-26, -14), Vector2(-14, -22), Vector2(10, -24), Vector2(18, -14), Vector2(8, -4), Vector2(-14, -6)])
	draw_colored_polygon(bp, body)
	bp.append(bp[0])
	draw_polyline(bp, OUTL, 2.0)
	if flying:
		var flap := sin(ph * 9.0)
		for sd in [-1.0, 1.0]:
			var wing := PackedVector2Array([Vector2(-8, -18), Vector2(6, -18), Vector2(-4 + 6 * sd, -18 - 26 * flap * sd)])
			draw_colored_polygon(wing, body.darkened(0.15))
			wing.append(wing[0])
			draw_polyline(wing, OUTL, 1.5)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(-12, -18), Vector2(6, -20), Vector2(-4, -10)]), body.darkened(0.15))
	var peck := maxf(0.0, sin(ph * 3.0)) * cell * 0.03 if peck_on and not flying else 0.0
	var hc := Vector2(18, -26) + Vector2(0, peck / u)
	draw_circle(hc, 8, Color("#6b7385") * light)
	draw_arc(hc, 8, 0, TAU, 12, OUTL, 2.0)
	draw_arc(hc + Vector2(-4, 6), 6, 0, PI, 6, Color("#5fae8c"), 3.0)
	draw_circle(hc + Vector2(3, -2), 1.8, OUTL)
	draw_colored_polygon(PackedVector2Array([hc + Vector2(7, -1), hc + Vector2(14, 2), hc + Vector2(7, 3)]), Color("#e8c07a"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Une vitrine commence-t-elle à cette colonne de la façade (une sur deux cases, loin des portes) ?
func _has_window(col: int) -> bool:
	if posmod(col, 2) == 1:
		return false
	for d in [-1, 0, 1]:
		if world.cells.get(Vector2i(col + d, world.sidewalk_y - 1), "") == "entree":
			return false
	return world.cells.get(Vector2i(col, world.sidewalk_y - 1), "") == "mur"


## Façade du magasin (la rangée du mur du bas), vue de face, comme sur l'écran d'accueil : corniche,
## enseigne bleue au nom du magasin, stores rayés au-dessus des vitrines (on y voit les rayons, et
## quelques affiches), jardinières, soubassement en pierre ; portes vitrées coulissantes (et la grille
## baissée avant l'ouverture), voyant et horaires. Teintée par la lumière du moment.
func _draw_facade_front(lay: Dictionary) -> void:
	var cell: float = lay.cell
	var light := _daylight(_hour_now())
	var m := STORE_FRAME * cell * 0.65
	var top: float = lay.y0 + lay.rows * cell
	var fr := Rect2(Vector2(lay.x0 - m, top), Vector2(lay.cols * cell + 2.0 * m, FACADE_H * cell))
	var doors := {}
	for p in world.cells:
		if world.cells[p] == "entree":
			doors[lay.ox + p.x] = true
	# le mur, sans peindre les ouvertures des portes (ce qui passe la porte reste visible dedans)
	var d_top := top + cell * 0.28
	var d_bot := fr.end.y  # l'ouverture descend jusqu'au trottoir
	var wall := Color("#f3f4f6") * light
	draw_rect(Rect2(fr.position, Vector2(fr.size.x, d_top - top)), wall)
	var xs: Array = []
	for col in doors:
		xs.append(lay.x0 + col * cell + cell * 0.04)
	xs.sort()
	var xa := fr.position.x
	for xd in xs:
		draw_rect(Rect2(Vector2(xa, d_top), Vector2(xd - xa, d_bot - d_top)), wall)
		xa = xd + cell * 0.92
	draw_rect(Rect2(Vector2(xa, d_top), Vector2(fr.end.x - xa, d_bot - d_top)), wall)
	var sx := fr.position.x
	var spans: Array = []
	for xd in xs:
		spans.append([sx, xd])
		sx = xd + cell * 0.92
	spans.append([sx, fr.end.x])
	for sp in spans:  # plinthe sombre, interrompue aux portes
		var a: float = sp[0]
		var b: float = sp[1]
		if b - a < 1.0:
			continue
		draw_rect(Rect2(Vector2(a, top + cell * 1.50), Vector2(b - a, fr.end.y - top - cell * 1.50)), Color("#5b6272") * light)
		draw_line(Vector2(a, top + cell * 1.50), Vector2(b, top + cell * 1.50), Color(OUTL, 0.7), 1.0)
	# corniche
	draw_rect(Rect2(fr.position + Vector2(-cell * 0.05, 0), Vector2(fr.size.x + cell * 0.10, cell * 0.06)), Color("#d4ccbd") * light)
	draw_line(fr.position + Vector2(-cell * 0.05, cell * 0.06), Vector2(fr.end.x + cell * 0.05, top + cell * 0.06), OUTL, 1.0)
	# vitrines, puis leurs stores rayés (une vitrine sur deux cases, hors entrée)
	var wins: Array = []
	for col in range(0, lay.cols):
		if _has_window(col - lay.ox):
			wins.append([col, Rect2(Vector2(lay.x0 + col * cell + cell * 0.12, top + cell * 0.44), Vector2(cell * 1.76 if col + 1 < lay.cols else cell * 0.76, cell * 0.84))])
	# une grande vitrine continue (les vitrines voisines réunies), montants fins, liseré bleu au-dessus
	for stv in _window_strips(wins, cell):
		var st: Rect2 = stv
		_draw_glass(st, cell, light, 0.45)
		var mx := st.position.x + cell
		while mx < st.end.x - cell * 0.3:
			draw_line(Vector2(mx, st.position.y), Vector2(mx, st.end.y), Color("#7b8494") * light, maxf(1.5, cell * 0.03))
			mx += cell
		draw_rect(st, Color("#7b8494") * light, false, maxf(1.5, cell * 0.035))
		draw_rect(st.grow(cell * 0.02), OUTL, false, 1.0)
	for sp in spans:
		if float(sp[1]) - float(sp[0]) > 1.0:
			draw_rect(Rect2(Vector2(float(sp[0]), top + cell * 0.34), Vector2(float(sp[1]) - float(sp[0]), cell * 0.035)), Color("#2f6fd1") * light)
	# enseigne, sur le plus grand morceau de mur sans porte
	var best := [fr.position.x, fr.end.x]
	var bw := 0.0
	for sp in spans:
		if float(sp[1]) - float(sp[0]) > bw:
			bw = float(sp[1]) - float(sp[0])
			best = sp
	_draw_store_sign(Rect2(Vector2(best[0], top + cell * 0.08), Vector2(float(best[1]) - float(best[0]), cell * 0.24)), cell, light)
	# portes vitrées
	for col in doors:
		_draw_store_door(lay, col, top, light)
	draw_rect(fr, OUTL, false, 1.2)


## L'enseigne : un caisson bleu arrondi, le logo (tête du robot) et le nom en lettres blanches.
func _draw_store_sign(area: Rect2, cell: float, light: Color) -> void:
	var w := minf(area.size.x - cell * 0.6, cell * 7.5)
	if w < cell * 2.0:
		return
	var r := Rect2(Vector2(area.get_center().x - w / 2.0, area.position.y), Vector2(w, area.size.y))
	var night := clampf(1.0 - light.get_luminance(), 0.0, 1.0)
	_box(Rect2(r.position + Vector2(0, cell * 0.025), r.size), Color(0, 0, 0, 0.22), cell * 0.06, false)
	_box(r, Color("#2f6fd1") * light.lerp(Color.WHITE, 0.4), cell * 0.06, true, 1.2)
	draw_rect(Rect2(r.position + Vector2(cell * 0.05, cell * 0.03), Vector2(r.size.x - cell * 0.10, cell * 0.03)), Color(1, 1, 1, 0.12))
	# logo
	var lc := Vector2(r.position.x + cell * 0.28, r.get_center().y + cell * 0.01)
	var head := Rect2(lc - Vector2(cell * 0.13, cell * 0.085), Vector2(cell * 0.26, cell * 0.17))
	_box(head, Color("#f4f6fa"), cell * 0.05, true, 1.0)
	_box(head.grow(-cell * 0.03), Color("#11213a"), cell * 0.03, false)
	for sd in [-1.0, 1.0]:
		draw_arc(lc + Vector2(sd * cell * 0.045, cell * 0.012), cell * 0.022, PI * 1.1, PI * 1.9, 6, Color("#6fe8ff"), maxf(1.0, cell * 0.012))
	# le nom
	var fs := int(clampf(cell * 0.155, 6, 48))
	var tx := r.position.x + cell * 0.5
	var tw := r.end.x - tx - cell * 0.15
	var by := r.get_center().y + fs * 0.36
	var font := _font(true)
	if night > 0.2:
		draw_texture_rect(_glow(), Rect2(Vector2(tx, r.position.y - cell * 0.1), Vector2(tw, r.size.y + cell * 0.2)), false, Color(1.0, 0.95, 0.75, 0.35 * night))
	draw_string(font, Vector2(tx + 1.0, by + 1.5), STORE_NAME, HORIZONTAL_ALIGNMENT_CENTER, tw, fs, Color("#1c3f7d"))
	draw_string(font, Vector2(tx, by), STORE_NAME, HORIZONTAL_ALIGNMENT_CENTER, tw, fs, Color("#fffdf3"))


## Vitrines voisines regroupées en bandes continues (pour le bandeau vitré et l'auvent plat).
func _window_strips(wins: Array, cell: float) -> Array:
	var out: Array = []
	for w in wins:
		var r: Rect2 = w[1]
		if not out.is_empty() and r.position.x - (out[-1] as Rect2).end.x < cell * 0.5:
			out[-1] = (out[-1] as Rect2).merge(r)
		else:
			out.append(r)
	return out


## Vitre : le ciel s'y reflète (dégradé, reflets en biais) et on devine plus ou moins les rayons
## derrière (inside, de 0 à 1).
func _draw_glass(wr: Rect2, cell: float, light: Color, inside: float) -> void:
	_vgrad(wr, Color("#b9d6ea") * light, Color("#e4eff7") * light)
	if inside > 0.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = _hash(int(wr.position.x), 77)
		for L in 2:
			var sy := wr.position.y + wr.size.y * (0.48 + 0.36 * L)
			var x := wr.position.x + cell * 0.04
			while x < wr.end.x - cell * 0.08:
				var pw := cell * rng.randf_range(0.08, 0.13)
				var ph := cell * rng.randf_range(0.10, 0.18)
				var pc: Color = PROD[rng.randi_range(0, PROD.size() - 1)]
				draw_rect(Rect2(Vector2(x, sy - ph), Vector2(pw - 1.0, ph)), Color(pc.lerp(Color("#e4eff7"), 0.35), inside))
				x += pw
			draw_rect(Rect2(Vector2(wr.position.x, sy), Vector2(wr.size.x, cell * 0.022)), Color(Color("#9aa6b6"), inside))
	var k := wr.position.x + cell * 0.25
	while k < wr.end.x:
		draw_colored_polygon(PackedVector2Array([Vector2(k, wr.position.y), Vector2(k + cell * 0.22, wr.position.y),
			Vector2(k - cell * 0.12, wr.end.y), Vector2(k - cell * 0.34, wr.end.y)]), Color(1, 1, 1, 0.22))
		draw_colored_polygon(PackedVector2Array([Vector2(k + cell * 0.30, wr.position.y), Vector2(k + cell * 0.36, wr.position.y),
			Vector2(k + cell * 0.02, wr.end.y), Vector2(k - cell * 0.04, wr.end.y)]), Color(1, 1, 1, 0.18))
		k += cell * 1.7


## Texte centré sur `c` (horizontalement et verticalement), à la taille donnée en pixels.
func _ctext(c: Vector2, txt: String, sz: float, col: Color, font: Font) -> void:
	var fs := int(maxf(5.0, sz))
	draw_string(font, Vector2(c.x - 500.0, c.y + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_CENTER, 1000.0, fs, col)


## Porte d'entrée : portes vitrées coulissantes, qui ne s'ouvrent que pour un client dans l'axe de la
## porte qui a commencé à monter depuis le trottoir (ou qui arrive de l'intérieur pour sortir) ; la
## grille, baissée avant l'ouverture, remonte au début de la journée ; voyant et horaires à droite.
func _draw_store_door(lay: Dictionary, col: int, top: float, light: Color) -> void:
	var cell: float = lay.cell
	var dr := Rect2(Vector2(lay.x0 + col * cell + cell * 0.04, top + cell * 0.28), Vector2(cell * 0.92, (FACADE_H - 0.28) * cell))
	var door_c := Vector2(float(col - lay.ox), float(world.sidewalk_y - 1))
	var op := 0.0
	for cl in world.clients:
		if cl.state != "actif":
			continue
		var vq := _thief_visual(cl)
		if absf(vq.x - door_c.x) > 0.3:
			continue
		var up := clampf((door_c.y + 1.0 - vq.y) / 0.3, 0.0, 1.0)  # depuis le trottoir
		var down := clampf((vq.y - (door_c.y - 1.0)) / 0.4, 0.0, 1.0)  # depuis l'intérieur
		op = maxf(op, minf(up, down))
	if world.evac and world.evac_alarme_t >= 0:  # alarme : les portes automatiques restent ouvertes
		op = clampf((_t_now() - float(world.evac_alarme_t - 1)) / 0.6, 0.0, 1.0)
	op = op * op * (3.0 - 2.0 * op)
	var pw := dr.size.x / 2.0 * (1.0 - 0.85 * op)
	for side in [0, 1]:
		var pr := Rect2(Vector2(dr.position.x if side == 0 else dr.end.x - pw, dr.position.y), Vector2(pw, dr.size.y))
		draw_rect(pr, Color("#cfe6f5") * light)
		draw_colored_polygon(PackedVector2Array([pr.position + Vector2(pr.size.x * 0.35, cell * 0.02), pr.position + Vector2(pr.size.x * 0.65, cell * 0.02),
			Vector2(pr.position.x + pr.size.x * 0.25, pr.end.y - cell * 0.02), Vector2(pr.position.x - pr.size.x * 0.05, pr.end.y - cell * 0.02)]), Color(1, 1, 1, 0.22))
		draw_rect(pr, Color("#5b6272") * light, false, maxf(1.5, cell * 0.03))
		if pr.size.x > cell * 0.12:  # poignée
			var hx := pr.end.x - cell * 0.06 if side == 0 else pr.position.x + cell * 0.04
			draw_rect(Rect2(Vector2(hx, dr.position.y + dr.size.y * 0.45), Vector2(cell * 0.02, dr.size.y * 0.16)), Color("#3a3f4b"))
	# « ENTRÉE » sur la vitre, qui s'efface quand la porte s'ouvre
	if op < 0.5:
		var pl := Rect2(Vector2(dr.position.x + cell * 0.12, dr.position.y + dr.size.y * 0.30), Vector2(dr.size.x - cell * 0.24, cell * 0.11))
		_box(pl, Color(1, 1, 1, 0.9 * (1.0 - op * 2.0)), cell * 0.03, false)
		if cell * 0.065 >= 5.0:
			_ctext(pl.get_center(), "ENTRÉE", cell * 0.065, Color(Color("#2f6fd1"), 1.0 - op * 2.0), _font(true))
	# grille baissée avant l'ouverture (et toute la scène si le magasin n'accueille pas de clients),
	# qui remonte au début de la journée
	var g := 1.0
	if not world.clients.is_empty() and world.tick_n > 0:
		g = clampf(1.0 - _t_now() / 1.5, 0.0, 1.0)
	elif world.evac and world.evac_alarme_t >= 0:  # le test incendie : la grille remonte
		g = clampf(1.0 - (_t_now() - float(world.evac_alarme_t - 1)) / 0.8, 0.0, 1.0)
	if g > 0.0:
		var gh := dr.size.y * g
		draw_rect(Rect2(dr.position, Vector2(dr.size.x, gh)), Color("#b9bec8") * light)
		var yy := dr.position.y + gh - 2.0
		while yy > dr.position.y:
			draw_line(Vector2(dr.position.x, yy), Vector2(dr.end.x, yy), Color("#8d939e") * light, 1.5)
			draw_line(Vector2(dr.position.x, yy + 1.5), Vector2(dr.end.x, yy + 1.5), Color("#d3d7de") * light, 1.0)
			yy -= cell * 0.09
		draw_rect(Rect2(Vector2(dr.position.x, dr.position.y + gh - cell * 0.05), Vector2(dr.size.x, cell * 0.05)), Color("#6b7280") * light)
	draw_rect(dr, OUTL, false, 1.5)
	# coffre de la grille, au-dessus de la porte
	_box(Rect2(Vector2(dr.position.x - cell * 0.03, dr.position.y - cell * 0.08), Vector2(dr.size.x + cell * 0.06, cell * 0.09)), Color("#9aa1ad") * light, cell * 0.02, true, 1.0)
	# voyant à droite de la porte : vert quand le magasin est ouvert, rouge sinon ; horaires en dessous
	if not world.clients.is_empty():
		var lc := Vector2(dr.end.x + cell * 0.14, dr.position.y + cell * 0.30)
		var lit := Color("#3ddc6a") if world.doors_open() else Color("#ff4a3d")
		_box(Rect2(lc - Vector2(cell * 0.075, cell * 0.075), Vector2(cell * 0.15, cell * 0.15)), Color("#3a3f4a"), cell * 0.03, true, 1.0)
		draw_texture_rect(_glow(), Rect2(lc - Vector2(cell * 0.16, cell * 0.16), Vector2(cell * 0.32, cell * 0.32)), false, Color(lit, 0.55))
		draw_circle(lc, cell * 0.05, lit)
		draw_circle(lc + Vector2(-cell * 0.015, -cell * 0.015), cell * 0.015, Color(1, 1, 1, 0.7))
		var hr := Rect2(Vector2(lc.x - cell * 0.10, lc.y + cell * 0.14), Vector2(cell * 0.46, cell * 0.20))
		if _wall_free(col - lay.ox + 1):
			_box(hr, Color("#fffdf6") * light.lerp(Color.WHITE, 0.5), cell * 0.03, true, 1.0)
			var hh: Array = world.level.get("heures", [8.0, 20.0])
			if cell * 0.06 >= 5.0:
				_ctext(Vector2(hr.get_center().x, hr.position.y + hr.size.y * 0.32), "HORAIRES", cell * 0.05, Color("#2f6fd1"), _font(true))
				_ctext(Vector2(hr.get_center().x, hr.position.y + hr.size.y * 0.70), "%d h – %d h" % [int(hh[0]), int(hh[1])], cell * 0.06, Color("#23262e"), _font(false))
			else:
				draw_rect(Rect2(hr.position + Vector2(cell * 0.06, cell * 0.08), Vector2(hr.size.x - cell * 0.12, cell * 0.04)), Color("#23262e"))


## Un client qui passe la porte s'efface progressivement dans le noir de l'ouverture : on repeint par-
## dessus lui la couleur de l'ouverture, de plus en plus opaque à mesure qu'il y entre (seulement dans
## l'ouverture : ce qui dépasse encore sur le trottoir reste visible).
func _fade_in_door(lay: Dictionary, cl: Dictionary, dy: float) -> void:
	var cell: float = lay.cell
	var top: float = lay.y0 + lay.rows * cell
	var a := clampf((1.0 - dy) * 1.25, 0.0, 1.0)
	if a <= 0.0:
		return
	var vp := _thief_visual(cl)
	for p in world.cells:
		if world.cells[p] != "entree":
			continue
		var col: int = lay.ox + p.x
		var dr := Rect2(Vector2(lay.x0 + col * cell + cell * 0.04, top + cell * 0.28), Vector2(cell * 0.92, (FACADE_H - 0.28) * cell))
		var cx: float = lay.x0 + (lay.ox + vp.x + 0.5) * cell
		var body := Rect2(Vector2(cx - cell * 0.45, dr.position.y), Vector2(cell * 0.9, dr.size.y))
		var r := dr.intersection(body)
		if r.has_area():
			draw_rect(r, Color(Color("#2a2e37"), a))


## Le fond sombre des portes d'entrée (dessiné avant ceux qui les passent, puis la façade par-dessus).
func _draw_door_openings(lay: Dictionary) -> void:
	var cell: float = lay.cell
	var top: float = lay.y0 + lay.rows * cell
	for p in world.cells:
		if world.cells[p] == "entree":
			var col: int = lay.ox + p.x
			draw_rect(Rect2(Vector2(lay.x0 + col * cell + cell * 0.04, top + cell * 0.28), Vector2(cell * 0.92, (FACADE_H - 0.28) * cell)), Color("#2a2e37"))


## (ancien) enseigne posée sur le trottoir
func _draw_entrance_sign(lay: Dictionary) -> void:
	var cell: float = lay.cell
	var font := ThemeDB.fallback_font
	for p in world.cells:
		if world.cells[p] != "entree":
			continue
		var rc := _cell_rect(lay, lay.ox + p.x, lay.oy + p.y)
		var fs := int(clampf(cell * 0.20, 9, 15))
		var sign := Rect2(Vector2(rc.get_center().x - cell * 0.7, rc.position.y + cell * 0.10), Vector2(cell * 1.4, cell * 0.28))
		_box(sign, Color("#2f6fd1"), 4, true, 1.0)
		draw_string(font, Vector2(sign.position.x, sign.get_center().y + fs * 0.36), "ENTRÉE", HORIZONTAL_ALIGNMENT_CENTER, sign.size.x, fs, Color.WHITE)
		# reflet de la lumière du dehors sur la porte vitrée
		var light := _daylight(_hour_now())
		draw_rect(Rect2(Vector2(rc.position.x + cell * 0.05, rc.position.y - cell * 0.06), Vector2(cell * 0.9, cell * 0.12)), Color(light, 0.35))


## Contour d'un rectangle arrondi (polygone), utilisable aussi dans un repère mis à l'échelle.
const _RR_DIRS := [Vector2(0, -1), Vector2(0.5, -0.8660254), Vector2(0.8660254, -0.5), Vector2(1, 0),
	Vector2(1, 0), Vector2(0.8660254, 0.5), Vector2(0.5, 0.8660254), Vector2(0, 1),
	Vector2(0, 1), Vector2(-0.5, 0.8660254), Vector2(-0.8660254, 0.5), Vector2(-1, 0),
	Vector2(-1, 0), Vector2(-0.8660254, -0.5), Vector2(-0.5, -0.8660254), Vector2(0, -1)]


func _rr_pts(r: Rect2, radius: float) -> PackedVector2Array:
	var rad := minf(radius, minf(r.size.x, r.size.y) * 0.45)
	if rad <= 0.0:
		return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var ctr := [Vector2(r.end.x - rad, r.position.y + rad), Vector2(r.end.x - rad, r.end.y - rad),
		Vector2(r.position.x + rad, r.end.y - rad), Vector2(r.position.x + rad, r.position.y + rad)]
	var pts := PackedVector2Array()
	pts.resize(16)
	for k in 16:
		pts[k] = (ctr[k >> 2] as Vector2) + (_RR_DIRS[k] as Vector2) * rad
	return pts


## Rectangle arrondi plein, avec un contour sombre facultatif (épaisseur w, 0 = sans contour).
func _box(r: Rect2, fill: Color, radius: float, outline := true, w := 1.0) -> void:
	var ci: CanvasItem = _ci if _ci != null else self
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	if r.size.x < 3.0 and r.size.y < 3.0 and radius > 1.0 and absf(r.size.x) > 0.5:  # minuscule (vue très dézoomée)
		ci.draw_rect(r, fill)
		return
	var pts := _rr_pts(r, radius)
	ci.draw_colored_polygon(pts, fill)
	if outline and w > 0.0:
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, OUTL, w)


## Sol en terrazzo à confettis : une texture de 4 × 4 cases (64 pixels par case), fabriquée une fois.
## Fond presque blanc, petits éclats pastel, joints des dalles discrets.
const TZ := 64
const TZ_N := 4
var _tz_tex: Texture2D = null


func _terrazzo() -> Texture2D:
	if _tz_tex == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var W := TZ * TZ_N
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><rect width="%d" height="%d" fill="#f1ece3"/>' % [W, W, W, W]
		var pal := ["#f4a6a0", "#8fc9e8", "#f6d27a", "#9fd8b0", "#c7b3e6", "#f2b98a"]
		var orig := OS.get_environment("TERRAZZO") == "1"  # (essai) les éclats d'origine, plus nombreux et plus vifs
		for _k in int(W * W / (150 if orig else 230)):
			var cx := rng.randf() * W
			var cy := rng.randf() * W
			var r := rng.randf_range(1.2, 3.2) if orig else rng.randf_range(1.0, 2.8)
			var a := rng.randf() * TAU
			var pts := ""
			for j in 3:
				pts += "%.1f,%.1f " % [cx + r * cos(a + j * 2.1) * rng.randf_range(0.7, 1.3), cy + r * sin(a + j * 2.1) * rng.randf_range(0.7, 1.3)]
			svg += '<polygon points="%s" fill="%s" opacity="%s"/>' % [pts, pal[rng.randi_range(0, pal.size() - 1)], "0.9" if orig else "0.72"]
		for i in TZ_N + 1:
			svg += '<line x1="%d" y1="0" x2="%d" y2="%d" stroke="#dfd7ca" stroke-width="1.6"/>' % [i * TZ, i * TZ, W]
			svg += '<line x1="0" y1="%d" x2="%d" y2="%d" stroke="#dfd7ca" stroke-width="1.6"/>' % [i * TZ, W, i * TZ]
		svg += "</svg>"
		var img := Image.new()
		img.load_svg_from_string(svg)
		img.generate_mipmaps()
		_tz_tex = ImageTexture.create_from_image(img)
	return _tz_tex


func _draw_store(lay: Dictionary) -> void:
	_sync_static(lay)
	_draw_zone_tape(lay)
	for p in world.stains:
		_draw_stain(_cell_rect(lay, lay.ox + p.x, lay.oy + p.y), p, world.stains[p])
	_draw_etals(lay)
	# caisses (le caissier, derrière le comptoir, bouge : elles ne sont pas dans le calque fixe)
	var furn: Array = []
	for p in world.cells:
		if world.cells[p] == "caisse":
			furn.append(p)
	furn.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	for p in furn:
		var rc := _cell_rect(lay, lay.ox + p.x, lay.oy + p.y)
		for cs in world.cashiers:
			if cs.pos == p:
				_draw_cashier(lay, rc, cs)
		_draw_checkout(rc, p)
	var bips: Array = world.robots.filter(func(r): return r.get("caissier", false))
	for rb in bips:
		BipView.draw_portal(self, _bip_pose(lay, rb), true)
	_draw_checkout_flow(lay)
	for rb in bips:
		BipView.draw_portal(self, _bip_pose(lay, rb), false)
	_draw_vigie(lay)


## Bip, le robot caissier : une tête posée sur un portique de bip, sur le tapis de sa caisse
## (dessin : scripts/bip_view.gd ; BIPHEAD=1 pour la tête du périscope). La pose : où il regarde,
## les bips, le ticket, à quelle étape du passage en caisse on en est.
const BipView = preload("res://scripts/bip_view.gd")
const ProductView = preload("res://scripts/product_view.gd")
const DroneView = preload("res://scripts/drone_view.gd")
var bip_head := -1
## Caisse de Bip : la zone d'arrivée des articles (le bac inox) occupe le début de la case du robot ;
## le portique est juste après, entièrement dans la même case.
const BIN_W := 0.50  # largeur du bac de Bip (en cases)
const PORTAL_X := BIN_W + BipView.HALF_W + 0.04  # milieu du portique, en cases depuis le bord gauche de la case du robot
const BELT_V := 0.12  # vitesse du tapis de Bip (cases par tick)
const BIP_SLIDE := 1.1  # durée de la glissade d'un article, du portique au bout du tapis (ticks)


func _bip_pose(lay: Dictionary, rb: Dictionary) -> Dictionary:
	if bip_head < 0:
		bip_head = int(OS.get_environment("BIPHEAD")) if OS.has_environment("BIPHEAD") else 0
	var s: float = lay.cell
	var lr := _cell_rect(lay, lay.ox + rb.pos, lay.oy + rb.ry)
	var base := Vector2(lr.position.x + s * PORTAL_X, lr.position.y + s * 0.10)
	var T := float(world.tick_n) + alpha
	var P := {"base": base, "feet": base, "s": s, "u": s * 0.92, "head": bip_head, "t": T, "hs": bool(rb.hs),
		"belt_back": 0.24, "belt_front": 0.45, "belt_y": 0.37, "beep": false,
		"look": sin(T * 0.6) * 0.4, "look_y": 0.2, "blink": fposmod(T * 0.9 + 0.7, 3.4) < 0.09,
		"tilt": sin(T * 0.7) * 0.06, "ticket": 0.0, "lines": 0, "total_line": false,
		"tear": -1.0, "torn_len": 0.0, "torn_lines": 0, "spin": 0.0}
	if rb.hs:
		P.tilt = 0.35
		return P
	var cl := _bip_client(rb)
	if not cl.is_empty():
		var co: Dictionary = cl.co
		var t := _t_now() - float(co.t0)
		var n := int(co.n)
		var ns: float = world.checkout_scan_end(n, true)
		var td := -1.0
		if co.has("dit"):
			td = t - (float(co.dit) - float(co.t0))
		var leave: float = world.CO_PRICE + world.CO_PAY + world.CO_TAKE
		var lines := 0
		var grow := 0.0
		var printing := 0.0
		for j in n:
			var sc: float = world.checkout_scan_time(j, true)
			if absf(t - sc) < 0.16:
				P.beep = true
			if t >= sc:
				lines += 1
				grow += BipView.sm((t - sc) / 0.3)
				if t < sc + 0.3:
					printing = 1.0
		P.lines = lines
		P.ticket = 0.05 + 0.032 * grow
		P.spin = T * 6.0 * printing + float(lines) * 1.3
		if t < ns:  # il regarde les articles passer sous lui
			P.look = 0.5 * sin(T * 3.0)
			P.look_y = 1.0
			P.tilt = 0.08
		elif td < 0.0:  # il calcule (c'est le programme du joueur qui travaille)
			P.look = sin(T * 1.5) * 0.6
			P.look_y = -0.7
			P.tilt = 0.08 * sin(T * 2.5)
		if td >= 0.0:  # il annonce la somme au client (devant la caisse, à sa gauche)
			P.look = -0.9
			P.look_y = 0.8
			P.tilt = -0.15
			P.total_line = true
			if td >= 0.15:  # le ticket est coupé : il tombe vers le client
				P.tear = (td - 0.15) / 1.3
				P.torn_len = P.ticket
				P.torn_lines = P.lines
				P.ticket = 0.0
			if td >= leave - 0.6:
				P.tilt = lerpf(-0.15, 0.0, BipView.sm((td - leave + 0.6) / 0.6))
	var since := T - float(rb.get("repris_t", -99))
	if since >= 0.0 and since < 1.6:  # il fixe la déco qui n'est pas à vendre
		P.look = -1.0
		P.look_y = 1.0
		P.tilt = -0.2
	return P


## Le client en train de passer à la caisse du robot (vide s'il n'y en a pas, ou s'il est reparti).
func _bip_client(rb: Dictionary) -> Dictionary:
	var k := Vector2i(rb.pos, rb.ry)
	var leave: float = world.CO_PRICE + world.CO_PAY + world.CO_TAKE
	for c in world.clients:
		if c.state == "actif" and c.has("co") and c.co.k == k:
			var t := _t_now() - float(c.co.t0)
			if t >= 0.0 and (not c.co.has("dit") or _t_now() - float(c.co.dit) < leave):
				return c
	return {}


## Par-dessus tout : la bulle quand il refuse une déco, le cadre au survol.
func _draw_bip_fg(lay: Dictionary, rb: Dictionary, hovered: bool) -> void:
	var cell: float = lay.cell
	var rc := _cell_rect(lay, lay.ox + rb.pos, lay.oy + rb.ry)
	var t := float(world.tick_n) + alpha
	var since := t - float(rb.get("repris_t", -99))
	if since >= 0.0 and since < 2.2:
		var label := "Pas à vendre !"
		var font := ThemeDB.fallback_font
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var bp := Vector2(rc.position.x + cell * (PORTAL_X + 0.24) + 8, rc.position.y - cell * 0.05 - 16)  # à droite de sa tête (comme le prix)
		var hx := rc.position.x + cell * (PORTAL_X + 0.24)
		var hy := rc.position.y - cell * 0.05
		_ci.draw_colored_polygon(PackedVector2Array([Vector2(hx - 2, hy + 2), Vector2(hx + 10, hy - 5), Vector2(hx + 10, hy + 5)]), Color(0.2, 0.22, 0.28))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.96)
		sb.set_corner_radius_all(8)
		sb.border_color = Color(0.2, 0.22, 0.28)
		sb.set_border_width_all(1)
		_ci.draw_style_box(sb, Rect2(bp, Vector2(tw + 14, 22)))
		_ci.draw_colored_polygon(PackedVector2Array([Vector2(hx, hy + 1), Vector2(hx + 11, hy - 4), Vector2(hx + 11, hy + 4)]), Color.WHITE)
		_ci.draw_string(font, bp + Vector2(7, 16), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.75, 0.2, 0.2))
	if hovered:
		var hr := Rect2(rc.position + Vector2(cell * (PORTAL_X - 0.25), -cell * 0.20), Vector2(cell * 0.5, cell * 0.78))
		_ci.draw_rect(hr, Color(0.55, 0.8, 1.0, 0.8), false, 1.5)


## Le robot-caméra, perché sur la chaise de l'ancienne vigie : sa tête pivote vers la case qu'il
## regarde (un faisceau l'éclaire pendant le tick de voir), des ondes partent quand il envoie sa liste.
func _draw_camera(lay: Dictionary, rb: Dictionary, hovered: bool) -> void:
	var cell: float = lay.cell
	var rc := _cell_rect(lay, lay.ox + rb.pos, lay.oy + rb.ry)
	var top := Vector2(rc.get_center().x, rc.position.y + cell * 0.05)
	var t := float(world.tick_n) + alpha
	var looking: bool = int(rb.look_t) == world.tick_n or int(rb.look_t) == world.tick_n - 1
	var tgt: Vector2 = top + Vector2(-cell, cell * 2.0)
	if int(rb.look_t) > -50:
		var lr := _cell_rect(lay, lay.ox + rb.look.x, lay.oy + rb.look.y)
		tgt = lr.get_center()
		if looking:  # faisceau vers la case regardée et cadre autour d'elle
			var dirv := (tgt - top).normalized()
			var nrm := Vector2(-dirv.y, dirv.x)
			var dirty: bool = world.stains.has(rb.look) or world.rotten.has(rb.look)
			var bc := Color(1.0, 0.35, 0.30, 0.20) if dirty else Color(0.45, 0.85, 1.0, 0.18)
			_ci.draw_colored_polygon(PackedVector2Array([top + dirv * cell * 0.12 + nrm * cell * 0.04, tgt + nrm * cell * 0.42,
				tgt - nrm * cell * 0.42, top + dirv * cell * 0.12 - nrm * cell * 0.04]), bc)
			_ci.draw_rect(lr.grow(-2.0), Color(bc.r, bc.g, bc.b, 0.85), false, 2.0)
	# corps : un boîtier sur un pied, et la tête (objectif) tournée vers la cible
	_ci.draw_rect(Rect2(top + Vector2(-cell * 0.05, cell * 0.05), Vector2(cell * 0.10, cell * 0.22)), Color("#9aa3b2"))
	_ci.draw_rect(Rect2(top + Vector2(-cell * 0.20, cell * 0.22), Vector2(cell * 0.40, cell * 0.10)), Color("#d7dbe3"))
	_ci.draw_rect(Rect2(top + Vector2(-cell * 0.20, cell * 0.22), Vector2(cell * 0.40, cell * 0.10)), Color("#6b7385"), false, 1.0)
	var ang := (tgt - top).angle()
	_ci.draw_set_transform(top + Vector2(0, cell * 0.02), ang, Vector2.ONE)
	var hb := Rect2(Vector2(-cell * 0.16, -cell * 0.10), Vector2(cell * 0.30, cell * 0.20))
	_ci.draw_rect(hb, Color("#eef1f6") if not rb.hs else Color(0.55, 0.57, 0.6))
	_ci.draw_rect(hb, Color("#5b6476"), false, 1.2)
	_ci.draw_rect(Rect2(Vector2(cell * 0.14, -cell * 0.07), Vector2(cell * 0.06, cell * 0.14)), Color("#2b2f38"))
	_ci.draw_circle(Vector2(cell * 0.20, 0), cell * 0.05, Color("#1a1d24"))
	_ci.draw_circle(Vector2(cell * 0.20, 0), cell * 0.028, Color("#4fb6ff") if not rb.hs else Color(0.3, 0.3, 0.32))
	_ci.draw_circle(Vector2(-cell * 0.10, -cell * 0.05), cell * 0.022, Color("#ff4d4d") if fmod(t, 1.0) < 0.5 and not rb.hs else Color("#7a2b2b"))
	_ci.draw_set_transform(Vector2.ZERO)
	var since := t - float(rb.sent_t)
	if since >= 0.0 and since < 3.0:  # ondes radio quand la liste part vers Zoé
		for k in 3:
			var r := cell * (0.25 + 0.22 * k + since * 0.25)
			_ci.draw_arc(top, r, -PI * 0.95, -PI * 0.05, 24, Color(0.45, 0.85, 1.0, maxf(0.0, 0.8 - since * 0.25 - k * 0.2)), 2.0)
		var who := "Zoé"
		for r2 in world.robots:
			if r2.get("drone", false):
				who = String(r2.nom)
		var what := "cageot" if not world.etals.is_empty() else "tache"
		var label := "%d %s%s signalé%s à %s" % [rb.sent_n, what, "s" if rb.sent_n > 1 else "", "s" if rb.sent_n > 1 else "", who] if rb.sent_n > 0 else "Rien à signaler"
		var font := ThemeDB.fallback_font
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var bp := Vector2(top.x - tw - 22, top.y - cell * 0.55)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.10, 0.12, 0.17, 0.92)
		sb.set_corner_radius_all(8)
		_ci.draw_style_box(sb, Rect2(bp, Vector2(tw + 14, 22)))
		_ci.draw_string(font, bp + Vector2(7, 16), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.75, 0.92, 1.0))
	if hovered:
		_ci.draw_rect(rc.grow(-1.0), Color(0.55, 0.8, 1.0, 0.8), false, 1.5)


## La vigie : une vieille dame sur une chaise haute (comme au bord d'une piscine), jumelles aux yeux. Quand
## elle vient de repérer une chute, elle baisse ses jumelles et annonce la case dans une bulle.
func _draw_vigie(lay: Dictionary) -> void:
	var k: Vector2i = world.vigie
	if k.x < -100:
		return
	var cell: float = lay.cell
	var rc := _cell_rect(lay, lay.ox + k.x, lay.oy + k.y)
	var wood := Color("#f2f2ee")
	var wood_d := Color("#b9bcc4")
	var seat_y := rc.position.y + cell * 0.30
	# ombre, pieds écartés, barreaux, siège et dossier
	draw_set_transform(Vector2(rc.get_center().x, rc.end.y - cell * 0.08), 0.0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, cell * 0.36, Color(0, 0, 0, 0.16))
	draw_set_transform(Vector2.ZERO)
	for sx in [-1.0, 1.0]:
		draw_line(Vector2(rc.get_center().x + sx * cell * 0.20, seat_y), Vector2(rc.get_center().x + sx * cell * 0.33, rc.end.y - cell * 0.08), wood_d, cell * 0.06)
	for f in [0.45, 0.70]:
		var yy := lerpf(seat_y, rc.end.y - cell * 0.08, f)
		var hw := lerpf(0.20, 0.33, f) * cell
		draw_line(Vector2(rc.get_center().x - hw, yy), Vector2(rc.get_center().x + hw, yy), wood_d, cell * 0.04)
	if world.level.get("camera_vigie", false):
		return  # la vigie a été remplacée par le robot-caméra (dessiné avec les robots)
	var t := float(world.tick_n) + alpha
	var ann: Dictionary = world.annonce
	var talking: bool = not ann.is_empty() and t - float(ann.tick) < 9.0
	var tn := {"hs": 2, "hc": 6, "sk": 1, "ts": 1, "tc": 3, "bs": 2, "bc": 3, "ac": 0 if not talking else 2}  # une dame âgée : chignon blanc, lunettes quand elle parle
	var hands := [Vector2(-0.075, -0.70), Vector2(0.075, -0.70)] if not talking else [Vector2(-0.20, -0.30), Vector2(0.21, -0.32)]
	var who := {"_vp": Vector2(float(k.x), float(k.y) - 0.30), "_scale": 0.85, "_vert": 1, "_nohold": true, "_jug": hands,
		"_moving": false, "face": 1.0, "cart": false, "items": 0, "state": "", "look": 31, "tenue": tn, "fache_until": 0, "_blink": 31, "_noshadow": true}
	draw_rect(Rect2(rc.get_center().x - cell * 0.24, seat_y - cell * 0.05, cell * 0.48, cell * 0.08), wood)
	draw_rect(Rect2(rc.get_center().x - cell * 0.24, seat_y - cell * 0.05, cell * 0.48, cell * 0.08), wood_d, false, 1.0)
	_draw_client(lay, who)
	var u := cell * 0.85
	var feet := Vector2(rc.get_center().x, rc.get_center().y - cell * 0.30 + u * 0.36)
	var jcol := Color("#2b2f38")
	if talking:  # jumelles posées sur les genoux, bulle avec la case
		draw_rect(Rect2(feet + Vector2(-0.09, -0.36) * u, Vector2(0.18, 0.07) * u), jcol)
		var label := ("Ligne %d, colonne %d : c'est pourri !" if not world.etals.is_empty() else "Ligne %d, colonne %d !") % [ann.case.y, ann.case.x]
		var font := ThemeDB.fallback_font
		var fs := 13
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var bp := Vector2(rc.get_center().x - tw - 18, rc.position.y - cell * 0.95)
		var br := Rect2(bp, Vector2(tw + 14, 22))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.96)
		sb.set_corner_radius_all(8)
		sb.border_color = Color(0.2, 0.22, 0.28)
		sb.set_border_width_all(1)
		draw_style_box(sb, br)
		draw_colored_polygon(PackedVector2Array([br.end - Vector2(14, 0), br.end - Vector2(4, 0), feet + Vector2(-0.06, -0.80) * u]), Color(1, 1, 1, 0.96))
		draw_string(font, bp + Vector2(7, 16), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.12, 0.13, 0.17))
	else:  # jumelles aux yeux, qui balaient lentement la zone
		var sway := sin(t * 0.35) * 0.015
		for sx in [-1.0, 1.0]:
			var ctr := feet + Vector2(sx * 0.045 + sway, -0.75) * u
			draw_rect(Rect2(ctr - Vector2(0.035, 0.03) * u, Vector2(0.07, 0.075) * u), jcol)
			draw_circle(ctr + Vector2(0, 0.045) * u, 0.034 * u, Color("#5d7aa8"))
		draw_rect(Rect2(feet + Vector2(-0.012 + sway, -0.77) * u, Vector2(0.024, 0.03) * u), jcol)


## Zone délimitée au sol par un ruban adhésif jaune et noir (niveaux avec "zone": [[x0, y0], [x1, y1]]).
func _draw_zone_tape(lay: Dictionary) -> void:
	var z: Array = world.level.get("zone", [])
	if z.size() < 2:
		return
	var a := _cell_rect(lay, lay.ox + int(z[0][0]), lay.oy + int(z[0][1]))
	var b := _cell_rect(lay, lay.ox + int(z[1][0]), lay.oy + int(z[1][1]))
	var r := a.merge(b).grow(-lay.cell * 0.04)
	var w: float = maxf(3.0, lay.cell * 0.07)
	var seg: float = w * 2.2
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for k in 4:
		var p0: Vector2 = pts[k]
		var p1: Vector2 = pts[k + 1]
		var L := p0.distance_to(p1)
		var d := (p1 - p0) / L
		draw_line(p0 - d * w * 0.5, p1 + d * w * 0.5, Color(0.98, 0.80, 0.12), w)
		var t := 0.0
		var n := 0
		while t < L:
			if n % 2 == 1:
				draw_line(p0 + d * t, p0 + d * minf(L, t + seg), Color(0.12, 0.12, 0.14), w)
			t += seg
			n += 1


var _glow_tex: Texture2D = null


## Tache de lumière douce (dégradé radial blanc → transparent), pour les néons du plafond et les lueurs.
func _glow() -> Texture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.45))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 128
		gt.height = 128
		_glow_tex = gt
	return _glow_tex


## Lumière sur le sol : flaques claires sous les néons (une rangée sur trois), ombre douce au pied
## des murs.
func _draw_floor_light(lay: Dictionary) -> void:
	var cell: float = lay.cell
	var sr := _store_rect(lay)
	var gt := _glow()
	var nx := maxi(1, int(floor((sr.size.x - 1.0) / 3.0)))
	var ny := maxi(1, int(floor((sr.size.y - 1.0) / 3.0)))
	for j in ny:
		for i in nx:
			var gx := sr.position.x + (sr.size.x) * (i + 0.5) / nx
			var gy := sr.position.y + (sr.size.y) * (j + 0.5) / ny
			var ctr := Vector2(lay.x0 + gx * cell, lay.y0 + gy * cell)
			draw_texture_rect(gt, Rect2(ctr - Vector2(cell * 1.3, cell * 0.7), Vector2(cell * 2.6, cell * 1.4)), false, Color(1.0, 1.0, 0.95, 0.20))
	for p in world.cells:  # lueur froide au pied des frigos
		if world.cells[p] == "frigo" and _interior(p + Vector2i(0, 1)) and not world.cells[p + Vector2i(0, 1)] in ["rayon", "frigo", "caisse"]:
			var rq := _cell_rect(lay, lay.ox + p.x, lay.oy + p.y + 1)
			_vgrad(Rect2(rq.position, Vector2(rq.size.x, cell * 0.45)), Color(0.55, 0.80, 1.0, 0.16), Color(0.55, 0.80, 1.0, 0.0))
	for p in world.cells:
		if not _interior(p) or world.cells[p] in ["rayon", "frigo", "caisse"]:
			continue
		var rc := _cell_rect(lay, lay.ox + p.x, lay.oy + p.y)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			if _interior(p + d):
				continue
			for j in 3:
				var w := cell * (0.05 + 0.07 * j)
				var r: Rect2
				if d.x > 0:
					r = Rect2(rc.end.x - w, rc.position.y, w, cell)
				elif d.x < 0:
					r = Rect2(rc.position.x, rc.position.y, w, cell)
				else:
					r = Rect2(rc.position.x, rc.position.y, cell, w)
				draw_rect(r, Color(0.20, 0.17, 0.12, 0.045))


## Décor fixe du magasin (sol, rayons, frigos, murs), dessiné dans un calque à part (_static) qui ne
## se redessine que si le zoom ou la taille changent : le déplacer suffit quand la vue glisse.
func _draw_store_static(lay: Dictionary) -> void:
	var cell: float = lay.cell
	var tex := _terrazzo()
	var k := cell / float(TZ)
	var o := Vector2(lay.x0, lay.y0)
	draw_rect(Rect2(-size * 2.0, size * 5.0), Color("#1f232b"))  # hors du magasin : on ne voit rien
	# sol du magasin : seulement à l'intérieur des murs
	draw_set_transform(o, 0.0, Vector2(k, k))
	for p in world.cells:
		if _interior(p):
			var c: int = lay.ox + p.x
			var r: int = lay.oy + p.y
			draw_texture_rect_region(tex, Rect2(c * TZ, r * TZ, TZ, TZ), Rect2(posmod(c, TZ_N) * TZ, posmod(r, TZ_N) * TZ, TZ, TZ))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_floor_light(lay)
	for p in world.cells:
		if world.cells[p] == "limite":
			_draw_limit(_cell_rect(lay, lay.ox + p.x, lay.oy + p.y), p)
	# meubles : de haut en bas, pour que les ombres retombent bien
	var furn: Array = []
	for p in world.cells:
		if world.cells[p] in ["rayon", "frigo"]:
			furn.append(p)
	furn.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	for p in furn:
		var rc := _cell_rect(lay, lay.ox + p.x, lay.oy + p.y)
		match world.cells[p]:
			"rayon":
				_draw_rayon(rc, p)
			"frigo":
				_draw_fridge(rc, p)
	_draw_fridge_signs(lay)
	_draw_shelf_signs(lay)
	_draw_store_shell(lay)


## Calque du décor fixe : créé au premier dessin du magasin, redessiné quand la géométrie change.
func _sync_static(lay: Dictionary) -> void:
	if _static == null:
		_static = load("res://scripts/rail_view.gd").new()
		_static.static_only = true
		_static.show_behind_parent = true
		_static.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_static.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_static)
		move_child(_static, 0)
	var key := [world.get_instance_id(), size, zoom, inset_top, inset_bottom, inset_left, inset_right]
	if key != _static_key or _static.world != world:
		_static_key = key
		_static.world = world
		_static.zoom = zoom
		_static.inset_top = inset_top
		_static.inset_bottom = inset_bottom
		_static.inset_left = inset_left
		_static.inset_right = inset_right
		_static.pan = pan
		_static_pan = pan
		_static.queue_redraw()
	_static.position = pan - _static_pan
	_static.visible = true


## Case à l'intérieur du magasin (sol ou meuble) : ni mur, ni entrée, ni dehors.
func _interior(p: Vector2i) -> bool:
	var kind: String = world.cells.get(p, "")
	return kind != "" and kind != "mur" and kind != "entree" and kind != "trottoir" and kind != "secours"


## Rectangle (en cases de la grille) qui englobe l'intérieur du magasin.
func _store_rect(lay: Dictionary) -> Rect2i:
	var first := true
	var r := Rect2i()
	for p in world.cells:
		if _interior(p):
			var g := Vector2i(lay.ox + p.x, lay.oy + p.y)
			if first:
				r = Rect2i(g, Vector2i.ONE)
				first = false
			else:
				r = r.expand(g).merge(Rect2i(g, Vector2i.ONE))
	return r


## Dehors : trottoir le long des murs, parking devant (en bas), pelouse et arbres ailleurs.
func _draw_exterior(lay: Dictionary) -> void:
	var sr := _store_rect(lay)
	var cell: float = lay.cell
	var c_min: int = floori(-lay.x0 / cell) - 1
	var c_max: int = ceili((size.x - lay.x0) / cell) + 1
	var r_min: int = floori(-lay.y0 / cell) - 1
	var r_max: int = ceili((size.y - lay.y0) / cell) + 1
	var ext := String(world.level.get("exterieur", "verdure"))
	var city: bool = ext == "ville"  # essai urbain (toits vus du ciel) : écarté pour l'instant
	if ext == "rue":
		_draw_street_scene(lay, sr, c_min, c_max, r_min, r_max)
		return
	if ext == "quartier":
		_draw_quarter(lay, sr, c_min, c_max, r_min, r_max)
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#7dbb6b"))
	for r in range(r_min, r_max + 1):
		for c in range(c_min, c_max + 1):
			var g := Vector2i(c, r)
			if _interior(g - Vector2i(lay.ox, lay.oy)):
				continue
			var rc := _cell_rect(lay, c, r)
			var dx: int = maxi(sr.position.x - c, c - (sr.end.x - 1))
			var dy: int = maxi(sr.position.y - r, r - (sr.end.y - 1))
			var d: int = maxi(dx, dy)
			var h := _hash(c, r)
			var below := r - sr.end.y  # 0 : trottoir de la façade, 1 : places, 2 : allée du parking
			if below == 0 or (city and below == 5):  # trottoirs
				draw_rect(rc, Color("#d3d0c8"))
				draw_rect(rc, Color("#bdb9af"), false, 1.0)
			elif below == 1:  # une rangée de places
				draw_rect(rc, Color("#5b5f66"))
				draw_line(rc.position, rc.position + Vector2(0, cell), Color(1, 1, 1, 0.8), 2.0)
				if h % 5 < 3:
					_draw_car(rc, h, true)
			elif below == 2:  # allée du parking
				draw_rect(rc, Color("#5b5f66"))
				if posmod(c, 3) == 0:
					draw_line(rc.position + Vector2(cell * 0.2, cell * 0.5), rc.position + Vector2(cell * 0.8, cell * 0.5), Color(1, 1, 1, 0.6), 2.0)
			elif city and (below == 3 or below == 4):  # la rue, deux voies
				draw_rect(rc, Color("#45484e"))
				if below == 3:
					draw_rect(Rect2(rc.position, Vector2(cell, cell * 0.06)), Color("#c3c0b8"))  # bordure du trottoir
					if posmod(c, 2) == 0:
						draw_rect(Rect2(rc.position + Vector2(cell * 0.2, cell - 1.5), Vector2(cell * 0.6, 3)), Color(1, 1, 1, 0.75))
					if h % 9 == 0:
						_draw_car_side(rc, h, 1)
				elif h % 11 == 0:
					_draw_car_side(rc, h, -1)
			elif city:
				_draw_roof(rc, c, r, sr)
			elif d <= 1:  # pelouse rase au pied des murs
				pass
			elif h % 5 == 0:
				_draw_tree(rc.get_center(), cell, h)
			elif h % 7 == 1:
				_draw_bush(rc.get_center(), cell, h)
	# tapis devant les entrées
	for p in world.cells:
		if world.cells[p] == "entree":
			var rc2 := _cell_rect(lay, lay.ox + p.x, lay.oy + p.y)
			var mat := Rect2(rc2.position + Vector2(cell * 0.12, 0), Vector2(cell * 0.76, cell * 0.42))
			draw_rect(mat, Color("#4a505e"))
			for j in 4:
				var yy := mat.position.y + mat.size.y * (0.2 + 0.2 * j)
				draw_line(Vector2(mat.position.x + 3, yy), Vector2(mat.end.x - 3, yy), Color("#5d6472"), 1.0)


## « Quartier » : en bas, le trottoir puis une route à deux voies ; à gauche, un grand parking ;
## à droite, au choix (« droite ») un parc, une station-service ou un terrain de sport ; au-dessus, de l'herbe.
func _draw_quarter(lay: Dictionary, sr: Rect2i, c_min: int, c_max: int, r_min: int, r_max: int) -> void:
	var cell: float = lay.cell
	draw_rect(Rect2(Vector2.ZERO, size), Color("#7dbb6b"))
	var top := sr.position.y - 1  # rangée du mur du haut
	var bot := sr.end.y  # rangée du mur du bas (trottoir)
	# parking à gauche : de la ligne du mur du haut jusqu'au trottoir
	var pl := sr.position.x - 2  # dernière colonne du parking (une haie le sépare du magasin)
	for r in range(top, bot):
		for c in range(c_min, pl + 1):
			var rc := _cell_rect(lay, c, r)
			draw_rect(rc, Color("#5b5f66"))
			var k := r - top
			var h := _hash(c, r)
			if k % 3 == 1:  # allée de circulation
				if posmod(c, 3) == 0:
					draw_line(rc.position + Vector2(cell * 0.2, cell * 0.5), rc.position + Vector2(cell * 0.8, cell * 0.5), Color(1, 1, 1, 0.6), 2.0)
			else:
				draw_line(rc.position, rc.position + Vector2(0, cell), Color(1, 1, 1, 0.8), 2.0)
				if h % 7 < 5:
					_draw_car(rc, h, k % 3 == 2)
	var px1: float = lay.x0 + (pl + 1) * cell  # bordure du parking (haut et côté du magasin)
	var py0: float = lay.y0 + top * cell
	draw_line(Vector2(0, py0), Vector2(px1, py0), Color("#c3c0b8"), 4.0)
	draw_line(Vector2(px1, py0), Vector2(px1, lay.y0 + bot * cell), Color("#c3c0b8"), 4.0)
	# haie entre le parking et le magasin
	for r in range(top, bot):
		_draw_bush(_cell_rect(lay, pl + 1, r).get_center(), cell * 0.9, 3)
	# à droite
	var x0 := sr.end.x + 1
	var area := Rect2(Vector2(lay.x0 + x0 * cell, lay.y0 + top * cell), Vector2((c_max - x0 + 1) * cell, (bot - top) * cell))
	match String(world.level.get("droite", "parc")):
		"station":
			_draw_gas_station(area, cell)
		"sport":
			_draw_sports(area, cell)
		_:
			_draw_park(area, cell)
	# trottoir le long du magasin et de ses voisins, puis la route
	for c in range(c_min, c_max + 1):
		var rc2 := _cell_rect(lay, c, bot)
		draw_rect(rc2, Color("#d3d0c8"))
		draw_rect(rc2, Color("#bdb9af"), false, 1.0)
		for k2 in [1, 2]:
			var rc3 := _cell_rect(lay, c, bot + k2)
			draw_rect(rc3, Color("#45484e"))
			var h2 := _hash(c, bot + k2)
			if k2 == 1:
				draw_rect(Rect2(rc3.position, Vector2(cell, cell * 0.06)), Color("#c3c0b8"))
				if posmod(c, 2) == 0:
					draw_rect(Rect2(rc3.position + Vector2(cell * 0.2, cell - 1.5), Vector2(cell * 0.6, 3)), Color(1, 1, 1, 0.75))
				if h2 % 9 == 0:
					_draw_car_side(rc3, h2, 1)
			else:
				draw_rect(Rect2(rc3.position + Vector2(0, cell * 0.94), Vector2(cell, cell * 0.06)), Color("#c3c0b8"))
				if h2 % 11 == 0:
					_draw_car_side(rc3, h2, -1)
	# entrée du parking (coupure dans le trottoir, flèches)
	for c in range(pl - 2, pl):
		var rc4 := _cell_rect(lay, c, bot)
		draw_rect(rc4, Color("#5b5f66"))
	# tapis devant l'entrée du magasin
	for p in world.cells:
		if world.cells[p] == "entree":
			var rc5 := _cell_rect(lay, lay.ox + p.x, lay.oy + p.y)
			var mat := Rect2(rc5.position + Vector2(cell * 0.12, 0), Vector2(cell * 0.76, cell * 0.42))
			draw_rect(mat, Color("#4a505e"))


## Petit parc vu de dessus : allées sablées, bassin, pelouse plus claire, arbres, bancs, massifs.
func _draw_park(a: Rect2, cell: float) -> void:
	draw_rect(a, Color("#8fcf7a"))
	var c := a.get_center()
	var path := Color("#e6d3a3")
	draw_line(Vector2(a.position.x, a.end.y - cell * 0.6), Vector2(c.x, c.y), path, cell * 0.45)
	draw_line(Vector2(c.x, c.y), Vector2(a.end.x, a.position.y + cell * 1.2), path, cell * 0.45)
	draw_line(Vector2(c.x, c.y), Vector2(c.x + cell * 0.5, a.end.y), path, cell * 0.45)
	draw_circle(c, cell * 0.6, path)
	draw_circle(c, cell * 0.28, Color("#7cc4f2"))  # fontaine
	draw_arc(c, cell * 0.28, 0, TAU, 20, Color("#5a6070"), 2.0)
	draw_set_transform(a.position + Vector2(a.size.x * 0.72, a.size.y * 0.68), 0.0, Vector2(1.0, 0.6))
	draw_circle(Vector2.ZERO, cell * 1.4, Color("#6fb6e6"))  # bassin
	draw_arc(Vector2.ZERO, cell * 1.4, 0, TAU, 32, Color("#4a8fc0"), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for k in 3:  # canards
		draw_circle(a.position + Vector2(a.size.x * (0.66 + 0.05 * k), a.size.y * (0.66 + 0.03 * (k % 2))), cell * 0.07, Color.WHITE)
	for b in [[0.25, 0.25], [0.55, 0.18], [0.20, 0.62]]:  # bancs
		var bp := a.position + Vector2(a.size.x * b[0], a.size.y * b[1])
		draw_rect(Rect2(bp, Vector2(cell * 0.6, cell * 0.16)), Color("#8a5a3c"))
		draw_rect(Rect2(bp, Vector2(cell * 0.6, cell * 0.16)), OUTL, false, 1.0)
	for f in [[0.40, 0.42], [0.85, 0.35]]:  # massifs de fleurs
		var fp := a.position + Vector2(a.size.x * f[0], a.size.y * f[1])
		draw_circle(fp, cell * 0.4, Color("#6a9a55"))
		for j in 7:
			draw_circle(fp + Vector2(cos(j * 0.9), sin(j * 0.9)) * cell * 0.22, cell * 0.06, [Color("#f4a6a0"), Color("#f6d27a"), Color("#c7b3e6")][j % 3])
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for _k in int(a.size.x * a.size.y / (cell * cell * 5.0)):
		var tp := a.position + Vector2(rng.randf() * a.size.x, rng.randf() * a.size.y)
		if tp.distance_to(c) < cell * 1.5 or (tp - (a.position + Vector2(a.size.x * 0.72, a.size.y * 0.68))).length() < cell * 1.8:
			continue
		_draw_tree(tp, cell, rng.randi_range(0, 99))


## Station-service vue de dessus : piste, auvent avec pompes, boutique, totem des prix, voitures.
func _draw_gas_station(a: Rect2, cell: float) -> void:
	draw_rect(a, Color("#7dbb6b"))
	var lot := Rect2(a.position + Vector2(cell * 0.5, cell * 0.8), Vector2(minf(a.size.x - cell, cell * 8.0), a.size.y - cell * 0.8))
	draw_rect(lot, Color("#6a6e75"))
	draw_rect(lot, Color("#c3c0b8"), false, 3.0)
	# boutique au fond
	var shop := Rect2(lot.position + Vector2(cell * 0.4, cell * 0.4), Vector2(lot.size.x * 0.55, cell * 1.6))
	_box(shop, Color("#e9edf2"), 3, true, 1.5)
	draw_rect(Rect2(shop.position + Vector2(0, shop.size.y - cell * 0.35), Vector2(shop.size.x, cell * 0.35)), Color("#2f7fe0"))
	var font := ThemeDB.fallback_font
	var fs := int(clampf(cell * 0.24, 8, 15))
	draw_string(font, Vector2(shop.position.x, shop.get_center().y), "BOUTIQUE", HORIZONTAL_ALIGNMENT_CENTER, shop.size.x, fs, Color("#2b2f38"))
	# îlots de pompes et auvent
	var canopy := Rect2(lot.position + Vector2(cell * 0.8, cell * 3.0), Vector2(lot.size.x - cell * 1.6, cell * 3.6))
	for i in 3:
		var px := canopy.position.x + canopy.size.x * (0.2 + 0.3 * i)
		for j in 2:
			var py := canopy.position.y + canopy.size.y * (0.3 + 0.4 * j)
			_box(Rect2(Vector2(px - cell * 0.15, py - cell * 0.3), Vector2(cell * 0.3, cell * 0.6)), Color("#d9dde3"), 2, true, 1.0)
			draw_rect(Rect2(Vector2(px - cell * 0.1, py - cell * 0.2), Vector2(cell * 0.2, cell * 0.14)), Color("#36b37e"))
			if (i + j) % 2 == 0:
				_draw_car(Rect2(Vector2(px + cell * 0.25, py - cell * 0.5), Vector2(cell, cell)), i * 5 + j * 3, j == 0)
	draw_rect(canopy, Color(1, 1, 1, 0.35))  # auvent translucide
	draw_rect(canopy, Color("#e5534b"), false, 4.0)
	# totem des prix
	var tot := Rect2(Vector2(lot.end.x - cell * 0.8, lot.end.y - cell * 1.6), Vector2(cell * 0.6, cell * 1.2))
	_box(tot, Color("#2b2f38"), 3, true, 1.0)
	for j in 3:
		draw_rect(Rect2(tot.position + Vector2(cell * 0.08, cell * (0.12 + 0.34 * j)), Vector2(cell * 0.44, cell * 0.22)), Color("#ffb347"))
	_draw_tree(Vector2(lot.end.x + cell * 0.9, lot.position.y + cell), cell, 4)


## Terrain de sport en plein air vu de dessus : terrain de foot synthétique, terrain de basket, grillage.
func _draw_sports(a: Rect2, cell: float) -> void:
	draw_rect(a, Color("#7dbb6b"))
	var w := minf(a.size.x - cell, cell * 8.0)
	var foot := Rect2(a.position + Vector2(cell * 0.5, cell * 0.6), Vector2(w, a.size.y * 0.52))
	draw_rect(foot, Color("#4fa35a"))
	for k in 6:  # bandes de tonte
		if k % 2 == 0:
			draw_rect(Rect2(foot.position + Vector2(foot.size.x * k / 6.0, 0), Vector2(foot.size.x / 6.0, foot.size.y)), Color("#58ad62"))
	var white := Color(1, 1, 1, 0.9)
	var inner := foot.grow(-cell * 0.3)
	draw_rect(inner, white, false, 2.0)
	draw_line(Vector2(inner.get_center().x, inner.position.y), Vector2(inner.get_center().x, inner.end.y), white, 2.0)
	draw_arc(inner.get_center(), cell * 0.8, 0, TAU, 28, white, 2.0)
	for side in [0, 1]:
		var gx := inner.position.x if side == 0 else inner.end.x - cell * 0.9
		draw_rect(Rect2(Vector2(gx, inner.get_center().y - cell * 0.9), Vector2(cell * 0.9, cell * 1.8)), white, false, 2.0)
		var bx := inner.position.x - cell * 0.18 if side == 0 else inner.end.x
		draw_rect(Rect2(Vector2(bx, inner.get_center().y - cell * 0.4), Vector2(cell * 0.18, cell * 0.8)), Color("#f2f2f2"))
	draw_rect(foot.grow(cell * 0.1), Color("#2b2f38"), false, 2.0)  # grillage
	# terrain de basket
	var bk := Rect2(Vector2(foot.position.x, foot.end.y + cell * 0.5), Vector2(w * 0.62, a.end.y - foot.end.y - cell * 0.9))
	draw_rect(bk, Color("#d9734a"))
	var bi := bk.grow(-cell * 0.2)
	draw_rect(bi, white, false, 2.0)
	draw_line(Vector2(bi.get_center().x, bi.position.y), Vector2(bi.get_center().x, bi.end.y), white, 2.0)
	draw_arc(bi.get_center(), cell * 0.4, 0, TAU, 20, white, 2.0)
	for side in [0, 1]:
		var kx := bi.position.x if side == 0 else bi.end.x - cell * 0.9
		draw_rect(Rect2(Vector2(kx, bi.get_center().y - cell * 0.5), Vector2(cell * 0.9, cell * 1.0)), Color("#2c6fbb"))
		draw_rect(Rect2(Vector2(kx, bi.get_center().y - cell * 0.5), Vector2(cell * 0.9, cell * 1.0)), white, false, 2.0)
	draw_rect(bk.grow(cell * 0.08), Color("#2b2f38"), false, 2.0)
	# quelques bancs et arbres
	for j in 3:
		draw_rect(Rect2(Vector2(bk.end.x + cell * 0.5, bk.position.y + cell * (0.4 + 0.8 * j)), Vector2(cell * 0.6, cell * 0.16)), Color("#8a5a3c"))
	_draw_tree(Vector2(bk.end.x + cell * 2.0, bk.position.y + cell * 0.8), cell, 2)
	_draw_tree(Vector2(bk.end.x + cell * 2.4, bk.end.y - cell * 0.6), cell, 5)


## Essai « rue » : le magasin est pris entre des immeubles vus de face (comme les rayons), qui donnent
## tous sur le même trottoir ; d'autres immeubles dépassent derrière le magasin ; devant, le parking puis la rue.
const FACADES := [Color("#efe3c8"), Color("#c9785b"), Color("#c9d9e8"), Color("#e3c99a"), Color("#d8d2c8"), Color("#e8b9b0"), Color("#b9cdb0")]
const SHOPS := [["BOULANGERIE", Color("#c0392b")], ["PHARMACIE", Color("#27ae60")], ["CAFÉ", Color("#8e5a2b")],
	["FLEURISTE", Color("#d35400")], ["LIBRAIRIE", Color("#2c6fbb")], ["PRESSING", Color("#7f4fa0")], ["TABAC", Color("#b03a2e")]]


func _draw_street_scene(lay: Dictionary, sr: Rect2i, c_min: int, c_max: int, r_min: int, r_max: int) -> void:
	var cell: float = lay.cell
	draw_rect(Rect2(Vector2.ZERO, size), Color("#cfe0ee"))  # ciel
	# immeubles derrière le magasin (plus loin : un peu passés)
	var x := c_min
	while x <= c_max:
		var h := _hash(x, 77)
		var w := 2 + h % 3
		var hh := 2 + (h / 3) % 3
		var r := Rect2(Vector2(lay.x0 + x * cell, lay.y0 + (sr.position.y - hh) * cell), Vector2(w * cell, hh * cell + cell * 0.5))
		_draw_facade(r, h, false, cell, 0.22)
		x += w
	# immeubles à gauche et à droite du magasin, posés sur le trottoir
	for side in [-1, 1]:
		x = sr.position.x - 1 if side < 0 else sr.end.x
		var k := 0
		while (side < 0 and x >= c_min - 4) or (side > 0 and x <= c_max + 4):
			var h2 := _hash(x * 3 + side, 41 + k)
			var w2 := 3 + h2 % 2
			var hh2 := 5 + (h2 / 5) % 4
			var x0 := x - w2 + 1 if side < 0 else x
			var r2 := Rect2(Vector2(lay.x0 + x0 * cell, lay.y0 + (sr.end.y - hh2) * cell), Vector2(w2 * cell, hh2 * cell))
			_draw_facade(r2, h2, true, cell, 0.0)
			x += w2 * side
			k += 1
	# le trottoir, le parking, la rue, le trottoir d'en face
	for r in range(sr.end.y, r_max + 1):
		for c in range(c_min, c_max + 1):
			var rc := _cell_rect(lay, c, r)
			var below := r - sr.end.y
			var h3 := _hash(c, r)
			if below == 0 or below >= 5:
				draw_rect(rc, Color("#d3d0c8"))
				draw_rect(rc, Color("#bdb9af"), false, 1.0)
				if below == 5 and posmod(c, 4) == 1:  # réverbère
					draw_rect(Rect2(rc.get_center() + Vector2(-1.5, -cell * 0.9), Vector2(3, cell * 0.9)), Color("#3a3f4b"))
					draw_circle(rc.get_center() + Vector2(0, -cell * 0.92), cell * 0.08, Color("#fff3c4"))
			elif below == 1:
				draw_rect(rc, Color("#5b5f66"))
				draw_line(rc.position, rc.position + Vector2(0, cell), Color(1, 1, 1, 0.8), 2.0)
				if h3 % 5 < 3 and c >= sr.position.x - 1 and c <= sr.end.x:
					_draw_car(rc, h3, true)
			elif below == 2:
				draw_rect(rc, Color("#5b5f66"))
			else:  # la rue
				draw_rect(rc, Color("#45484e"))
				if below == 3:
					draw_rect(Rect2(rc.position, Vector2(cell, cell * 0.06)), Color("#c3c0b8"))
					if posmod(c, 2) == 0:
						draw_rect(Rect2(rc.position + Vector2(cell * 0.2, cell - 1.5), Vector2(cell * 0.6, 3)), Color(1, 1, 1, 0.75))
					if h3 % 9 == 0:
						_draw_car_side(rc, h3, 1)
				elif h3 % 11 == 0:
					_draw_car_side(rc, h3, -1)
	# le parking s'arrête devant le magasin : ailleurs, le trottoir continue
	for c in range(c_min, c_max + 1):
		if c < sr.position.x - 1 or c > sr.end.x:
			for rr in [sr.end.y + 1, sr.end.y + 2]:
				var rc4 := _cell_rect(lay, c, rr)
				draw_rect(rc4, Color("#d3d0c8"))
				draw_rect(rc4, Color("#bdb9af"), false, 1.0)
				if rr == sr.end.y + 2 and posmod(c, 3) == 0:  # arbre d'alignement
					_draw_tree(rc4.get_center(), cell * 0.9, _hash(c, rr))


## Façade d'immeuble vue de face : murs, corniche, toit de zinc, fenêtres à volets, balcons ;
## au rez-de-chaussée (si `shop`), une boutique avec vitrine, porte, store rayé et enseigne.
func _draw_facade(r: Rect2, h: int, shop: bool, cell: float, fade: float) -> void:
	var wall: Color = FACADES[h % FACADES.size()]
	var roof := Color("#7d8a99")
	if fade > 0.0:
		wall = wall.lerp(Color("#cfe0ee"), fade)
		roof = roof.lerp(Color("#cfe0ee"), fade)
	var floors := int(round(r.size.y / cell))
	var cols := int(round(r.size.x / cell))
	# toit de zinc (trapèze) et cheminée
	var rt := cell * 0.45
	draw_colored_polygon(PackedVector2Array([r.position + Vector2(cell * 0.15, 0), r.position + Vector2(r.size.x - cell * 0.15, 0),
		r.position + Vector2(r.size.x, rt), r.position + Vector2(0, rt)]), roof)
	if h % 3 == 0:
		draw_rect(Rect2(r.position + Vector2(r.size.x * 0.7, -cell * 0.25), Vector2(cell * 0.22, cell * 0.3)), Color("#a0604a").lerp(Color("#cfe0ee"), fade))
	var body := Rect2(r.position + Vector2(0, rt), Vector2(r.size.x, r.size.y - rt))
	draw_rect(body, wall)
	draw_rect(Rect2(body.position, Vector2(body.size.x, cell * 0.08)), wall.darkened(0.18))  # corniche
	var glass := Color("#a9cfe6").lerp(Color("#cfe0ee"), fade)
	var shutter: Color = [Color("#4f7c5a"), Color("#3f6ea8"), Color("#8a5a3c"), Color("#5a6070")][(h / 7) % 4]
	var top_floor := 1 if shop else 0
	for f in range(top_floor, floors):
		var fy := r.end.y - (f + 1) * cell
		if fy < body.position.y + cell * 0.10:
			continue
		for ccol in cols:
			var wr := Rect2(Vector2(r.position.x + ccol * cell + cell * 0.30, fy + cell * 0.22), Vector2(cell * 0.40, cell * 0.55))
			draw_rect(wr.grow(1.5), Color.WHITE.lerp(Color("#cfe0ee"), fade))
			draw_rect(wr, glass)
			draw_line(wr.position + Vector2(wr.size.x / 2.0, 0), wr.position + Vector2(wr.size.x / 2.0, wr.size.y), Color.WHITE, 1.0)
			if (h + f) % 2 == 0 and fade == 0.0:  # volets
				draw_rect(Rect2(wr.position - Vector2(cell * 0.11, 0), Vector2(cell * 0.09, wr.size.y)), shutter)
				draw_rect(Rect2(wr.position + Vector2(wr.size.x + cell * 0.02, 0), Vector2(cell * 0.09, wr.size.y)), shutter)
			if f == 2 and fade == 0.0:  # balcon filant
				draw_line(Vector2(wr.position.x - cell * 0.12, wr.end.y), Vector2(wr.end.x + cell * 0.12, wr.end.y), Color("#2b2f38"), 2.0)
				for j in 5:
					var bx := wr.position.x - cell * 0.10 + j * (wr.size.x + cell * 0.2) / 4.0
					draw_line(Vector2(bx, wr.end.y), Vector2(bx, wr.end.y - cell * 0.14), Color("#2b2f38"), 1.0)
	if shop:
		var gy := r.end.y - cell
		var sh: Array = SHOPS[(h / 3) % SHOPS.size()]
		var sc: Color = sh[1]
		draw_rect(Rect2(r.position.x, gy, r.size.x, cell), wall.darkened(0.06))
		# vitrine et porte
		draw_rect(Rect2(r.position.x + cell * 0.15, gy + cell * 0.38, r.size.x - cell * 0.75, cell * 0.55), Color("#bfdcee"))
		draw_rect(Rect2(r.position.x + cell * 0.15, gy + cell * 0.38, r.size.x - cell * 0.75, cell * 0.55), sc.darkened(0.3), false, 2.0)
		draw_rect(Rect2(r.end.x - cell * 0.50, gy + cell * 0.30, cell * 0.36, cell * 0.70), sc.darkened(0.35))
		# store rayé
		var aw := Rect2(r.position.x + cell * 0.08, gy + cell * 0.18, r.size.x - cell * 0.16, cell * 0.16)
		var n := int(aw.size.x / (cell * 0.18))
		for j in n:
			draw_rect(Rect2(aw.position.x + j * aw.size.x / n, aw.position.y, aw.size.x / n, aw.size.y), sc if j % 2 == 0 else Color.WHITE)
		draw_rect(aw, OUTL, false, 1.0)
		# enseigne
		var font := ThemeDB.fallback_font
		var fs := int(clampf(cell * 0.17, 7, 14))
		var sign := Rect2(r.position.x + cell * 0.2, gy - cell * 0.05, r.size.x - cell * 0.4, cell * 0.22)
		draw_rect(sign, sc)
		draw_string(font, Vector2(sign.position.x, sign.get_center().y + fs * 0.36), String(sh[0]), HORIZONTAL_ALIGNMENT_CENTER, sign.size.x, fs, Color.WHITE)
	draw_rect(r, OUTL.lerp(Color("#cfe0ee"), fade), false, 1.2)


## Immeubles voisins vus du ciel : toits par îlots (couleurs, bords, parapets), quelques
## climatiseurs, lucarnes et réservoirs. Une ruelle sépare les îlots du magasin.
const ROOFS := [Color("#b9b2a6"), Color("#a8a29a"), Color("#c7bfb1"), Color("#9e9a94"), Color("#b5a48f"), Color("#8f99a3"), Color("#a3907e")]


func _block(c: int, r: int, sr: Rect2i) -> Vector2i:
	# îlots de 4 × 3 cases, comptés à partir du magasin (ruelle d'une case tout autour du magasin)
	return Vector2i(floori(float(c - sr.position.x + 1) / 4.0), floori(float(r - sr.position.y + 1) / 3.0))


func _draw_roof(rc: Rect2, c: int, r: int, sr: Rect2i) -> void:
	var s := rc.size.x
	var dx: int = maxi(sr.position.x - c, c - (sr.end.x - 1))
	var dy: int = maxi(sr.position.y - r, r - (sr.end.y - 1))
	if maxi(dx, dy) == 1:  # ruelle pavée autour du magasin
		draw_rect(rc, Color("#8d8a84"))
		draw_rect(rc, Color("#7f7c76"), false, 1.0)
		return
	var b := _block(c, r, sr)
	var bh := _hash(b.x * 7 + 3, b.y * 13 + 5)
	var roof: Color = ROOFS[bh % ROOFS.size()]
	draw_rect(rc, roof)
	var lw := maxf(2.0, s * 0.06)
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nb: Vector2i = Vector2i(c, r) + d
		var same: bool = _block(nb.x, nb.y, sr) == b
		var ndx: int = maxi(sr.position.x - nb.x, nb.x - (sr.end.x - 1))
		var ndy: int = maxi(sr.position.y - nb.y, nb.y - (sr.end.y - 1))
		if maxi(ndx, ndy) <= 1 or nb.y >= sr.end.y:
			same = false
		if same:
			continue
		var a: Vector2
		var e: Vector2
		if d.x != 0:
			var xx := rc.end.x if d.x > 0 else rc.position.x
			a = Vector2(xx, rc.position.y)
			e = Vector2(xx, rc.end.y)
		else:
			var yy := rc.end.y if d.y > 0 else rc.position.y
			a = Vector2(rc.position.x, yy)
			e = Vector2(rc.end.x, yy)
		var inward := -Vector2(d) * lw * 0.5
		draw_line(a + inward, e + inward, roof.lightened(0.18), lw)  # parapet
		draw_line(a, e, OUTL, 1.5)
		if d == Vector2i(0, 1) or d == Vector2i(1, 0):  # ombre portée vers le bas et la droite
			draw_line(a + Vector2(d) * lw, e + Vector2(d) * lw, Color(0, 0, 0, 0.25), lw * 1.5)
	var h := _hash(c, r)
	var ctr := rc.get_center()
	if h % 7 == 0:  # climatiseur
		_box(Rect2(ctr - Vector2(s * 0.18, s * 0.14), Vector2(s * 0.36, s * 0.28)), Color("#d7dade"), 2, true, 1.0)
		draw_circle(ctr, s * 0.09, Color("#8a8f99"))
		draw_line(ctr - Vector2(s * 0.08, 0), ctr + Vector2(s * 0.08, 0), Color("#5d636d"), 1.5)
	elif h % 11 == 1:  # lucarne
		_box(Rect2(ctr - Vector2(s * 0.20, s * 0.13), Vector2(s * 0.40, s * 0.26)), Color("#a9cfe6"), 1, true, 1.0)
		draw_line(ctr - Vector2(s * 0.12, s * 0.06), ctr + Vector2(s * 0.02, -s * 0.10), Color(1, 1, 1, 0.6), 1.5)
	elif h % 13 == 2:  # réservoir
		draw_circle(ctr, s * 0.20, Color("#8f7d6a"))
		draw_arc(ctr, s * 0.20, 0, TAU, 20, OUTL, 1.2)
		draw_arc(ctr, s * 0.12, 0, TAU, 16, Color("#6d5d4d"), 1.2)


## Voiture qui roule dans la rue, vue de dessus (vers la droite si dir > 0).
func _draw_car_side(rc: Rect2, h: int, dir: int) -> void:
	var s := rc.size.x
	var col: Color = [Color("#d94f4f"), Color("#4a90d9"), Color("#f2f2f2"), Color("#2d3445"), Color("#f2b134"), Color("#5cb85c")][(h / 5) % 6]
	var body := Rect2(rc.position + Vector2(s * 0.06, s * 0.22), Vector2(s * 0.88, s * 0.56))
	draw_rect(Rect2(body.position + Vector2(3, 3), body.size), Color(0, 0, 0, 0.25))
	_box(body, col, s * 0.12, true, 1.0)
	var wx := body.position.x + (s * 0.52 if dir > 0 else s * 0.16)
	_box(Rect2(wx, body.position.y + s * 0.06, s * 0.14, body.size.y - s * 0.12), Color("#2a3140"), s * 0.04, false)
	_box(Rect2(body.position.x + s * 0.34, body.position.y + s * 0.08, s * 0.16, body.size.y - s * 0.16), col.darkened(0.12), s * 0.04, false)


## Voiture garée, vue de dessus (nez vers le magasin si `up`).
func _draw_car(rc: Rect2, h: int, up: bool) -> void:
	var s := rc.size.x
	var col: Color = [Color("#d94f4f"), Color("#4a90d9"), Color("#f2f2f2"), Color("#2d3445"), Color("#f2b134"), Color("#5cb85c"), Color("#9aa2b0")][(h / 7) % 7]
	var body := Rect2(rc.position + Vector2(s * 0.22, s * 0.08), Vector2(s * 0.56, s * 0.84))
	draw_rect(Rect2(body.position + Vector2(3, 3), body.size), Color(0, 0, 0, 0.25))
	_box(body, col, s * 0.12, true, 1.0)
	var wy := body.position.y + (s * 0.18 if up else s * 0.52)
	_box(Rect2(body.position.x + s * 0.06, wy, body.size.x - s * 0.12, s * 0.14), Color("#2a3140"), s * 0.04, false)
	_box(Rect2(body.position.x + s * 0.08, body.position.y + s * 0.36, body.size.x - s * 0.16, s * 0.14), col.darkened(0.12), s * 0.04, false)


## Murs extérieurs, fins, qui suivent le plan : un segment sur chaque bord entre l'intérieur et le
## reste ; face à une entrée, des portes vitrées à la place du mur, et l'enseigne dehors.
func _draw_store_shell(lay: Dictionary) -> void:
	var cell: float = lay.cell
	var t := maxf(5.0, cell * 0.16)
	var wall := Color("#868b95")
	var font := ThemeDB.fallback_font
	var signs: Array = []
	var segs: Array = []  # [début, fin, porte ?]
	for p in world.cells:
		if not _interior(p):
			continue
		var rc := _cell_rect(lay, lay.ox + p.x, lay.oy + p.y)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if _interior(q):
				continue
			if world.store and d.y > 0 and q.y == world.sidewalk_y - 1:  # le mur du bas est dessiné en façade
				continue
			var a: Vector2
			var b: Vector2
			if d.x != 0:
				var x := rc.end.x if d.x > 0 else rc.position.x
				a = Vector2(x, rc.position.y)
				b = Vector2(x, rc.end.y)
			else:
				var y := rc.end.y if d.y > 0 else rc.position.y
				a = Vector2(rc.position.x, y)
				b = Vector2(rc.end.x, y)
			var door: bool = world.cells.get(q, "") == "entree" or world.cells.get(q, "") == "secours"
			segs.append([a, b, door, Vector2(d), world.cells.get(q, "")])
			if door:
				signs.append([_cell_rect(lay, lay.ox + q.x, lay.oy + q.y), Vector2(d)])
	for sg in segs:  # contour sombre, puis le mur (les coins se recouvrent proprement)
		var dir: Vector2 = (sg[1] - sg[0]).normalized()
		if not sg[2]:
			draw_line(sg[0] - dir * t / 2.0, sg[1] + dir * t / 2.0, OUTL, t + 2.0)
	for sg in segs:
		var dir2: Vector2 = (sg[1] - sg[0]).normalized()
		if sg[2] and sg[4] == "secours":
			_draw_evac_exit(sg[0], sg[1], sg[3], t, cell)
		elif sg[2]:
			draw_line(sg[0], sg[1], OUTL, t * 0.7 + 2.0)
			draw_line(sg[0], sg[1], Color("#a6d8f2"), t * 0.7)
			var mid: Vector2 = (sg[0] + sg[1]) / 2.0
			var nrm := Vector2(-dir2.y, dir2.x) * t * 0.4
			draw_line(mid - nrm, mid + nrm, OUTL, 1.0)
		else:
			draw_line(sg[0] - dir2 * t / 2.0, sg[1] + dir2 * t / 2.0, wall, t)
	for sg in segs:  # arête claire du côté du magasin (le dessus du mur)
		if sg[2]:
			continue
		var dir3: Vector2 = (sg[1] - sg[0]).normalized()
		var inn: Vector2 = -(sg[3] as Vector2) * t * 0.30
		draw_line(sg[0] + inn - dir3 * t * 0.2, sg[1] + inn + dir3 * t * 0.2, Color("#b3b8c1"), maxf(1.0, t * 0.22))
	for sn in []:  # (enseigne dehors : plus affichée, la vue reste dans le magasin)
		var rc3: Rect2 = sn[0]
		var out: Vector2 = sn[1]
		var fs := int(clampf(cell * 0.20, 9, 15))
		var ctr := rc3.get_center() + out * cell * 0.25
		var sign := Rect2(ctr - Vector2(cell * 0.75, cell * 0.17), Vector2(cell * 1.5, cell * 0.34))
		_box(sign, Color("#2f6fd1"), 4, true, 1.0)
		draw_string(font, Vector2(sign.position.x, sign.get_center().y + fs * 0.36), "ENTRÉE", HORIZONTAL_ALIGNMENT_CENTER, sign.size.x, fs, Color.WHITE)


func _same(p: Vector2i, kind: String) -> bool:
	return world.cells.get(p, "") == kind


## Bande jaune au sol : le robot ne la franchit pas (regarder() y voit un mur), les clients si.
## Elle borde la zone du robot : on la dessine du côté de la case d'allée (« . ») voisine.
func _draw_limit(rc: Rect2, p: Vector2i) -> void:
	var s := rc.size.x
	var side := Vector2i.ZERO
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if world.cells.get(p + d, "") == "couloir":
			side = d
	if side == Vector2i.ZERO:
		side = Vector2i(1, 0)
	var bw := s * 0.14
	var band: Rect2
	if side.x != 0:
		band = Rect2(rc.position.x + (s - bw - 1.0 if side.x > 0 else 1.0), rc.position.y, bw, s)
	else:
		band = Rect2(rc.position.x, rc.position.y + (s - bw - 1.0 if side.y > 0 else 1.0), s, bw)
	draw_rect(band, Color("#ffd34d"))
	var k := 0.0
	while k + bw <= s + 0.5:  # hachures
		if side.x != 0:
			draw_line(band.position + Vector2(0, k), band.position + Vector2(bw, k + bw), Color(0.15, 0.15, 0.18, 0.8), 2.0)
		else:
			draw_line(band.position + Vector2(k, bw), band.position + Vector2(k + bw, 0), Color(0.15, 0.15, 0.18, 0.8), 2.0)
		k += s * 0.16
	draw_rect(band, Color(0.55, 0.45, 0.10), false, 1.0)


func _touches_walk(p: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if world.walkable(p.x + d.x, p.y + d.y):
			return true
	return false


## Mur du magasin le long d'une allée (pas de produits de ce côté) : muret clair, bande bleue, plinthe.
func _draw_store_wall(rc: Rect2, p: Vector2i) -> void:
	var s := rc.size.x
	var x := rc.position.x
	var y := rc.position.y
	draw_rect(Rect2(x, y + s * 0.04, s, s * 0.92), Color("#d5dae3"))
	draw_rect(Rect2(x, y + s * 0.04, s, s * 0.14), Color("#eef0f4"))
	draw_rect(Rect2(x, y + s * 0.42, s, s * 0.12), Color("#2f6fd1"))
	draw_rect(Rect2(x, y + s * 0.82, s, s * 0.14), Color("#9aa2b0"))
	for yy in [s * 0.04, s * 0.18, s * 0.96]:
		draw_line(Vector2(x, y + yy), Vector2(x + s, y + yy), OUTL, 1.2)
	for d in [-1, 1]:
		if not _same(p + Vector2i(d, 0), "mur") or not (world.walkable(p.x + d, p.y - 1) or world.walkable(p.x + d, p.y + 1)):
			var xx := x if d < 0 else x + s
			draw_line(Vector2(xx, y + s * 0.04), Vector2(xx, y + s * 0.96), OUTL, 1.4)


## Bout d'allée fermé : une palette de cartons en promotion (le robot ne passe pas).
func _draw_endcap(rc: Rect2, p: Vector2i) -> void:
	var s := rc.size.x
	var x := rc.position.x
	var y := rc.position.y
	draw_rect(Rect2(x + s * 0.06, y + s * 0.86, s * 0.92, s * 0.10), Color(0, 0, 0, 0.18))
	_box(Rect2(x + s * 0.06, y + s * 0.80, s * 0.88, s * 0.10), Color("#c8a26a"), 1, true, 1.0)  # palette
	for k in 3:
		draw_rect(Rect2(x + s * (0.12 + 0.29 * k), y + s * 0.86, s * 0.12, s * 0.04), Color("#7a5c33"))
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash(p.x + 7, p.y + 3)
	var col: Color = PROD[rng.randi_range(0, PROD.size() - 1)]
	for row in 3:
		var n := 3 if row < 2 else 2
		var bw := s * 0.86 / 3.0
		var ox := x + s * 0.07 + (bw * 0.5 if row == 2 else 0.0)
		for k in n:
			var r := Rect2(ox + k * bw, y + s * (0.80 - 0.19 * (row + 1)), bw - 2, s * 0.19 - 2)
			_box(r, Color("#d9b77e"), 1.5, true, 1.0)
			draw_rect(Rect2(r.position.x + 2, r.position.y + r.size.y * 0.35, r.size.x - 4, r.size.y * 0.30), col)
	# panneau PROMO
	var sign := Rect2(x + s * 0.18, y + s * 0.04, s * 0.64, s * 0.17)
	draw_line(Vector2(x + s * 0.5, sign.end.y), Vector2(x + s * 0.5, y + s * 0.24), OUTL, 1.5)
	_box(sign, Color("#e23b3b"), 3, true, 1.0)
	var font := ThemeDB.fallback_font
	var fs := int(clampf(s * 0.13, 7, 14))
	draw_string(font, Vector2(sign.position.x, sign.get_center().y + fs * 0.36), "PROMO", HORIZONTAL_ALIGNMENT_CENTER, sign.size.x, fs, Color.WHITE)


## Cloison grise (bout d'allée, dos d'un autre rayon).
func _draw_partition(rc: Rect2, p: Vector2i) -> void:
	var s := rc.size.x
	draw_rect(Rect2(rc.position + Vector2(0, s * 0.10), Vector2(s, s * 0.90)), Color("#8a93a3"))
	draw_rect(Rect2(rc.position + Vector2(0, s * 0.82), Vector2(s, s * 0.18)), Color("#6c7482"))
	draw_rect(Rect2(rc.position, Vector2(s, s * 0.12)), Color("#c3c9d4"))
	draw_line(rc.position + Vector2(0, s * 0.12), rc.position + Vector2(s, s * 0.12), OUTL, 1.0)
	if not _same(p + Vector2i(-1, 0), "mur"):
		draw_line(rc.position, rc.position + Vector2(0, s), OUTL, 1.2)
	if not _same(p + Vector2i(1, 0), "mur"):
		draw_line(rc.position + Vector2(s, 0), rc.end, OUTL, 1.2)


## Petites marques qui évoquent un texte ou une étiquette sur un produit.
func _labels(r: Rect2, col: Color, rng: RandomNumberGenerator) -> void:
	if r.size.x < 4.0 or r.size.y < 6.0:
		return
	var light := col.get_luminance() > 0.55
	var ink := Color("#3a3f4b") if light else Color.WHITE
	if rng.randf() < 0.7:
		var by := r.position.y + r.size.y * rng.randf_range(0.35, 0.55)
		draw_rect(Rect2(r.position.x + r.size.x * 0.12, by, r.size.x * 0.76, r.size.y * 0.20), Color(Color("#2f6fd1") if light else Color.WHITE, 0.75))
	var ly := r.position.y + r.size.y * 0.22
	draw_line(Vector2(r.position.x + r.size.x * 0.2, ly), Vector2(r.position.x + r.size.x * rng.randf_range(0.5, 0.8), ly), Color(ink, 0.8), maxf(1.0, r.size.y * 0.05))


const FONT_SANS := preload("res://fonts/DejaVuSans.ttf")
const FONT_SANS_B := preload("res://fonts/DejaVuSans-Bold.ttf")


func _font(bold := false) -> Font:
	return FONT_SANS_B if bold else FONT_SANS


## Rayons : nom, couleur du bandeau, formes de produits qu'on y trouve.
const SHELF_CATS := [
	["Épicerie", Color("#e85d4a"), ["box", "box", "jar", "pack", "small", "can"]],
	["Boissons", Color("#2f6fd1"), ["bottle", "bottle", "can", "pack6", "bottle"]],
	["Petit-déjeuner", Color("#f2a33a"), ["cereal", "cereal", "jar", "box", "small"]],
	["Hygiène", Color("#3fb6b0"), ["flacon", "flacon", "box", "small", "tall"]],
	["Conserves", Color("#7a5230"), ["can", "can", "can", "jar"]],
	["Biscuits", Color("#d94f8a"), ["pack", "box", "pack", "small", "cereal"]],
	["Pâtes & riz", Color("#5cb85c"), ["pack", "box", "tall", "pack"]],
]


## Tronçons d'un meuble de rayon : [première case du meuble, nombre de cases, nombre de tronçons].
func _shelf_run(p: Vector2i) -> Array:
	var st := p
	while _same(st + Vector2i(-1, 0), "rayon"):
		st += Vector2i(-1, 0)
	var n := 0
	while _same(st + Vector2i(n, 0), "rayon"):
		n += 1
	return [st, n, maxi(1, int(round(n / 4.5)))]


## Rayon (catégorie) de la case p : le meuble est coupé en tronçons de 4 ou 5 cases.
func _shelf_cat(p: Vector2i) -> int:
	var run := _shelf_run(p)
	var st: Vector2i = run[0]
	var g := int(float(p.x - st.x) * run[2] / run[1])
	return (_hash(st.x + 3 * g, st.y) + g) % SHELF_CATS.size()


## Rayon vu de face : dessus clair, bandeau de couleur du rayon (son nom est écrit après coup : 
## _draw_shelf_signs), fond ombré, deux planches avec leurs produits et leurs étiquettes de prix.
func _draw_rayon(rc: Rect2, p: Vector2i) -> void:
	var s := rc.size.x
	var x := rc.position.x
	var y := rc.position.y
	var left_end := not _same(p + Vector2i(-1, 0), "rayon")
	var right_end := not _same(p + Vector2i(1, 0), "rayon")
	var x0 := x + (2.0 if left_end else 0.0)
	var x1 := x + s - (2.0 if right_end else 0.0)
	var w := x1 - x0
	var cat: Array = SHELF_CATS[_shelf_cat(p)]
	draw_rect(Rect2(x0 + 3, y + s * 0.90, w, s * 0.12), Color(0, 0, 0, 0.16))
	var top := y + s * 0.03
	var face_t := top + s * 0.08
	var head_b := face_t + s * 0.09
	var bot := y + s * 0.97
	draw_rect(Rect2(x0, top, w, face_t - top), Color("#f3f4f7"))
	draw_rect(Rect2(x0, face_t, w, head_b - face_t), cat[1])  # bandeau du rayon
	draw_rect(Rect2(x0, head_b - s * 0.015, w, s * 0.015), (cat[1] as Color).darkened(0.25))
	draw_rect(Rect2(x0, head_b, w, bot - head_b), Color("#d4d8e0"))
	var ux0 := x0 + (s * 0.05 if left_end else 0.0)
	var ux1 := x1 - (s * 0.05 if right_end else 0.0)
	var usable := bot - s * 0.14 - head_b  # (sous la dernière planche : son bandeau de prix, puis la plinthe)
	var lev_h := usable / 2.0
	var rng := RandomNumberGenerator.new()
	for L in 2:  # fond, ombré sous chaque planche
		var lt := head_b + L * lev_h + (s * 0.08 if L == 1 else 0.0)
		_vgrad(Rect2(ux0, lt, ux1 - ux0, head_b + (L + 1) * lev_h - lt), Color("#a9b1be"), Color("#cfd5de"))
	for L in 2:
		rng.seed = _hash(p.x * 5 + L, p.y * 11 + 7)
		var shelf_y := head_b + (L + 1) * lev_h
		var hmax := lev_h - s * 0.10
		var cx := ux0 + 1.0
		var xe := ux1 - 1.0
		var shapes: Array = cat[2]
		while cx < xe - s * 0.08:
			var col: Color = PROD[rng.randi_range(0, PROD.size() - 1)]
			var shape: String = shapes[rng.randi_range(0, shapes.size() - 1)]
			var pw: float = s * {"box": 0.15, "tall": 0.11, "jar": 0.14, "can": 0.11, "pack": 0.28, "small": 0.09, "bottle": 0.10, "pack6": 0.30, "cereal": 0.17, "flacon": 0.12}[shape]
			var ph: float = hmax * {"box": 0.9, "tall": 1.0, "jar": 0.62, "can": 0.55, "pack": 0.7, "small": 0.45, "bottle": 0.98, "pack6": 0.6, "cereal": 1.0, "flacon": 0.92}[shape]
			var fam_w := minf(s * [0.55, 0.7, 0.9][rng.randi_range(0, 2)], xe - cx)
			var n := int(fam_w / pw)
			if n < 1:
				pw = xe - cx
				n = 1
				if pw < s * 0.07:
					break
			for k in n:
				_product(Rect2(cx + k * pw + 0.6, shelf_y - ph, pw - 1.2, ph), shape, col, rng)
			cx += n * pw + 3.0
		# planche et bandeau de prix jaune
		draw_rect(Rect2(ux0, shelf_y, ux1 - ux0, s * 0.035), Color("#eef0f4"))
		var band := shelf_y + s * 0.035
		draw_rect(Rect2(ux0, band, ux1 - ux0, s * 0.045), Color("#ffd34d"))
		var lx := ux0 + s * 0.06
		while lx < ux1 - s * 0.18:
			draw_rect(Rect2(lx, band + 0.5, s * 0.15, s * 0.035), Color.WHITE)
			draw_line(Vector2(lx + s * 0.02, band + s * 0.018), Vector2(lx + s * 0.09, band + s * 0.018), Color("#3a3f4b"), maxf(0.8, s * 0.008))
			if rng.randf() < 0.18:
				draw_rect(Rect2(lx + s * 0.16, band + 0.5, s * 0.11, s * 0.035), Color("#e23b3b"))
			lx += s * 0.42
	draw_rect(Rect2(x0, bot - s * 0.06, w, s * 0.06), Color("#9aa2b0"))  # plinthe
	if left_end:  # montants aux bouts du meuble
		draw_rect(Rect2(x0, head_b, s * 0.05, bot - head_b - s * 0.06), Color("#b4bbc7"))
	if right_end:
		draw_rect(Rect2(x1 - s * 0.05, head_b, s * 0.05, bot - head_b - s * 0.06), Color("#b4bbc7"))
	# contours : haut et bas sur toute la longueur, côtés seulement aux bouts du meuble
	for yy in [top, face_t, bot]:
		draw_line(Vector2(x0, yy), Vector2(x1, yy), OUTL, 1.2)
	if left_end:
		draw_line(Vector2(x0, top), Vector2(x0, bot), OUTL, 1.4)
	if right_end:
		draw_line(Vector2(x1, top), Vector2(x1, bot), OUTL, 1.4)


## Un produit sur une étagère, posé sur le bas du rectangle pr.
func _product(pr: Rect2, shape: String, col: Color, rng: RandomNumberGenerator) -> void:
	var ph := pr.size.y
	var pw := pr.size.x
	var gloss := Color(1, 1, 1, 0.38)
	match shape:
		"bottle":
			_box(Rect2(pr.position.x + pw * 0.32, pr.position.y + ph * 0.04, pw * 0.36, ph * 0.22), col.lightened(0.15), 1, true, 0.6)
			draw_rect(Rect2(pr.position.x + pw * 0.30, pr.position.y, pw * 0.40, ph * 0.07), col.darkened(0.35))  # bouchon
			_box(Rect2(pr.position.x, pr.position.y + ph * 0.22, pw, ph * 0.78), col, pw * 0.35, true, 0.6)
			draw_rect(Rect2(pr.position.x + pw * 0.12, pr.position.y + ph * 0.45, pw * 0.76, ph * 0.22), Color(1, 1, 1, 0.75))
			draw_line(Vector2(pr.position.x + pw * 0.25, pr.position.y + ph * 0.30), Vector2(pr.position.x + pw * 0.25, pr.end.y - ph * 0.08), gloss, maxf(0.8, pw * 0.10))
		"flacon":
			_box(Rect2(pr.position.x + pw * 0.28, pr.position.y, pw * 0.44, ph * 0.16), col.darkened(0.3), 1, true, 0.6)
			_box(Rect2(pr.position.x, pr.position.y + ph * 0.14, pw, ph * 0.86), col, pw * 0.25, true, 0.6)
			_box(Rect2(pr.position.x + pw * 0.15, pr.position.y + ph * 0.40, pw * 0.70, ph * 0.30), Color(1, 1, 1, 0.8), pw * 0.1, false)
			draw_line(Vector2(pr.position.x + pw * 0.22, pr.position.y + ph * 0.22), Vector2(pr.position.x + pw * 0.22, pr.end.y - ph * 0.1), gloss, maxf(0.8, pw * 0.10))
		"jar", "can":
			_box(pr, col, 2.5, true, 0.6)
			draw_rect(Rect2(pr.position.x, pr.position.y, pw, ph * 0.18), Color("#d9dde3") if shape == "can" else Color("#e8e2d0"))
			_labels(Rect2(pr.position.x, pr.position.y + ph * 0.25, pw, ph * 0.7), col, rng)
			draw_line(Vector2(pr.position.x + pw * 0.22, pr.position.y + ph * 0.24), Vector2(pr.position.x + pw * 0.22, pr.end.y - ph * 0.1), gloss, maxf(0.8, pw * 0.10))
		"pack6":  # pack de canettes sous film
			_box(pr, col, 2.0, true, 0.6)
			for k in range(1, 3):
				draw_line(Vector2(pr.position.x + pw * k / 3.0, pr.position.y + 1), Vector2(pr.position.x + pw * k / 3.0, pr.end.y - 1), col.darkened(0.25), 0.8)
			draw_rect(Rect2(pr.position.x, pr.position.y + ph * 0.40, pw, ph * 0.22), Color(1, 1, 1, 0.65))
			draw_rect(Rect2(pr.position.x + pw * 0.35, pr.position.y - ph * 0.08, pw * 0.30, ph * 0.10), Color(1, 1, 1, 0.55))  # poignée
			draw_rect(Rect2(pr.position.x + 1, pr.position.y + 1, pw - 2, ph * 0.12), Color(1, 1, 1, 0.25))
		"cereal":  # grande boîte : un bol sur la face
			_box(pr, col, 1.5, true, 0.6)
			draw_rect(Rect2(pr.position.x + pw * 0.1, pr.position.y + ph * 0.08, pw * 0.8, ph * 0.16), Color(1, 1, 1, 0.8))
			if pw > 4.0:
				draw_circle(Vector2(pr.get_center().x, pr.position.y + ph * 0.60), pw * 0.28, Color(1, 1, 1, 0.85))
				draw_circle(Vector2(pr.get_center().x, pr.position.y + ph * 0.56), pw * 0.20, Color("#f2c84b"))
		_:
			_box(pr, col, 1.5, true, 0.6)
			_labels(pr, col, rng)


## Le nom de chaque rayon, en blanc sur son bandeau de couleur (au milieu de son tronçon).
func _draw_shelf_signs(lay: Dictionary) -> void:
	var cell: float = lay.cell
	var font := _font(true)
	var fs := int(clampf(cell * 0.075, 5, 20))
	if cell * 0.075 < 6.0:  # trop petit pour être lu
		return
	for p in world.cells:
		if world.cells[p] != "rayon" or _same(p + Vector2i(-1, 0), "rayon"):
			continue
		var run := _shelf_run(p)
		var n: int = run[1]
		var groups: int = run[2]
		var k0 := 0
		for g in groups:
			var k1 := k0
			while k1 < n and int(float(k1) * groups / n) == g:
				k1 += 1
			var q: Vector2i = p + Vector2i(k0, 0)
			var rc := _cell_rect(lay, lay.ox + q.x, lay.oy + q.y)
			var band := Rect2(Vector2(rc.position.x, rc.position.y + cell * 0.11), Vector2((k1 - k0) * cell, cell * 0.09))
			var cat: Array = SHELF_CATS[_shelf_cat(q)]
			draw_string(font, Vector2(band.position.x, band.get_center().y + fs * 0.36), (cat[0] as String).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, band.size.x, fs, Color.WHITE)
			if g > 0:
				draw_line(band.position, band.position + Vector2(0, band.size.y), Color(1, 1, 1, 0.6), 1.0)
			k0 = k1


## Dégradé vertical dans un rectangle.
func _vgrad(r: Rect2, top: Color, bot: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bot, bot]))


## Meuble réfrigéré vu de face : caisson clair, mince bandeau bleu en haut (le nom du rayon est écrit
## après coup, sur toute la longueur : _draw_fridge_signs), une porte vitrée par case, produits frais
## sur trois clayettes, derrière une vitre embuée (voile laiteux plus dense en bas, nappes de buée,
## gouttes) avec ses reflets en biais ; bandeau bleu en bas.
func _draw_fridge(rc: Rect2, p: Vector2i) -> void:
	var s := rc.size.x
	var x := rc.position.x
	var fy := rc.position.y + s * 0.05
	var fh := s * 0.92
	draw_rect(Rect2(x, fy, s, fh), Color("#dfe6ee"))
	draw_rect(Rect2(x, fy + s * 0.03, s, s * 0.10), Color("#2f6fd1"))
	var door := Rect2(x + 3, fy + s * 0.16, s - 6, fh - s * 0.27)
	_box(door, Color("#eef6fc"), 2, false)
	draw_rect(door, Color("#8fa7bd"), false, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash(p.x, p.y + 101)
	var lh := door.size.y / 3.0
	for L in 3:
		var sy := door.position.y + (L + 1) * lh
		_fridge_items(Rect2(door.position.x + s * 0.03, sy - lh * 0.82, door.size.x - s * 0.06, lh * 0.80), s, rng)
		draw_rect(Rect2(door.position.x + 1, sy - 2, door.size.x - 2, 2.5), Color("#b8c6d4"))
	# buée : voile laiteux, plus dense en bas, nappes accrochées à la vitre, quelques gouttes
	_vgrad(door, Color(0.82, 0.91, 0.97, 0.12), Color(0.90, 0.95, 0.99, 0.36))
	var drng := RandomNumberGenerator.new()
	drng.seed = _hash(p.x + 17, p.y + 3)
	for k in 3:
		var bw := door.size.x * drng.randf_range(0.6, 0.95)
		var bc := Vector2(drng.randf_range(door.position.x + bw * 0.3, door.end.x - bw * 0.3), door.position.y + door.size.y * drng.randf_range(0.55, 0.95))
		draw_texture_rect(_glow(), Rect2(bc - Vector2(bw, bw * 0.7) / 2.0, Vector2(bw, bw * 0.7)), false, Color(1, 1, 1, 0.30))
	for k in 6:
		var dp := Vector2(drng.randf_range(door.position.x + 4, door.end.x - 4), door.position.y + door.size.y * drng.randf_range(0.40, 0.95))
		var dr := s * drng.randf_range(0.011, 0.02)
		draw_line(dp - Vector2(0, dr * 4.0), dp, Color(1, 1, 1, 0.35), maxf(1.0, dr * 0.8))
		draw_circle(dp, dr, Color(1, 1, 1, 0.75))
	# reflets, poignée, bandeau du bas, contours
	# reflets doux en biais, comme sur la vitrine de la devanture
	var dx0 := door.position.x
	var dy0 := door.position.y
	var dy1 := door.end.y
	draw_colored_polygon(PackedVector2Array([Vector2(dx0 + s * 0.46, dy0), Vector2(dx0 + s * 0.62, dy0),
		Vector2(dx0 + s * 0.30, dy1), Vector2(dx0 + s * 0.14, dy1)]), Color(1, 1, 1, 0.16))
	draw_colored_polygon(PackedVector2Array([Vector2(dx0 + s * 0.70, dy0), Vector2(dx0 + s * 0.75, dy0),
		Vector2(dx0 + s * 0.43, dy1), Vector2(dx0 + s * 0.38, dy1)]), Color(1, 1, 1, 0.13))
	draw_rect(Rect2(door.end.x - s * 0.09, door.position.y + door.size.y * 0.35, s * 0.04, door.size.y * 0.25), Color("#8fa7bd"))
	draw_rect(Rect2(x, fy + fh - s * 0.11, s, s * 0.11), Color("#3b7dd8"))
	draw_line(Vector2(x, fy), Vector2(x + s, fy), OUTL, 1.2)
	draw_line(Vector2(x, fy + fh), Vector2(x + s, fy + fh), OUTL, 1.2)
	if not _same(p + Vector2i(-1, 0), "frigo"):
		draw_line(Vector2(x, fy), Vector2(x, fy + fh), OUTL, 1.4)
	if not _same(p + Vector2i(1, 0), "frigo"):
		draw_line(Vector2(x + s, fy), Vector2(x + s, fy + fh), OUTL, 1.4)


## Produits frais sur une clayette (dans le rectangle r, posés en bas) : lait, yaourts, jus, fromages,
## beurre ou desserts, tirés au hasard (graine de la case).
func _fridge_items(r: Rect2, s: float, rng: RandomNumberGenerator) -> void:
	var kind: String = ["lait", "yaourt", "jus", "fromage", "beurre", "dessert", "lait", "jus"][rng.randi_range(0, 7)]
	var caps := [Color("#2f6fd1"), Color("#e23b3b"), Color("#3aa655"), Color("#f2b134")]
	var x := r.position.x
	var yb := r.end.y
	var h := r.size.y
	match kind:
		"lait":  # bouteilles blanches à bouchon de couleur
			var cap: Color = caps[rng.randi_range(0, 3)]
			var w := s * 0.115
			while x + w <= r.end.x + 0.5:
				var bh := h * 0.92
				_box(Rect2(x + w * 0.12, yb - bh * 0.78, w * 0.76, bh * 0.78), Color("#fbfbf7"), w * 0.22, true, 0.6)
				draw_rect(Rect2(x + w * 0.30, yb - bh * 0.94, w * 0.40, bh * 0.18), Color("#fbfbf7"))
				draw_rect(Rect2(x + w * 0.27, yb - bh, w * 0.46, bh * 0.10), cap)
				draw_rect(Rect2(x + w * 0.12, yb - bh * 0.46, w * 0.76, bh * 0.20), cap.lightened(0.35))
				x += w
		"yaourt":  # pots par quatre, opercule de couleur
			var lid: Color = [Color("#e86fa6"), Color("#f2b134"), Color("#5cb85c"), Color("#9b59b6"), Color("#4a90d9")][rng.randi_range(0, 4)]
			var w := s * 0.10
			for row in 2:
				var xx := x
				var yy := yb - row * h * 0.44
				while xx + w <= r.end.x + 0.5:
					var ph := h * 0.40
					draw_colored_polygon(PackedVector2Array([Vector2(xx + w * 0.08, yy - ph), Vector2(xx + w * 0.92, yy - ph), Vector2(xx + w * 0.82, yy), Vector2(xx + w * 0.18, yy)]), Color("#f6f4ee"))
					draw_rect(Rect2(xx + w * 0.04, yy - ph - h * 0.05, w * 0.92, h * 0.07), lid)
					draw_rect(Rect2(xx + w * 0.25, yy - ph * 0.65, w * 0.5, ph * 0.3), Color(lid, 0.6))
					xx += w
		"jus":  # briques à toit pointu
			var col: Color = [Color("#f07c3e"), Color("#f2b134"), Color("#e85d4a"), Color("#5cb85c"), Color("#d94f8a")][rng.randi_range(0, 4)]
			var w := s * 0.13
			while x + w <= r.end.x + 0.5:
				var bh := h * 0.80
				draw_rect(Rect2(x + w * 0.08, yb - bh, w * 0.84, bh), col)
				draw_colored_polygon(PackedVector2Array([Vector2(x + w * 0.08, yb - bh), Vector2(x + w * 0.5, yb - bh - h * 0.14), Vector2(x + w * 0.92, yb - bh)]), col.lightened(0.25))
				draw_circle(Vector2(x + w * 0.5, yb - bh * 0.52), w * 0.22, Color(1, 1, 1, 0.85))
				draw_circle(Vector2(x + w * 0.5, yb - bh * 0.52), w * 0.13, col.darkened(0.1))
				draw_rect(Rect2(x + w * 0.08, yb - bh, w * 0.84, bh), Color(OUTL, 0.5), false, 0.6)
				x += w
		"fromage":  # meules entamées et pointes
			var w := s * 0.20
			while x + w <= r.end.x + 0.5:
				var ch := h * 0.55
				var cx := x + w * 0.5
				draw_colored_polygon(PackedVector2Array([Vector2(x + w * 0.05, yb), Vector2(x + w * 0.05, yb - ch * 0.7), Vector2(cx, yb - ch), Vector2(x + w * 0.95, yb - ch * 0.7), Vector2(x + w * 0.95, yb)]), Color("#f6cf57"))
				draw_rect(Rect2(x + w * 0.05, yb - ch * 0.18, w * 0.9, ch * 0.18), Color("#e0a93a"))
				draw_circle(Vector2(cx - w * 0.18, yb - ch * 0.45), w * 0.06, Color("#e0a93a"))
				draw_circle(Vector2(cx + w * 0.15, yb - ch * 0.62), w * 0.045, Color("#e0a93a"))
				x += w
		"beurre":  # plaquettes dorées
			var w := s * 0.15
			for row in 2:
				var xx := x
				while xx + w <= r.end.x + 0.5:
					var bb := Rect2(xx + w * 0.06, yb - (row + 1) * h * 0.30, w * 0.88, h * 0.28)
					draw_rect(bb, Color("#f4d36b") if (row + int(xx)) % 2 == 0 else Color("#fbf6e4"))
					draw_rect(Rect2(bb.position.x, bb.position.y + bb.size.y * 0.35, bb.size.x, bb.size.y * 0.3), Color("#2f6fd1"))
					xx += w
		_:  # desserts : petits pots au chocolat
			var w := s * 0.09
			for row in 2:
				var xx := x
				var yy := yb - row * h * 0.42
				while xx + w <= r.end.x + 0.5:
					draw_rect(Rect2(xx + w * 0.1, yy - h * 0.38, w * 0.8, h * 0.38), Color("#7a5230"))
					draw_rect(Rect2(xx + w * 0.05, yy - h * 0.43, w * 0.9, h * 0.06), Color("#f6f4ee"))
					xx += w


## Le nom des rayons frais, sur le bandeau bleu en haut des frigos (par tronçons de 3 ou 4 portes).
func _draw_fridge_signs(lay: Dictionary) -> void:
	var cell: float = lay.cell
	var font := _font(true)
	var names := ["CRÈMERIE", "PRODUITS FRAIS", "FROMAGES", "YAOURTS & DESSERTS", "BOISSONS FRAÎCHES", "BEURRE & ŒUFS"]
	for p in world.cells:
		if world.cells[p] != "frigo" or _same(p + Vector2i(-1, 0), "frigo"):
			continue
		var n := 0
		while _same(p + Vector2i(n, 0), "frigo"):
			n += 1
		var groups := maxi(1, int(round(n / 3.5)))
		var k0 := 0
		for g in groups:
			var k1 := int(round(float(n) * (g + 1) / groups))
			var rc := _cell_rect(lay, lay.ox + p.x + k0, lay.oy + p.y)
			var band := Rect2(Vector2(rc.position.x, rc.position.y + cell * 0.08), Vector2((k1 - k0) * cell, cell * 0.10))
			var fs := int(clampf(cell * 0.075, 6, 24))
			if cell * 0.075 < 6.0:  # trop petit pour être lu : on n'écrit rien
				return
			var txt: String = names[(_hash(p.x + g, p.y) + g) % names.size()]
			draw_string(font, Vector2(band.position.x, band.get_center().y + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_CENTER, band.size.x, fs, Color.WHITE)
			if g > 0:  # séparation entre deux tronçons
				draw_line(band.position + Vector2(0, cell * 0.03), band.position + Vector2(0, band.size.y - cell * 0.03), Color("#1f4f9e"), 1.5)
			k0 = k1


## Passage en caisse (dessin) : les articles posés sur le tapis avancent jusqu'au caissier, qui les
## scanne (flash rouge) et les pousse au bout ; puis il annonce le prix dans une bulle.
func _draw_checkout_flow(lay: Dictionary) -> void:
	var s: float = lay.cell
	var font := ThemeDB.fallback_font
	for cl in world.clients:
		if not cl.has("co") or cl.state != "actif":
			continue
		var co: Dictionary = cl.co
		var t := _t_now() - float(co.t0)
		var n := int(co.n)
		var send: float = world.checkout_price_at(co)  # (annonce du prix)
		if t < 0.0 or t > send + world.CO_PRICE + world.CO_PAY + world.CO_TAKE:
			continue
		var k: Vector2i = co.k
		var lr := _cell_rect(lay, lay.ox + k.x, lay.oy + k.y)  # case du caissier (gauche du meuble)
		var belt_y := lr.position.y + s * 0.47  # posés à plat sur le comptoir (pas sur son bord arrière)
		var scan_x := lr.position.x + s * 0.75
		var sc_cell: Vector2i = co.get("s", k + Vector2i(1, 1))  # où le client pose ses articles
		var right_x := lr.position.x + (float(sc_cell.x - k.x) + 0.5) * s
		var taken: bool = t >= send + world.CO_PRICE + world.CO_PAY
		for j in n:
			var put: float = world.CO_PLACE * float(j) + 0.3
			if t < put:
				continue
			var sc: float = world.checkout_scan_time(j, co.get("robot", false))
			if taken and t >= sc and not (co.get("robot", false) and int(co.get("repris_idx", -1)) == j):
				continue  # (une déco refusée reste sur le comptoir quand le client reprend ses courses)
			var x := _co_item_x(lr, s, co, j, t)
			var robot_co: bool = co.get("robot", false)
			var nm0: String = String(co.get("articles0", [])[j]) if j < co.get("articles0", []).size() else ""
			var dy := 0.0  # (au bout du tapis de Bip : au fond ou devant)
			if robot_co and t >= sc:
				var f := clampf((t - sc) / BIP_SLIDE, 0.0, 1.0)
				dy = s * _bip_bin(j).y * (1.0 - (1.0 - f) * (1.0 - f))
			if world.DECOS.has(nm0):  # une déco du magasin : on la reconnaît sur le tapis
				draw_set_transform(Vector2(x, belt_y + dy), 0.0, Vector2(s * 1.35, s * 1.35))
				BipView.deco(self, Vector2.ZERO, nm0, 1.0)
				draw_set_transform(Vector2.ZERO)
				continue
			var nm := nm0
			if not world.CATALOGUE.has(nm):  # (articles sans nom : un produit du magasin, pour le décor)
				var cat: Array = world.CATALOGUE.keys()
				nm = cat[(int(cl.look) * 7 + j * 5) % cat.size()]
			ProductView.draw(self, Vector2(x, belt_y + dy), s * 0.20, nm)
			if absf(t - sc) < 0.18 and not robot_co:  # bip du scanner
				draw_line(Vector2(scan_x - s * 0.06, belt_y - s * 0.02), Vector2(scan_x + s * 0.06, belt_y - s * 0.02), Color(1, 0.2, 0.2, 0.9), 3.0)



## Abscisse (à l'écran) de l'article j du passage en caisse co, au temps t (depuis le début du passage) :
## sur le tapis, il avance vers le scanner ; une fois scanné, il est poussé vers la zone de décharge
## (d'un coup chez les caissiers humains, en glissant à la caisse du robot, qui le pousse de la main).
func _co_item_x(lr: Rect2, s: float, co: Dictionary, j: int, t: float) -> float:
	var put: float = world.CO_PLACE * float(j) + 0.3
	var sc: float = world.checkout_scan_time(j, co.get("robot", false))
	var k: Vector2i = co.k
	var scan_x := lr.position.x + s * 0.75
	var sc_cell: Vector2i = co.get("s", k + Vector2i(1, 1))
	var right_x := lr.position.x + (float(sc_cell.x - k.x) + 0.5) * s
	var bin_x := lr.position.x + s * (0.09 + 0.09 * float(j))
	if co.get("robot", false):  # caisse automatique : le tapis l'amène au portique (bip), puis il glisse tout seul
		var px := lr.position.x + s * PORTAL_X
		if t < sc:  # le tapis avance d'un pas régulier : l'article attend là où il est posé que le tapis l'emporte
			var drop := maxf(right_x, px + s * 0.4) - float(j % 2) * s * 0.10
			return minf(drop, px + s * BELT_V * (sc - t))
		var f := clampf((t - sc) / BIP_SLIDE, 0.0, 1.0)
		return lerpf(px, lr.position.x + s * _bip_bin(j).x, 1.0 - (1.0 - f) * (1.0 - f))
	if t < sc:
		var u := clampf((t - put) / maxf(0.2, sc - put), 0.0, 1.0)
		return lerpf(right_x - float(j % 2) * s * 0.10, scan_x, u)
	return bin_x


## Place de l'article j au bout du tapis de Bip (en cases, depuis le bord gauche du comptoir) : tous
## tiennent dans la zone, les trois premiers au fond, les suivants devant (x, décalage vertical).
func _bip_bin(j: int) -> Vector2:
	if j < 3:
		return Vector2(0.11 + 0.145 * float(j), -0.045)
	return Vector2(0.18 + 0.145 * float(j - 3), 0.035)





## Bulles des caissiers qui annoncent le prix (dessinées après les clients, pour rester visibles).
func _draw_price_bubbles(lay: Dictionary) -> void:
	var s: float = lay.cell
	var font := ThemeDB.fallback_font
	for cl in world.clients:
		if not cl.has("co") or cl.state != "actif":
			continue
		var co: Dictionary = cl.co
		var t := _t_now() - float(co.t0)
		var send: float = world.checkout_price_at(co)
		if t < send or t >= send + world.CO_PRICE + world.CO_PAY:
			continue
		var k: Vector2i = co.k
		var lr := _cell_rect(lay, lay.ox + k.x, lay.oy + k.y)
		var txt := ("%d pyastre%s" % [int(co.prix), "s" if int(co.prix) > 1 else ""]) if world.level.has("caisse") else ("%.2f €" % float(co.prix)).replace(".", ",")
		var fs := int(clampf(s * 0.18, 10, 16))
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if co.get("robot", false):  # le robot caissier : bulle à droite de sa tête (elle ne cache pas son visage)
			var hx := lr.position.x + s * (PORTAL_X + 0.24)
			var hy := lr.position.y - s * 0.05
			var br := Rect2(Vector2(hx + 8, hy - fs * 0.5 - 5), Vector2(tw + 14, fs + 10))
			draw_colored_polygon(PackedVector2Array([Vector2(hx - 2, hy + 2), Vector2(hx + 10, hy - 5), Vector2(hx + 10, hy + 5)]), Color.WHITE)
			_box(br, Color.WHITE, 6, true, 1.2)
			draw_colored_polygon(PackedVector2Array([Vector2(hx, hy + 1), Vector2(hx + 11, hy - 4), Vector2(hx + 11, hy + 4)]), Color.WHITE)
			draw_string(font, Vector2(br.position.x + 7, br.position.y + fs + 2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#1a1d27"))
			continue
		var bp := Vector2(lr.position.x + s * 0.74, lr.position.y - s * 0.22)
		_speech(Rect2(bp - Vector2(tw / 2.0 + 7, fs + 6), Vector2(tw + 14, fs + 10)), bp + Vector2(0, 6))
		draw_string(font, bp - Vector2(tw / 2.0, 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#1a1d27"))


## Décalage vers le haut (en cases) d'un client devant une caisse (case juste sous un comptoir),
## interpolé entre cases pour éviter les sauts.
func _counter_lift(vp: Vector2) -> float:
	var x0 := floori(vp.x)
	var y0 := floori(vp.y)
	var fx := vp.x - x0
	var fy := vp.y - y0
	var acc := 0.0
	for dx in [0, 1]:
		for dy in [0, 1]:
			var w := (fx if dx == 1 else 1.0 - fx) * (fy if dy == 1 else 1.0 - fy)
			if w > 0.0 and world.cells.get(Vector2i(x0 + dx, y0 + dy - 1), "") == "caisse":
				acc += w
	return 0.32 * acc

## Repère du client en cours de dessin (unité : la case), retenu pour y dessiner ses articles.
var _pxf := Transform2D.IDENTITY
var _pface := 1.0


func _person_xf(pos: Vector2, rot: float, sc: Vector2) -> void:
	_pxf = Transform2D(rot, sc, 0.0, pos)
	_pface = signf(sc.x) if sc.x != 0.0 else 1.0
	draw_set_transform(pos, rot, sc)


## Nom du k-ième article encore dans son caddie (ou panier) : ceux de son passage en caisse s'il est
## en train de passer (même ordre que sur le tapis), sinon un produit du magasin choisi d'après lui.
func _cart_item_name(cl: Dictionary, k: int) -> String:
	var j := k + maxi(0, int(cl.get("items", 0)) - _items_in_hand(cl))
	if cl.has("co"):
		var names: Array = cl.co.get("articles0", [])
		if j < names.size():
			return String(names[j])
	var pan: Array = cl.get("panier", [])  # (articles choisis d'avance pour ce client, s'il y en a)
	if j < pan.size():
		return String(pan[j])
	var cat: Array = world.CATALOGUE.keys()
	return cat[(int(cl.look) * 7 + j * 5) % cat.size()]


## Un article dans le repère du client : posé en `at` (milieu du bas), haut de `size` cases pour un
## grand article ; jamais retourné, même quand le client regarde à gauche.
func _cart_item(at: Vector2, size: float, nm: String) -> void:
	if world.DECOS.has(nm):
		draw_set_transform_matrix(_pxf * Transform2D(0.0, Vector2(_pface * size / 0.15, size / 0.15), 0.0, at))
		BipView.deco(self, Vector2.ZERO, nm, 1.0)
		draw_set_transform_matrix(_pxf)
		return
	ProductView.draw_xf(self, _pxf * Transform2D(0.0, Vector2(_pface * size, size), 0.0, at), nm, _pxf)


## Articles encore dans le caddie (ou le panier) : pendant le passage en caisse, ceux déjà posés sur
## le tapis n'y sont plus, jusqu'à ce qu'il les reprenne.
func _items_in_hand(cl: Dictionary) -> int:
	var n := int(cl.get("items", 0))
	if not cl.has("co") or cl.get("state", "") != "actif":
		return n
	var co: Dictionary = cl.co
	var t := _t_now() - float(co.t0)
	if t >= world.checkout_price_at(co) + world.CO_PRICE + world.CO_PAY:
		return n
	var placed := 0
	for j in int(co.n):
		if t >= world.CO_PLACE * float(j) + 0.3:
			placed += 1
	return maxi(0, n - placed)


## Bulle de dialogue blanche, avec une pointe vers `tip`.
func _speech(r: Rect2, tip: Vector2) -> void:
	var pts := PackedVector2Array([Vector2(tip.x - 5, r.end.y - 1), Vector2(tip.x + 5, r.end.y - 1), tip])
	draw_colored_polygon(pts, Color.WHITE)
	_box(r, Color.WHITE, 6, true, 1.2)
	draw_colored_polygon(PackedVector2Array([Vector2(tip.x - 4, r.end.y - 2), Vector2(tip.x + 4, r.end.y - 2), tip - Vector2(0, 1)]), Color.WHITE)


## Caissier ou caissière, dessiné comme les clients (même bonhomme) mais en uniforme : polo bleu du
## magasin à col blanc, badge. Debout derrière le comptoir (seul le haut dépasse, le comptoir est
## dessiné ensuite) : de face, sauf pendant qu'il scanne, où il se tourne vers le tapis.
func _draw_cashier(lay: Dictionary, rc: Rect2, cs: Dictionary) -> void:
	var h := int(cs.look)
	var acc := 2 if h % 5 == 0 else 6 if h % 7 == 3 else 0  # quelques lunettes, quelques barbes
	var tn := {"hs": [0, 1, 2, 3, 5, 6, 4][h % 7], "hc": (h / 7) % 7, "sk": (h / 3) % 6, "ts": 2, "tc": 4, "bs": 0, "bc": 0, "ac": acc}
	var k: Vector2i = cs.pos
	var vert := 1
	var face := 1.0
	for cl in world.clients:
		if not cl.has("co") or cl.state != "actif" or cl.co.k != k:
			continue
		var t := _t_now() - float(cl.co.t0)
		if t > 0.3 and t < world.checkout_scan_end(int(cl.co.n)) - 0.1:
			vert = 0  # il scanne : de profil, tourné vers le tapis (à droite)
	var yawn: float = curios.yawn_of(k) if curios != null else 0.0
	if yawn > 0.0:
		vert = 1
	var who := {"_vp": Vector2(float(k.x) + 0.24, float(k.y) - 0.20), "_scale": 0.92, "_vert": vert, "_nohold": true, "_yawn": yawn,
		"_moving": false, "face": face, "cart": false, "items": 0, "state": "", "look": h, "tenue": tn, "fache_until": 0, "_blink": h}
	_draw_client(lay, who)
	# badge sur la poitrine
	var u: float = lay.cell * 0.92
	var feet := Vector2(rc.position.x + lay.cell * 0.74, rc.position.y + lay.cell * 0.30 + u * 0.36)
	var bx := 0.04 if vert != 0 else 0.0
	_box(Rect2(feet + Vector2(u * bx, -u * 0.47), Vector2(u * 0.075, u * 0.045)), Color.WHITE, 1.0, true, 0.6)
	draw_rect(Rect2(feet + Vector2(u * bx, -u * 0.47), Vector2(u * 0.075, u * 0.012)), Color("#2f6fd1"))


## Numéro de la caisse dont la case de gauche est k (de haut en bas, puis de gauche à droite).
func _lane_number(k: Vector2i) -> int:
	var n := 1
	for c in world.cells:
		if world.cells[c] == "caisse" and not _same(c + Vector2i(-1, 0), "caisse"):
			if c.y < k.y or (c.y == k.y and c.x < k.x):
				n += 1
	return n


## Caisse vue de face (comme sur l'écran d'accueil) : dessus inox, tapis roulant noir strié et son
## rouleau au bout, bac de décharge et scanner côté caissier, façade bleu nuit à liseré bleu ; sur un
## mât, le numéro de la caisse (vert si un caissier est là) et l'afficheur du prix (ambre).
## Un meuble de caisse fait en général plusieurs cases ; le caissier se tient derrière la case de gauche.
func _draw_checkout(rc: Rect2, p: Vector2i) -> void:
	var s := rc.size.x
	var x := rc.position.x
	var y := rc.position.y
	var left_end := not _same(p + Vector2i(-1, 0), "caisse")
	var right_end := not _same(p + Vector2i(1, 0), "caisse")
	draw_rect(Rect2(x, y + s * 0.90, s, s * 0.10), Color(0, 0, 0, 0.18))
	var ty := y + s * 0.34
	var th := s * 0.20
	var robot_here := false  # caisse du robot : pas de caissier, le tapis va jusqu'à la décharge
	for rb in world.robots:
		if rb.get("caissier", false) and Vector2i(rb.pos, rb.ry) == p:
			robot_here = true
	if left_end and robot_here:
		_vgrad(Rect2(x, ty, s * BIN_W, th), Color("#d3d8df"), Color("#aeb5c0"))  # bac d'arrivée des articles (inox)
		draw_rect(Rect2(x + s * 0.03, ty + s * 0.05, s * (BIN_W - 0.06), th - s * 0.08), Color("#e1e5ea"))
		draw_rect(Rect2(x + s * BIN_W, ty, s * (1.0 - BIN_W), th), Color("#23272f"))  # le tapis continue
		var k2 := BIN_W + 0.04
		while k2 < 1.0:
			draw_line(Vector2(x + s * k2, ty + 2), Vector2(x + s * minf(1.0, k2 + 0.05), ty + th - 2), Color("#363c49"), maxf(1.0, s * 0.02))
			k2 += 0.13
		draw_rect(Rect2(x + s * (BIN_W - 0.02), ty, s * 0.05, th), Color("#8d95a3"))  # rouleau de bout de tapis
		draw_line(Vector2(x + s * BIN_W, ty), Vector2(x + s * BIN_W, ty + th), OUTL, 1.0)
	elif left_end:
		_vgrad(Rect2(x, ty, s * 0.46, th), Color("#d3d8df"), Color("#aeb5c0"))  # bac de décharge (inox)
		draw_rect(Rect2(x + s * 0.03, ty + s * 0.05, s * 0.40, th - s * 0.08), Color("#e1e5ea"))
		draw_line(Vector2(x + s * 0.46, ty), Vector2(x + s * 0.46, ty + th), OUTL, 1.0)
		draw_rect(Rect2(x + s * 0.46, ty, s * 0.54, th), Color("#8d95a3"))  # plan du caissier
		var sc := Rect2(x + s * 0.60, ty + s * 0.045, s * 0.30, s * 0.115)  # scanner : vitre et croix laser
		_box(sc, Color("#1d2430"), 2, true, 1.0)
		var lz := Color(1, 0.3, 0.3, 0.55)
		draw_line(sc.position + Vector2(s * 0.04, s * 0.025), sc.end - Vector2(s * 0.04, s * 0.025), lz, maxf(1.0, s * 0.012))
		draw_line(Vector2(sc.position.x + s * 0.04, sc.end.y - s * 0.025), Vector2(sc.end.x - s * 0.04, sc.position.y + s * 0.025), lz, maxf(1.0, s * 0.012))
	else:  # tapis roulant
		draw_rect(Rect2(x, ty, s, th), Color("#23272f"))
		var kk := 0.02
		while kk < 1.0:
			draw_line(Vector2(x + s * kk, ty + 2), Vector2(x + s * (kk + 0.05), ty + th - 2), Color("#363c49"), maxf(1.0, s * 0.02))
			kk += 0.13
		if right_end:  # rouleau
			draw_rect(Rect2(x + s * 0.84, ty, s * 0.16, th), Color("#8d95a3"))
			draw_circle(Vector2(x + s * 0.92, ty + th / 2.0), s * 0.065, Color("#d3d8df"))
			draw_arc(Vector2(x + s * 0.92, ty + th / 2.0), s * 0.065, 0, TAU, 16, OUTL, 1.0, true)
			draw_circle(Vector2(x + s * 0.92, ty + th / 2.0), s * 0.02, Color("#6d7482"))
	draw_rect(Rect2(x, ty, s, s * 0.025), Color("#eef1f4"))  # rebord
	draw_rect(Rect2(x, ty + th - s * 0.02, s, s * 0.02), Color("#c3c9d4"))
	# façade
	var cc: Array = CHECKOUT_COLS[checkout_style]  # [haut, bas, liseré, plinthe]
	_vgrad(Rect2(x, y + s * 0.54, s, s * 0.40), cc[0], cc[1])
	draw_rect(Rect2(x, y + s * 0.565, s, s * 0.05), cc[2])
	draw_rect(Rect2(x, y + s * 0.88, s, s * 0.06), cc[3])
	for yy in [s * 0.34, s * 0.54, s * 0.94]:
		draw_line(Vector2(x, y + yy), Vector2(x + s, y + yy), OUTL, 1.2)
	if right_end:
		draw_line(Vector2(x + s, y + s * 0.34), Vector2(x + s, y + s * 0.94), OUTL, 1.4)
	if not left_end:
		return
	draw_line(Vector2(x, y + s * 0.34), Vector2(x, y + s * 0.94), OUTL, 1.4)
	# terminal de paiement, au bord du comptoir, tourné vers le client
	var paying := _paying_at(p)
	var tpe := Rect2(x + s * (1.10 if robot_here else 0.47), ty - s * 0.03, s * 0.11, s * 0.13)  # (chez Bip : à droite du portique, dans la case suivante)
	_box(tpe, Color("#2a303c"), 2, true, 1.0)
	draw_rect(Rect2(tpe.position + Vector2(s * 0.02, s * 0.02), Vector2(s * 0.07, s * 0.04)), Color("#7dd3fc") if paying else Color("#3d4757"))
	# mât : numéro de la caisse et afficheur du prix
	var px := x + s * 0.20
	draw_line(Vector2(px, ty), Vector2(px, y - s * 0.20), OUTL, maxf(2.0, s * 0.035))
	draw_line(Vector2(px, ty), Vector2(px, y - s * 0.20), Color("#8d95a3"), maxf(1.0, s * 0.018))
	var scr := Rect2(x + s * 0.01, y - s * 0.15, s * 0.40, s * 0.17)
	_box(scr, Color("#1b1f27"), s * 0.03, true, 1.0)
	draw_rect(Rect2(scr.position + Vector2(s * 0.025, s * 0.025), scr.size - Vector2(s * 0.05, s * 0.05)), Color("#11141a"))
	var price := _price_on_screen(p)
	if price != "":
		var fs := int(clampf(s * 0.09, 6, 22))
		var ink := Color("#ffb53d")
		draw_string(_font(true), Vector2(scr.position.x, scr.get_center().y + fs * 0.36), price, HORIZONTAL_ALIGNMENT_CENTER, scr.size.x, fs, ink)
	var lamp := Vector2(px, y - s * 0.25)
	var open := false
	for cs in world.cashiers:
		if cs.pos == p:
			open = true
	for rb in world.robots:
		if rb.get("caissier", false) and Vector2i(rb.pos, rb.ry) == p and not rb.hs:
			open = true  # caisse tenue par le robot caissier
	var lc := Color("#3ddc6a") if open else Color("#6b7280")
	if open:
		draw_circle(lamp, s * 0.13, Color(lc, 0.18))
	draw_circle(lamp, s * 0.085, OUTL)
	draw_circle(lamp, s * 0.072, lc)
	var nfs := int(clampf(s * 0.10, 6, 26))
	draw_string(_font(true), Vector2(lamp.x - s * 0.1, lamp.y + nfs * 0.36), str(_lane_number(p)), HORIZONTAL_ALIGNMENT_CENTER, s * 0.2, nfs, Color.WHITE)


## Le client de la caisse k est en train de payer (carte sur le terminal).
func _paying_at(k: Vector2i) -> bool:
	for cl in world.clients:
		if cl.state != "actif" or not cl.has("co") or cl.co.k != k:
			continue
		var t := _t_now() - float(cl.co.t0)
		var t1: float = world.checkout_price_at(cl.co) + world.CO_PRICE
		if t >= t1 and t < t1 + world.CO_PAY:
			return true
	return false


## Texte affiché sur l'écran de la caisse dont la case de gauche est k : le total du client en cours,
## dès que tous ses articles sont scannés (sinon rien).
func _price_on_screen(k: Vector2i) -> String:
	for cl in world.clients:
		if cl.state != "actif" or not cl.has("co") or cl.co.k != k:
			continue
		var t := _t_now() - float(cl.co.t0)
		var send: float = world.checkout_scan_end(int(cl.co.n), cl.co.get("robot", false))
		if cl.co.get("robot", false) and not cl.co.has("dit"):
			continue  # caisse robot : l'afficheur attend la somme demandée par le robot
		if t >= send - 0.5 and t < world.checkout_price_at(cl.co) + world.CO_PRICE + world.CO_PAY + world.CO_TAKE:
			return str(int(cl.co.prix)) if world.level.has("caisse") else ("%.2f" % float(cl.co.prix)).replace(".", ",")
	return ""


## Une tache au sol (forme tirée de la case). Le lait, très clair, a un contour bleuté et un reflet.
func _draw_stain(rc: Rect2, p: Vector2i, kind: String) -> void:
	var cols0: Array = STAIN_COL.get(kind, STAIN_COL["jus"])
	# une tache tenace pâlit à chaque passage (plus elle a de passages restants, plus elle est foncée)
	var hp := float(world.stain_hp.get(p, 1))
	var mx := float(world.stain_max.get(p, 1))
	var fade := 1.0 if mx <= 1.0 else 0.35 + 0.65 * hp / mx
	var cols: Array = [Color(cols0[0], (cols0[0] as Color).a * fade), Color(cols0[1], (cols0[1] as Color).a * fade)]
	if mx > 1.0 and hp >= mx:  # tache tenace pas encore entamée : bord plus épais, foncé
		cols[1] = (cols0[1] as Color).darkened(0.25)
	var ctr := rc.get_center()
	var s := rc.size.x
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash(p.x + 31, p.y - 17)
	if kind == "boue":  # traces de pas
		for k in 5:  # en travers de la case : les traces dépassent de chaque côté du robot
			var fp := ctr + Vector2(-s * 0.40 + k * s * 0.20, (s * 0.10 if k % 2 else -s * 0.06) + s * 0.04)
			draw_set_transform(fp, 1.4, Vector2(1.0, 0.62))
			draw_circle(Vector2.ZERO, s * 0.10, Color(cols[0], (cols[0] as Color).a * 0.85))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# tache large et basse : elle dépasse à gauche et à droite du robot, et ses éclaboussures
	# montent de part et d'autre de sa tête (là où il reste de la place)
	var base := s * 0.30
	var pts := PackedVector2Array()
	for i in 16:
		var a := i * TAU / 16.0
		var rad := base * rng.randf_range(0.78, 1.12)
		pts.append(ctr + Vector2(cos(a) * rad * 1.55, sin(a) * rad * 0.80 + s * 0.06))
	draw_colored_polygon(pts, Color(cols[0], (cols[0] as Color).a * 0.94))
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, cols[1], 2.0 if kind == "lait" else 1.5, true)
	for side in [-1.0, 1.0]:  # éclaboussures en haut, de chaque côté
		for k in 2:
			var dp := ctr + Vector2(side * s * rng.randf_range(0.28, 0.40), -s * rng.randf_range(0.10, 0.30) + k * s * 0.12)
			var dr := s * rng.randf_range(0.035, 0.06)
			draw_circle(dp, dr, cols[0])
			draw_arc(dp, dr, 0, TAU, 12, cols[1], 1.0)
	draw_set_transform(ctr + Vector2(-base * 0.7, -base * 0.1), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, base * 0.35, Color(Color("#cfe6f7") if kind == "lait" else Color.WHITE, 0.6))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if kind == "confiture":  # éclat du pot cassé
		var q := PackedVector2Array([ctr + Vector2(6, -4), ctr + Vector2(14, -7), ctr + Vector2(17, 0), ctr + Vector2(8, 4)])
		draw_colored_polygon(q, Color("#cfe9f5"))


## Client vu de profil, avec ou sans caddie ; une bulle fâchée quand il vient de marcher dans une tache.
func _draw_person(lay: Dictionary, vp: Vector2, face: int, look: int, cart: bool, moving: bool, tint: Color, tenue := {}) -> void:
	var fake := {"state": "decor", "x": 0, "ry": 0, "face": face, "cart": cart, "look": look, "fache_until": 0, "tenue": tenue,
		"wt": Vector2i.ZERO, "wf": Vector2i.ZERO, "pwt": Vector2i.ZERO, "pwf": Vector2i.ZERO, "ws": 0, "_vp": vp, "_moving": moving}
	modulate_person = tint
	_draw_client(lay, fake)
	modulate_person = Color.WHITE


var modulate_person := Color.WHITE
var deco_t := 0.0  # horloge du décor (passants), en ticks : avance aussi avant l'ouverture
## Autres façons de montrer une tache sous le robot (essais, via la variable d'environnement TACHE_VISU) :
## « ecran » (goutte sur l'écran du robot), « haut » (robot dessiné plus haut dans sa case).
## Par défaut : les taches sont larges et dépassent de chaque côté du robot.
var stain_view := OS.get_environment("TACHE_VISU")


## Corps d'un client vu de dos (vert = -1, il monte) ou de face (vert = 1, il descend), dans le repère
## des pieds (unité : la case). Le caddie est vu de bout : derrière lui (plus haut) quand il monte, sans
## montrer les articles ; devant ses jambes quand il descend, avec les articles au fond. La tête est
## dessinée ensuite par _draw_client.
## Accessoire sur la tête ou au cou (repère des pieds, tête centrée en hc) : lunettes, lunettes de
## soleil, casquette, bonnet, écharpe, barbe.
func _accessory(acc: String, head: String, hc: Vector2, hair: Color, col: Color) -> void:
	var ink := Color("#222222")
	match acc:
		"lunettes", "soleil":
			var fill := acc == "soleil"
			if head == "face":
				for sx in [-0.065, 0.065]:
					if fill:
						draw_circle(hc + Vector2(sx, 0.01), 0.048, Color("#1e2430"))
					draw_arc(hc + Vector2(sx, 0.01), 0.048, 0, TAU, 14, ink, 0.012, true)
				draw_line(hc + Vector2(-0.017, 0.0), hc + Vector2(0.017, 0.0), ink, 0.012)
			elif head == "profil":  # (tête de trois quarts : les deux yeux, le verre du fond plus petit)
				for e in [[0.075, 0.036], [0.152, 0.032]]:
					if fill:
						draw_circle(hc + Vector2(e[0], 0.01), e[1], Color("#1e2430"))
					draw_arc(hc + Vector2(e[0], 0.01), e[1], 0, TAU, 14, ink, 0.011, true)
				draw_line(hc + Vector2(0.111, 0.005), hc + Vector2(0.12, 0.005), ink, 0.011)
				draw_line(hc + Vector2(0.039, 0.0), hc + Vector2(-0.03, -0.015), ink, 0.011)
		"casquette", "bonnet":
			var dome := PackedVector2Array()
			var r := 0.205
			var cy := -0.035 if acc == "casquette" else -0.015
			for j in 13:
				var a := PI * (1.0 + float(j) / 12.0)
				dome.append(hc + Vector2(cos(a) * r, cy + sin(a) * r))
			draw_colored_polygon(dome, col)
			var dl := dome.duplicate()
			dl.append(dome[0])
			draw_polyline(dl, OUTL, 0.012, true)
			if acc == "casquette":
				if head == "profil":
					_box(Rect2(hc + Vector2(0.10, -0.075), Vector2(0.20, 0.045)), col.darkened(0.15), 0.02, true, 0.01)
				elif head == "face":
					_box(Rect2(hc + Vector2(-0.18, -0.07), Vector2(0.36, 0.05)), col.darkened(0.15), 0.025, true, 0.01)
				else:
					draw_rect(Rect2(hc + Vector2(-0.05, -0.06), Vector2(0.10, 0.03)), col.darkened(0.3))
			else:
				_box(Rect2(hc + Vector2(-0.205, -0.06), Vector2(0.41, 0.06)), col.darkened(0.18), 0.03, true, 0.01)
				draw_circle(hc + Vector2(0, -0.235), 0.05, col.lightened(0.35))
				draw_arc(hc + Vector2(0, -0.235), 0.05, 0, TAU, 12, OUTL, 0.01, true)
		"echarpe":
			_box(Rect2(-0.15, -0.60, 0.30, 0.075), col, 0.035, true, 0.01)
			if head == "profil":
				_box(Rect2(0.05, -0.56, 0.065, 0.17), col, 0.025, true, 0.01)
			elif head == "face":
				_box(Rect2(0.03, -0.56, 0.065, 0.17), col, 0.025, true, 0.01)
		"barbe":
			if head == "face":
				draw_arc(hc, 0.165, -PI * 0.05, PI * 1.05, 18, hair, 0.065)  # (les pattes rejoignent les cheveux)
			elif head == "profil":  # la joue et la mâchoire, de la patte (devant l'oreille) au menton, sous la bouche
				var bd := PackedVector2Array([hc + Vector2(-0.05, -0.025), hc + Vector2(-0.015, -0.025), hc + Vector2(-0.005, 0.02),
					hc + Vector2(0.035, 0.055), hc + Vector2(0.085, 0.10), hc + Vector2(0.14, 0.118), hc + Vector2(0.178, 0.085)])
				var rim := PackedVector2Array()
				var a0 := atan2(0.085, 0.178)
				for j in 11:  # le bord du crâne, du menton à la patte
					var a := a0 + (PI * 0.58 - a0) * float(j) / 10.0
					rim.append(hc + Vector2(cos(a), sin(a)) * 0.2)
				bd.append_array(rim)
				draw_colored_polygon(bd, hair)
				draw_polyline(rim, OUTL, 0.012, true)
				draw_arc(hc + Vector2(0.12, 0.06), 0.035, PI * 0.15, PI * 0.85, 6, Color("#222222"), 0.012)  # la bouche, par-dessus


## Couronne de cheveux d'un chauve : une bande presque horizontale à hauteur des oreilles, un peu
## courbée comme le crâne (de profil : de l'arrière jusque derrière l'oreille ; de dos : toute la
## largeur ; de face : deux touffes sur les côtés).
func _bald_crown(hc: Vector2, head: String, hair: Color) -> void:
	var r := 0.198
	if head == "face":
		for sg: float in [-1.0, 1.0]:
			var pts := PackedVector2Array()
			var outer := PackedVector2Array()
			var y1 := -0.085
			var y2 := 0.02
			pts.append(hc + Vector2(sg * 0.135, y1 + 0.012))
			for j in 9:
				var y := lerpf(y1, y2, float(j) / 8.0)
				outer.append(hc + Vector2(sg * sqrt(r * r - y * y), y))
			pts.append_array(outer)
			pts.append(hc + Vector2(sg * 0.14, y2 - 0.005))
			draw_colored_polygon(pts, hair)
			draw_polyline(outer, OUTL, 0.012, true)
		return
	var y1 := -0.055  # haut et bas de la bande (au bord du crâne)
	var y2 := 0.040
	var sag := 0.022  # elle descend un peu au milieu (la courbure du crâne)
	var x0 := -sqrt(r * r - y1 * y1)
	var x1 := sqrt(r * r - y1 * y1) if head != "profil" else -0.035
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for j in 13:
		var f := float(j) / 12.0
		var x := lerpf(x0, x1, f)
		var dy := sag * sin(f * PI)
		top.append(hc + Vector2(x, y1 + dy))
		var xb := clampf(x, -sqrt(r * r - y2 * y2), sqrt(r * r - y2 * y2))
		bot.append(hc + Vector2(xb, y2 + dy))
	var pts := top.duplicate()
	if head == "profil":  # le bout arrondi, juste derrière l'oreille
		pts.append(hc + Vector2(x1 + 0.03, (y1 + y2) / 2.0 + sag * 0.3))
	bot.reverse()
	pts.append_array(bot)
	draw_colored_polygon(pts, hair)
	# le bord du crâne, là où la bande dépasse un peu
	for sg: float in ([-1.0] if head == "profil" else [-1.0, 1.0]):
		var edge := PackedVector2Array()
		for j in 6:
			var y := lerpf(y1, y2, float(j) / 5.0)
			edge.append(hc + Vector2(sg * sqrt(r * r - y * y), y))
		draw_polyline(edge, OUTL, 0.012, true)


## Décalage de côté (en cases) d'un client qui en croise ou en double un autre dans la même colonne
## (l'un au-dessus de l'autre) : celui qui monte passe à gauche, celui qui descend à droite (sinon, le
## plus petit numéro à gauche). Il grandit à mesure qu'ils se rapprochent, puis revient à zéro.
func _side_step(cl: Dictionary, vp: Vector2) -> float:
	var off := 0.0
	var my_dy: int = (cl.wt - cl.wf).y
	for o in world.clients:
		if o.state != "actif" or int(o.id) == int(cl.id):
			continue
		var vq := _thief_visual(o)
		var dy := absf(vq.y - vp.y)
		if absf(vq.x - vp.x) > 0.35 or dy >= 1.0 or vq.y - float(world.sidewalk_y - 1) >= 0.0:
			continue
		var o_dy: int = (o.wt - o.wf).y
		if my_dy == 0 and o_dy == 0:
			continue  # personne ne bouge verticalement : ce n'est pas un croisement
		var side := 0.0
		if my_dy != o_dy and my_dy != 0:
			side = -1.0 if my_dy < 0 else 1.0
		elif my_dy != o_dy:
			side = 1.0 if o_dy < 0 else -1.0
		else:
			side = -1.0 if int(cl.id) < int(o.id) else 1.0
		var k := 1.0 - dy
		off += side * 0.2 * k * k * (3.0 - 2.0 * k)
	return clampf(off, -0.22, 0.22)


## Queue de cheval : de a à b (relatifs au centre de la tête), effilée, avec son élastique en a.
func _ponytail(hc: Vector2, a: Vector2, b: Vector2, hair: Color, tie: Color) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var pts := PackedVector2Array([hc + a + n * 0.05, hc + a.lerp(b, 0.5) + n * 0.062, hc + b + n * 0.015,
		hc + b - n * 0.015, hc + a.lerp(b, 0.5) - n * 0.062, hc + a - n * 0.05])
	draw_colored_polygon(pts, hair)
	var pl := pts.duplicate()
	pl.append(pts[0])
	draw_polyline(pl, OUTL, 0.01, true)
	draw_circle(hc + a, 0.03, tie)


## Une jambe : pantalon, short (haut de la jambe seulement, puis la peau) ou jupe (jambe nue).
func _leg(r: Rect2, bs: int, pants: Color, skin: Color, prof := false) -> void:
	if bs == 0:
		_box(r, pants, 0.04, false)
	elif bs == 1:
		_box(r, skin, 0.04, false)
		_box(Rect2(r.position, Vector2(r.size.x + 0.01, r.size.y * 0.45)), pants, 0.03, false)
	else:
		_box(Rect2(r.position.x + 0.01, r.position.y, r.size.x - 0.02, r.size.y), skin, 0.03, false)
	# chaussure (de profil, elle dépasse vers l'avant)
	var sh := Rect2(r.position.x - 0.008, r.end.y - 0.045, r.size.x + 0.016 + (0.035 if prof else 0.0), 0.05)
	_box(sh, _shoe_col, 0.022, false)
	if _shoe_col.get_luminance() > 0.6:  # baskets claires : semelle soulignée
		draw_line(Vector2(sh.position.x + 0.01, sh.end.y - 0.006), Vector2(sh.end.x - 0.01, sh.end.y - 0.006), Color("#9aa2b0"), 0.01)


var _shoe_col := Color("#2b2f3a")


## Jupe, par-dessus le bas du corps.
func _skirt(col: Color) -> void:
	var pts := PackedVector2Array([Vector2(-0.14, -0.27), Vector2(0.14, -0.27), Vector2(0.19, -0.11), Vector2(-0.19, -0.11)])
	draw_colored_polygon(pts, col)
	var pl := pts.duplicate()
	pl.append(pts[0])
	draw_polyline(pl, OUTL, 0.012, true)


## Demi-largeur du corps (gélule de -0.56 à -0.18, coins arrondis de 0.14) à la hauteur y, pour que
## les motifs du haut restent dans le corps.
func _body_hw(y: float) -> float:
	var r := 0.14
	var dy := 0.0
	if y < -0.56 + r:
		dy = (-0.56 + r) - y
	elif y > -0.18 - r:
		dy = y - (-0.18 - r)
	return 0.15 - r + sqrt(maxf(0.0, r * r - dy * dy)) - 0.012


## Bande verticale du haut entre x0 et x1, de y0 à y1, coupée au bord du corps.
func _body_band(x0: float, x1: float, y0: float, y1: float, col: Color) -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for k in 13:
		var y := lerpf(y0, y1, float(k) / 12.0)
		var hw := _body_hw(y)
		left.append(Vector2(clampf(x0, -hw, hw), y))
		right.append(Vector2(clampf(x1, -hw, hw), y))
	right.reverse()
	left.append_array(right)
	draw_colored_polygon(left, col)


## Motif du haut : 0 uni, 1 rayé, 2 col blanc, 3 veste ouverte (sur un t-shirt clair).
func _top_detail(ts: int, shirt: Color, view: String) -> void:
	var dark := shirt.darkened(0.25)
	var light := Color("#f4f2ec") if shirt.get_luminance() < 0.8 else Color("#c7c3ba")
	if ts == 1:
		for y in [-0.47, -0.39, -0.31, -0.23]:
			var hw := _body_hw(y)
			draw_line(Vector2(-hw, y), Vector2(hw, y), dark, 0.025)
	elif ts == 2:
		if view == "profil":
			draw_colored_polygon(PackedVector2Array([Vector2(0.0, -0.548), Vector2(0.085, -0.525), Vector2(0.045, -0.465)]), light)
		elif view == "face":
			draw_colored_polygon(PackedVector2Array([Vector2(-0.065, -0.545), Vector2(0.065, -0.545), Vector2(0.0, -0.465)]), light)
		else:
			draw_line(Vector2(-0.055, -0.543), Vector2(0.055, -0.543), light, 0.022)
	elif ts == 3:
		if view == "profil":
			_body_band(0.075, 0.2, -0.55, -0.20, light)
			draw_line(Vector2(0.075, -0.53), Vector2(0.075, -0.21), dark, 0.012)
		elif view == "face":
			_body_band(-0.045, 0.045, -0.55, -0.20, light)
			draw_line(Vector2(-0.045, -0.53), Vector2(-0.045, -0.21), dark, 0.012)
			draw_line(Vector2(0.045, -0.53), Vector2(0.045, -0.21), dark, 0.012)
		else:
			draw_line(Vector2(0.0, -0.55), Vector2(0.0, -0.20), dark, 0.012)


## Caddie d'un client qui monte : [décalage vertical, décalage horizontal, échelle, dessiné par-dessus]
var cart_back: Array = [-0.08, 0.0, 1.0, false]


func _draw_client_vert(cl: Dictionary, vert: int, has_cart: bool, has_basket: bool, has_bag: bool, swing: float,
		shirt: Color, skin: Color, pants: Color, hair: Color, h: int, bs := 0, ts := 0) -> void:
	var grey := Color("#6d7888")
	var up := vert < 0
	var lift := absf(swing) * 2.0  # la jambe qui avance se lève un peu
	var cb: Array = cart_back
	if has_cart and up and not bool(cb[3]):  # caddie devant lui (donc dessiné derrière, plus haut)
		_cart_end(float(cb[0]), false, h, 0, float(cb[1]), float(cb[2]))
	if has_basket and up:
		_box(Rect2(-0.27, -0.36, 0.15, 0.11), Color("#e23b3b"), 0.02, true, 0.008)
	if has_bag and up:
		_box(Rect2(-0.27, -0.30, 0.14, 0.15), Color("#d9b77e"), 0.015, true, 0.008)
	# jambes
	var l1 := lift if swing > 0.0 else 0.0
	var l2 := lift if swing <= 0.0 else 0.0
	_leg(Rect2(-0.10, -0.24 - l1, 0.08, 0.24), bs, pants, skin)
	_leg(Rect2(0.02, -0.24 - l2, 0.08, 0.24), bs, pants, skin)
	# bras le long du corps (de face avec un caddie : tendus vers la poignée, dessinés après)
	var yawn := float(cl.get("_yawn", 0.0))
	if cl.has("_jug"):  # (curiosité) il jongle : bras écartés, coudes bas, mains aux points donnés
		var hands: Array = cl._jug
		for i in 2:
			var sx := -1.0 if i == 0 else 1.0
			var sh := Vector2(sx * 0.14, -0.50)
			var hd: Vector2 = hands[i]
			var el := Vector2(sx * 0.27, -0.36)
			draw_line(sh, el, shirt.darkened(0.12), 0.07)
			draw_line(el, hd, shirt.darkened(0.12), 0.065)
			draw_circle(sh, 0.035, shirt.darkened(0.12))
			draw_circle(el, 0.034, shirt.darkened(0.12))
			draw_circle(hd, 0.034, skin)
	elif yawn > 0.0:  # (curiosité) il s'étire : les bras se lèvent au-dessus de la tête
		for sx in [-1.0, 1.0]:
			var sh := Vector2(sx * 0.15, -0.50)
			var hd := sh.lerp(Vector2(sx * 0.24, -1.02), yawn)
			draw_line(sh, hd, shirt.darkened(0.12), 0.07)
			draw_circle(sh, 0.035, shirt.darkened(0.12))
			draw_circle(hd, 0.032, skin)
	elif not (has_cart and not up):
		var held := has_basket or has_bag  # (de dos, tenu à gauche ; de face, à droite)
		_box(Rect2(-0.205, -0.50 + swing * 0.6, 0.07, 0.17), shirt.darkened(0.12), 0.035, false)
		_box(Rect2(0.135, -0.50 - swing * 0.6, 0.07, 0.17), shirt.darkened(0.12), 0.035, false)
		if not (held and up):
			draw_circle(Vector2(-0.17, -0.335 + swing * 0.6), 0.03, skin)
		if not (held and not up):
			draw_circle(Vector2(0.17, -0.335 - swing * 0.6), 0.03, skin)
	_box(Rect2(-0.15, -0.56, 0.30, 0.38), shirt, 0.14, true, 0.014)
	_body_band(0.075, 0.16, -0.55, -0.19, shirt.darkened(0.08))
	_top_detail(ts, shirt, "dos" if up else "face")
	if bs == 2:
		_skirt(pants)
	if has_cart and up and bool(cb[3]):  # variante : caddie dessiné par-dessus (grillage transparent)
		_cart_end(float(cb[0]), false, h, 0, float(cb[1]), float(cb[2]))
	if has_cart and not up:  # caddie devant ses jambes, articles au fond, mains sur la poignée
		_box(Rect2(-0.20, -0.48, 0.07, 0.15), shirt.darkened(0.12), 0.035, false)
		_box(Rect2(0.13, -0.48, 0.07, 0.15), shirt.darkened(0.12), 0.035, false)
		_cart_end(0.14, true, h, mini(_items_in_hand(cl), 4), 0.0, 1.0, cl)
		draw_line(Vector2(-0.25, -0.24), Vector2(0.25, -0.24), grey, 0.025)
		draw_circle(Vector2(-0.16, -0.25), 0.035, skin)
		draw_circle(Vector2(0.16, -0.25), 0.035, skin)
	if has_basket and not up:  # panier à la main, articles qui dépassent
		var nb := mini(_items_in_hand(cl), 3)
		for k in nb:
			_cart_item(Vector2(0.17 + k * 0.04, -0.21 - 0.015 * float(k % 2)), 0.14, _cart_item_name(cl, k))
		_box(Rect2(0.13, -0.28, 0.16, 0.11), Color("#e23b3b"), 0.02, true, 0.008)
		draw_circle(Vector2(0.17, -0.31), 0.03, skin)
	if has_bag and not up:  # sac de courses, tenu bas
		_box(Rect2(0.13, -0.27, 0.15, 0.17), Color("#d9b77e"), 0.015, true, 0.008)
		draw_rect(Rect2(Rect2(0.15, -0.31, 0.04, 0.05)), PROD[h % PROD.size()])
		draw_circle(Vector2(0.17, -0.29), 0.03, skin)


## Caddie vu de bout (de devant ou de derrière), décalé verticalement de dy (en cases), avec n articles
## posés au fond du panier si show_items.
func _cart_end(dy: float, show_items: bool, h: int, n: int, dx := 0.0, sc := 1.0, cl := {}) -> void:
	var grey := Color("#6d7888")
	var top := -0.40 * sc + dy
	var bot := -0.14 * sc + dy
	var o := Vector2(dx, 0)
	draw_line(o + Vector2(-0.15, bot) * Vector2(sc, 1), o + Vector2(-0.15 * sc, bot + 0.10 * sc), grey, 0.025)
	draw_line(o + Vector2(0.15 * sc, bot), o + Vector2(0.15 * sc, bot + 0.10 * sc), grey, 0.025)
	draw_circle(o + Vector2(-0.15 * sc, bot + 0.11 * sc), 0.035 * sc, Color("#333333"))
	draw_circle(o + Vector2(0.15 * sc, bot + 0.11 * sc), 0.035 * sc, Color("#333333"))
	if show_items:
		for k in n:
			if cl.is_empty():
				var ih := 0.07 + 0.04 * float((h + k) % 3) / 2.0
				_box(Rect2(-0.16 + k * 0.08, bot - 0.005 - ih, 0.065, ih), PROD[(h + k * 3) % PROD.size()], 0.01, true, 0.006)
			else:
				_cart_item(Vector2(-0.12 + k * 0.08, bot - 0.005 - (0.03 if k % 2 else 0.0)), 0.18, _cart_item_name(cl, k))
	var basket := PackedVector2Array([o + Vector2(-0.24 * sc, top), o + Vector2(0.24 * sc, top), o + Vector2(0.19 * sc, bot), o + Vector2(-0.19 * sc, bot)])
	draw_colored_polygon(basket, Color(0.79, 0.82, 0.86, 0.40))
	for k in range(1, 4):
		var f := float(k) / 4.0
		draw_line(o + Vector2(lerpf(-0.24, 0.24, f) * sc, top), o + Vector2(lerpf(-0.19, 0.19, f) * sc, bot), Color("#8d98a8"), 0.008)
	var bl := basket.duplicate()
	bl.append(basket[0])
	draw_polyline(bl, grey, 0.017, true)


func _draw_client(lay: Dictionary, cl: Dictionary) -> void:
	var u: float = lay.cell
	var vp: Vector2 = cl["_vp"] if cl.has("_vp") else _thief_visual(cl)
	var c := Vector2(lay.x0 + (lay.ox + vp.x + 0.5) * u, lay.y0 + (lay.oy + vp.y + 0.5) * u)
	# la façade est plus haute qu'une case : sous l'intérieur, on décale vers le bas (pieds sur le seuil
	# de la porte, puis sur le trottoir)
	var dd: float = vp.y - float(world.sidewalk_y - 1)  # < 0 : dedans ; 0 → 1 : dans la porte ; 1 : trottoir
	if dd >= 0.0:
		c.y += (FACADE_H - 1.0) * u
	if cl.has("_scale"):
		u *= float(cl._scale)
	var saved_mod := modulate_person
	# (dans la porte, il s'efface dans le noir : voir _fade_in_door, dessiné juste après lui)
	c.y -= _counter_lift(vp) * u  # devant une caisse : on le dessine contre le comptoir
	var face: float = float(cl.face)
	# caddie ou panier seulement dans le magasin (on le prend en entrant) ; dehors, un sac s'il a acheté
	var inside: bool = dd < 0.0
	var has_cart: bool = cl.cart and inside
	var has_basket: bool = (not cl.cart) and inside and not cl.has("_nohold")
	var has_bag: bool = (not inside) and int(cl.get("items", 0)) > 0
	# vu de dos quand il monte (vert = -1), de face quand il descend (vert = 1), de profil sinon
	var vert := 0
	if not cl.has("_vp") and cl.get("state", "") == "actif":
		var tv := _t_now()
		var dv := Vector2i.ZERO
		if tv >= float(cl.ws):
			dv = cl.wt - cl.wf
		elif tv < float(cl.pws) + float(cl.periode):  # fin du pas précédent (avant le début du suivant)
			dv = cl.pwt - cl.pwf
		if dv == Vector2i.ZERO and cl.get("phase", "") == "attend":  # il attend que la place se libère :
			dv = cl.get("last_dir", Vector2i.ZERO)  # il reste tourné comme quand il marchait
		if dv.x == 0 and dv.y != 0:
			vert = signi(dv.y)
	if cl.has("_vert"):  # (galerie des tenues)
		vert = int(cl._vert)
	if vert != 0:
		face = 1.0
	if inside and not cl.has("_vp"):  # deux clients qui se croisent dans une colonne : chacun s'écarte un peu
		c.x += _side_step(cl, vp) * u
	var feet := c + Vector2(-face * u * 0.20 if has_cart and vert == 0 else 0.0, u * 0.36)
	var moving: bool = cl["_moving"] if cl.has("_moving") else _walking_now(cl)
	var tt: float = float(cl._tt) if cl.has("_tt") else (deco_t if cl.has("_vp") else _t_now())
	var b := -absf(sin(tt * PI * 1.0)) * u * 0.025 if moving else 0.0
	var swing := sin(tt * PI * 2.0) * 0.03 if moving else 0.0
	var h: int = cl.look
	var tn: Dictionary = cl.get("tenue", {})
	if tn.is_empty():  # (ancien tirage, d'après look)
		tn = {"hs": 1 if h % 3 == 0 else 0, "hc": (h / 6) % 7, "sk": (h / 30) % 6, "ts": 0, "tc": h % 6, "bs": 0, "bc": h % 2, "ac": 0}
	var shirt: Color = T_TOP_COLS[int(tn.tc)] * modulate_person
	var hair: Color = T_HAIR_COLS[int(tn.hc)] * modulate_person
	var skin: Color = T_SKINS[int(tn.sk)] * modulate_person
	var pants: Color = T_BOTTOM_COLS[int(tn.bc)] * modulate_person
	var hs := int(tn.hs)
	var bs := int(tn.bs)
	var ts := int(tn.ts)
	var acc: String = T_ACC[int(tn.ac)]
	var angry: bool = int(cl.fache_until) > world.tick_n
	_shoe_col = [Color("#2b2f3a"), Color("#f2f0ea"), Color("#5a3d2b"), Color("#2b2f3a"), Color("#8a2f3a")][(h + int(tn.tc)) % 5] * modulate_person
	# clignement des yeux (en temps réel, chacun à son rythme)
	var rt := Time.get_ticks_msec() / 1000.0
	var blink := fposmod(rt + float(h) * 0.731, 3.3 + float(h % 5) * 0.4) < 0.13
	# (curiosités) options de dessin : inclinaison, danse, pas d'ombre (quelqu'un qui roule en hauteur)
	var rot := float(cl.get("_rot", 0.0))
	var dz: float = curios.dance_of(cl) if curios != null and not cl.has("_vp") and vert == 0 and not moving else 0.0
	var rot_d := sin(ev_t * 7.0) * 0.10 * dz  # (appliqué au corps seulement, après le caddie)
	var b_d := -absf(sin(ev_t * 7.0)) * u * 0.04 * dz
	if not cl.has("_noshadow"):
		draw_set_transform(feet + Vector2(face * u * 0.16 if vert == 0 else 0.0, 0), 0.0, Vector2(1.0, 0.33))
		draw_circle(Vector2.ZERO, u * (0.42 if has_cart and vert == 0 else 0.26 if has_cart else 0.2), Color(0, 0, 0, 0.20))
	_person_xf(feet + Vector2(0, b), rot, Vector2(face * u, u))
	var o := 0.012
	if vert != 0:
		_draw_client_vert(cl, vert, has_cart, has_basket, has_bag, swing, shirt, skin, pants, hair, h, bs, ts)
	elif has_cart:  # caddie devant le client ; les articles sont posés au fond, derrière le grillage
		var cx := 0.10
		var basket := PackedVector2Array([Vector2(cx + 0.12, -0.40), Vector2(cx + 0.56, -0.40), Vector2(cx + 0.50, -0.12), Vector2(cx + 0.18, -0.12)])
		var n := mini(_items_in_hand(cl), 4)
		for k in [1, 3, 0, 2]:  # (ceux du fond d'abord, un peu plus haut : un petit tas)
			if k < n:
				_cart_item(Vector2(cx + 0.265 + k * 0.048, -0.125 - (0.04 if k % 2 else 0.0)), 0.20, _cart_item_name(cl, k))
		draw_colored_polygon(basket, Color(0.79, 0.82, 0.86, 0.40))
		for k in range(1, 5):
			draw_line(Vector2(cx + 0.12 + k * 0.088, -0.40), Vector2(cx + 0.18 + k * 0.064, -0.12), Color("#8d98a8"), 0.008)
		var bl := basket.duplicate()
		bl.append(basket[0])
		draw_polyline(bl, Color("#6d7888"), o * 1.4, true)
		# châssis : deux montants, une barre basse, les roues au bout des montants
		draw_line(Vector2(cx + 0.18, -0.12), Vector2(cx + 0.19, -0.04), Color("#6d7888"), 0.014)
		draw_line(Vector2(cx + 0.50, -0.12), Vector2(cx + 0.49, -0.04), Color("#6d7888"), 0.014)
		draw_line(Vector2(cx + 0.19, -0.06), Vector2(cx + 0.49, -0.06), Color("#6d7888"), 0.012)
		draw_circle(Vector2(cx + 0.19, -0.03), 0.03, Color("#333333"))
		draw_circle(Vector2(cx + 0.49, -0.03), 0.03, Color("#333333"))
		draw_line(Vector2(cx + 0.12, -0.40), Vector2(cx + 0.06, -0.46), Color("#6d7888"), 0.02)  # poignée
	if vert == 0:
		if dz > 0.0:  # (curiosité) il danse : le corps se balance, le caddie reste où il est
			rot += rot_d
			b += b_d
			_person_xf(feet + Vector2(0, b), rot, Vector2(face * u, u))
		# jambes courtes et arrondies (elles partent de sous le buste)
		if cl.get("_legs", true):
			# en marchant, les jambes se croisent : à mi-pas, l'une passe derrière l'autre ; celle qui
			# avance se lève un peu (à l'arrêt, elles sont un peu écartées)
			var stp := sin(tt * PI * 2.0)
			var adv := cos(tt * PI * 2.0)
			var lx1 := -0.04 + stp * 0.075 if moving else -0.075
			var lx2 := -0.04 - stp * 0.075 if moving else -0.005
			var up1 := maxf(0.0, adv) * 0.035 if moving else 0.0
			var up2 := maxf(0.0, -adv) * 0.035 if moving else 0.0
			_leg(Rect2(lx2, -0.24 - up2, 0.08, 0.24), bs, pants.darkened(0.18), skin.darkened(0.12), true)  # celle du fond
			_leg(Rect2(lx1, -0.24 - up1, 0.08, 0.24), bs, pants, skin, true)
		# corps en gélule, un peu ombré dans le dos
		_box(Rect2(-0.15, -0.56, 0.30, 0.38), shirt, 0.14, true, 0.014)
		_body_band(-0.16, -0.075, -0.55, -0.19, shirt.darkened(0.09))
		_top_detail(ts, shirt, "profil")
		if bs == 2:
			_skirt(pants)
		if has_cart:  # bras tendu vers la poignée
			draw_line(Vector2(0.06, -0.44), Vector2(0.15, -0.45), shirt.darkened(0.12), 0.06)
			draw_circle(Vector2(0.16, -0.45), 0.032, skin)
		elif has_basket:  # panier à la main, avec ses articles qui dépassent
			draw_line(Vector2(0.06, -0.42), Vector2(0.13, -0.33), shirt.darkened(0.12), 0.06)
			var nb := mini(_items_in_hand(cl), 3)
			for k in nb:
				_cart_item(Vector2(0.12 + k * 0.045, -0.23 - 0.015 * float(k % 2)), 0.15, _cart_item_name(cl, k))
			_box(Rect2(0.08, -0.30, 0.16, 0.11), Color("#e23b3b"), 0.02, true, 0.008)
			draw_arc(Vector2(0.16, -0.30), 0.05, PI, TAU, 8, Color("#a02020"), 0.012)
			draw_circle(Vector2(0.14, -0.32), 0.03, skin)
		elif has_bag:  # sac de courses en papier
			draw_line(Vector2(0.06, -0.42), Vector2(0.12, -0.34), shirt.darkened(0.12), 0.06)
			_box(Rect2(0.07, -0.33, 0.15, 0.17), Color("#d9b77e"), 0.015, true, 0.008)
			draw_rect(Rect2(0.09, -0.37, 0.04, 0.05), PROD[h % PROD.size()])
			draw_circle(Vector2(0.12, -0.34), 0.03, skin)
		else:  # mains libres : le bras se balance en marchant
			var hand: Vector2 = cl._hand if cl.has("_hand") else Vector2(0.02 - swing * 2.2, -0.31 + absf(swing) * 0.4)  # (à l'opposé de la jambe de devant)
			draw_line(Vector2(0.0, -0.47), hand + Vector2(0, -0.02), shirt.darkened(0.14), 0.058)
			draw_circle(Vector2(0.0, -0.47), 0.029, shirt.darkened(0.14))
			draw_circle(hand, 0.03, skin)

	# grosse tête ronde, cheveux, yeux, sourire (ou mine fâchée). La tête se tourne :
	# « dos » quand il prend un article dans le rayon (on voit l'arrière de sa tête, bras levé),
	# « face » quand il parle au caissier (annonce du prix, paiement), sinon de profil.
	var head := "profil"
	if vert != 0:
		head = "dos" if vert < 0 else "face"
	elif cl.get("phase", "") == "regarde" and not angry:
		head = "dos"
	elif cl.has("co") and cl.get("state", "") == "actif" and not angry:
		var tco := _t_now() - float(cl.co.t0)
		var tt1: float = world.checkout_price_at(cl.co)
		if tco >= tt1 and tco < tt1 + world.CO_PRICE + world.CO_PAY:
			head = "dos"  # il regarde le caissier, derrière le comptoir
	var hc := Vector2(0, -0.74)
	if acc == "echarpe" and head == "dos":  # de dos, l'écharpe passe sous les cheveux
		_accessory(acc, head, hc, hair, T_TOP_COLS[(int(tn.tc) + 4) % T_TOP_COLS.size()] * modulate_person)
	# coiffure, ce qui est derrière la tête : 0 court, 1 long, 2 chignon, 3 bouclé, 4 chauve,
	# 5 queue de cheval, 6 en épis
	var hat := acc == "bonnet" or acc == "casquette"
	if hs == 3:  # bouclé : une masse ronde autour de la tête (plus petite sous un chapeau)
		var mc := hc + Vector2(-0.045 if head == "profil" else 0.0, 0.0 if hat else -0.03)
		var mr := 0.205 if hat else 0.225
		draw_circle(mc, mr, hair)
		for j in 7:  # le bord frisé (sous un chapeau, seulement sur les côtés, sous le bord)
			var a := PI * (0.95 + 1.1 * float(j) / 6.0)
			if hat and j >= 2 and j <= 4:
				continue
			draw_circle(mc + Vector2(cos(a), sin(a)) * mr, 0.04, hair)
	if hs == 1 and head == "dos" and vert != 0:  # de dos : les cheveux longs tombent sur le dos
		_box(Rect2(-0.17, -0.84, 0.34, 0.32), hair, 0.08, true, 0.012)
	elif hs == 1 and head != "face":  # cheveux longs, derrière la tête
		_box(Rect2(-0.20, -0.84, 0.17, 0.30), hair, 0.07, true, 0.012)
	if hs == 1 and head == "face":
		_box(Rect2(-0.21, -0.84, 0.42, 0.28), hair, 0.08, true, 0.012)
	if hs == 2 and head != "dos" and acc != "bonnet" and not (acc == "casquette" and head == "face"):  # chignon
		var bun := hc + (Vector2(-0.15, -0.12) if head == "profil" else Vector2(0, -0.19))
		draw_circle(bun, 0.078, hair)
		draw_arc(bun, 0.078, 0, TAU, 14, OUTL, 0.012, true)
	if hs == 5 and head == "profil":  # queue de cheval, attachée à l'arrière de la tête
		_ponytail(hc, Vector2(-0.17, -0.07), Vector2(-0.31, 0.17), hair, shirt.darkened(0.3))
	draw_circle(hc, 0.19, skin)
	if head == "dos":  # l'arrière de la tête : tout en cheveux (chauve : une couronne en bas)
		if hs != 4:
			draw_circle(hc, 0.19, hair)
		if hs == 2 and acc != "bonnet" and acc != "casquette":
			draw_circle(hc + Vector2(0, -0.10), 0.078, hair.darkened(0.12))
			draw_arc(hc + Vector2(0, -0.10), 0.078, 0, TAU, 14, OUTL, 0.012, true)
	draw_arc(hc, 0.19, 0, TAU, 28, OUTL, 0.014, true)
	if hs == 4:  # chauve : une couronne de cheveux presque horizontale, à hauteur des oreilles
		_bald_crown(hc, head, hair)
	if hs == 3 and head == "dos":  # bouclés vus de dos : que des boucles (on ne voit pas le rond de la tête)
		var mr2 := 0.205 if hat else 0.225
		var mc2 := hc + Vector2(0, 0.0 if hat else -0.03)
		draw_circle(mc2, mr2, hair)
		for j in 7:
			var a := PI * (0.95 + 1.1 * float(j) / 6.0)
			if hat and j >= 2 and j <= 4:
				continue
			draw_circle(mc2 + Vector2(cos(a), sin(a)) * mr2, 0.04, hair)
		for j in 6:  # quelques boucles plus sombres dedans
			var q := mc2 + Vector2(-0.12 + 0.048 * j, -0.06 + 0.07 * float(j % 3))
			draw_circle(q, 0.035, hair.darkened(0.14))
	if hs == 5 and head == "dos":  # queue de cheval qui tombe dans le dos
		_ponytail(hc, Vector2(0.0, 0.02), Vector2(0.0, 0.25), hair.darkened(0.08), shirt.darkened(0.3))
	if hs == 6 and acc != "casquette" and acc != "bonnet":  # en épis (aussi de dos)
		for j in 5:
			var a0 := PI * (1.12 + 0.19 * float(j))
			var tip := hc + Vector2(cos(a0 + 0.08), sin(a0 + 0.08)) * 0.27
			draw_colored_polygon(PackedVector2Array([hc + Vector2(cos(a0 - 0.12), sin(a0 - 0.12)) * 0.17, tip, hc + Vector2(cos(a0 + 0.22), sin(a0 + 0.22)) * 0.17]), hair)
	if head != "dos" and hs != 4:
		var hp := PackedVector2Array()
		for j in 13:
			var a := PI * (1.0 + float(j) / 12.0)
			hp.append(hc + Vector2(cos(a), sin(a)) * 0.195)
		if head == "face":  # frange symétrique
			hp.append(hc + Vector2(0.19, -0.02))
			hp.append(hc + Vector2(0.10, -0.10))
			hp.append(hc + Vector2(0.0, -0.07))
			hp.append(hc + Vector2(-0.10, -0.10))
			hp.append(hc + Vector2(-0.19, -0.02))
		else:
			hp.append(hc + Vector2(0.19, -0.02))
			hp.append(hc + Vector2(0.09, -0.11))
			hp.append(hc + Vector2(-0.04, -0.09))
			hp.append(hc + Vector2(-0.19, -0.02))
		draw_colored_polygon(hp, hair)
		if (hs == 0 or hs == 6) and head == "profil":  # cheveux courts : l'arrière du crâne, jusqu'à la nuque
			var nape := PackedVector2Array([hc + Vector2(-0.045, -0.088), hc + Vector2(-0.05, -0.03), hc + Vector2(-0.045, 0.05), hc + Vector2(-0.085, 0.12)])
			var back := PackedVector2Array()
			for j in 9:
				var a := PI * (0.66 + 0.40 * float(j) / 8.0)
				back.append(hc + Vector2(cos(a), sin(a)) * 0.198)
			nape.append_array(back)
			draw_colored_polygon(nape, hair)
			draw_polyline(back, OUTL, 0.012, true)
		if hs == 1 and head == "profil":  # cheveux longs : ils couvrent aussi le côté de la tête, jusqu'en bas
			var side := PackedVector2Array([hc + Vector2(0.045, -0.12), hc + Vector2(0.035, 0.0), hc + Vector2(0.01, 0.12), hc + Vector2(-0.05, 0.20), hc + Vector2(-0.14, 0.21)])
			var edge := side.duplicate()
			for j in 9:
				var a := PI * (0.78 + 0.62 * float(j) / 8.0)
				side.append(hc + Vector2(cos(a), sin(a)) * 0.2)
			draw_colored_polygon(side, hair)
			draw_polyline(edge, OUTL, 0.012, true)
	if head != "dos" and hs != 4 and not hat:  # reflet sur les cheveux
		draw_arc(hc, 0.16, PI * 1.24, PI * 1.40, 5, Color(hair.lightened(0.4), 0.32), 0.03)
	if head == "face":
		for ex in [-0.065, 0.065]:
			if blink:
				draw_line(hc + Vector2(ex - 0.022, 0.012), hc + Vector2(ex + 0.022, 0.012), Color("#222222"), 0.012)
			else:
				draw_circle(hc + Vector2(ex, 0.01), 0.022, Color("#222222"))
				draw_circle(hc + Vector2(ex + 0.008, 0.002), 0.0075, Color(1, 1, 1, 0.9))
		if angry:  # sourcils froncés, bouche à l'envers
			draw_line(hc + Vector2(-0.10, -0.05), hc + Vector2(-0.04, -0.03), Color("#222222"), 0.014)
			draw_line(hc + Vector2(0.10, -0.05), hc + Vector2(0.04, -0.03), Color("#222222"), 0.014)
			draw_arc(hc + Vector2(0.0, 0.11), 0.04, PI * 1.15, PI * 1.85, 8, Color("#222222"), 0.012)
		elif float(cl.get("_yawn", 0.0)) > 0.25:  # (curiosité) il bâille : grande bouche ouverte
			var yo := float(cl._yawn)
			draw_set_transform(feet + Vector2(0, b) + Vector2(0, u * (hc.y + 0.085)), rot, Vector2(u, u * (0.6 + 0.6 * yo)))
			draw_circle(Vector2.ZERO, 0.045, Color("#5a2a2a"))
			draw_arc(Vector2.ZERO, 0.045, 0, TAU, 12, Color("#222222"), 0.01)
			_person_xf(feet + Vector2(0, b), rot, Vector2(face * u, u))
		else:
			draw_arc(hc + Vector2(0.0, 0.06), 0.045, PI * 0.15, PI * 0.85, 8, Color("#222222"), 0.012)
			for sx in [-0.12, 0.12]:
				draw_circle(hc + Vector2(sx, 0.06), 0.03, Color(0.95, 0.6, 0.6, 0.5))
	elif head == "profil":
		if blink:
			draw_line(hc + Vector2(0.06, 0.012), hc + Vector2(0.10, 0.012), Color("#222222"), 0.012)
			draw_line(hc + Vector2(0.14, 0.012), hc + Vector2(0.17, 0.012), Color("#222222"), 0.012)
		else:
			draw_circle(hc + Vector2(0.08, 0.01), 0.022, Color("#222222"))
			draw_circle(hc + Vector2(0.155, 0.01), 0.018, Color("#222222"))
			draw_circle(hc + Vector2(0.088, 0.002), 0.0075, Color(1, 1, 1, 0.9))
			draw_circle(hc + Vector2(0.161, 0.003), 0.006, Color(1, 1, 1, 0.9))
		if angry:
			draw_line(hc + Vector2(0.05, -0.05), hc + Vector2(0.10, -0.03), Color("#222222"), 0.014)
			draw_line(hc + Vector2(0.18, -0.05), hc + Vector2(0.13, -0.03), Color("#222222"), 0.014)
			draw_arc(hc + Vector2(0.12, 0.11), 0.035, PI * 1.15, PI * 1.85, 6, Color("#222222"), 0.012)
		else:
			draw_arc(hc + Vector2(0.12, 0.06), 0.035, PI * 0.15, PI * 0.85, 6, Color("#222222"), 0.012)
			draw_set_transform(feet + Vector2(0, b) + Vector2(face * u * 0.07, -u * 0.68), 0.0, Vector2(u, u * 0.6))
			draw_circle(Vector2.ZERO, 0.03, Color(0.95, 0.6, 0.6, 0.55))
	if acc != "" and not (acc == "echarpe" and head == "dos"):
		_person_xf(feet + Vector2(0, b), rot, Vector2(face * u, u))
		_accessory(acc, head, hc, hair, T_TOP_COLS[(int(tn.tc) + 4) % T_TOP_COLS.size()] * modulate_person)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if cl.has("co") and cl.get("state", "") == "actif":  # il paie : bulle avec une carte bancaire
		var co: Dictionary = cl.co
		var t := _t_now() - float(co.t0)
		var t1: float = world.checkout_price_at(co) + world.CO_PRICE
		if t >= t1 and t < t1 + world.CO_PAY:
			var bp := feet + Vector2(u * 0.42, -u * 0.98)  # à côté de sa tête, pour ne pas cacher le caissier
			_speech(Rect2(bp - Vector2(u * 0.24, u * 0.30), Vector2(u * 0.48, u * 0.26)), bp + Vector2(-u * 0.12, 0))
			var card := Rect2(bp - Vector2(u * 0.15, u * 0.26), Vector2(u * 0.30, u * 0.18))
			_box(card, Color("#2f6fd1"), 3, true, 1.0)
			draw_rect(Rect2(card.position + Vector2(u * 0.04, u * 0.05), Vector2(u * 0.07, u * 0.05)), Color("#f6d27a"))
	modulate_person = saved_mod
	if int(cl.fache_until) > world.tick_n:  # bulle fâchée
		var bp := feet + Vector2(face * u * 0.05, -u * 1.10)
		var br := maxf(9.0, u * 0.16)
		draw_circle(bp, br + 3, Color.WHITE)
		draw_arc(bp, br + 3, 0, TAU, 20, OUTL, 1.2)
		draw_colored_polygon(PackedVector2Array([bp + Vector2(-3, br + 1), bp + Vector2(3, br + 1), bp + Vector2(0, br + 7)]), Color.WHITE)
		draw_circle(bp, br, Color("#e5534b"))
		var k := br * 0.5
		draw_arc(bp + Vector2(0, k * 0.9), k * 0.7, PI * 1.15, PI * 1.85, 8, Color.WHITE, 1.8)
		draw_line(bp + Vector2(-k * 1.1, -k * 0.9), bp + Vector2(-k * 0.25, -k * 0.45), Color.WHITE, 1.8)
		draw_line(bp + Vector2(k * 1.1, -k * 0.9), bp + Vector2(k * 0.25, -k * 0.45), Color.WHITE, 1.8)


## Passants : ils marchent sur la moitié du trottoir côté rue (devant les clients, qui longent la
## façade), dessinés après eux.
func _draw_passersby(lay: Dictionary) -> void:
	var cell: float = lay.cell
	var light := _daylight(_hour_now())
	# passants
	# ils marchent en boucle, sur une horloge de décor qui tourne même avant l'ouverture
	var span := float(world.sidewalk_x.y - world.sidewalk_x.x + 8)
	for ps in world.passersby:
		var per := float(ps.per)
		var cycle := span * per * 1.6  # un passage, puis une pause hors de l'écran
		var t := fposmod(deco_t - float(ps.t0), cycle)
		var xs: float = float(world.sidewalk_x.x - 4) if ps.dir > 0 else float(world.sidewalk_x.y + 4)
		var px2: float = xs + float(ps.dir) * t / per
		if px2 < world.sidewalk_x.x - 4 or px2 > world.sidewalk_x.y + 4:
			continue
		_draw_person(lay, Vector2(px2, float(world.sidewalk_y) + 0.28), int(ps.dir), int(ps.look), false, true, light, ps.get("tenue", {}))


## Le robot nettoyeur : socle à roues, corps blanc et bleu, tête-écran avec des yeux, gyrophare orange.
func _draw_cleaner(lay: Dictionary, rb: Dictionary, hovered: bool) -> void:
	var u: float = lay.cell
	var c: Vector2 = _robot_center(lay, rb)
	var broken: bool = rb.hs
	var f: float = float(rb.facing)
	var b := _bob(rb.prev, rb.pos, u)
	# chevron au sol : la case que regarde le robot
	var d := Vector2(rb.dir)
	var tip := c + d * u * 0.50
	var side := Vector2(-d.y, d.x)
	if not broken:
		_cv().draw_colored_polygon(PackedVector2Array([tip, tip - d * u * 0.12 + side * u * 0.11, tip - d * u * 0.12 - side * u * 0.11]), Color(0.18, 0.50, 0.88, 0.85))
	var feet := c + Vector2(0, u * (0.10 if stain_view == "haut" else 0.36))
	_cv().draw_set_transform(feet, 0.0, Vector2(1.0, 0.3))
	_cv().draw_circle(Vector2.ZERO, u * 0.32, Color(0, 0, 0, 0.25))
	_cv().draw_set_transform(feet + Vector2(0, b), 0.0, Vector2(f * u, u))
	var body := Color("#b9bec8") if broken else Color("#f4f6fa")
	var blue := Color("#7d8594") if broken else Color("#2f7fe0")
	_box(Rect2(-0.30, -0.16, 0.60, 0.16), Color("#2b2f3a"), 0.07, true, 0.014)
	for wx in [-0.18, 0.18]:
		_cv().draw_circle(Vector2(wx, -0.07), 0.065, Color("#3a3f4b"))
		_cv().draw_circle(Vector2(wx, -0.07), 0.025, Color("#9aa3b2"))
	_box(Rect2(-0.28, -0.52, 0.56, 0.38), body, 0.10, true, 0.014)
	_cv().draw_rect(Rect2(-0.28, -0.30, 0.56, 0.10), blue)
	_cv().draw_circle(Vector2(-0.16, -0.42), 0.03, Color(blue, 0.6))
	_cv().draw_circle(Vector2(-0.08, -0.42), 0.03, Color(blue, 0.35))
	var hx := -0.14
	_box(Rect2(hx, -0.82, 0.28, 0.30), body, 0.09, true, 0.014)
	_box(Rect2(hx + 0.04, -0.77, 0.20, 0.14), Color("#11213a"), 0.045, false)
	if broken:
		for ex in [hx + 0.10, hx + 0.18]:
			_cv().draw_line(Vector2(ex - 0.025, -0.73), Vector2(ex + 0.025, -0.68), Color(0.95, 0.3, 0.3), 0.018)
			_cv().draw_line(Vector2(ex - 0.025, -0.68), Vector2(ex + 0.025, -0.73), Color(0.95, 0.3, 0.3), 0.018)
	elif stain_view == "ecran" and world.stains.has(Vector2i(rb.pos, rb.ry)) and _smooth_t() >= 0.5:
		# l'écran affiche une goutte : il y a une tache sous le robot
		var gc := Vector2(hx + 0.14, -0.69)
		_cv().draw_circle(gc + Vector2(0, 0.012), 0.032, Color("#ffb347"))
		_cv().draw_colored_polygon(PackedVector2Array([gc + Vector2(-0.028, -0.004), gc + Vector2(0.028, -0.004), gc + Vector2(0, -0.055)]), Color("#ffb347"))
	else:
		for ex in [hx + 0.10, hx + 0.17]:
			_cv().draw_arc(Vector2(ex, -0.69), 0.025, PI * 1.05, PI * 1.95, 6, Color("#6fe8ff"), 0.018)
	if not broken and int(rb.get("frotte", -99)) == world.tick_n - 1:  # il vient de nettoyer : bulles de savon
		for k in 6:
			var a := float(k) * 1.1 + _t_now() * 2.0
			_cv().draw_arc(Vector2(cos(a) * 0.30, -0.06 - absf(sin(a * 1.3)) * 0.12), 0.035 + 0.01 * (k % 3), 0, TAU, 10, Color(0.75, 0.9, 1.0, 0.9), 0.012)
	var beacon := Color("#8a8f99") if broken else Color("#ffb347")
	_cv().draw_circle(Vector2(hx + 0.14, -0.86), 0.07, Color(beacon, 0.25))
	_cv().draw_circle(Vector2(hx + 0.14, -0.86), 0.03, beacon)
	_cv().draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_robot_frame(c + Vector2(0, -u * 0.08), u * 1.12, broken, hovered)


# ---------- le coin fruits et légumes : les étals et le drone ----------

const DRONE_UP := 0.50  # le drone vole au-dessus de sa case (en cases) : au-dessus de la tête des clients
const CLAW_MAX := 0.19  # longueur du fil quand la pince atteint le cageot


## État d'un cageot pour le dessin, pendant que le drone le remplace : 0 frais, 1 pourri, -1 vide.
func _etal_state(c: Vector2i) -> float:
	var st := 1.0 if world.rotten.has(c) else 0.0
	for rb in world.robots:
		if rb.get("drone", false) and rb.remplace_c == c:
			var ph := _t_now() - float(rb.remplace_t) + 1.0  # (l'action du tick N se voit de N - 1 à N)
			if ph >= 0.0 and ph < 3.0:
				if ph < float(DRONE_PH.prise):
					return 1.0 if rb.remplace_pourri else 0.0  # la pince descend : il est encore là
				if ph < float(DRONE_PH.pose) - 0.05:
					return -1.0  # remonté ; les frais ne sont pas encore posés
	return st


## Les cageots, de haut en bas (le client d'une case passe devant son cageot et derrière celui du dessous),
## puis l'ombre du drone au sol.
func _draw_etals(lay: Dictionary) -> void:
	if world.etals.is_empty():
		return
	var keys: Array = world.etals.keys()
	keys.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	var t := _t_now()
	for c in keys:
		_draw_etal(_cell_rect(lay, lay.ox + c.x, lay.oy + c.y), c, String(world.etals[c]), _etal_state(c), t)
	for rb in world.robots:
		if rb.get("drone", false):
			var dc: Vector2 = _robot_center(lay, rb)
			draw_set_transform(dc + Vector2(0, lay.cell * 0.30), 0.0, Vector2(1.0, 0.26))
			draw_circle(Vector2.ZERO, lay.cell * 0.30, Color(0, 0, 0, 0.13))
			draw_circle(Vector2.ZERO, lay.cell * 0.18, Color(0, 0, 0, 0.10))
			draw_set_transform(Vector2.ZERO)


## Un cageot incliné au fond de la case (l'allée passe devant, sur la même case) : planche du fond,
## fond du cageot, trois tas du produit, planche de devant avec une petite ardoise de prix. Pourri : les
## couleurs brunissent, des taches de moisi, des mouches et une odeur qui monte.
func _draw_etal(rc: Rect2, c: Vector2i, nm: String, st: float, t: float) -> void:
	var s := rc.size.x
	var o := rc.position
	var wood := Color("#d6a463")
	var wood_d := Color("#a8743c")
	var inner := Color("#7a4f28")
	var ol := Color(0.10, 0.11, 0.15)
	var ow := maxf(1.0, s * 0.012)
	draw_set_transform(o + Vector2(s * 0.5, s * 0.60), 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, s * 0.46, Color(0, 0, 0, 0.12))
	draw_set_transform(Vector2.ZERO)
	var back := Rect2(o + Vector2(s * 0.07, s * 0.05), Vector2(s * 0.86, s * 0.16))
	draw_rect(back, wood_d)
	draw_line(back.position + Vector2(0, back.size.y * 0.5), back.position + Vector2(back.size.x, back.size.y * 0.5), Color(0, 0, 0, 0.18), maxf(1.0, s * 0.008))
	draw_rect(back, ol, false, ow)
	var bed := PackedVector2Array([o + Vector2(s * 0.09, s * 0.21), o + Vector2(s * 0.91, s * 0.21), o + Vector2(s * 0.94, s * 0.43), o + Vector2(s * 0.06, s * 0.43)])
	draw_colored_polygon(bed, inner if st < 0.5 else inner.darkened(0.25))
	if st >= 0.0:  # les produits (pourris : couleurs brunies)
		var rot := st
		ProductView.draw(self, o + Vector2(s * 0.50, s * 0.36), s * 0.25, nm, rot)
		ProductView.draw(self, o + Vector2(s * 0.29, s * 0.44), s * 0.27, nm, rot)
		ProductView.draw(self, o + Vector2(s * 0.71, s * 0.44), s * 0.27, nm, rot)
		if st >= 0.5:
			for d in [Vector2(0.22, 0.33), Vector2(0.47, 0.25), Vector2(0.62, 0.36), Vector2(0.80, 0.30), Vector2(0.36, 0.38)]:
				draw_circle(o + d * s, s * 0.026, Color(0.85, 0.90, 0.78, 0.75))  # moisi
				draw_circle(o + d * s + Vector2(s * 0.012, -s * 0.008), s * 0.014, Color(0.65, 0.75, 0.55, 0.8))
	var front := Rect2(o + Vector2(s * 0.04, s * 0.41), Vector2(s * 0.92, s * 0.17))
	draw_rect(front, wood)
	draw_rect(Rect2(front.position + Vector2(0, front.size.y * 0.78), Vector2(front.size.x, front.size.y * 0.22)), wood_d)
	draw_line(front.position + Vector2(0, front.size.y * 0.45), front.position + Vector2(front.size.x, front.size.y * 0.45), Color(0, 0, 0, 0.15), maxf(1.0, s * 0.008))
	for fx in [0.08, 0.92]:
		draw_circle(o + Vector2(s * fx, s * 0.47), maxf(0.8, s * 0.012), Color(0.25, 0.2, 0.15, 0.8))
	draw_rect(front, ol, false, ow)
	var slate := Rect2(o + Vector2(s * 0.40, s * 0.44), Vector2(s * 0.20, s * 0.10))
	draw_rect(slate, Color("#2b2f36"))
	draw_rect(slate, Color("#c9a26b"), false, maxf(1.0, s * 0.01))
	if s >= 56.0 and world.CATALOGUE.has(nm):
		var font := ThemeDB.fallback_font
		var fs := int(s * 0.075)
		draw_string(font, Vector2(slate.position.x, slate.position.y + slate.size.y * 0.78), str(world.CATALOGUE[nm]), HORIZONTAL_ALIGNMENT_CENTER, slate.size.x, fs, Color(0.95, 0.95, 0.9))
	if st >= 0.5:  # mouches et odeur
		var ctr := o + Vector2(s * 0.5, s * 0.22)
		for k in 3:
			var a := t * (4.0 + float(k)) + float(k) * 2.1 + float(c.x * 3 + c.y)
			var fp := ctr + Vector2(cos(a) * s * 0.30, sin(a * 1.3) * s * 0.09 - s * 0.06)
			var flap := absf(sin(t * 40.0 + float(k)))
			draw_circle(fp + Vector2(-s * 0.012, -s * 0.01), s * (0.008 + 0.008 * flap), Color(1, 1, 1, 0.7))
			draw_circle(fp + Vector2(s * 0.012, -s * 0.01), s * (0.008 + 0.008 * flap), Color(1, 1, 1, 0.7))
			draw_circle(fp, maxf(1.0, s * 0.014), Color(0.08, 0.08, 0.1))
		for k in 2:
			var x0 := o.x + s * (0.38 + 0.24 * float(k))
			var ph := fposmod(t * 0.6 + float(k) * 0.5, 1.0)
			var wv := PackedVector2Array()
			for i in 7:
				var f := float(i) / 6.0
				wv.append(Vector2(x0 + sin(f * 6.0 + t * 3.0 + float(k)) * s * 0.025, o.y + s * (0.18 - 0.16 * f - 0.08 * ph)))
			draw_polyline(wv, Color(0.55, 0.65, 0.25, 0.55 * (1.0 - ph)), maxf(1.0, s * 0.014), true)


## Pollen, le drone : il vole au-dessus de sa case. Quand il remplace un cageot, sa pince descend, attrape
## les produits pourris et les remonte jusque dans le drone (ils disparaissent par la trappe du ventre), puis
## elle ressort avec des produits frais, redescend les poser et remonte. Des mouches le suivent : une de plus
## à chaque cageot pourri ramassé (jusqu'à DRONE_FLIES_MAX).
## Minutage (ph, en ticks depuis le début de remplacer(), qui en dure 3) :
const DRONE_PH := {"bas": 0.40, "prise": 0.55, "haut": 1.00, "avale": 1.25, "rend": 1.55, "pose_bas": 1.95, "pose": 2.10, "fin": 2.55}
const DRONE_FLIES_MAX := 12
const CLAW_IN := -0.25  # la pince rentrée dans le drone (fil négatif : derrière la coque)


func _draw_drone(lay: Dictionary, rb: Dictionary, hovered: bool) -> void:
	var s: float = lay.cell
	var t := _t_now()
	var ground: Vector2 = _robot_center(lay, rb)
	var moving_x := float(rb.pos - rb.prev) if _smooth_t() < 1.0 else 0.0
	var bob := sin(t * 3.2) * s * 0.018
	var c := ground + Vector2(0, -s * DRONE_UP + bob)
	var claw := {"len": 0.0, "open": 0.0, "item": "", "rot": 0.0}
	var hatch := 0.0
	var ph := t - float(rb.remplace_t) + 1.0  # (l'action du tick N se voit de N - 1 à N)
	var nm := String(rb.remplace_nom)
	var look := Vector2(sin(t * 0.7) * 0.6, 0.2)
	var D := DRONE_PH
	var swallowed := true  # (pour les mouches : le cageot pourri en cours est-il déjà dans le drone ?)
	if ph >= 0.0 and ph < 3.0 and nm != "":
		var old_rot := 1.0 if rb.remplace_pourri else 0.0
		look = Vector2(0.0, 1.0)
		swallowed = ph >= float(D.avale)
		if ph < D.bas:  # elle descend, ouverte
			claw.len = lerpf(0.0, CLAW_MAX, BipView.sm(ph / D.bas))
			claw.open = 1.0
		elif ph < D.prise:  # elle se referme sur les produits
			claw.len = CLAW_MAX
			claw.open = 1.0 - (ph - D.bas) / (D.prise - D.bas)
			if ph >= D.prise - 0.04:
				claw.item = nm
				claw.rot = old_rot
		elif ph < D.haut:  # elle remonte avec
			claw.len = lerpf(CLAW_MAX, 0.0, BipView.sm((ph - D.prise) / (D.haut - D.prise)))
			claw.item = nm
			claw.rot = old_rot
			hatch = BipView.sm((ph - D.prise) / (D.haut - D.prise))
		elif ph < D.avale:  # ... et rentre dans le drone, par la trappe
			claw.len = lerpf(0.0, CLAW_IN, BipView.sm((ph - D.haut) / (D.avale - D.haut)))
			claw.item = nm
			claw.rot = old_rot
			hatch = 1.0
			look = Vector2(0.0, -0.6)
		elif ph < D.rend:  # elle ressort, avec des frais
			claw.len = lerpf(CLAW_IN, 0.0, BipView.sm((ph - D.avale) / (D.rend - D.avale)))
			claw.item = nm
			hatch = 1.0
		elif ph < D.pose_bas:  # elle redescend
			claw.len = lerpf(0.0, CLAW_MAX, BipView.sm((ph - D.rend) / (D.pose_bas - D.rend)))
			claw.item = nm
			hatch = 1.0 - BipView.sm((ph - D.rend) / 0.25)
		elif ph < D.pose:  # elle s'ouvre : les frais sont dans le cageot
			claw.len = CLAW_MAX
			claw.open = (ph - D.pose_bas) / (D.pose - D.pose_bas)
			if ph < D.pose - 0.05:
				claw.item = nm
		elif ph < D.fin:  # elle remonte, à vide
			claw.len = lerpf(CLAW_MAX, 0.0, BipView.sm((ph - D.pose) / (D.fin - D.pose)))
			claw.open = 1.0 - (ph - D.pose) / (D.fin - D.pose)
	var P := {"c": c, "s": s, "t": t, "tilt": 0.14 * signf(moving_x), "look": look,
		"blink": fposmod(t * 0.8 + 0.3, 3.1) < 0.09, "hs": bool(rb.hs), "claw": claw, "hatch": hatch}
	_ci.draw_set_transform(Vector2.ZERO)
	DroneView.draw(_ci, P)
	# les mouches qui le suivent : une par cageot pourri ramassé
	var nf := int(rb.get("pourris_ramasses", 0))
	if not swallowed and rb.remplace_pourri:
		nf -= 1
	_drone_flies(c, s, t, mini(nf, DRONE_FLIES_MAX), int(rb.get("pourris_t", -99)))
	if hovered:
		_ci.draw_rect(Rect2(c - Vector2(s * 0.42, s * 0.28), Vector2(s * 0.84, s * 0.56)), Color(1, 1, 1, 0.85), false, 2.0)


## Les mouches autour du drone : chacune tourne sur sa propre boucle (un peu de travers, à sa vitesse) ;
## la dernière arrivée sort de la trappe et rejoint les autres.
func _drone_flies(c: Vector2, s: float, t: float, n: int, born: int) -> void:
	for k in n:
		var sd := float(k) * 1.618
		var r := s * (0.26 + 0.05 * fposmod(sd * 3.1, 1.0))
		var sp := 2.2 + 1.3 * fposmod(sd * 7.3, 1.0)
		var a := t * sp * (1.0 if k % 2 == 0 else -1.0) + sd * 2.4
		var fp := c + Vector2(cos(a) * r, sin(a * 1.4 + sd) * s * 0.13 - s * 0.02)
		if k == n - 1:  # la dernière : elle vient de sortir du drone
			var age := (_t_now() - float(born)) / 1.2
			if age >= 0.0 and age < 1.0:
				fp = (c + Vector2(0, s * 0.10)).lerp(fp, BipView.sm(age))
		var flap := absf(sin(t * 40.0 + float(k) * 1.7))
		var wr := s * (0.008 + 0.008 * flap)
		_ci.draw_colored_polygon(BipView.ell(fp + Vector2(-s * 0.012, -s * 0.010), wr, wr, 10), Color(1, 1, 1, 0.75))
		_ci.draw_colored_polygon(BipView.ell(fp + Vector2(s * 0.012, -s * 0.010), wr, wr, 10), Color(1, 1, 1, 0.75))
		_ci.draw_colored_polygon(BipView.ell(fp, maxf(1.0, s * 0.015), maxf(1.0, s * 0.012), 10), Color(0.08, 0.08, 0.1))


# ---------- le niveau de tri : la tour qui échange les caisses, et la pile à l'affiche mélangée ----------

const TRI_CH := 0.27  # hauteur d'une caisse (en cases)
const TRI_CW := 0.86  # largeur d'une caisse
## Minutage d'un échange (ph, en ticks depuis le début de echanger(), qui en dure 3)
const TRI_PH := {"monte": 0.45, "prise": 0.75, "sort": 1.20, "croise": 1.95, "rentre": 2.40, "fin": 2.85}


## L'affiche par défaut (en unités « largeur de l'affiche = 1 », hauteur _tri_h()) ; chaque caisse en montre une
## bande. Tous les motifs passent d'une caisse à l'autre (rayons de soleil, ruban en arc, macaron, « -50 % »,
## pièces) : une caisse à la mauvaise place casse le dessin.
var _tri_aff: Array = []
var _tri_aff_n := -1


func _tri_affiche() -> Array:
	if _tri_aff_n == world.tri_pile.size():
		return _tri_aff
	var H := _tri_h()
	var out: Array = []
	var ctr := Vector2(0.5, H * 0.5)
	out.append([PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, H), Vector2(0, H)]), Color("#ffd23f")])
	for k in 9:  # les rayons de soleil, depuis le centre du macaron
		var a0 := TAU * (float(k) + 0.25) / 9.0
		var a1 := TAU * (float(k) + 0.75) / 9.0
		out.append([PackedVector2Array([ctr, ctr + Vector2(cos(a0), sin(a0)) * 3.0, ctr + Vector2(cos(a1), sin(a1)) * 3.0]), Color("#ffad2e")])
	# le ruban bleu en arc au-dessus du macaron, semé d'étoiles
	var arc := PackedVector2Array()
	for k in 25:
		var th := PI * (1.0 - float(k) / 24.0)
		arc.append(Vector2(0.5 + 0.43 * cos(th), H * 0.40 - 0.56 * sin(th)))
	for pg in Geometry2D.offset_polyline(arc, 0.065, Geometry2D.JOIN_ROUND, Geometry2D.END_SQUARE):
		out.append([pg, Color("#1f3f7a")])
	for pg in Geometry2D.offset_polyline(arc, 0.050, Geometry2D.JOIN_ROUND, Geometry2D.END_SQUARE):
		out.append([pg, Color("#2f6fc0")])
	for k in 5:
		out.append([_tri_star(arc[2 + 5 * k], 0.045, 0.019, 5), Color.WHITE])
	# le macaron de promo, bord festonné
	out.append([_tri_star(ctr, 0.47, 0.43, 22), Color.WHITE])
	out.append([_tri_star(ctr, 0.44, 0.40, 22), Color("#e8363f")])
	out.append([_tri_circle(ctr, 0.355), Color("#d22a33")])
	# « -50 % » en blanc, sur deux caisses
	var g := 0.14  # demi-hauteur des chiffres
	var y0 := ctr.y - g
	var y1 := ctr.y + g
	var w := 0.026  # demi-épaisseur du trait
	out.append([PackedVector2Array([Vector2(0.16, ctr.y - w), Vector2(0.235, ctr.y - w), Vector2(0.235, ctr.y + w), Vector2(0.16, ctr.y + w)]), Color.WHITE])
	var cinq := PackedVector2Array([Vector2(0.40, y0), Vector2(0.285, y0), Vector2(0.275, ctr.y - 0.005)])
	for k in 13:  # la panse du 5
		var th := -PI * 0.70 + PI * 1.38 * float(k) / 12.0
		cinq.append(Vector2(0.33 + 0.06 * cos(th), ctr.y + 0.065 + 0.075 * sin(th)))
	for pg in Geometry2D.offset_polyline(cinq, w, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
		out.append([pg, Color.WHITE])
	var zero := PackedVector2Array()
	var zi := PackedVector2Array()
	for k in 24:
		var th := TAU * float(k) / 24.0
		zero.append(Vector2(0.534, ctr.y) + Vector2(cos(th) * (0.058 + w), sin(th) * (g + w)))
		zi.append(Vector2(0.534, ctr.y) + Vector2(cos(th) * (0.058 - w), sin(th) * (g - w)))
	out.append([zero, Color.WHITE])
	out.append([zi, Color("#d22a33")])
	var pa := Vector2(0.81, y0 + 0.01)
	var pb := Vector2(0.665, y1 - 0.01)
	var nrm := (pb - pa).normalized().orthogonal() * w
	out.append([PackedVector2Array([pa + nrm, pb + nrm, pb - nrm, pa - nrm]), Color.WHITE])
	for c in [Vector2(0.687, y0 + 0.05), Vector2(0.79, y1 - 0.05)]:
		out.append([_tri_circle(c, 0.044), Color.WHITE])
		out.append([_tri_circle(c, 0.019), Color("#d22a33")])
	# trois grosses pièces (des pyastres) en bas, à cheval sur les deux dernières caisses
	for c in [Vector2(0.21, H * 0.87), Vector2(0.79, H * 0.87), Vector2(0.50, H * 0.905)]:
		out.append([_tri_circle(c, 0.15), Color("#b98400")])
		out.append([_tri_circle(c, 0.125), Color("#f6c21a")])
		out.append([_tri_circle(c, 0.085), Color("#e3ad0c")])
		out.append([_tri_star(c, 0.055, 0.022, 4), Color("#fff3b0")])
	_tri_aff = out
	_tri_aff_n = world.tri_pile.size()
	return out


func _tri_h() -> float:
	return float(world.tri_pile.size()) * TRI_CH * 0.80 / (TRI_CW * 0.86)


func _tri_star(c: Vector2, r0: float, r1: float, n: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in 2 * n:
		var a := -PI / 2.0 + PI * float(k) / float(n)
		p.append(c + Vector2(cos(a), sin(a)) * (r0 if k % 2 == 0 else r1))
	return p


func _tri_circle(c: Vector2, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in 24:
		var a := TAU * float(k) / 24.0
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p


## Une ventouse vue de profil, collée par son bord large (en xf) sur le côté gauche d'une caisse.
func _tri_cup(xf: float, y: float, s: float, ch: float, col: Color) -> void:
	var L := s * 0.09
	var h0 := ch * 0.24  # côté tige
	var h1 := ch * 0.78  # côté caisse : le bord qui colle
	var x0 := xf - L
	var pts := PackedVector2Array([Vector2(x0, y - h0 * 0.5), Vector2(xf - L * 0.18, y - h1 * 0.5), Vector2(xf, y - h1 * 0.5),
		Vector2(xf, y + h1 * 0.5), Vector2(xf - L * 0.18, y + h1 * 0.5), Vector2(x0, y + h0 * 0.5)])
	_ci.draw_colored_polygon(pts, col)
	_ci.draw_polyline(pts + PackedVector2Array([pts[0]]), OUTL, maxf(1.0, s * 0.015))
	_ci.draw_line(Vector2(x0 + L * 0.25, y - h0 * 0.35), Vector2(xf - L * 0.25, y - h1 * 0.36), Color(1, 1, 1, 0.35), maxf(1.0, s * 0.012))


## Une caisse de la pile : cadre en bois, sa bande de l'affiche, son numéro.
func _tri_crate(r: Rect2, num: int, n: int, s: float) -> void:
	var lw := maxf(1.0, s * 0.02)
	_box(r, Color("#b5803f"), s * 0.03, true, lw)
	var pan := Rect2(r.position + Vector2(r.size.x * 0.07, r.size.y * 0.10), Vector2(r.size.x * 0.86, r.size.y * 0.80))
	var H := _tri_h()
	var v0 := H * float(n - num) / float(n)
	var v1 := H * float(n - num + 1) / float(n)
	var band := PackedVector2Array([Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)])
	for e in _tri_affiche():
		for cl in Geometry2D.intersect_polygons(e[0], band):
			var q := PackedVector2Array()
			for v in cl:
				q.append(pan.position + Vector2(v.x * pan.size.x, (v.y - v0) / (v1 - v0) * pan.size.y))
			if q.size() >= 3:
				_ci.draw_colored_polygon(q, e[1])
	_ci.draw_rect(pan, OUTL, false, maxf(1.0, s * 0.012))
	# le numéro, sur une pastille blanche au bord droit du cadre
	var c := Vector2(r.end.x - r.size.x * 0.035, r.position.y + r.size.y * 0.5)  # (à droite : à gauche, ce sont les ventouses)
	var rad := r.size.y * 0.30
	_ci.draw_colored_polygon(_circle_pts(c, rad + maxf(1.0, s * 0.012)), OUTL)
	_ci.draw_colored_polygon(_circle_pts(c, rad), Color.WHITE)
	var fs := int(maxf(7.0, rad * 1.5))
	var font := _font(true)
	var txt := str(num)
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_ci.draw_string(font, c + Vector2(-tw / 2.0, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, OUTL)


func _circle_pts(c: Vector2, r: float, n := 20) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in n:
		var a := TAU * float(k) / float(n)
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p


func _draw_trieuse(lay: Dictionary, rb: Dictionary, hovered: bool) -> void:
	var s: float = lay.cell
	var rp := _cell_rect(lay, lay.ox + world.tri_cell.x, lay.oy + world.tri_cell.y)
	var rt := _cell_rect(lay, lay.ox + world.tri_tour.x, lay.oy + world.tri_tour.y)
	var n: int = world.tri_pile.size()
	var ch := TRI_CH * s
	var cw := TRI_CW * s
	var y0 := rp.end.y - s * 0.10  # bas de la pile
	var px := rp.get_center().x
	var t := _t_now()
	var ph := t - float(rb.ech_t) + 1.0
	var D := TRI_PH
	var anim: bool = ph >= 0.0 and ph < 3.0 and not (rb.ech_avant as Array).is_empty()
	var order: Array = rb.ech_avant if anim else world.tri_pile
	var j: int = rb.ech_j
	# niveau du chariot (entre la caisse j et j + 1)
	var lvl := float(rb.niveau)
	if anim and ph < D.monte:
		lvl = lerpf(float(rb.niveau_avant), float(j), BipView.sm(ph / D.monte))
	var out := 0.0  # les deux caisses tirées hors de la pile (vers la tour)
	var cross := 0.0  # 0 : à leur place ; 1 : échangées
	var grip := 0.0  # pince et ventouses : 0 rentrées, 1 en prise
	if anim:
		if ph < D.monte:
			grip = 0.0
		elif ph < D.prise:
			grip = (ph - D.monte) / (D.prise - D.monte)
		elif ph < D.rentre + 0.2:
			grip = 1.0
		else:
			grip = clampf(1.0 - (ph - D.rentre - 0.2) / (D.fin - D.rentre - 0.2), 0.0, 1.0)
		if ph >= D.prise and ph < D.sort:
			out = BipView.sm((ph - D.prise) / (D.sort - D.prise))
		elif ph >= D.sort and ph < D.croise:
			out = 1.0
			cross = BipView.sm((ph - D.sort) / (D.croise - D.sort))
		elif ph >= D.croise and ph < D.rentre:
			out = 1.0 - BipView.sm((ph - D.croise) / (D.rentre - D.croise))
			cross = 1.0
		elif ph >= D.rentre:
			cross = 1.0
	# --- la tour : un mât, un petit boîtier (le tout petit processeur) en haut, le chariot
	var mx := rt.end.x - s * 0.52  # le mât, au milieu de sa case : on voit les bras
	var top := y0 - float(n) * ch - s * 0.30
	_ci.draw_colored_polygon(_rr_pts(Rect2(rt.position.x + s * 0.08, rt.end.y - s * 0.16, s * 0.84, s * 0.12), s * 0.03), Color("#5b6372"))
	_box(Rect2(mx - s * 0.07, top, s * 0.14, y0 - top + s * 0.02), Color("#9aa6b8"), s * 0.02, true, maxf(1.0, s * 0.02))
	_ci.draw_rect(Rect2(mx - s * 0.02, top + s * 0.05, s * 0.04, y0 - top - s * 0.06), Color("#c9d2de"))
	for k in n + 1:  # les crans du mât
		var yk := y0 - float(k) * ch
		_ci.draw_line(Vector2(mx - s * 0.07, yk), Vector2(mx - s * 0.03, yk), Color(0.3, 0.33, 0.4, 0.7), maxf(1.0, s * 0.012))
	var cpu := Rect2(mx - s * 0.16, top - s * 0.16, s * 0.32, s * 0.18)
	_box(cpu, Color("#3f4656"), s * 0.03, true, maxf(1.0, s * 0.02))
	var thinking: bool = rb.vm.thinking
	var led := Color("#ff6b3d") if thinking and fposmod(t * 4.0, 1.0) < 0.5 else (Color("#57d36b") if not anim else Color("#ffd23f"))
	_ci.draw_colored_polygon(_circle_pts(cpu.get_center() + Vector2(-s * 0.07, 0), s * 0.025), led)
	for k in 3:  # les petites pattes de la puce
		_ci.draw_line(Vector2(cpu.position.x + s * (0.12 + 0.06 * float(k)), cpu.end.y), Vector2(cpu.position.x + s * (0.12 + 0.06 * float(k)), cpu.end.y + s * 0.03), Color("#c9d2de"), maxf(1.0, s * 0.012))
	# le chariot, à hauteur des caisses lvl et lvl + 1
	var cy := y0 - (lvl + 1.0) * ch
	var car := Rect2(mx - s * 0.10, cy - ch * 1.05, s * 0.26, ch * 2.1)
	_box(car, Color("#f2b233"), s * 0.03, true, maxf(1.0, s * 0.02))
	_ci.draw_rect(Rect2(car.position.x + s * 0.03, car.position.y + s * 0.03, s * 0.04, car.size.y - s * 0.06), Color(1, 1, 1, 0.35))
	# deux bras à ventouse rouge (les deux caisses échangées) et un bras à ventouse noire (la caisse du dessus,
	# retenue pendant l'échange) ; les ventouses restent collées sur le côté gauche des caisses
	var rest_l := px - cw * 0.5  # bord gauche de la pile au repos
	var pull := out * s * 0.22  # de combien les deux caisses sont tirées hors de la pile
	var swing := s * 0.12 * sin(PI * cross)  # la caisse du bas repart un peu vers la pile pour croiser l'autre
	var retr := car.end.x + s * 0.11  # bord d'une ventouse rentrée
	var aw := maxf(3.0, s * 0.06)
	var cups: Array = []  # [x du bord qui colle, y, couleur]
	for k in 2:
		var yk := y0 - (lvl + 0.5 + float(k)) * ch
		if anim and grip > 0.0 and cross > 0.0:  # pendant le croisement, chaque ventouse suit sa caisse
			yk = y0 - (lvl + 0.5 + lerpf(float(k), float(1 - k), cross)) * ch
		var xf := retr
		if anim:
			xf = lerpf(retr, rest_l - pull + (swing if k == 0 else 0.0), grip)
		_ci.draw_line(Vector2(car.end.x, yk), Vector2(xf - s * 0.08, yk), OUTL, aw)
		_ci.draw_line(Vector2(car.end.x, yk), Vector2(xf - s * 0.08, yk), Color("#c9d2de"), aw - 2.0)
		cups.append([xf, yk, Color("#e8363f"), j + k if anim else n])
	if lvl + 2.0 < float(n) or (anim and j + 2 < n):  # le bras qui retient la caisse du dessus
		var yc := y0 - (float(j) + 2.5) * ch if anim else cy - ch * 1.5
		var cx0 := car.end.x - s * 0.04
		var xf2 := lerpf(retr, rest_l, grip) if anim else retr
		_ci.draw_line(Vector2(cx0, car.position.y), Vector2(cx0, yc), OUTL, aw)
		_ci.draw_line(Vector2(cx0, car.position.y), Vector2(cx0, yc), Color("#f2b233"), aw - 2.0)
		_ci.draw_line(Vector2(cx0 - aw * 0.4, yc), Vector2(xf2 - s * 0.08, yc), OUTL, aw)
		_ci.draw_line(Vector2(cx0 - aw * 0.4 + 1.0, yc), Vector2(xf2 - s * 0.08, yc), Color("#f2b233"), aw - 2.0)
		cups.append([xf2, yc, Color("#262a33"), j + 2 if anim else n])
	# --- la pile (caisses vues de face, sans profondeur pour l'instant)
	var rects: Array = []
	for k in n:
		var dy := 0.0
		var dx := 0.0
		if anim and (k == j or k == j + 1):
			dx = -pull + (swing if k == j else 0.0)
			var up := 1.0 if k == j else -1.0  # celle du bas monte, celle du haut descend
			dy = -up * cross * ch
		rects.append(Rect2(px - cw * 0.5 + dx, y0 - float(k + 1) * ch + dy, cw, ch * 0.96))
	for k in n + 1:  # chaque ventouse juste après sa caisse : une caisse qui passe devant la cache
		if k < n:
			_tri_crate(rects[k], int(order[k]), n, s)
		for cp: Array in cups:
			if int(cp[3]) == k or (k == n and int(cp[3]) > n):
				_tri_cup(cp[0], cp[1], s, ch, cp[2])
	if world.tri_trie_t >= 0 and t - float(world.tri_trie_t) < 6.0:  # elle est triée : quelques étincelles
		var age := t - float(world.tri_trie_t)
		for k in 6:
			var a := float(k) * 1.05 + age
			var sp := Vector2(px, y0 - float(n) * ch * 0.5) + Vector2(cos(a), sin(a) * 1.6) * s * (0.45 + 0.1 * age)
			_ci.draw_colored_polygon(_tri_star(Vector2.ZERO, s * 0.05, s * 0.02, 4) * Transform2D(0.0, sp), Color(1, 0.95, 0.4, clampf(1.0 - age / 6.0, 0.0, 1.0)))
	if hovered:
		_ci.draw_rect(Rect2(rt.position.x, top - s * 0.2, rp.end.x - rt.position.x, y0 - top + s * 0.3), Color(0.45, 0.85, 1.0, 0.8), false, 2.0)


# ---------- le test incendie (niveau d'évacuation) ----------

const EVAC_VERT := Color("#1f9d4c")


## Sortie de secours dans un mur (calque fixe) : l'ouverture ; le battant et le pictogramme sont
## dessinés à chaque image (_draw_evac_doors), car ils s'animent pendant l'alarme.
func _draw_evac_exit(a: Vector2, b: Vector2, _d: Vector2, t: float, _cell: float) -> void:
	draw_line(a, b, OUTL, t + 2.0)
	draw_line(a, b, Color("#3b4250"), t)


## Les sorties de secours : un battant vert à barre anti-panique (il s'ouvre vers dehors quand
## l'alarme sonne) et, au-dessus, le pictogramme vert, qui s'éclaire pendant l'alarme.
func _draw_evac_doors(lay: Dictionary) -> void:
	var cell: float = lay.cell
	var t := maxf(5.0, cell * 0.16)
	var on: bool = world.evac_alarme_t >= 0
	var op := 0.0
	if on:
		op = clampf((_t_now() - float(world.evac_alarme_t - 1)) / 0.6, 0.0, 1.0)
		op = op * op * (3.0 - 2.0 * op)
	for q in world.evac_sorties:
		if world.cells.get(q, "") != "secours":
			continue
		for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var p: Vector2i = q - dd
			if not _interior(p):
				continue
			var d := Vector2(dd)
			var rc := _cell_rect(lay, lay.ox + p.x, lay.oy + p.y)
			var a: Vector2
			var b: Vector2
			if dd.x != 0:
				var x := rc.end.x if dd.x > 0 else rc.position.x
				a = Vector2(x, rc.position.y)
				b = Vector2(x, rc.end.y)
			else:
				var y := rc.end.y if dd.y > 0 else rc.position.y
				a = Vector2(rc.position.x, y)
				b = Vector2(rc.end.x, y)
			var dir := (b - a).normalized()
			var ln := (b - a).length()
			var leaf := (dir * cos(op * 1.35) + d * sin(op * 1.35)) * ln * 0.96
			draw_line(a, a + leaf, OUTL, t * 0.55 + 2.0)
			draw_line(a, a + leaf, EVAC_VERT, t * 0.55)
			if op < 0.05:  # la barre anti-panique, côté magasin
				var inn := -d * t * 0.45
				draw_line(a + leaf * 0.18 + inn, a + leaf * 0.82 + inn, Color("#e9ecef"), maxf(1.5, t * 0.22))
			# pictogramme « sortie de secours », accroché au-dessus, côté magasin
			var mid := (a + b) / 2.0
			var sz := Vector2(cell * 0.62, cell * 0.28)
			var ctr := mid - d * cell * 0.36 + Vector2(0, -cell * 0.40)
			if dd.x == 0:
				ctr = mid - d * cell * 0.30
			var sr := Rect2(ctr - sz / 2.0, sz)
			if on:
				var gl := 0.55 + 0.25 * sin(_t_now() * 6.0)
				draw_texture_rect(_glow(), sr.grow(cell * 0.22), false, Color(0.3, 1.0, 0.5, gl))
			_box(sr, Color("#2fbf5f") if on else EVAC_VERT, cell * 0.04, true, 1.0)
			var u := sz.y
			var o := sr.position
			var w := Color.WHITE
			var lw := maxf(1.0, u * 0.09)
			# le bonhomme qui court (à gauche) et la porte (à droite)
			draw_circle(o + Vector2(u * 0.55, u * 0.24), u * 0.10, w)
			draw_line(o + Vector2(u * 0.50, u * 0.36), o + Vector2(u * 0.40, u * 0.62), w, lw)
			draw_line(o + Vector2(u * 0.40, u * 0.62), o + Vector2(u * 0.62, u * 0.84), w, lw)
			draw_line(o + Vector2(u * 0.40, u * 0.62), o + Vector2(u * 0.22, u * 0.80), w, lw)
			draw_line(o + Vector2(u * 0.48, u * 0.42), o + Vector2(u * 0.70, u * 0.48), w, lw)
			draw_line(o + Vector2(u * 0.48, u * 0.42), o + Vector2(u * 0.28, u * 0.38), w, lw)
			draw_rect(Rect2(o + Vector2(sz.x - u * 0.62, u * 0.16), Vector2(u * 0.36, u * 0.70)), w, false, lw)
			draw_line(o + Vector2(u * 0.86, u * 0.52), o + Vector2(sz.x - u * 0.70, u * 0.52), w, lw)
			draw_colored_polygon(PackedVector2Array([o + Vector2(sz.x - u * 0.70, u * 0.40), o + Vector2(sz.x - u * 0.58, u * 0.52), o + Vector2(sz.x - u * 0.70, u * 0.64)]), w)


## Les flèches au sol (elles s'allument une à une, dans l'ordre où la centrale les pose ; pendant
## l'alarme, elles brillent), puis les pompiers.
func _draw_evac(lay: Dictionary) -> void:
	var cell: float = lay.cell
	var tn := _t_now()
	var on: bool = world.evac_alarme_t >= 0
	var glow := 0.0
	if on:
		glow = clampf((tn - float(world.evac_alarme_t - 1)) / 0.5, 0.0, 1.0) * (0.75 + 0.25 * sin(tn * 5.0))
	for c in world.evac_fleches:
		var k := clampf((tn - float(int(world.evac_fleche_t[c]) - 1)) / 0.35, 0.0, 1.0)
		if k <= 0.0:
			continue
		var rc := _cell_rect(lay, lay.ox + c.x, lay.oy + c.y)
		var dv := Vector2(world.evac_fleches[c] - c)
		if k < 1.0:  # un petit éclair quand elle s'allume
			draw_circle(rc.get_center(), cell * (0.15 + 0.35 * k), Color(0.6, 1.0, 0.7, 0.45 * (1.0 - k)))
		if glow > 0.0:
			draw_texture_rect(_glow(), rc.grow(-cell * 0.05), false, Color(0.25, 1.0, 0.45, 0.45 * glow))
		_evac_arrow(rc.get_center(), dv, cell * (0.55 + 0.45 * k), Color("#2fd36a") if on else EVAC_VERT, k)
	_draw_evac_doors(lay)
	var pfs: Array = world.evac_pompiers.duplicate()
	pfs.sort_custom(func(p1, p2): return _evac_vp(p1).y < _evac_vp(p2).y)
	for pf in pfs:
		_draw_pompier(lay, pf)


## Une flèche peinte au sol, centrée en c, pointant vers dv, de longueur s (environ une case).
func _evac_arrow(c: Vector2, dv: Vector2, s: float, col: Color, a: float) -> void:
	var f := dv.normalized()
	var n := f.orthogonal()
	var pts := PackedVector2Array([c - f * s * 0.30 + n * s * 0.09, c + f * s * 0.04 + n * s * 0.09, c + f * s * 0.04 + n * s * 0.22,
		c + f * s * 0.34, c + f * s * 0.04 - n * s * 0.22, c + f * s * 0.04 - n * s * 0.09, c - f * s * 0.30 - n * s * 0.09])
	draw_colored_polygon(pts, Color(col, 0.92 * a))
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, Color(1, 1, 1, 0.85 * a), maxf(1.0, s * 0.035))


## Position affichée (en cases) d'un pompier : il marche en continu vers sa case suivante.
func _evac_vp(pf: Dictionary) -> Vector2:
	var ph := clampf(_t_now() - float(int(pf.t) - 1), 0.0, 1.0)
	if pf.etat == "marche":
		return Vector2(pf.prev).lerp(Vector2(pf.pos), ph)
	if pf.etat == "sorti":
		var ph2 := clampf(_t_now() - float(int(pf.t) - 1), 0.0, 2.0)
		return Vector2(pf.pos) + Vector2(pf.sortie - pf.pos) * ph2
	return Vector2(pf.pos)


## Un robot de test déguisé en pompier : veste bleu marine à bandes jaunes, casque rouge ; tête de
## robot (visière, yeux bleus). Vu de profil, de face (il descend, ou il attend) ou de dos (il monte).
func _draw_pompier(lay: Dictionary, pf: Dictionary) -> void:
	var u: float = lay.cell
	var vp := _evac_vp(pf)
	var tn := _t_now()
	var fade := 1.0
	var dv := Vector2i.ZERO
	var moving := false
	var ph := clampf(tn - float(int(pf.t) - 1), 0.0, 2.0)
	if pf.etat == "marche":
		dv = pf.pos - pf.prev
		moving = true
	elif pf.etat == "sorti":
		dv = pf.sortie - pf.pos
		moving = ph < 2.0
		fade = clampf(1.6 - ph, 0.0, 1.0)
		if fade <= 0.0:
			return
	var c := Vector2(lay.x0 + (lay.ox + vp.x + 0.5) * u, lay.y0 + (lay.oy + vp.y + 0.5) * u)
	var vert := 1 if dv == Vector2i.ZERO else (signi(dv.y) if dv.x == 0 else 0)
	var face := 1.0 if dv.x >= 0 else -1.0
	var feet := c + Vector2(0, u * 0.36)
	var tt := tn
	var b := -absf(sin(tt * PI * 2.0)) * u * 0.025 if moving else 0.0
	var m := Color(1, 1, 1, fade)
	var navy := Color("#22305a") * m
	var navy_d := Color("#18213f") * m
	var jaune := Color("#f4cf1d") * m
	var argent := Color("#dfe4ea") * m
	var rouge := Color("#d7262b") * m
	var rouge_d := Color("#a51b20") * m
	var metal := Color("#c3cad5") * m
	var botte := Color("#15171c") * m
	var ol := Color(OUTL, fade)
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.33))
	draw_circle(Vector2.ZERO, u * 0.22, Color(0, 0, 0, 0.20 * fade))
	draw_set_transform(feet + Vector2(0, b), 0.0, Vector2((face if vert == 0 else 1.0) * u, u))
	var w := 0.014
	var stp := sin(tt * PI * 2.0) if moving else 0.0
	if vert == 0:
		# jambes (bottes noires), qui se croisent en marchant
		var lx1 := -0.04 + stp * 0.07 if moving else -0.07
		var lx2 := -0.04 - stp * 0.07 if moving else 0.0
		for lg in [[lx2, navy_d, botte.darkened(0.2)], [lx1, navy, botte]]:
			_box(Rect2(lg[0], -0.24, 0.085, 0.20), lg[1], 0.03, true, w)
			_box(Rect2(lg[0] - 0.005, -0.08, 0.11, 0.08), lg[2], 0.025, true, w)
		# veste, avec ses deux bandes jaunes (et un liseré argent)
		_box(Rect2(-0.15, -0.57, 0.30, 0.38), navy, 0.12, true, w)
		for yb in [-0.43, -0.29]:
			draw_rect(Rect2(-0.148, yb, 0.296, 0.045), jaune)
			draw_rect(Rect2(-0.148, yb + 0.017, 0.296, 0.011), argent)
		# bras qui balance
		var sw := stp * 0.08
		draw_line(Vector2(0.0, -0.50), Vector2(0.05 + sw, -0.30), ol, 0.085)
		draw_line(Vector2(0.0, -0.50), Vector2(0.05 + sw, -0.30), navy.lightened(0.08), 0.06)
		draw_rect(Rect2(0.025 + sw, -0.36, 0.05, 0.02), jaune)
		draw_circle(Vector2(0.055 + sw, -0.28), 0.03, botte)
		# tête de robot, visière et œil
		_box(Rect2(-0.11, -0.77, 0.22, 0.21), metal, 0.06, true, w)
		_box(Rect2(0.01, -0.71, 0.10, 0.08), Color("#1b2230") * m, 0.025, false)
		draw_circle(Vector2(0.075, -0.67), 0.018, Color("#5fd3ff") * m)
		draw_rect(Rect2(-0.06, -0.60, 0.12, 0.03), Color("#9aa3b0") * m)  # cou
		# casque rouge, visière en avant, insigne doré
		var dome := PackedVector2Array()
		for k in 13:
			var an := PI + PI * float(k) / 12.0
			dome.append(Vector2(0.005 + cos(an) * 0.135, -0.735 + sin(an) * 0.125))
		draw_colored_polygon(dome, rouge)
		var dl := dome.duplicate()
		draw_polyline(dl, ol, w)
		draw_line(Vector2(-0.14, -0.735), Vector2(0.20, -0.735), ol, 0.05)
		draw_line(Vector2(-0.135, -0.735), Vector2(0.195, -0.735), rouge_d, 0.03)
		draw_line(Vector2(-0.02, -0.855), Vector2(-0.02, -0.75), rouge_d, 0.02)  # la crête
		draw_circle(Vector2(0.07, -0.79), 0.028, Color("#f2c230") * m)
	else:
		# de face (vert = 1) ou de dos (vert = -1) : les jambes côte à côte
		var up1 := maxf(0.0, stp) * 0.03
		var up2 := maxf(0.0, -stp) * 0.03
		for lg in [[-0.10, up1], [0.015, up2]]:
			_box(Rect2(lg[0], -0.24 - lg[1], 0.085, 0.20), navy_d, 0.03, true, w)
			_box(Rect2(lg[0] - 0.01, -0.08 - lg[1], 0.105, 0.08), botte, 0.025, true, w)
		_box(Rect2(-0.17, -0.57, 0.34, 0.38), navy, 0.12, true, w)
		for yb in [-0.43, -0.29]:
			draw_rect(Rect2(-0.168, yb, 0.336, 0.045), jaune)
			draw_rect(Rect2(-0.168, yb + 0.017, 0.336, 0.011), argent)
		if vert < 0:  # dans le dos, une bande en plus et le casque vu de derrière (couvre-nuque)
			draw_rect(Rect2(-0.10, -0.53, 0.20, 0.04), jaune)
		for sd in [-1.0, 1.0]:  # les bras, le long du corps
			draw_line(Vector2(0.15 * sd, -0.50), Vector2(0.19 * sd, -0.30 + sd * stp * 0.02), ol, 0.085)
			draw_line(Vector2(0.15 * sd, -0.50), Vector2(0.19 * sd, -0.30 + sd * stp * 0.02), navy.lightened(0.08), 0.06)
			draw_circle(Vector2(0.19 * sd, -0.28 + sd * stp * 0.02), 0.03, botte)
		_box(Rect2(-0.12, -0.77, 0.24, 0.21), metal, 0.06, true, w)
		draw_rect(Rect2(-0.06, -0.60, 0.12, 0.03), Color("#9aa3b0") * m)
		if vert > 0:  # la visière et les deux yeux
			_box(Rect2(-0.09, -0.71, 0.18, 0.08), Color("#1b2230") * m, 0.03, false)
			for ex in [-0.042, 0.042]:
				draw_circle(Vector2(ex, -0.67), 0.018, Color("#5fd3ff") * m)
		var dome2 := PackedVector2Array()
		for k in 13:
			var an2 := PI + PI * float(k) / 12.0
			dome2.append(Vector2(cos(an2) * 0.145, -0.735 + sin(an2) * 0.13))
		if vert < 0:  # couvre-nuque
			_box(Rect2(-0.13, -0.745, 0.26, 0.09), rouge_d, 0.03, true, w)
		draw_colored_polygon(dome2, rouge)
		draw_polyline(dome2, ol, w)
		draw_line(Vector2(-0.16, -0.735), Vector2(0.16, -0.735), ol, 0.05)
		draw_line(Vector2(-0.155, -0.735), Vector2(0.155, -0.735), rouge_d, 0.03)
		draw_line(Vector2(0, -0.865), Vector2(0, -0.75), rouge_d, 0.02)
		if vert > 0:
			draw_circle(Vector2(0, -0.80), 0.03, Color("#f2c230") * m)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## La centrale incendie : une armoire rouge sur pied, avec son écran, ses voyants et le gyrophare.
func _draw_centrale(lay: Dictionary, rb: Dictionary, hovered: bool) -> void:
	var cell: float = lay.cell
	var rc := _cell_rect(lay, lay.ox + rb.pos, lay.oy + rb.ry)
	var tn := _t_now()
	var on: bool = world.evac_alarme_t >= 0
	var cx := rc.get_center().x
	_ci.draw_set_transform(Vector2(cx, rc.end.y - cell * 0.12), 0.0, Vector2(1.0, 0.33))
	_ci.draw_circle(Vector2.ZERO, cell * 0.34, Color(0, 0, 0, 0.20))
	_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_box(Rect2(Vector2(cx - cell * 0.05, rc.end.y - cell * 0.30), Vector2(cell * 0.10, cell * 0.18)), Color("#7d8594"), 1.0, true, 1.0)
	_box(Rect2(Vector2(cx - cell * 0.22, rc.end.y - cell * 0.15), Vector2(cell * 0.44, cell * 0.06)), Color("#5d6573"), cell * 0.02, true, 1.0)
	var cab := Rect2(Vector2(cx - cell * 0.32, rc.position.y + cell * 0.06), Vector2(cell * 0.64, cell * 0.60))
	_box(cab, Color("#c62828") if not rb.hs else Color("#7a5555"), cell * 0.06, true, 1.4)
	_box(Rect2(cab.position + Vector2(cell * 0.03, cell * 0.03), Vector2(cab.size.x - cell * 0.06, cell * 0.06)), Color("#e05151"), cell * 0.03, false)
	# l'écran : le nombre de flèches allumées (ou « ALARME » pendant le test)
	var scr := Rect2(cab.position + Vector2(cell * 0.08, cell * 0.12), Vector2(cab.size.x - cell * 0.16, cell * 0.20))
	_box(scr, Color("#10261a"), cell * 0.02, true, 1.0)
	var fs := cell * 0.12
	if fs >= 5.0:
		var txt := ("ALARME" if fmod(tn, 0.8) < 0.55 else "") if on else str(world.evac_fleches.size())
		_ci.draw_string(_font(true), Vector2(scr.position.x, scr.get_center().y + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_CENTER, scr.size.x, int(fs), Color("#ff6a5a") if on else Color("#5df08c"))
	# trois voyants : sous tension, calcul en cours, alarme
	var busy: bool = not rb.hs and not rb.vm.done and not on
	var leds := [Color("#3ddc6a"), Color("#ffb22e") if busy and fmod(tn * 2.0, 1.0) < 0.5 else Color("#6b4a1c"),
		Color("#ff3b30") if on and fmod(tn * 2.5, 1.0) < 0.5 else Color("#5c1c1c")]
	for k in 3:
		var lc := Vector2(cab.position.x + cell * (0.16 + 0.16 * k), cab.end.y - cell * 0.12)
		_ci.draw_circle(lc, cell * 0.04, OUTL)
		_ci.draw_circle(lc, cell * 0.03, leds[k])
	# le gyrophare, sur le dessus
	var bc := Vector2(cx, cab.position.y - cell * 0.02)
	if on:
		_ci.draw_texture_rect(_glow(), Rect2(bc - Vector2(cell * 0.45, cell * 0.45), Vector2(cell * 0.9, cell * 0.9)), false, Color(1.0, 0.15, 0.1, 0.55 + 0.35 * sin(tn * 9.0)))
	_box(Rect2(bc + Vector2(-cell * 0.12, -cell * 0.02), Vector2(cell * 0.24, cell * 0.05)), Color("#3a3f4a"), cell * 0.01, true, 1.0)
	var dome := PackedVector2Array()
	for k in 11:
		var an := PI + PI * float(k) / 10.0
		dome.append(bc + Vector2(cos(an) * cell * 0.10, sin(an) * cell * 0.12))
	_ci.draw_colored_polygon(dome, Color("#ff4a3d") if on and fmod(tn * 2.0, 0.5) < 0.3 else Color("#b8322c"))
	_ci.draw_polyline(dome, OUTL, 1.0)
	_ci.draw_line(bc + Vector2(-cell * 0.05, -cell * 0.08), bc + Vector2(-cell * 0.02, -cell * 0.03), Color(1, 1, 1, 0.6), maxf(1.0, cell * 0.02))
	if hovered:
		_ci.draw_rect(rc.grow(-2.0), Color(1, 1, 1, 0.55), false, 2.0)


## L'éclairage d'alarme : la lumière baisse, et deux gyrophares (sur la centrale et près de la porte)
## balaient le magasin de leurs faisceaux rouges.
func _draw_gyrophare(lay: Dictionary) -> void:
	var cell: float = lay.cell
	var bb := _interior_bounds()
	var r0 := _cell_rect(lay, lay.ox + bb.position.x, lay.oy + bb.position.y)
	var r1 := _cell_rect(lay, lay.ox + bb.end.x - 1, lay.oy + bb.end.y - 1)
	var area := Rect2(r0.position, r1.end - r0.position)
	var since := _t_now() - float(world.evac_alarme_t - 1)
	var on := clampf(since / 0.5, 0.0, 1.0)
	var rt := Time.get_ticks_msec() / 1000.0
	_ci.draw_rect(area, Color(0.30, 0.0, 0.03, 0.18 * on))
	var beacons: Array = []
	for rb in world.robots:
		if rb.get("centrale", false):
			var rc := _cell_rect(lay, lay.ox + rb.pos, lay.oy + rb.ry)
			beacons.append(Vector2(rc.get_center().x, rc.position.y + cell * 0.0))
	for e in world.evac_sorties:  # (au-dessus de la porte d'entrée, côté magasin)
		if world.cells.get(e, "") == "entree":
			var re := _cell_rect(lay, lay.ox + e.x, lay.oy + e.y - 1)
			beacons.append(Vector2(re.get_center().x, re.end.y - cell * 0.05))
	var flash := 0.0
	for bi in beacons.size():
		var bc: Vector2 = beacons[bi]
		var ang := rt * TAU * 0.6 + float(bi) * 1.9
		for beam in 2:
			var a0 := ang + PI * float(beam)
			var pts := PackedVector2Array([bc])
			var cols := PackedColorArray([Color(1.0, 0.12, 0.08, 0.34 * on)])
			for k in 17:
				var a := a0 - 0.32 + 0.64 * float(k) / 16.0
				var dv := Vector2(cos(a), sin(a))
				var ln := 1e6
				if dv.x > 0.0001:
					ln = minf(ln, (area.end.x - bc.x) / dv.x)
				elif dv.x < -0.0001:
					ln = minf(ln, (area.position.x - bc.x) / dv.x)
				if dv.y > 0.0001:
					ln = minf(ln, (area.end.y - bc.y) / dv.y)
				elif dv.y < -0.0001:
					ln = minf(ln, (area.position.y - bc.y) / dv.y)
				pts.append(bc + dv * maxf(0.0, ln))
				cols.append(Color(1.0, 0.12, 0.08, 0.04 * on))
			_ci.draw_polygon(pts, cols)
		flash = maxf(flash, pow(maxf(0.0, cos(ang - PI * 0.75)), 8.0))
	_ci.draw_rect(area, Color(1.0, 0.1, 0.05, 0.08 * flash * on))
