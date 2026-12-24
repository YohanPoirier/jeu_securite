extends RefCounted
## Analyse syntaxique : jetons -> arbre syntaxique NEUTRE (dictionnaires).
## L'arbre ne dépend pas de Python : un autre langage pourra produire le même arbre.
##
## Instructions : expr, assign, augassign, if, while, for, break, continue, pass, def, return
## Instructions (suite) : unpack (a, b = ...), setitem (t[k] = ...), augitem (t[k] += ...), foreach (for x in t)
## Expressions  : num, str, const, name, call, binop, unop, cmp, boolop, tuple, list, index, method

const UNSUPPORTED := ["import", "from", "class", "lambda", "try", "except",
	"finally", "with", "as", "global", "nonlocal", "del", "assert", "raise", "yield", "is",
	"async", "await"]
const RESERVED := ["if", "elif", "else", "while", "for", "pass", "break", "continue",
	"and", "or", "not", "def", "return", "in"]
const AUGOPS := ["+=", "-=", "*=", "/=", "//=", "%=", "**="]
const CMPOPS := ["==", "!=", "<", ">", "<=", ">="]

var toks: Array = []
var p := 0
var err: Dictionary = {}
var loop_depth := 0
var func_depth := 0


func parse(tokens: Array) -> Dictionary:
	toks = tokens
	p = 0
	err = {}
	loop_depth = 0
	func_depth = 0
	var body: Array = []
	while not _at("EOF") and err.is_empty():
		var s = _statement()
		if s != null:
			body.append(s)
	if not err.is_empty():
		return {"ok": false, "line": err.line, "msg": err.msg}
	return {"ok": true, "ast": body}


# ---------- utilitaires ----------

func _peek() -> Dictionary:
	return toks[p]


func _at(t: String, v = null) -> bool:
	var tk: Dictionary = toks[p]
	return tk.t == t and (v == null or tk.v == v)


func _next() -> Dictionary:
	var tk: Dictionary = toks[p]
	if tk.t != "EOF":
		p += 1
	return tk


func _fail(msg: String, line: int) -> void:
	if err.is_empty():
		err = {"line": line, "msg": msg}
	p = toks.size() - 1


func _desc(tk: Dictionary) -> String:
	match tk.t:
		"NEWLINE":
			return "la fin de la ligne"
		"INDENT", "DEDENT":
			return "un changement d'indentation"
		"EOF":
			return "la fin du programme"
		"STR":
			return "un texte"
	return "« %s »" % str(tk.v)


func _fail_unexpected() -> void:
	var tk := _peek()
	_fail("Syntaxe incorrecte près de %s." % _desc(tk), tk.line)


## Une instruction finie, mais la ligne continue. Cas fréquent : un nom de fonction suivi directement de
## ce qu'on voulait lui donner (« attendre 3 », « deplacer est », « print sol() ») : on le dit clairement.
func _fail_after(st) -> void:
	var tk := _peek()
	var e = null
	if st is Dictionary and (st.k == "expr" or st.k == "assign"):
		e = st.value
	var colle: bool = tk.t == "NUM" or tk.t == "STR" or (tk.t == "NAME" and not _is_kw(String(tk.v)))
	if e is Dictionary and e.k == "name" and colle:
		_fail("Syntaxe incorrecte près de %s : pour donner quelque chose à la fonction « %s », il faut des parenthèses. Écris %s(%s)." % [
			_desc(tk), e.id, e.id, _rest_text()], tk.line)
		return
	_fail_unexpected()


## Le texte des jetons qui restent sur la ligne (pour proposer la correction).
func _rest_text() -> String:
	var out := ""
	var prev := ""
	var k := p
	while k < toks.size() and toks[k].t != "NEWLINE" and toks[k].t != "EOF":
		var tk: Dictionary = toks[k]
		var txt := "\"%s\"" % tk.v if tk.t == "STR" else str(tk.v)
		var colle_g := txt in [")", "]", ",", ".", ":", "("] and not (txt == "(" and prev in [",", "=", "+", "-", "*", "/"])
		var colle_d := prev in ["(", "[", "."]
		if out != "" and not colle_g and not colle_d:
			out += " "
		if txt == "," :
			out += ","
		else:
			out += txt
		prev = txt
		k += 1
	return out.replace(",", ", ").replace(",  ", ", ")


func _is_kw(v: String) -> bool:
	return UNSUPPORTED.has(v) or RESERVED.has(v)


func _kw_error(tk: Dictionary) -> void:
	if UNSUPPORTED.has(tk.v):
		_fail("« %s » n'est pas disponible dans ce jeu pour l'instant." % tk.v, tk.line)
	else:
		_fail("Le mot « %s » est réservé ; il ne peut pas être utilisé ici." % tk.v, tk.line)


func _expect_op(v: String, msg: String) -> bool:
	if _at("OP", v):
		_next()
		return true
	_fail(msg, _peek().line)
	return false


# ---------- instructions ----------

func _statement():
	var t := _peek()
	if t.t == "NAME":
		match t.v:
			"if":
				return _if_stmt()
			"while":
				return _while_stmt()
			"for":
				return _for_stmt()
			"def":
				return _def_stmt()
			"elif", "else":
				_fail("« %s » sans « if » correspondant." % t.v, t.line)
				return null
	if t.t == "INDENT":
		_fail("Indentation inattendue (rien ne la justifie à cet endroit).", t.line)
		return null
	if t.t == "NEWLINE":
		_next()
		return null
	var s = _simple()
	if s == null:
		return null
	if not _at("NEWLINE"):
		_fail_after(s)
		return null
	_next()
	return s


func _simple():
	var t := _peek()
	if t.t == "NAME":
		match t.v:
			"pass":
				_next()
				return {"k": "pass", "line": t.line}
			"return":
				if func_depth == 0:
					_fail("« return » en dehors d'une fonction (il ne sert qu'à l'intérieur d'un « def »).", t.line)
					return null
				_next()
				if _at("NEWLINE"):
					return {"k": "return", "value": null, "line": t.line}
				var rv = _exprlist()
				if rv == null:
					return null
				return {"k": "return", "value": rv, "line": t.line}
			"break", "continue":
				if loop_depth == 0:
					_fail("« %s » en dehors d'une boucle." % t.v, t.line)
					return null
				_next()
				return {"k": t.v, "line": t.line}
	var e = _exprlist()
	if e == null:
		return null
	if _at("OP", "="):
		if e.k == "tuple":  # a, b = ... : chaque variable (ou case t[k]) reçoit une des valeurs
			var names: Array = []
			var with_items := false
			for it in e.items:
				if it.k == "index":
					with_items = true
				elif it.k != "name":
					_fail("À gauche de « = », il faut des noms de variables (ou des cases t[k]) séparés par des virgules : a, b = ...", t.line)
					return null
				names.append(it.id if it.k == "name" else "t[k]")
			_next()
			var vt = _exprlist()
			if vt == null:
				return null
			if with_items:  # par exemple t[j], t[j + 1] = t[j + 1], t[j] (l'échange de deux cases)
				return {"k": "unpack", "names": names, "targets": e.items, "value": vt, "line": t.line}
			return {"k": "unpack", "names": names, "value": vt, "line": t.line}
		if e.k == "index":
			_next()
			var vi = _exprlist()
			if vi == null:
				return null
			return {"k": "setitem", "obj": e.obj, "idx": e.idx, "value": vi, "line": t.line}
		if e.k != "name":
			_fail("On ne peut affecter qu'à une variable : nom = valeur.", t.line)
			return null
		_next()
		var v = _exprlist()
		if v == null:
			return null
		return {"k": "assign", "name": e.id, "value": v, "line": t.line}
	var tk := _peek()
	if tk.t == "OP" and AUGOPS.has(tk.v) and e.k == "index":
		_next()
		var va = _expr()
		if va == null:
			return null
		return {"k": "augitem", "obj": e.obj, "idx": e.idx, "op": String(tk.v).substr(0, String(tk.v).length() - 1),
			"value": va, "line": t.line}
	if tk.t == "OP" and AUGOPS.has(tk.v):
		if e.k != "name":
			_fail("On ne peut modifier qu'une variable (par exemple : x += 1).", t.line)
			return null
		_next()
		var v2 = _expr()
		if v2 == null:
			return null
		return {"k": "augassign", "name": e.id, "op": String(tk.v).substr(0, String(tk.v).length() - 1),
			"value": v2, "line": t.line}
	return {"k": "expr", "value": e, "line": t.line}


func _colon() -> bool:
	return _expect_op(":", "Il manque « : » à la fin de la ligne.")


func _block() -> Array:
	var body: Array = []
	if _at("NEWLINE"):
		_next()
		if not _at("INDENT"):
			_fail("Il manque un bloc indenté après « : » (la ligne suivante doit être décalée).", _peek().line)
			return body
		_next()
		while not _at("DEDENT") and not _at("EOF") and err.is_empty():
			var s = _statement()
			if s != null:
				body.append(s)
		if _at("DEDENT"):
			_next()
		return body
	var s2 = _simple()
	if s2 == null:
		return body
	if not _at("NEWLINE"):
		_fail_after(s2)
		return body
	_next()
	body.append(s2)
	return body


func _if_stmt():
	var line: int = _next().line  # « if » ou « elif »
	var test = _expr()
	if test == null or not _colon():
		return null
	var body := _block()
	var orelse: Array = []
	if _at("NAME", "elif"):
		var sub = _if_stmt()
		if sub == null:
			return null
		orelse = [sub]
	elif _at("NAME", "else"):
		_next()
		if not _colon():
			return null
		orelse = _block()
	return {"k": "if", "test": test, "body": body, "orelse": orelse, "line": line}


func _def_stmt():
	var line: int = _next().line
	if func_depth > 0 or loop_depth > 0:
		_fail("Dans ce jeu, « def » s'écrit tout à gauche, en dehors des boucles et des autres fonctions.", line)
		return null
	var n := _peek()
	if n.t != "NAME" or _is_kw(n.v):
		_fail("Après « def », il faut le nom de la fonction (par exemple : def aller(i, j):).", n.line)
		return null
	_next()
	if not _expect_op("(", "Il manque « ( » après le nom de la fonction (par exemple : def aller(i, j):)."):
		return null
	var params: Array = []
	if not _at("OP", ")"):
		while true:
			var a := _peek()
			if a.t != "NAME" or _is_kw(a.v):
				_fail("Entre les parenthèses de « def », il faut des noms de paramètres séparés par des virgules.", a.line)
				return null
			if params.has(a.v):
				_fail("Le paramètre « %s » apparaît deux fois." % a.v, a.line)
				return null
			_next()
			params.append(a.v)
			if _at("OP", ","):
				_next()
				continue
			break
	if not _expect_op(")", "Il manque « ) » pour fermer la liste des paramètres."):
		return null
	if not _colon():
		return null
	func_depth += 1
	var saved := loop_depth
	loop_depth = 0
	var body := _block()
	loop_depth = saved
	func_depth -= 1
	return {"k": "def", "name": n.v, "params": params, "body": body, "line": line}


func _while_stmt():
	var line: int = _next().line
	var test = _expr()
	if test == null or not _colon():
		return null
	loop_depth += 1
	var body := _block()
	loop_depth -= 1
	return {"k": "while", "test": test, "body": body, "line": line}


var for_comma := false


## « for n, in ... » (un seul nom suivi d'une virgule) : c'est aussi un découpage.
func _peek_tuple_target(names: Array) -> bool:
	return for_comma and names.size() == 1


func _for_stmt():
	var line: int = _next().line
	for_comma = false
	var v := _peek()
	if v.t != "NAME" or _is_kw(v.v):
		_fail("Après « for », il faut un nom de variable (par exemple : for i in range(5):).", v.line)
		return null
	_next()
	var names: Array = [v.v]  # for a, b in t : chaque élément est réparti dans a et b
	while _at("OP", ","):
		_next()
		for_comma = true
		var vn := _peek()
		if vn.t != "NAME" or _is_kw(vn.v):
			break
		_next()
		names.append(vn.v)
	if not _at("NAME", "in"):
		_fail("Il manque « in » après la variable du « for ».", _peek().line)
		return null
	_next()
	if names.size() > 1 or _peek_tuple_target(names) or not (_at("NAME", "range") and toks[p + 1].t == "OP" and toks[p + 1].v == "("):
		# for x in t : on parcourt les éléments d'une liste (ou d'un tuple)
		var it = _expr()
		if it == null or not _colon():
			return null
		loop_depth += 1
		var fb := _block()
		loop_depth -= 1
		var fe := {"k": "foreach", "var": v.v, "iter": it, "body": fb, "line": line}
		if names.size() > 1 or for_comma:
			fe["names"] = names
		return fe
	_next()
	if not _expect_op("(", "Il manque « ( » après range."):
		return null
	var args: Array = []
	if not _at("OP", ")"):
		while true:
			var a = _expr()
			if a == null:
				return null
			args.append(a)
			if _at("OP", ","):
				_next()
				continue
			break
	if not _expect_op(")", "Il manque « ) » pour fermer range(...)."):
		return null
	if args.size() < 1 or args.size() > 3:
		_fail("range(...) prend entre 1 et 3 arguments.", line)
		return null
	if not _colon():
		return null
	loop_depth += 1
	var body := _block()
	loop_depth -= 1
	return {"k": "for", "var": v.v, "args": args, "body": body, "line": line}


# ---------- expressions ----------

func _expr():
	return _or()


## Une expression, ou plusieurs séparées par des virgules : un tuple (a, b sans parenthèses).
func _exprlist():
	var first = _expr()
	if first == null or not _at("OP", ","):
		return first
	var items: Array = [first]
	while _at("OP", ","):
		_next()
		if _at("NEWLINE") or _at("OP", "=") or _at("OP", ")"):
			break
		var it = _expr()
		if it == null:
			return null
		items.append(it)
	return {"k": "tuple", "items": items, "line": first.line}


func _or():
	var first = _and()
	if first == null:
		return null
	if _at("NAME", "or"):
		var line: int = _peek().line
		var vals: Array = [first]
		while _at("NAME", "or"):
			_next()
			var r = _and()
			if r == null:
				return null
			vals.append(r)
		return {"k": "boolop", "op": "or", "values": vals, "line": line}
	return first


func _and():
	var first = _not()
	if first == null:
		return null
	if _at("NAME", "and"):
		var line: int = _peek().line
		var vals: Array = [first]
		while _at("NAME", "and"):
			_next()
			var r = _not()
			if r == null:
				return null
			vals.append(r)
		return {"k": "boolop", "op": "and", "values": vals, "line": line}
	return first


func _not():
	if _at("NAME", "not"):
		var line: int = _next().line
		var operand = _not()
		if operand == null:
			return null
		return {"k": "unop", "op": "not", "operand": operand, "line": line}
	return _comparison()


func _comparison():
	var left = _arith()
	if left == null:
		return null
	var ops: Array = []
	var rights: Array = []
	var line: int = _peek().line
	while (_peek().t == "OP" and CMPOPS.has(_peek().v)) or _at("NAME", "in") or (_at("NAME", "not") and toks[p + 1].t == "NAME" and toks[p + 1].v == "in"):
		if _at("NAME", "not"):
			_next()
			_next()
			ops.append("not in")
		else:
			ops.append(_next().v)
		var r = _arith()
		if r == null:
			return null
		rights.append(r)
	if ops.is_empty():
		return left
	return {"k": "cmp", "left": left, "ops": ops, "rights": rights, "line": line}


func _arith():
	var left = _term()
	if left == null:
		return null
	while _at("OP", "+") or _at("OP", "-"):
		var op: Dictionary = _next()
		var r = _term()
		if r == null:
			return null
		left = {"k": "binop", "op": op.v, "l": left, "r": r, "line": op.line}
	return left


func _term():
	var left = _unary()
	if left == null:
		return null
	while _at("OP", "*") or _at("OP", "/") or _at("OP", "//") or _at("OP", "%"):
		var op: Dictionary = _next()
		var r = _unary()
		if r == null:
			return null
		left = {"k": "binop", "op": op.v, "l": left, "r": r, "line": op.line}
	return left


func _unary():
	if _at("OP", "-") or _at("OP", "+"):
		var op: Dictionary = _next()
		var operand = _unary()
		if operand == null:
			return null
		return {"k": "unop", "op": op.v, "operand": operand, "line": op.line}
	return _power()


func _power():
	var base = _postfix()
	if base == null:
		return null
	if _at("OP", "**"):
		var op: Dictionary = _next()
		var e = _unary()
		if e == null:
			return null
		return {"k": "binop", "op": "**", "l": base, "r": e, "line": op.line}
	return base


## Après une valeur : t[k] (un élément) ou t.methode(...) (par exemple t.append(x)), éventuellement enchaînés.
func _postfix():
	var e = _atom()
	while e != null:
		if _at("OP", "["):
			var ln: int = _next().line
			var ix = _expr()
			if ix == null:
				return null
			if not _expect_op("]", "Il manque « ] » pour fermer le crochet."):
				return null
			e = {"k": "index", "obj": e, "idx": ix, "line": ln}
		elif _at("OP", "."):
			var ld: int = _next().line
			var m := _peek()
			if m.t != "NAME" or _is_kw(m.v):
				_fail("Après le point, il faut le nom d'une méthode (par exemple : t.append(x)).", ld)
				return null
			_next()
			if not _expect_op("(", "Il manque « ( » après %s (par exemple : t.%s(x))." % [m.v, m.v]):
				return null
			var margs: Array = []
			if not _at("OP", ")"):
				while true:
					var a = _expr()
					if a == null:
						return null
					margs.append(a)
					if _at("OP", ","):
						_next()
						continue
					break
			if not _expect_op(")", "Il manque « ) » pour fermer l'appel de %s." % m.v):
				return null
			e = {"k": "method", "obj": e, "name": m.v, "args": margs, "line": ld}
		else:
			break
	return e


func _atom():
	var t := _peek()
	match t.t:
		"NUM":
			_next()
			return {"k": "num", "v": t.v, "line": t.line}
		"STR":
			_next()
			return {"k": "str", "v": t.v, "line": t.line}
		"NAME":
			if _is_kw(t.v):
				_kw_error(t)
				return null
			_next()
			if t.v == "True":
				return {"k": "const", "v": true, "line": t.line}
			if t.v == "False":
				return {"k": "const", "v": false, "line": t.line}
			if t.v == "None":
				return {"k": "const", "v": null, "line": t.line}
			if _at("OP", "("):
				_next()
				var args: Array = []
				if not _at("OP", ")"):
					while true:
						var a = _expr()
						if a == null:
							return null
						args.append(a)
						if _at("OP", ","):
							_next()
							if _at("OP", ")"):
								break
							continue
						break
				if not _expect_op(")", "Il manque « ) » pour fermer l'appel de %s." % t.v):
					return null
				return {"k": "call", "name": t.v, "args": args, "line": t.line}
			if ["nord", "sud", "est", "ouest"].has(t.v):
				return {"k": "str", "v": t.v, "line": t.line}  # les points cardinaux sont des constantes
			return {"k": "name", "id": t.v, "line": t.line}
		"OP":
			if t.v == "{":  # un dictionnaire : {}, {"lait": 3, "pain": 2}
				_next()
				var keys: Array = []
				var vals: Array = []
				while not _at("OP", "}"):
					var dk = _expr()
					if dk == null:
						return null
					if not _expect_op(":", "Dans un dictionnaire, chaque clé est suivie de « : » puis de sa valeur, par exemple {\"lait\": 3}."):
						return null
					var dv = _expr()
					if dv == null:
						return null
					keys.append(dk)
					vals.append(dv)
					if _at("OP", ","):
						_next()
						continue
					break
				if not _expect_op("}", "Il manque « } » pour fermer le dictionnaire."):
					return null
				return {"k": "dict", "keys": keys, "vals": vals, "line": t.line}
			if t.v == "[":  # une liste : [], [a, b, c]
				_next()
				var litems: Array = []
				while not _at("OP", "]"):
					var li = _expr()
					if li == null:
						return null
					litems.append(li)
					if _at("OP", ","):
						_next()
						continue
					break
				if not _expect_op("]", "Il manque « ] » pour fermer la liste."):
					return null
				return {"k": "list", "items": litems, "line": t.line}
			if t.v == "(":
				_next()
				if _at("OP", ")"):
					_next()
					return {"k": "tuple", "items": [], "line": t.line}
				var e = _expr()
				if e == null:
					return null
				if _at("OP", ","):  # (a, b) : un tuple
					var items: Array = [e]
					while _at("OP", ","):
						_next()
						if _at("OP", ")"):
							break
						var it = _expr()
						if it == null:
							return null
						items.append(it)
					e = {"k": "tuple", "items": items, "line": t.line}
				if not _expect_op(")", "Il manque une parenthèse fermante « ) »."):
					return null
				return e
	_fail("Expression attendue, mais on trouve %s." % _desc(t), t.line)
	return null
