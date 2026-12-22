extends "res://scripts/rail_view.gd"
## Calque de personnages pour les écrans d'accueil : ils sont dessinés exactement comme dans le jeu
## (même code), à n'importe quelle taille. L'écran d'accueil remplit `people` à chaque image :
##   {"feet": pieds (repère virtuel 1600 × 900), "u": taille d'une case (virtuelle), "tenue": {...},
##    "look": int, "face": 1 ou -1, "moving": bool, "vert": 0 / -1 (de dos) / 1 (de face),
##    "items": articles (sac dehors, caddie dedans), "cart": bool, "inside": bool (dans le magasin),
##    "phase": décalage de la marche (secondes), "pace": pas par seconde}

class FakeWorld:
	var sidewalk_y := 0
	var tick_n := 0
	var clients: Array = []
	var cells := {}
	var store := true
	var stains := {}

var host = null  # l'écran d'accueil (pour passer du repère virtuel à l'écran)
var people: Array = []
var _w_in := FakeWorld.new()
var _w_out := FakeWorld.new()


func _ready() -> void:
	_w_in.sidewalk_y = 1000000  # tout le monde « dans le magasin » (caddie, panier)
	_w_out.sidewalk_y = -1000000  # tout le monde dehors (sac de courses)


func _process(_delta: float) -> void:
	pass


func _draw() -> void:
	if host == null:
		return
	var sc: float = host._sc
	for p in people:
		var su: float = float(p.u) * sc
		var feet: Vector2 = host.to_screen(p.feet)
		var inside: bool = p.get("inside", false)
		world = _w_in if inside else _w_out
		var c := feet - Vector2(0, 0.36 * su)
		var vp := c / su - Vector2(0.5, 0.5)
		if not inside:
			vp.y -= FACADE_H - 1.0
		deco_t = (float(host.t) + float(p.get("phase", 0.0))) * float(p.get("pace", 1.6))
		modulate_person = p.get("tint", Color.WHITE)
		var fake := {"state": "decor", "x": 0, "ry": 0, "face": int(p.get("face", 1)), "cart": bool(p.get("cart", false)),
			"look": int(p.get("look", 0)), "fache_until": 0, "tenue": p.get("tenue", {}), "items": int(p.get("items", 0)),
			"wt": Vector2i.ZERO, "wf": Vector2i.ZERO, "pwt": Vector2i.ZERO, "pwf": Vector2i.ZERO, "ws": 0,
			"_vp": vp, "_moving": bool(p.get("moving", false)), "_vert": int(p.get("vert", 0))}
		if not p.get("hold", true):
			fake["_nohold"] = true
		var lay := {"cell": su, "x0": 0.0, "y0": 0.0, "ox": 0, "oy": 0, "cols": 1, "rows": 1}
		_draw_client(lay, fake)
	modulate_person = Color.WHITE
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
