extends RefCounted
## Déblocage progressif : parcourt l'arbre et refuse ce que le niveau n'autorise pas.
## Les fonctionnalités sont définies sur les TYPES DE NOEUDS de l'arbre, pas sur du texte.

## fonctionnalité -> {niveau où elle arrive, description}
const FEATURES := {
	"boucle_while": {"niveau": 1, "nom": "la boucle while"},
	"conditions": {"niveau": 2, "nom": "les conditions (if, comparaisons, and/or/not)"},
	"variables": {"niveau": 3, "nom": "les variables"},
	"arithmetique": {"niveau": 3, "nom": "les calculs (+ - * / // % **)"},
	"boucle_for": {"niveau": 4, "nom": "la boucle for"},
	"fonctions": {"niveau": 5, "nom": "les fonctions (def, return)"},
	"listes": {"niveau": 6, "nom": "les listes ([], append, len, t[k])"},
	"dictionnaires": {"niveau": 7, "nom": "les dictionnaires ({}, d[cle], cle in d)"},
}

var syntaxe: Array = []
var api: Array = []
var builtins: Array = []
var errs: Array = []
var defs: Array = []  # fonctions écrites par le joueur dans ce programme
var connues: Array = []  # toutes les fonctions de robot du jeu (même celles d'autres niveaux)


## Retourne une liste d'erreurs {"line", "msg"} (vide si tout est autorisé).
func check(ast: Array, p_syntaxe: Array, p_api: Array, p_builtins: Array) -> Array:
	syntaxe = p_syntaxe
	api = p_api
	builtins = p_builtins
	errs = []
	defs = []
	_collect_defs(ast)
	_block(ast)
	errs.sort_custom(func(a, b): return a.line < b.line)
	return errs


func _collect_defs(stmts: Array) -> void:
	for st in stmts:
		if st is Dictionary:
			if st.k == "def":
				defs.append(st.name)
			for key in ["body", "orelse"]:
				if st.has(key) and st[key] is Array:
					_collect_defs(st[key])


func _need(feature: String, label: String, line: int) -> void:
	if syntaxe.has(feature):
		return
	var info: Dictionary = FEATURES[feature]
	errs.append({"line": line, "msg": "%s n'est pas encore disponible ici. Tu débloqueras plus loin : %s." % [
		label, info.nom]})


func _block(stmts: Array) -> void:
	for s in stmts:
		_stmt(s)


func _stmt(s: Dictionary) -> void:
	match s.k:
		"expr":
			_expr(s.value)
		"assign":
			_need("variables", "L'affectation « %s = ... »" % s.name, s.line)
			_expr(s.value)
		"unpack":
			_need("variables", "L'affectation « %s = ... »" % ", ".join(s.names), s.line)
			if s.has("targets"):
				_need("listes", "La modification d'un élément « t[k] = ... »", s.line)
				for tg in s.targets:
					if tg.k == "index":
						_expr(tg.obj)
						_expr(tg.idx)
			_expr(s.value)
		"setitem", "augitem":
			_need("listes", "La modification d'un élément « t[k] = ... »", s.line)
			_expr(s.obj)
			_expr(s.idx)
			_expr(s.value)
		"foreach":
			_need("boucle_for", "« for »", s.line)
			_need("listes", "« for ... in » sur une liste", s.line)
			_expr(s.iter)
			_block(s.body)
		"augassign":
			_need("variables", "L'affectation « %s %s= ... »" % [s.name, s.op], s.line)
			_need("arithmetique", "Le calcul « %s »" % s.op, s.line)
			_expr(s.value)
		"if":
			_need("conditions", "« if »", s.line)
			_expr(s.test)
			_block(s.body)
			_block(s.orelse)
		"while":
			_need("boucle_while", "« while »", s.line)
			_expr(s.test)
			_block(s.body)
		"for":
			_need("boucle_for", "« for »", s.line)
			if not builtins.has("range"):
				errs.append({"line": s.line, "msg": "range(...) n'est pas disponible à ce niveau."})
			for a in s.args:
				_expr(a)
			_block(s.body)
		"def":
			_need("fonctions", "« def »", s.line)
			if api.has(s.name) or builtins.has(s.name) or s.name == "range":
				errs.append({"line": s.line, "msg": "« %s » est déjà une fonction du robot ou de Python : choisis un autre nom." % s.name})
			_block(s.body)
		"return":
			if s.value != null:
				_expr(s.value)
		"break", "continue":
			pass
		"pass":
			pass


func _expr(e: Dictionary) -> void:
	match e.k:
		"num", "str", "const":
			pass
		"name":
			# un nom de fonction sans parenthèses (« avancer ») : ce n'est pas une variable ; l'erreur
			# (parenthèses oubliées) est signalée à l'exécution de la ligne
			if not (api.has(e.id) or builtins.has(e.id) or defs.has(e.id) or connues.has(e.id)):
				_need("variables", "La variable « %s »" % e.id, e.line)
		"call":
			pass  # une fonction inconnue n'est signalée qu'à l'exécution de la ligne (NameError), comme en Python
			for a in e.args:
				_expr(a)
		"tuple":
			for it in e.items:
				_expr(it)
		"dict":
			_need("dictionnaires", "Le dictionnaire « {...} »", e.line)
			for k in e.keys.size():
				_expr(e.keys[k])
				_expr(e.vals[k])
		"list":
			_need("listes", "La liste « [...] »", e.line)
			for it in e.items:
				_expr(it)
		"index":
			_need("listes", "L'accès à un élément « [...] »", e.line)
			_expr(e.obj)
			_expr(e.idx)
		"method":
			_need("listes", "La méthode « .%s(...) »" % e.name, e.line)
			_expr(e.obj)
			for a in e.args:
				_expr(a)
		"binop":
			_need("arithmetique", "Le calcul « %s »" % e.op, e.line)
			_expr(e.l)
			_expr(e.r)
		"unop":
			if e.op == "not":
				_need("conditions", "« not »", e.line)
			else:
				_need("arithmetique", "Le signe « %s »" % e.op, e.line)
			_expr(e.operand)
		"cmp":
			_need("conditions", "La comparaison « %s »" % e.ops[0], e.line)
			if e.ops.has("in") or e.ops.has("not in"):
				_need("listes", "« in »", e.line)
			_expr(e.left)
			for r in e.rights:
				_expr(r)
		"boolop":
			_need("conditions", "« %s »" % e.op, e.line)
			for v in e.values:
				_expr(v)
