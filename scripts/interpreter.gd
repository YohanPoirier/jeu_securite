extends RefCounted
## Façade : texte du joueur -> code exécutable, en appliquant les règles du niveau.
##   texte -> lexer -> parser (arbre neutre) -> gating (règles du niveau) -> compilateur

const Lexer = preload("res://scripts/lexer.gd")
const Parser = preload("res://scripts/parser.gd")
const Gating = preload("res://scripts/gating.gd")
const Compiler = preload("res://scripts/compiler.gd")


## Fonctions que le joueur a écrites lui-même une première fois (et réussies) : dans les niveaux
## suivants (clé "acquis" du niveau), elles sont dans sa boîte à outils, écrites proprement par le jeu.
const ACQUIS := {
	"aller": {
		"niveau": "ordres",
		"doc": "aller(i, j) : va à la case de la ligne i et de la colonne j, d'abord le long de la ligne, puis le long de la colonne (la fonction que tu as écrite au niveau « La vigie »)",
		"src": "def aller(i, j):\n    while colonne() < j:\n        deplacer(est)\n    while colonne() > j:\n        deplacer(ouest)\n    while ligne() < i:\n        deplacer(sud)\n    while ligne() > i:\n        deplacer(nord)\n",
	},
}


## Retourne {"ok": true, "code": [...]} ou {"ok": false, "line": n, "msg": "..."}
static func compile(src: String, syntaxe: Array, api: Array, builtins: Array) -> Dictionary:
	var lx := Lexer.tokenize(src)
	if not lx.ok:
		return lx
	var ps := Parser.new()
	var pr := ps.parse(lx.tokens)
	if not pr.ok:
		return pr
	var g := Gating.new()
	var W = load("res://scripts/world.gd")  # toutes les fonctions de robot connues (pour un nom sans parenthèses)
	if W != null:
		g.connues = W.API_ARITY.keys()
	var errs := g.check(pr.ast, syntaxe, api, builtins)
	if errs.size() > 0:
		return {"ok": false, "line": errs[0].line, "msg": errs[0].msg}
	var cp := Compiler.new()
	return {"ok": true, "code": cp.compile(pr.ast)}


## Mémoire du robot : nombre de caractères du programme, commentaires et lignes vides exclus
## (l'indentation, elle, compte). Le niveau peut fixer une limite (champ "memoire").
static func chars_used(src: String) -> int:
	var lines: Array = []
	for raw in src.split("\n"):
		var line: String = raw
		var in_str := ""
		for i in line.length():
			var ch := line[i]
			if in_str != "":
				if ch == in_str:
					in_str = ""
			elif ch == "\"" or ch == "'":
				in_str = ch
			elif ch == "#":
				line = line.substr(0, i)
				break
		line = line.rstrip(" \t\r")
		if line.strip_edges() != "":
			lines.append(line)
	return "\n".join(lines).length()


## Programme d'un robot fait de trois morceaux, mis bout à bout : les fonctions reprises d'un niveau
## précédent (lecture seule), le texte du joueur, puis le programme principal imposé par le niveau
## (clé "programme" du robot, lecture seule). Avec "zone": "fonctions", le joueur n'écrit que des
## fonctions ; "fonctions_requises" liste celles que le programme imposé appelle.
## Retourne le résultat de compile(), avec "nlib" et "ned" (nombre de lignes des deux premiers
## morceaux) pour retrouver d'où vient une ligne en erreur.
static func compile_robot(level: Dictionary, spec: Dictionary, player: String, lib := "") -> Dictionary:
	# les fonctions acquises (écrites par le jeu) passent en premier, puis les fonctions reprises
	var acquis: Array = level.get("acquis", [])
	var acq := ""
	for f in acquis:
		acq += String(ACQUIS[f].src)
	var nacq := 0 if acq == "" else acq.strip_edges(false, true).count("\n") + 1
	var all_lib := (acq + lib).strip_edges(false, true)
	var nlib := 0 if all_lib == "" else all_lib.count("\n") + 1
	var ed := player.strip_edges(false, true)
	var ned := ed.count("\n") + 1
	var prog: String = spec.get("programme", "")
	var syntaxe: Array = level.get("syntaxe", [])
	var lx := Lexer.tokenize(ed + "\n")
	if lx.ok:
		var pr := Parser.new().parse(lx.tokens)
		if pr.ok:
			var names: Array = []
			for st in pr.ast:
				if st.k == "def":
					names.append(st.name)
					if acquis.has(st.name):
						return {"ok": false, "line": nlib + int(st.line), "nlib": nlib, "ned": ned, "nacq": nacq,
							"msg": "« %s » est déjà dans ta boîte à outils : utilise-la directement, sans la réécrire." % st.name}
				elif spec.get("zone", "") == "fonctions":
					return {"ok": false, "line": nlib + int(st.line), "nlib": nlib, "ned": ned, "nacq": nacq,
						"msg": "Ici, on n'écrit que des fonctions (def ...) : le programme principal est en dessous, en lecture seule."}
			for f in spec.get("fonctions_requises", []):
				if not names.has(f):
					return {"ok": false, "line": nlib + 1, "nlib": nlib, "ned": ned, "nacq": nacq,
						"msg": "Il manque la fonction « %s » : le programme principal l'utilise. Écris-la ici avec def %s(...):" % [f, f]}
	var parts: Array = []
	if nlib > 0:
		parts.append(all_lib)
	parts.append(ed)
	if prog != "":
		parts.append(prog)
	var res := compile("\n".join(parts) + "\n", syntaxe, spec.get("api", level.get("api", [])), level.get("builtins", []))
	res["nlib"] = nlib
	res["ned"] = ned
	res["nacq"] = nacq
	return res
