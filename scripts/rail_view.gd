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
	var cols := b.size.x + 2 * MX
	var rows := b.size.y + 2 * MY
	var avail_w := size.x  # l'échelle ne dépend ni de l'éditeur ni des sorties : ouvrir un panneau ne dézoome pas
	var avail_h := size.y - inset_top - inset_bottom
	var cell: float = minf(avail_w / float(cols), avail_h / float(rows)) * zoom
	return {
		"cols": cols, "rows": rows, "cell": cell,
		"x0": (avail_w - cell * cols) / 2.0 + pan.x,
		"y0": inset_top + (avail_h - cell * rows) / 2.0 + pan.y,
		"ox": MX - b.position.x, "oy": MY - b.position.y,
	}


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

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var lay := _layout()
	var lamps: Array = []
	draw_rect(Rect2(Vector2.ZERO, size), C_GRASS)
	_draw_outside(lay, lamps)
	_draw_warehouse(lay, font)
	var slots := _slots()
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
		_draw_robot(lay, world.robots[i], i == hover, _slot(slots, "r" + str(world.robots[i].id)))
	_ci = self


## Noms, « clic : programmer » et bulle de pensée : par-dessus la nuit, pour rester lisibles.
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
		if rb.vm.thinking and not broken:
			_draw_thinking(Rect2(c + Vector2(cell * 0.10, -cell * (0.75 + 0.4 * sl.sc)), Vector2(cell * 0.9, cell * 0.9) * sl.sc))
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
	var moving: bool = it.state == "actif" and it.wt != Vector2i(it.x, it.ry) or (it.state == "actif" and it.pwt != it.pwf and _t_now() < float(it.ws))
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
