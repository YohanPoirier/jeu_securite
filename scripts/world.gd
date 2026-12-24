extends RefCounted
## Le monde d'un niveau : un entrepôt dessiné sur une grille, un ou plusieurs robots, des voleurs.
## Un voleur arrive de l'extérieur par une fenêtre, la force, entre, va vers l'objet le plus proche
## (sur une étagère), le prend, puis essaie de ressortir par la fenêtre la plus proche.
## Simulation par ticks, déterministe pour une graine.
##
## La grille (`cells`) associe à chaque case (x, y) son type : couloir, sol (d'une salle), seuil
## (passage entre deux pièces), étagere, mur ou fenetre. Les cases absentes sont dehors.
## Elle vient soit d'un plan dessiné en texte dans le niveau (`plan`), soit, pour les niveaux
## « couloir droit », de la longueur et du nombre de salles : le couloir est alors la rangée y = 0
## (x de 0 à longueur - 1), les fenêtres en x = -1 et x = longueur, et les salles de part et d'autre
## (y = ±1 : seuil, ±2 : sol, ±3 : étagères). Par habitude, la coordonnée verticale s'appelle `ry`.
##
## Ordre d'un tick : 1) chaque robot exécute son programme (dans l'ordre de la liste)
##                   2) les voleurs avancent  3) interceptions.
## Un voleur est arrêté s'il est dans le couloir avec un robot sur sa case, ou s'ils se sont croisés.
## Un voleur qui ressort avec un objet fait perdre la partie.

const VM = preload("res://scripts/vm.gd")
const PyOps = preload("res://scripts/pyops.gd")

const API_ARITY := {
	"avancer": 0, "tourner": 1, "deplacer": 1, "attendre": 1,
	"regarder": 1, "assommer": 0,
	"nettoyer": 0, "sol": 0, "ligne": 0, "colonne": 0,
	"ordre": 0, "reception_ordre": 0, "voir": 2, "envoyer": 1,
	"scan_termine": 0, "liste_prix": 0, "liste_produits": 0, "tarifs": 0, "reprendre": 1, "encaisser": 1,
	"remplacer": 0,
	"lire_pile": 0, "echanger": 1,
	"sorties": 0, "voisins": 1, "fleche": 2,
}

const API_DOC := {
	"avancer": "avancer() : avance d'une case dans la direction où tu regardes (1 tick)",
	"tourner": "tourner(direction) : te tourne vers nord, sud, est ou ouest (1 tick)",
	"deplacer": "deplacer(direction) : se déplace d'une case vers nord, sud, est ou ouest (1 tick)",
	"attendre": "attendre(n) : ne fait rien pendant n ticks",
	"regarder": "regarder(direction) : décrit la case voisine vers nord, sud, est ou ouest : \"mur\", \"client\" ou \"rien\" (instantané)",
	"assommer": "assommer() : assomme le voleur qui est sur la case devant toi (1 tick). Attention : s'il n'y a personne, ton robot tombe en panne !",
	"nettoyer": "nettoyer() : frotte la case sous le robot (1 tick). Certaines taches tenaces demandent plusieurs passages : sol() dit s'il en reste.",
	"sol": "sol() : décrit la case sous le robot : \"sale\" ou \"propre\" (instantané)",
	"ligne": "ligne() : numéro de la ligne où se trouve le robot (instantané). Les lignes sont numérotées de haut en bas, à partir de 0.",
	"colonne": "colonne() : numéro de la colonne où se trouve le robot (instantané). Les colonnes sont numérotées de gauche à droite, à partir de 0.",
	"ordre": "ordre() : True si une tache t'a été signalée (par la vigie ou la caméra) et que tu ne l'as pas encore reçue, False sinon (instantané)",
	"scan_termine": "scan_termine() : True quand tous les articles du client sont passés au scanner, False sinon (instantané)",
	"liste_prix": "liste_prix() : la liste des prix des articles scannés, en pyastres, par exemple [4, 2, 7] (instantané)",
	"liste_produits": "liste_produits() : la liste des noms des articles scannés, par exemple [\"Lait\", \"Pain\"] (instantané)",
	"tarifs": "tarifs() : le dictionnaire des prix du magasin, en pyastres : tarifs()[\"Lait\"] vaut 3 (instantané)",
	"remplacer": "remplacer() : le drone remplace les fruits ou les légumes du cageot sous lui par des frais : sa pince remonte ceux du cageot, puis redescend avec les nouveaux (3 ticks). Sur un cageot frais : du temps perdu.",
	"lire_pile": "lire_pile() : la liste des numéros des caisses de la pile, de bas en haut, par exemple [4, 1, 6, 2, 5, 3] (instantané)",
	"echanger": "echanger(j) : la tour échange la caisse n° j de la pile (en partant de 0, en bas) et celle juste au-dessus, j + 1 (3 ticks). La pile, elle, ne se met pas à jour toute seule dans ta liste !",
	"sorties": "sorties() : la liste des sorties du magasin, sous forme de cases (ligne, colonne) (instantané)",
	"voisins": "voisins(case) : la liste des cases (ligne, colonne) du sol voisines de case, au nord, à l'est, au sud et à l'ouest ; les rayons, les murs et les caisses n'y sont pas (instantané)",
	"fleche": "fleche(case, vers) : allume sur la case (ligne, colonne) une flèche au sol qui pointe vers vers : une direction (nord, sud, est, ouest) ou la case voisine visée (instantané)",
	"reprendre": "reprendre(produit) : reprend au client un objet qui n'est pas à vendre (une déco du magasin) (1 tick)",
	"encaisser": "encaisser(somme) : demande la somme au client, en pyastres ; il paie et s'en va. Trop cher : il est très mécontent (2 points) ; pas assez : Otto perd de l'argent ! (1 tick)",
	"voir": "voir(i, j) : la caméra regarde la case de la ligne i et de la colonne j et renvoie \"sale\" ou \"propre\" (1 tick)",
	"envoyer": "envoyer(liste) : envoie à Zoé une liste de cases (i, j) à nettoyer ; elle remplace la liste précédente (1 tick)",
	"reception_ordre": "reception_ordre() : reçoit la plus ancienne tache signalée et renvoie sa position (ligne, colonne), à récupérer avec i, j = reception_ordre() (instantané)",
}
## (les anciens niveaux de l'entrepôt utilisent encore regarder() sans argument : la case devant)
const API_DOC_MAGASIN := {}

var level: Dictionary
var length := 6
var robots: Array = []
var intruders: Array = []
var tick_n := 0
var status := "en_cours"  # en_cours | victoire | defaite
var events_info: Array = []  # remarques à afficher dans les sorties (pas des erreurs)
var events: Array = []  # robots tombés en panne (HS) pendant un tick : {id, nom, line, msg}
var message := ""
var seed_used := 0
var rng := RandomNumberGenerator.new()
var vigie := Vector2i(-999, -999)  # case de la chaise haute de la vigie (clé "vigie" du niveau)
var annonce := {}  # dernière chute annoncée par la vigie : {"case", "tick"} (pour la bulle)
var orders: Array = []  # taches annoncées par la vigie et pas encore reçues par le robot (les plus anciennes d'abord)
var stain_born: Dictionary = {}  # tache tombée pendant la journée -> tick de sa chute
var chutes: Array = []  # chutes à venir dans la zone : [tick, case], triées par tick
# Coin fruits et légumes (clé "etals" du niveau) : une grille de cageots, un par case (l'allée passe devant,
# sur la même case). Des cageots pourrissent pendant la journée ; un cageot pourri trop longtemps gâte ses voisins.
var etals: Dictionary = {}  # case -> nom du fruit ou du légume
var rotten: Dictionary = {}  # cageots pourris : case -> tick où ils ont pourri
var rot_plan: Array = []  # pourritures à venir : [tick, case], triées par tick
var rot_contagion := 0  # au bout de combien de ticks un cageot pourri gâte ses voisins (0 : jamais)
var rot_never: Array = []  # ce qui ne pourrit pas (noms)
var remplaces := 0  # cageots pourris remplacés par le drone
# niveau de tri (clé "tri" du niveau) : une pile de caisses numérotées, triée par une tour qui ne sait
# qu'échanger deux caisses voisines ; tant qu'elle n'est pas triée, l'affiche de la promo est mélangée
var tri_pile: Array = []  # numéros des caisses, de bas en haut
var tri_cell := Vector2i(-999, -999)  # case de la pile
var tri_tour := Vector2i(-999, -999)  # case de la tour
var tri_trie_t := -1  # tick où la pile est devenue triée (-1 : pas triée)
var tri_echanges := 0
# niveau d'évacuation (clé "evacuation") : la centrale incendie allume des flèches au sol, puis l'alarme
# sonne et des robots de test déguisés en pompiers suivent les flèches jusqu'à une sortie
var evac := false
var evac_sorties: Array = []  # cases de sortie (porte d'entrée, sorties de secours)
var evac_fleches: Dictionary = {}  # case -> case visée par sa flèche
var evac_fleche_t: Dictionary = {}  # case -> tick où sa flèche s'est allumée (pour le dessin)
var evac_alarme_t := -1  # tick du déclenchement de l'alarme (-1 : pas encore)
var evac_pompiers: Array = []  # {pos, prev, etat ("attend", "marche", "arret", "sorti"), t (tick du dernier pas), sortie}
var evac_limite := 16  # secondes (ticks) pour sortir
var evac_loin: Array = []  # cases les plus éloignées d'une sortie
var fresh_t: Dictionary = {}  # cageot -> tick où le drone l'a remplacé (des produits tout frais ne pourrissent pas tout de suite)
const FRAIS_MIN := 20
var taken: Dictionary = {}  # étagères déjà vidées : case de l'étagère -> true
var cells: Dictionary = {}  # Vector2i -> "couloir" | "sol" | "seuil" | "porte" | "etagere" | "mur" | "fenetre"
var doors: Dictionary = {}  # portes des salles : case -> {state : fermee | crochetage | ouverte}
var lock_ticks := 20  # durée du crochetage d'une porte (ticks)
var shelves: Array = []  # cases des étagères, dans un ordre fixe
var windows: Array = []  # {pos, out (vers l'extérieur), state : ferme | force, forced : déjà forcée}
var bounds := Rect2i()  # rectangle qui contient toutes les cases de l'entrepôt
# ---- le magasin (niveaux "theme": "magasin") ----
var store := false
var stains: Dictionary = {}  # taches au sol : case -> sorte (lait, jus, soda, confiture, boue)
var clients: Array = []  # clients qui traversent le magasin
var mecontentement := 0  # +1 chaque fois qu'un client marche sur une case sale
var mec_max := 0  # on perd quand le mécontentement atteint ce seuil (0 = pas de jauge)
var stains_cleaned := 0
var stain_hp: Dictionary = {}  # passages de nettoyage encore nécessaires pour chaque tache
var stain_max: Dictionary = {}  # passages nécessaires au départ (pour le dessin : la tache pâlit)
var checkout_zone: Dictionary = {}  # cases réservées aux clients qui ont fini leurs courses
var lanes: Array = []  # caisses : {start (bout du tapis), pay (devant le caissier), queue (clients en attente), occupant}
var cashiers: Array = []  # caissiers humains : {pos (case de la caisse), look}
var passersby: Array = []  # passants sur le trottoir (décor) : {t0, dir, per, look, cart}
var sidewalk_y := 0  # rangée du trottoir (sous l'entrée)
var sidewalk_x := Vector2i.ZERO  # première et dernière case du trottoir
const STAIN_KINDS := ["lait", "jus", "soda", "confiture", "boue"]
## Les prix du magasin, en pyastres (une monnaie imaginaire, à prix entiers). Les produits en F ont des
## prix pairs : la fête du F fait moitié prix sans tomber sur des demi-pyastres.
const CATALOGUE := {
	"Pommes": 4, "Bananes": 3, "Fraises": 6, "Framboises": 6, "Figues": 8, "Citrons": 3, "Ananas": 5, "Pastèque": 7, "Raisin": 4, "Kiwis": 3, "Mangue": 4, "Litchis": 5, "Grenade": 4, "Fruit du dragon": 8, "Noix de coco": 5,
	"Tomates": 3, "Carottes": 2, "Salade": 2, "Brocoli": 3, "Champignons": 4, "Fenouil": 2, "Avocats": 4, "Artichaut": 3, "Aubergine": 2, "Potiron": 6, "Radis": 2, "Chou romanesco": 4, "Asperges": 7,
	"Lait": 3, "Beurre": 5, "Yaourts": 3, "Fromage": 8, "Camembert": 4, "Œufs": 4, "Flan": 2,
	"Pain": 2, "Baguette": 1, "Croissants": 4, "Fougasse": 4, "Brioche": 3, "Macarons": 9,
	"Poulet": 9, "Saumon": 11, "Jambon": 5, "Saucisson": 6, "Escargots": 12, "Huîtres": 14, "Sushis": 10, "Pizza": 7,
	"Riz": 3, "Pâtes": 2, "Farine": 4, "Sucre": 2, "Huile": 6, "Ketchup": 3, "Cornichons": 3, "Olives": 4, "Sardines": 3, "Confiture": 5, "Miel": 9, "Sirop d'érable": 11, "Chocolat": 6, "Biscuits": 3, "Céréales": 5, "Chips": 3, "Guimauves": 3, "Calissons": 13, "Café": 7, "Thé": 5,
	"Bûche de Noël": 15, "Galette des rois": 12, "Papillotes": 7,
	"Frites": 4, "Glace": 6,
	"Jus d'orange": 4, "Eau": 1, "Limonade": 2,
	"Savon": 2, "Dentifrice": 3, "Papier toilette": 6, "Bougies": 5, "Piles": 6,
	# troisième fournée
	"Poires": 4, "Cerises": 7, "Physalis": 6, "Ramboutans": 7, "Melon": 4,
	"Poivrons": 3, "Poireaux": 2, "Maïs": 2, "Choux de Bruxelles": 3, "Gingembre": 2,
	"Crème fraîche": 3, "Œufs de caille": 5,
	"Canelés": 6, "Bretzel": 2, "Pain d'épices": 4,
	"Homard": 15, "Caviar": 15, "Crevettes": 8, "Foie gras": 14,
	"Moutarde": 3, "Nouilles": 2, "Sauce soja": 4, "Truffe": 15, "Safran": 12,
	"Œuf en chocolat": 6, "Marrons glacés": 11,
	"Glaçons": 2, "Poisson pané": 4,
	"Sirop de menthe": 4,
	"Brosse à dents": 3}
## Ce que des clients prennent par erreur dans les rayons : les décorations du magasin (pas dans les tarifs).
const DECOS := ["Plante verte", "Guirlande", "Ballon", "Panneau promo", "Étoile dorée", "Pancarte"]
const CLIENT_WALK := ["couloir", "sol", "seuil", "limite", "entree", "trottoir", "etal"]  # les clients passent aussi les bandes jaunes
## (une case « étal » : le cageot au fond, l'allée devant ; on n'y entre et on n'en sort que par les côtés,
## est ou ouest : un pas vers le nord ou le sud traverserait un cageot)
var _reserved: Dictionary = {}
const WALK := ["couloir", "sol", "seuil", "etal"]  # cases où l'on marche (robots et voleurs)
const DIRS := {"nord": Vector2i(0, -1), "sud": Vector2i(0, 1), "est": Vector2i(1, 0), "ouest": Vector2i(-1, 0)}
const START_OUT := 4
const COR_B := 6  # décalage vertical du second couloir (niveaux avec "couloir2")
const STEAL_TICKS := 3  # durée pour prendre l'objet  # les voleurs partent à cette distance en dehors de l'écran


## codes : {id du robot -> code compilé}. Un robot sans code reste immobile ; un code `null`
## (programme qui ne compile pas) met le robot hors service (HS) dès le départ.
func _init(p_level: Dictionary, codes: Dictionary, p_seed: int) -> void:
	level = p_level
	seed_used = p_seed
	rng.seed = p_seed
	if level.has("plans"):  # plusieurs plans possibles : un tiré au hasard à chaque essai (même programme partout)
		var plans: Array = level.plans
		_build_from_plan(plans[rng.randi_range(0, plans.size() - 1)])
	elif level.has("plan"):
		_build_from_plan(level.plan)
	else:
		var l = level.get("longueur", 6)
		if l is Array:
			length = rng.randi_range(int(l[0]), int(l[1]))
		else:
			length = int(l)
		_build_straight()
	_compute_bounds()
	lock_ticks = int(level.get("crochetage", lock_ticks))
	var cfg: Dictionary = level.get("intrus", {})
	var cnt = cfg.get("nombre", 1)
	var n: int = rng.randi_range(int(cnt[0]), int(cnt[1])) if cnt is Array else int(cnt)
	if windows.is_empty():  # pas de fenêtre (le magasin) : pas de voleur qui arrive du dehors
		n = 0
	var ap: Array = cfg.get("apparition", [2, 6])
	var gap := int(cfg.get("ecart", 0))
	var periode := int(cfg.get("periode", 3))
	var forcer := int(cfg.get("forcer", 4))
	for i in n:
		var spawn := rng.randi_range(int(ap[0]), int(ap[1])) + i * gap
		# fenêtre par laquelle il arrive (le tirage est toujours fait : les graines gardent le même sens).
		# « cote » : 1 = la première fenêtre (à gauche du couloir droit), -1 = la seconde ; ou un numéro de fenêtre (« fenetre »).
		var nw := windows.size()
		var win := nw - 1 - rng.randi_range(0, nw - 1)
		if cfg.has("cote"):
			win = 0 if int(cfg["cote"]) == 1 else mini(1, nw - 1)
		if cfg.has("fenetre"):
			win = int(cfg["fenetre"])
		var w: Dictionary = windows[win]
		var p0: Vector2i = w.pos + w.out * (START_OUT - 1)
		var face0 := -int(w.out.x) if w.out.x != 0 else 1
		intruders.append({
			"spawn": spawn, "side": win, "dir": face0, "periode": periode, "t0": 0, "forcer": forcer,
			"x": p0.x, "ry": p0.y, "px": p0.x, "py": p0.y, "pos": p0.x, "prev": p0.x,
			"state": "attente", "phase": "arrivee", "path": [], "loot": false, "target": Vector2i.ZERO,
			"face": face0, "escaped": false, "exit_gate": win, "exit_cell": p0,
			"until": 0, "wf": p0, "wt": p0, "ws": 0,
			"pwf": p0, "pwt": p0, "pws": 0,
		})
	# voleurs « figés » (tuto) : déjà là au départ, immobiles jusqu'à ce qu'on les assomme.
	# "fixes" : cases données ; "fixes_alea" : [nombre, case min, case max] tirées au hasard (toutes différentes).
	var fixed: Array = cfg.get("fixes", []).duplicate()
	if cfg.has("fixes_alea") and not level.get("apercu", false):  # aperçu avant le lancement : les voleurs ne sont pas encore là
		var fa: Array = cfg["fixes_alea"]
		var pool: Array = range(int(fa[1]), int(fa[2]) + 1)
		for _k in mini(int(fa[0]), pool.size()):
			fixed.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	for cx in fixed:
		intruders.append({
			"spawn": 0, "side": 1, "dir": 1, "periode": periode, "t0": 0, "forcer": forcer,
			"x": int(cx), "ry": 0, "px": int(cx), "py": 0, "pos": int(cx), "prev": int(cx),
			"state": "actif", "phase": "fixe", "path": [], "loot": false, "target": Vector2i.ZERO,
			"face": -1, "escaped": false, "exit_gate": 0, "exit_cell": Vector2i.ZERO,
			"until": 1 << 30, "wf": Vector2i(int(cx), 0), "wt": Vector2i(int(cx), 0), "ws": 0,
			"pwf": Vector2i(int(cx), 0), "pwt": Vector2i(int(cx), 0), "pws": 0,
		})
	# voleurs « de ronde » (débogage) : font les cent pas dans le couloir, sans jamais voler, jusqu'à être assommés
	for rd in cfg.get("rondes", []):
		var rx := int(rd.x)
		var rdir := int(rd.get("dir", 1))
		intruders.append({
			"spawn": 0, "side": rdir, "dir": rdir, "periode": int(rd.get("periode", periode)), "t0": 0, "forcer": forcer,
			"x": rx, "ry": 0, "px": rx, "py": 0, "pos": rx, "prev": rx,
			"state": "actif", "phase": "ronde", "path": [], "loot": false, "target": Vector2i.ZERO,
			"face": rdir, "escaped": false, "exit_gate": 0, "exit_cell": Vector2i.ZERO,
			"until": 0, "wf": Vector2i(rx, 0), "wt": Vector2i(rx, 0), "ws": 0,
			"pwf": Vector2i(rx, 0), "pwt": Vector2i(rx, 0), "pws": 0,
		})
	var specs: Array = level.get("robots", [{"id": "robot", "nom": "Robot", "depart": 0}])
	for spec in specs:
		var dep = spec.get("depart", 0)
		var start: int
		var ry0: int
		if dep is Array:  # case [x, y] du plan
			start = int(dep[0])
			ry0 = int(dep[1])
		else:  # case du couloir droit (et, pour les niveaux de test, du second couloir)
			start = clampi(int(dep), 0, length - 1)
			ry0 = COR_B if (has_b() and int(spec.get("couloir", 1)) == 2) else 0
		var code = codes.get(spec.id, [])
		var face: Vector2i = DIRS.get(spec.get("orientation", "est"), Vector2i(1, 0))
		var rb := {"id": spec.id, "nom": spec.get("nom", spec.id), "pos": start, "prev": start, "ry": ry0, "pry": ry0, "dir": face, "vm": null, "hs": code == null, "facing": -1 if face.x < 0 else 1, "stun": false}
		var vm := VM.new(code if code != null else [], self, level.get("builtins", []))
		vm.robot_ref = rb
		vm.budget = int(spec.get("reflexion", level.get("reflexion", 200)))  # (une machine peut réfléchir plus lentement)
		vm.api = spec.get("api", level.get("api", []))  # un robot peut avoir son propre matériel
		rb["camera"] = spec.get("camera", false)
		rb["caissier"] = spec.get("caissier", false)
		rb["drone"] = spec.get("drone", false)
		rb["trieuse"] = spec.get("trieuse", false)
		rb["centrale"] = spec.get("centrale", false)
		rb["ech_t"] = -99  # dernier échange de la tour de tri (pour le dessin)
		rb["ech_j"] = 0
		rb["ech_avant"] = []
		rb["niveau"] = 0  # hauteur du chariot de la tour (la paire de caisses devant laquelle il est)
		rb["niveau_avant"] = 0
		rb["remplace_t"] = -99
		rb["remplace_c"] = Vector2i(-999, -999)
		rb["remplace_pourri"] = false
		rb["remplace_nom"] = ""
		rb["dit_t"] = -99
		rb["look"] = Vector2i(-999, -999)
		rb["look_t"] = -99
		rb["sent_t"] = -99
		rb["sent_n"] = 0
		rb.vm = vm
		robots.append(rb)
	store = level.get("theme", "") == "magasin"
	if store:
		_init_store()


## Les fruits et légumes du coin des étals, ligne par ligne (si le niveau n'en donne pas la liste).
const ETAL_PRODUITS := ["Pommes", "Salade", "Bananes", "Tomates", "Poires", "Carottes", "Raisin", "Poivrons",
	"Citrons", "Brocoli", "Cerises", "Aubergine", "Melon", "Poireaux", "Fraises", "Potiron",
	"Kiwis", "Champignons", "Mangue", "Radis", "Figues", "Grenade", "Avocats", "Artichaut", "Pastèque", "Asperges",
	"Framboises", "Noix de coco", "Ananas", "Fenouil", "Litchis", "Fruit du dragon", "Chou romanesco", "Maïs",
	"Physalis", "Choux de Bruxelles", "Ramboutans", "Gingembre"]


## "etals" : {"zone": [[x0, y0], [x1, y1]], "produits": [noms, ligne par ligne], "pourriture": {"nombre",
## "debut", "fin"}, "contagion": ticks, "max_pourris": au-delà, on perd, "jamais": [ce qui ne pourrit pas],
## "odeur": au bout de combien de ticks un cageot pourri dégoûte les clients qui passent devant}
func _init_etals() -> void:
	var cfg: Dictionary = level.get("etals", {})
	if cfg.is_empty():
		return
	var z: Array = cfg.zone
	var names: Array = cfg.get("produits", ETAL_PRODUITS)
	var k := 0
	for y in range(int(z[0][1]), int(z[1][1]) + 1):
		for x in range(int(z[0][0]), int(z[1][0]) + 1):
			var c := Vector2i(x, y)
			cells[c] = "etal"
			etals[c] = String(names[k % names.size()])
			k += 1
	rot_contagion = int(cfg.get("contagion", 0))
	rot_never = Array(cfg.get("jamais", []))
	var pc: Dictionary = cfg.get("pourriture", {})
	var crng := RandomNumberGenerator.new()  # tirage à part : ne change pas le reste du magasin
	crng.seed = rng.seed + 4241
	var cand: Array = []
	for c in etals:
		if not rot_never.has(etals[c]):
			cand.append(c)
	for _k in int(pc.get("nombre", 0)):
		var t := crng.randi_range(int(pc.get("debut", 5)), int(pc.get("fin", int(level.get("duree", 60)) - 10)))
		rot_plan.append([t, cand[crng.randi_range(0, cand.size() - 1)]])
	rot_plan.sort_custom(func(a, b): return a[0] < b[0])


## Un cageot pourrit (s'il n'est pas déjà pourri) : la vigie l'annonce.
func _rot(c: Vector2i) -> void:
	if rotten.has(c) or not etals.has(c) or rot_never.has(etals[c]):
		return
	if tick_n - int(fresh_t.get(c, -9999)) < FRAIS_MIN:
		return  # (tout juste remplacé : encore bien frais)
	rotten[c] = tick_n
	if level.get("ordres", false):
		orders.append(c)
		annonce = {"case": c, "tick": tick_n}


## Pourritures prévues, puis contagion : un cageot pourri depuis rot_contagion ticks (et à chaque fois
## qu'il en passe autant) gâte ses quatre voisins.
func _tick_etals() -> void:
	if etals.is_empty():
		return
	while not rot_plan.is_empty() and int(rot_plan[0][0]) <= tick_n:
		_rot(rot_plan.pop_front()[1])
	if rot_contagion <= 0:
		return
	var spread: Array = []
	for c in rotten:
		var age := tick_n - int(rotten[c])
		if age > 0 and age % rot_contagion == 0:
			spread.append(c)
	for c in spread:
		for dv in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var nb: Vector2i = c + dv
			if etals.has(nb) and not rotten.has(nb) and not rot_never.has(etals[nb]):
				_rot(nb)
				events_info.append("La pourriture s'étend : %s (ligne %d, colonne %d) se gâte à côté d'un cageot pourri." % [String(etals[nb]).to_lower(), nb.y, nb.x])


## Le magasin : taches de départ (dans le plan ou tirées au hasard au lancement) et clients.
## "taches" : {"cases": [[x, y]…], "alea": [nombre, [x0, y0], [x1, y1]] (rectangle où les tirer)}
## "clients" : {"nombre", "apparition": [min, max], "ecart", "periode", "renverse" (probabilité de
## renverser quelque chose en route), "pause" (probabilité de s'arrêter un instant devant un rayon)}
func _init_tri() -> void:
	var cfg: Dictionary = level.tri
	tri_cell = Vector2i(int(cfg.pile[0]), int(cfg.pile[1]))
	tri_tour = Vector2i(int(cfg.tour[0]), int(cfg.tour[1]))
	cells[tri_cell] = "machine"  # on n'y marche pas
	cells[tri_tour] = "machine"
	var n := int(cfg.get("nombre", 6))
	var trng := RandomNumberGenerator.new()  # tirage à part
	trng.seed = rng.seed + 3301
	if cfg.has("ordre"):
		tri_pile = Array(cfg.ordre).duplicate()
	else:
		while true:
			tri_pile = []
			for k in n:
				tri_pile.append(k + 1)
			for k in range(n - 1, 0, -1):  # mélange (Fisher-Yates)
				var r := trng.randi_range(0, k)
				var tmp = tri_pile[k]
				tri_pile[k] = tri_pile[r]
				tri_pile[r] = tmp
			if not _tri_ok() and _tri_inversions() >= int(cfg.get("desordre_min", 6)):
				break


func _tri_ok() -> bool:
	for k in tri_pile.size() - 1:
		if int(tri_pile[k]) > int(tri_pile[k + 1]):
			return false
	return true


func _tri_inversions() -> int:
	var c := 0
	for a in tri_pile.size():
		for b in range(a + 1, tri_pile.size()):
			if int(tri_pile[a]) > int(tri_pile[b]):
				c += 1
	return c


## Le sol où l'on marche pendant l'évacuation (les bandes jaunes comprises).
func _evac_sol(p: Vector2i) -> bool:
	return ["couloir", "sol", "seuil", "limite"].has(cells.get(p, ""))


func _init_evac() -> void:
	evac = true
	var cfg: Dictionary = level.evacuation
	evac_limite = int(cfg.get("secondes", 16))
	for rb in robots:
		if rb.centrale:
			cells[Vector2i(rb.pos, rb.ry)] = "machine"
	for p in cells:
		if cells[p] == "entree" or cells[p] == "secours":
			evac_sorties.append(p)
	evac_sorties.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	# distances à la sortie la plus proche (en pas) : pour placer un pompier tout au fond
	var dist := {}
	var file: Array = []
	for e in evac_sorties:
		for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			if _evac_sol(e + d) and not dist.has(e + d):
				dist[e + d] = 1
				file.append(e + d)
	var k := 0
	while k < file.size():
		var c: Vector2i = file[k]
		k += 1
		for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			if _evac_sol(c + d) and not dist.has(c + d):
				dist[c + d] = int(dist[c]) + 1
				file.append(c + d)
	var dmax := 0
	for c in dist:
		dmax = maxi(dmax, int(dist[c]))
	evac_loin = []
	for c in file:
		if int(dist[c]) == dmax:
			evac_loin.append(c)
	var erng := RandomNumberGenerator.new()  # tirage à part
	erng.seed = rng.seed + 4421
	var places: Array = [evac_loin[erng.randi_range(0, evac_loin.size() - 1)]]
	# et, pour chaque sortie, un pompier qui n'arriverait pas à temps par une autre : oublier une
	# sortie fait toujours perdre
	for e in evac_sorties:
		var autres: Array = evac_sorties.duplicate()
		autres.erase(e)
		if autres.is_empty():
			continue
		var da := _evac_dist(autres)
		var cand: Array = []
		for c in file:
			if int(da.get(c, 9999)) > evac_limite and not places.has(c) and int(dist[c]) >= int(cfg.get("distance_min", 4)):
				cand.append(c)
		if not cand.is_empty():
			places.append(cand[erng.randi_range(0, cand.size() - 1)])
	var libres: Array = []
	for c in file:
		if not places.has(c) and int(dist[c]) >= int(cfg.get("distance_min", 4)):
			libres.append(c)
	var nb := int(cfg.get("pompiers", 6))
	while places.size() < nb and not libres.is_empty():
		var c: Vector2i = libres[erng.randi_range(0, libres.size() - 1)]
		libres.erase(c)
		var proche := false  # pas deux pompiers côte à côte
		for q in places:
			if absi(q.x - c.x) + absi(q.y - c.y) < 3:
				proche = true
		if not proche:
			places.append(c)
	for c in places:
		evac_pompiers.append({"pos": c, "prev": c, "etat": "attend", "t": -99, "sortie": Vector2i(-999, -999), "look": erng.randi_range(0, 99)})


## Distances (en pas, la sortie comprise) depuis une liste de sorties.
func _evac_dist(srcs: Array) -> Dictionary:
	var dist := {}
	var file: Array = []
	for e in srcs:
		for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			if _evac_sol(e + d) and not dist.has(e + d):
				dist[e + d] = 1
				file.append(e + d)
	var k := 0
	while k < file.size():
		var c: Vector2i = file[k]
		k += 1
		for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			if _evac_sol(c + d) and not dist.has(c + d):
				dist[c + d] = int(dist[c]) + 1
				file.append(c + d)
	return dist


## Case (ligne, colonne) donnée par le programme -> Vector2i(colonne, ligne), ou null si ce n'est pas une case.
func _evac_case(v):
	if v is PyOps.PyList:
		v = v.items
	if not (v is Array) or v.size() != 2 or typeof(v[0]) != TYPE_INT or typeof(v[1]) != TYPE_INT:
		return null
	return Vector2i(int(v[1]), int(v[0]))


## Tick de l'évacuation : l'alarme sonne quand la centrale a fini (ou au bout du temps de balisage),
## puis chaque pompier fait un pas par seconde en suivant la flèche de sa case.
func _tick_evac() -> void:
	if evac_alarme_t < 0:
		var fini := true
		for rb in robots:
			if rb.centrale and not rb.hs and not rb.vm.done:
				fini = false
		if fini or tick_n >= int(level.evacuation.get("balisage_max", 120)):
			evac_alarme_t = tick_n
			for rb in robots:
				if rb.centrale:
					rb.vm.done = true  # le test commence : la centrale ne pose plus de flèches
			events_info.append("L'alarme sonne : test incendie !")
		return
	for pf in evac_pompiers:
		pf.prev = pf.pos
		if pf.etat == "attend" or pf.etat == "marche":
			var vise = evac_fleches.get(pf.pos, null)
			if vise == null or not (evac_sorties.has(vise) or _evac_sol(vise)):
				pf.etat = "arret"
				pf.t = tick_n
				pf["pourquoi"] = "sans" if vise == null else "mur"
			elif evac_sorties.has(vise):
				pf.etat = "sorti"
				pf.sortie = vise
				pf.t = tick_n
			else:
				pf.etat = "marche"
				pf.pos = vise
				pf.t = tick_n
	var dehors := 0
	var bouge := 0
	for pf in evac_pompiers:
		if pf.etat == "sorti":
			dehors += 1
		elif pf.etat == "marche":
			bouge += 1
	var sec := tick_n - evac_alarme_t
	if dehors == evac_pompiers.size():
		status = "victoire"
		message = "Tous les pompiers sont sortis en %d secondes : le test incendie est réussi !" % sec
	elif sec >= evac_limite or bouge == 0:
		status = "defaite"
		var arrete := {}
		for pf in evac_pompiers:
			if pf.etat == "arret":
				arrete = pf
				break
		if not arrete.is_empty():
			var c: Vector2i = arrete.pos
			message = ("Un pompier s'est arrêté (ligne %d, colonne %d) : il n'y a pas de flèche sur sa case." if arrete.get("pourquoi", "") == "sans" else "Un pompier s'est arrêté (ligne %d, colonne %d) : sa flèche pointe vers un mur ou un rayon.") % [c.y, c.x]
		else:
			message = "Au bout de %d secondes, un pompier est encore dans le magasin : les flèches lui font faire un détour." % evac_limite


func _init_store() -> void:
	mec_max = int(level.get("mecontentement_max", 0))
	# le trottoir, devant l'entrée, déborde de quelques cases de chaque côté du magasin
	# (juste sous la rangée du mur du bas, qui est dessinée comme la façade du magasin)
	for c in cells.keys():
		if cells[c] == "entree":
			sidewalk_y = c.y + 1
	sidewalk_x = Vector2i(bounds.position.x - 5, bounds.end.x + 4)
	for x in range(sidewalk_x.x, sidewalk_x.y + 1):
		cells[Vector2i(x, sidewalk_y)] = "trottoir"
	_compute_bounds()
	# passants (décor, tirés à part pour ne pas changer le reste)
	var prng := RandomNumberGenerator.new()
	prng.seed = hash(String(level.get("id", ""))) % 100000 + 3  # le même à chaque essai : pas de saut à l'ouverture
	var duree_p := int(level.get("duree", 60))
	for _k in int(level.get("passants", maxi(2, duree_p / 25))):
		passersby.append({"t0": prng.randf_range(-20.0, float(duree_p)), "dir": 1 if prng.randf() < 0.5 else -1,
			"per": prng.randf_range(2.0, 3.5), "look": prng.randi_range(0, 99), "cart": false})
	var tcfg: Dictionary = level.get("taches", {})
	for c in tcfg.get("cases", []):
		var p := Vector2i(int(c[0]), int(c[1]))
		_add_stain(p, STAIN_KINDS[rng.randi_range(0, STAIN_KINDS.size() - 1)], tcfg.get("tenacite", 1))
	if tcfg.has("alea"):
		var a: Array = tcfg["alea"]  # [nombre, coin, coin] ou [nombre] : n'importe où sur le sol
		var pool: Array = []
		var occupied := {}
		for rb in robots:
			occupied[Vector2i(rb.pos, rb.ry)] = true
		var r0 := bounds.position
		var r1 := bounds.end - Vector2i.ONE
		if a.size() >= 3:
			r0 = Vector2i(int(a[1][0]), int(a[1][1]))
			r1 = Vector2i(int(a[2][0]), int(a[2][1]))
		for x in range(r0.x, r1.x + 1):
			for y in range(r0.y, r1.y + 1):
				var p := Vector2i(x, y)
				if cells.get(p, "") == "couloir" and not stains.has(p) and not occupied.has(p):
					pool.append(p)
		var picks: Array = []
		for _k in mini(int(a[0]), pool.size()):
			picks.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		if not level.get("apercu", false):  # aperçu avant le lancement : le sol a l'air propre
			for p in picks:
				_add_stain(p, STAIN_KINDS[rng.randi_range(0, STAIN_KINDS.size() - 1)], tcfg.get("tenacite", 1))
	# chutes pendant la journée dans une zone : "chutes": {"zone": [[x0, y0], [x1, y1]], "nombre",
	# "debut", "fin" (ticks), "delai_max" (au-delà, une tache qui traîne fait perdre)}
	if level.has("vigie"):
		vigie = Vector2i(int(level.vigie[0]), int(level.vigie[1]))
	if level.has("tri"):
		_init_tri()
	if level.has("evacuation"):
		_init_evac()
	var ch: Dictionary = tcfg.get("chutes", {})
	if not ch.is_empty():
		var crng := RandomNumberGenerator.new()  # tirage à part : ne change pas le reste du magasin
		crng.seed = rng.seed + 7919
		var z: Array = ch.zone
		for _k in int(ch.get("nombre", 0)):
			var t := crng.randi_range(int(ch.get("debut", 5)), int(ch.get("fin", int(level.get("duree", 60)) - 10)))
			var c := Vector2i(crng.randi_range(int(z[0][0]), int(z[1][0])), crng.randi_range(int(z[0][1]), int(z[1][1])))
			chutes.append([t, c])
		chutes.sort_custom(func(a, b): return a[0] < b[0])
	_init_etals()
	var ccfg: Dictionary = level.get("clients", {})
	var n := int(ccfg.get("nombre", 0))
	# allées du robot (cases « . »), rangée par rangée : un client entre par la porte, parcourt une allée
	# d'un bout à l'autre, passe à une caisse, puis ressort
	var rows := {}
	var doors_in: Array = []
	var pay_cells: Array = []
	for c in cells:
		if cells[c] == "couloir":
			if not rows.has(c.y):
				rows[c.y] = [c.x, c.x]
			rows[c.y] = [mini(rows[c.y][0], c.x), maxi(rows[c.y][1], c.x)]
		elif cells[c] == "entree":
			doors_in.append(c)
		elif cells[c] == "caisse" and cells.get(c + Vector2i(-1, 0), "") != "caisse":
			# une caisse : comptoir avec le caissier à gauche et le tapis vers la droite ; la rangée du
			# dessous est sa file : on y entre par la droite, on pose ses articles à deux cases du
			# caissier, on paie devant lui, puis on ressort par la gauche
			var right: Vector2i = c
			while cells.get(right + Vector2i(1, 0), "") == "caisse":
				right += Vector2i(1, 0)
			var front_pay: Vector2i = c + Vector2i(0, 1)
			var front_start: Vector2i = c + Vector2i(mini(2, right.x - c.x), 1)
			if CLIENT_WALK.has(cells.get(front_pay, "")) and CLIENT_WALK.has(cells.get(front_start, "")):
				pay_cells.append([front_start, front_pay, right + Vector2i(1, 1)])
	doors_in.sort()
	pay_cells.sort()
	var row_keys: Array = rows.keys()
	row_keys.sort()
	if doors_in.is_empty() or row_keys.is_empty():
		n = 0
	# les caisses : chacune a sa file d'attente et au plus un client en train de passer. Le couloir
	# d'entrée (dans l'axe de la porte, sur 3 cases) reste libre ; la zone des caisses (bouts de
	# tapis, places devant les caissiers, places des files) est interdite à ceux qui arrivent.
	var reserved := {}
	for ln in pay_cells:
		reserved[ln[0]] = true
		reserved[ln[1]] = true
	for dcell in doors_in:
		for k in range(1, 4):
			reserved[dcell + Vector2i(0, -k)] = true
	for ln in pay_cells:
		lanes.append({"start": ln[0], "pay": ln[1], "queue": [], "occupant": -1, "spots": _queue_spots(ln[0], ln[2], reserved)})
	checkout_zone = {}
	for ln in lanes:
		checkout_zone[ln.start] = true
		checkout_zone[ln.pay] = true
		for sp in ln.spots:
			checkout_zone[sp] = true
	var ap: Array = ccfg.get("apparition", [2, 10])
	var gap := int(ccfg.get("ecart", 15))
	var queue := mini(int(ccfg.get("file", 3)), n)  # les premiers attendent devant la porte avant l'ouverture
	# entrées et sorties du trottoir : juste hors de l'écran, pas trop loin
	var sx0 := sidewalk_x.x + 2  # (bounds inclut déjà le trottoir : on part de ses bouts)
	var sx1 := sidewalk_x.y - 2
	for i in n:
		var qgap := int(ccfg.get("ecart_file", 10))  # écart entre les clients de la file, à l'ouverture
		var spawn := rng.randi_range(int(ap[0]), int(ap[1])) + (i - queue) * gap + queue * qgap
		if i < queue:
			spawn = 1 + qgap * i
		var ry: int = row_keys[rng.randi_range(0, row_keys.size() - 1)]
		var e0 := Vector2i(rows[ry][0], ry)
		var e1 := Vector2i(rows[ry][1], ry)
		if CLIENT_WALK.has(cells.get(e0 + Vector2i(-1, 0), "")):  # le bout de l'allée, juste dehors
			e0 += Vector2i(-1, 0)
		if CLIENT_WALK.has(cells.get(e1 + Vector2i(1, 0), "")):
			e1 += Vector2i(1, 0)
		if rng.randf() < 0.5 and not ccfg.get("sens_unique", false):  # sens unique : tous de gauche à droite
			var tmp := e0
			e0 = e1
			e1 = tmp
		var door: Vector2i = doors_in[rng.randi_range(0, doors_in.size() - 1)]
		var go_left := rng.randf() < 0.5
		var s_in := Vector2i(sx0 if go_left else sx1, sidewalk_y)  # il arrive par le trottoir…
		var s_out := Vector2i(sx1 if go_left else sx0, sidewalk_y)  # … et repart de l'autre côté
		if i < queue:  # file d'attente devant la porte, en partant de la porte
			s_in = Vector2i(door.x + 1 + i, sidewalk_y)
		var path := _client_path(s_in, door) + _client_path(door, e0, checkout_zone) + _client_path(e0, e1, checkout_zone)
		var pay_at := -1
		var start_at := -1
		var lane_k := Vector2i(-999, -999)
		var stage := "courses"
		if pay_cells.is_empty():  # pas de caisse : il ressort directement
			path += _client_path(e1, door) + _client_path(door, s_out)
			stage = "sortie"
		# sinon, le reste du chemin (file d'attente, caisse, sortie) est décidé au bout de l'allée
		var real_door := door
		door = s_in
		# ce qu'il renverse tombe dans la zone du robot (sinon le robot n'y pourrait rien)
		var spots: Array = []
		for k in range(1, path.size() - 1):
			if cells.get(path[k], "") == "couloir":
				spots.append(k)
		var spill := -1
		if rng.randf() < float(ccfg.get("renverse", 0.0)) and not spots.is_empty():
			spill = int(spots[rng.randi_range(0, spots.size() - 1)]) + 1  # numéro du pas qui arrive sur cette case
		clients.append({
			"spawn": spawn, "periode": int(ccfg.get("periode", 2)), "state": "attente", "phase": "marche",
			"x": door.x, "ry": door.y, "pos": door.x, "face": (1 if real_door.x >= door.x else -1) if i < queue else (1 if e0.x >= door.x else -1),
			"file": i < queue,
			"path": path, "step": 0, "spill": spill, "pause_p": float(ccfg.get("pause", 0.0)), "pay_at": pay_at,
			"id": i, "start_at": start_at, "lane_k": lane_k, "co_state": "", "stage": stage, "lane": -1, "door": real_door, "s_out": s_out,
			"until": 0, "wf": door, "wt": door, "ws": 0, "pwf": door, "pwt": door, "pws": 0,
			"salis": {}, "fache_until": 0,
			# apparence tirée à part (même niveau → mêmes clients à chaque essai) : ceux qui font la queue
			# avant l'ouverture ne changent pas au lancement
			"cart": (hash(String(level.get("id", "")) + "c%d" % i) % 10) < 6,
			"look": hash(String(level.get("id", "")) + "l%d" % i) % 100,
		})
	# figurants (niveaux de test) : ils font des allers-retours sur un parcours donné, sans courses
	var figs: Array = level.get("figurants", [])
	for j in figs.size():
		var fg: Dictionary = figs[j]
		var pts: Array = []
		for q in fg.chemin:
			pts.append(Vector2i(int(q[0]), int(q[1])))
		var p0: Vector2i = pts[0]
		var fid := clients.size()
		clients.append({
			"spawn": int(fg.get("depart", 1)), "periode": int(fg.get("periode", 3)), "state": "attente", "phase": "marche",
			"x": p0.x, "ry": p0.y, "pos": p0.x, "face": 1, "file": false,
			"path": _route(pts), "route": pts, "step": 0, "spill": -1, "pause_p": 0.0, "pay_at": -1,
			"id": fid, "start_at": -1, "lane_k": Vector2i(-999, -999), "co_state": "", "stage": "figurant", "lane": -1,
			"door": p0, "s_out": p0, "until": 0, "wf": p0, "wt": p0, "ws": 0, "pwf": p0, "pwt": p0, "pws": 0,
			"salis": {}, "fache_until": 0, "items": 2,
			"cart": bool(fg.get("caddie", false)),
			"look": hash(String(level.get("id", "")) + "f%d" % j) % 100,
		})
	# les caisses : chacune a sa file d'attente et au plus un client en train de passer
	# caissiers et caissières (humains, pour l'instant) : un par caisse qui a une place pour payer
	for c in cells:
		if cells[c] == "caisse" and not _same_left(c, "caisse") and _robot_cashier(c).is_empty() and not evac:  # (le week-end, magasin fermé : personne)
			cashiers.append({"pos": c, "look": rng.randi_range(0, 99)})
	_assign_outfits()


## Tenues des personnages (clients, puis passants) : on tire au sort une coiffure, une couleur de
## cheveux, une carnation, un haut, un bas et un accessoire. Tirage propre au niveau (le même à
## chaque essai) et sans sosies (voir les règles ci-dessous). Les nombres de choix sont ceux de rail_view.
const OUTFIT_SIZES := {"hs": 7, "hc": 7, "sk": 6, "ts": 4, "tc": 10, "bs": 3, "bc": 6, "ac": 8}


func _assign_outfits() -> void:
	var orng := RandomNumberGenerator.new()
	orng.seed = hash(String(level.get("id", "")) + "tenues")
	var used := {}
	var people: Array = clients.duplicate()
	people.append_array(passersby)
	for person in people:
		var t := {}
		for _try in 60:
			t = {}
			for k in OUTFIT_SIZES:
				t[k] = orng.randi_range(0, int(OUTFIT_SIZES[k]) - 1)
			# deux personnages ne se ressemblent pas : ni même coiffure + cheveux + haut, ni même haut
			# avec la même carnation ou le même accessoire
			if not used.has([t.hs, t.hc, t.tc]) and not used.has(["sk", t.sk, t.tc]) and not used.has(["ac", t.ac, t.tc]):
				break
		used[[t.hs, t.hc, t.tc]] = true
		used[["sk", t.sk, t.tc]] = true
		if int(t.ac) >= 2:
			used[["ac", t.ac, t.tc]] = true
		if not outfit_ok(t):  # (on retire l'accessoire après coup : le tirage des autres ne change pas)
			t.ac = 0
		person["tenue"] = t


## Les combinaisons qu'on ne veut pas voir : cheveux bouclés sous un bonnet (les boucles passent par-
## dessus), barbe avec une jupe, un chignon ou une queue de cheval.
static func outfit_ok(t: Dictionary) -> bool:
	if int(t.hs) == 3 and int(t.ac) == 4:
		return false
	if int(t.ac) == 6 and (int(t.bs) == 2 or int(t.hs) == 2 or int(t.hs) == 5):
		return false
	return true


## Pose une tache ; « tenacite » : nombre de passages de nettoyer() nécessaires (un entier, ou [min, max]).
func _add_stain(p: Vector2i, kind: String, tenacite) -> void:
	var n := 1
	if tenacite is Array:
		n = rng.randi_range(int(tenacite[0]), int(tenacite[1]))
	else:
		n = int(tenacite)
	stains[p] = kind
	stain_hp[p] = maxi(1, n)
	stain_max[p] = maxi(1, n)


## Suite du parcours d'un client arrivé au bout de son chemin actuel. Renvoie true s'il a un nouveau
## chemin (ou rien à faire de plus), false s'il attend sur place (il réessaiera au prochain tick).
##   courses → (choix de la caisse la moins chargée) file → caisse → sortie
func _client_stage(cl: Dictionary) -> bool:
	var here := Vector2i(cl.x, cl.ry)
	match String(cl.stage):
		"courses":
			if not etals.is_empty() and not cl.get("fruits_fait", false):
				cl["fruits_fait"] = true
				var keys: Array = etals.keys()
				keys.sort()
				var fr := RandomNumberGenerator.new()  # (tirage à part : ne change pas le reste de la journée)
				fr.seed = hash(String(level.get("id", "")) + ":fruits") + 7919 * int(cl.id) + 104729 * int(rng.seed % 1000003)
				if fr.randf() < float(level.etals.get("clients", 0.0)):  # il passe prendre des fruits ou des légumes
					var target: Vector2i = keys[fr.randi_range(0, keys.size() - 1)]
					var pth := _client_path(here, target)
					if not pth.is_empty():
						cl["fruit_case"] = target
						cl.stage = "fruits"
						cl.path = pth
						return true
			var best := 0
			for i in lanes.size():
				var load_i: int = lanes[i].queue.size() + (1 if int(lanes[i].occupant) >= 0 else 0)
				var load_b: int = lanes[best].queue.size() + (1 if int(lanes[best].occupant) >= 0 else 0)
				if load_i < load_b:
					best = i
			cl.lane = best
			lanes[best].queue.append(int(cl.id))
			cl.stage = "file"
			return _client_stage(cl)
		"fruits":  # devant son cageot : il se sert (si c'est pourri : beurk, il repart sans rien)
			if not cl.get("fruit_pris", false):
				cl["fruit_pris"] = true
				var fc: Vector2i = cl.fruit_case
				if rotten.has(fc):
					if not cl.get("beurk", false):
						cl["beurk"] = true
						mecontentement += 1
					cl.fache_until = tick_n + 8
				else:
					cl["items"] = int(cl.get("items", 0)) + 1
					cl["fruit"] = String(etals.get(fc, ""))
				cl.phase = "regarde"
				cl.face = 1 if posmod(int(cl.id), 2) == 0 else -1
				_pause(cl, 2)
				return false
			cl.stage = "courses"
			return _client_stage(cl)
		"file":
			var ln: Dictionary = lanes[int(cl.lane)]
			var me := int(cl.id)
			var q: int = ln.queue.find(me)
			if q == 0 and int(ln.occupant) < 0:  # son tour : il va au bout du tapis
				ln.queue.pop_front()
				ln.occupant = me
				cl.stage = "caisse"
				cl.path = _client_path(here, ln.start)
				cl.start_at = int(cl.step) + cl.path.size()
				cl.path += _client_path(ln.start, ln.pay)
				cl.pay_at = int(cl.start_at) + _client_path(ln.start, ln.pay).size()
				cl.lane_k = ln.pay + Vector2i(0, -1)
				if cl.start_at == cl.step:  # il y est déjà
					return true
				return true
			var spot := _queue_spot(ln, q)
			if spot != here:  # il avance dans la file
				cl.path = _client_path(here, spot)
				if not cl.path.is_empty():
					return true
			cl.face = -1
			cl.phase = "file"
			_pause(cl, 1)  # il attend son tour
			return false
		"figurant":  # au bout de son parcours, il repart dans l'autre sens
			cl.route.reverse()
			cl.path = _route(cl.route)
			return true
		"caisse":  # il a payé : la caisse se libère, il ressort
			lanes[int(cl.lane)].occupant = -1
			cl.stage = "sortie"
			cl.path = _client_path(here, cl.door) + _client_path(cl.door, cl.s_out)
			return true
	return true


## Places de la file d'attente d'une caisse : le long du tapis, dans la rangée de la file, de la case
## après le bout du tapis où l'on pose ses articles jusqu'à une case après la fin du comptoir.
func _queue_spots(start: Vector2i, last: Vector2i, reserved: Dictionary) -> Array:
	var out: Array = []
	for x in range(start.x + 1, last.x + 1):
		var p := Vector2i(x, start.y)
		var kind: String = cells.get(p, "")
		if not (kind == "sol" or kind == "couloir") or reserved.has(p):
			break
		out.append(p)
	return out


## Place n° q dans la file d'une caisse (au-delà de la dernière place prévue : il reste à la dernière).
func _queue_spot(ln: Dictionary, q: int) -> Vector2i:
	var spots: Array = ln.spots
	if spots.is_empty():
		return ln.start
	return spots[mini(q, spots.size() - 1)]


## Minutage d'un passage en caisse (en ticks, depuis l'arrivée au bout du tapis).
const CO_PLACE := 0.6  # un article posé sur le tapis toutes les 0,6 tick
const CO_SCAN0 := 1.6  # premier article scanné
const CO_SCAN := 0.9  # puis un toutes les 0,9 tick
const CO_PRICE := 1.4  # le caissier annonce le prix
const CO_PAY := 1.4  # le client paie
const CO_TAKE := 0.6  # il reprend ses articles


const CO_SCAN0_ROBOT := 2.4  # caisse de Bip : le tapis amène les articles au portique sans se presser,
const CO_SCAN_ROBOT := 1.8  # un toutes les 1,8 tick (on a le temps de les voir passer)


func checkout_scan_time(j: int, robot := false) -> float:
	if robot:
		return CO_SCAN0_ROBOT + CO_SCAN_ROBOT * float(j)
	return CO_SCAN0 + CO_SCAN * float(j)


func checkout_scan_end(n: int, robot := false) -> float:
	return checkout_scan_time(n - 1, robot) + 0.5


const CO_TURN := 0.3  # le temps de se tourner vers le caissier


## Moment (en ticks, depuis l'arrivée au bout du tapis) où le caissier annonce le prix : quand tous
## les articles sont scannés et que le client est arrivé face à lui (très loin tant qu'il n'y est pas).
func checkout_price_at(co: Dictionary) -> float:
	if co.get("robot", false):  # caisse robot : le prix est annoncé quand le robot le demande
		return float(co.dit) - float(co.t0) if co.has("dit") else 1.0e9
	if not co.has("ta"):
		return 1.0e9
	return maxf(checkout_scan_end(int(co.n)), float(co.ta) - float(co.t0) + CO_TURN)


## Robot caissier qui tient la caisse de la case c (vide s'il n'y en a pas).
func _robot_cashier(c: Vector2i) -> Dictionary:
	for rb in robots:
		if rb.get("caissier", false) and Vector2i(rb.pos, rb.ry) == c:
			return rb
	return {}


## Les articles d'un client (clé "caisse" du niveau : "mode" prix ou produits, "reduc" moins_cher ou F,
## "decos" : probabilité qu'il ait pris une déco du magasin). Le prix dû est calculé ici.
var _sans_deco := 0  # clients de la caisse de Bip passés de suite sans déco


func _fill_basket(co: Dictionary) -> void:
	var cfg: Dictionary = level.caisse
	var names: Array = []
	var prices: Array = []
	var cat: Array = CATALOGUE.keys()
	var even_only: bool = cfg.get("reduc", "") == "moins_cher"
	var fday: Array = []  # jour de la fête du F : les clients en profitent, beaucoup de produits en F
	if cfg.get("reduc", "") == "F":
		for nm in cat:
			if String(nm).begins_with("F"):
				fday.append(nm)
	for _k in int(co.n):
		if cfg.get("mode", "prix") == "prix":
			var pr := rng.randi_range(1, 7) * 2 if even_only else rng.randi_range(1, 12)
			prices.append(pr)
			names.append("")
		else:
			var nm: String = cat[rng.randi_range(0, cat.size() - 1)]
			if not fday.is_empty() and rng.randf() < 0.35:
				nm = fday[rng.randi_range(0, fday.size() - 1)]
			names.append(nm)
			prices.append(int(CATALOGUE[nm]))
	var pdeco := float(cfg.get("decos", 0.0))
	var deco := rng.randf() < pdeco
	if co.get("robot", false):  # (à la caisse de Bip, jamais plus de deux clients de suite sans déco)
		if pdeco > 0.0 and not deco and _sans_deco >= 2:
			deco = true
		_sans_deco = 0 if deco else _sans_deco + 1
	if deco:  # une déco du magasin glissée dans le caddie
		var at := rng.randi_range(0, names.size())
		names.insert(at, DECOS[rng.randi_range(0, DECOS.size() - 1)])
		prices.insert(at, 0)
		co.n = int(co.n) + 1
	co["articles"] = names
	co["prix_articles"] = prices
	co["articles0"] = names.duplicate()  # (pour le dessin : ce qui est posé sur le tapis)
	var orig: Array = []
	for k in names.size():
		orig.append(k)
	co["orig"] = orig
	co["prix"] = _du(co)


## Ce que le client doit vraiment payer (sans les décos qui restent dans son caddie).
func _du(co: Dictionary) -> int:
	var cfg: Dictionary = level.caisse
	var tot := 0
	var real: Array = []
	for k in co.articles.size():
		if DECOS.has(co.articles[k]):
			continue
		real.append(int(co.prix_articles[k]))
		var pr := int(co.prix_articles[k])
		if cfg.get("reduc", "") == "F" and String(co.articles[k]).begins_with("F"):
			pr = pr / 2
		tot += pr
	if cfg.get("reduc", "") == "moins_cher" and not real.is_empty():
		tot -= int(real.min()) / 2
	return tot


## Client face au robot caissier rb, dont le scan est terminé (vide sinon).
func _robot_client(rb: Dictionary, need_scan := true) -> Dictionary:
	var k := Vector2i(rb.pos, rb.ry)
	for cl in clients:
		if cl.state == "actif" and cl.co_state == "attente_robot" and cl.co.k == k and not cl.co.has("dit"):
			if not need_scan or float(tick_n) - float(cl.co.t0) >= checkout_scan_end(int(cl.co.n), true):
				return cl
	return {}


func _same_left(c: Vector2i, kind: String) -> bool:
	return cells.get(c + Vector2i(-1, 0), "") == kind


## Chemin d'un client (sans la case de départ), sur les cases où marchent les clients.
func _client_path(from: Vector2i, to: Vector2i, forbid: Dictionary = {}) -> Array:
	var dist := {from: 0}
	var prev := {}
	var queue: Array = [from]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		if c == to:
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + d
			var by_side: bool = d.y == 0 or (cells.get(c, "") != "etal" and cells.get(nb, "") != "etal")
			if not dist.has(nb) and by_side and CLIENT_WALK.has(cells.get(nb, "")) and (not forbid.has(nb) or nb == to):
				dist[nb] = dist[c] + 1
				prev[nb] = c
				queue.append(nb)
	var out: Array = []
	var cur := to
	while prev.has(cur):
		out.push_front(cur)
		cur = prev[cur]
	return out


## Un tick de clients : ils avancent case par case ; un client qui pose le pied sur une case sale
## (à mi-chemin de son pas) se fâche, une fois par case. Il peut aussi renverser quelque chose.
func _tick_clients() -> void:
	for cl in clients:
		if cl.state == "attente" and tick_n >= cl.spawn:
			cl.state = "actif"
			cl.ws = tick_n
			cl.pws = tick_n
			_client_next(cl)
		elif cl.state == "actif" and tick_n >= cl.until:
			_client_arrive(cl)
		if cl.state == "actif" and cl.wt != Vector2i(cl.x, cl.ry) and 2 * (tick_n - cl.ws) >= int(cl.until - cl.ws):
			cl.x = cl.wt.x
			cl.ry = cl.wt.y
			cl.pos = cl.x
			_client_step_on(cl)


func _client_step_on(cl: Dictionary) -> void:
	var here := Vector2i(cl.x, cl.ry)
	if tri_cell.x > -999 and tri_trie_t < 0 and not cl.get("vu_affiche", false) and absi(here.x - tri_cell.x) + absi(here.y - tri_cell.y) == 1:
		cl["vu_affiche"] = true  # il passe devant l'affiche de la promo, toute mélangée : pas content
		mecontentement += 1
		cl.fache_until = tick_n + 8
	if stains.has(here) and not cl.salis.has(here):
		cl.salis[here] = true
		mecontentement += 1
		cl.fache_until = tick_n + 8
	if rotten.has(here) and tick_n - int(rotten[here]) >= int(level.etals.get("odeur", 8)) and not cl.get("beurk", false):
		cl["beurk"] = true  # il passe devant un cageot qui pourrit depuis un moment (ça sent) : beurk (une fois par client)
		mecontentement += 1
		cl.fache_until = tick_n + 8


func _client_arrive(cl: Dictionary) -> void:
	# il remplit son caddie en passant devant les rayons (au plus 4 articles visibles)
	var above: String = cells.get(Vector2i(cl.wt.x, cl.wt.y - 1), "")
	if cl.wf != cl.wt and (above == "rayon" or above == "frigo") and (int(cl.look) + int(cl.step)) % 3 == 0:
		cl["items"] = int(cl.get("items", 0)) + 1
	if cl.wt != Vector2i(cl.x, cl.ry):
		cl.x = cl.wt.x
		cl.ry = cl.wt.y
		cl.pos = cl.x
		_client_step_on(cl)
	if cl.step == cl.spill and not stains.has(Vector2i(cl.x, cl.ry)):
		_add_stain(Vector2i(cl.x, cl.ry), STAIN_KINDS[rng.randi_range(0, STAIN_KINDS.size() - 1)], level.get("clients", {}).get("tenacite", 1))  # oups !
		cl.salis[Vector2i(cl.x, cl.ry)] = true  # c'est lui qui l'a fait : il ne s'en plaint pas
		cl.spill = -1
	_client_next(cl)


func _client_next(cl: Dictionary) -> void:
	# passage en caisse : il vide son caddie sur le tapis, le caissier scanne les articles un par un,
	# annonce le prix, le client paie puis reprend ses articles (le dessin suit le même minutage)
	if cl.step == cl.start_at and cl.co_state == "":
		cl.co_state = "vide"
		cl.phase = "vide"
		cl["items"] = clampi(int(cl.get("items", 0)), 1, 4)
		var n := int(cl.items)
		cl["co"] = {"k": cl.lane_k, "s": Vector2i(cl.x, cl.ry), "t0": float(tick_n), "n": n, "prix": n * 3 + (int(cl.look) % 5) + 0.01 * float((int(cl.look) * 37) % 100)}
		if not _robot_cashier(cl.lane_k).is_empty():
			cl.co["robot"] = true
		if level.has("caisse"):
			_fill_basket(cl.co)
		cl.face = -1
		_pause(cl, int(ceil(CO_PLACE * n + 0.5)))
		return
	if cl.co_state == "attente_robot":  # face au robot caissier : il attend qu'on lui demande la somme
		var co2: Dictionary = cl.co
		if co2.has("dit"):
			cl.co_state = "paie"
			_pause(cl, maxi(1, int(ceil(float(co2.dit) + CO_PRICE + CO_PAY + CO_TAKE - float(tick_n)))))
			return
		var waited := tick_n - int(float(co2.t0) + checkout_scan_end(int(co2.n), co2.get("robot", false)))
		var pat := int(level.get("caisse", {}).get("patience", 30))
		if waited > 0 and waited % pat == 0:  # il s'impatiente (et de plus en plus)
			mecontentement += 1  # il attend depuis trop longtemps
			cl.fache_until = tick_n + 8
		_pause(cl, 1)
		return
	if cl.step == cl.pay_at and cl.co_state == "vide" and cl.co.get("robot", false):
		cl.co_state = "attente_robot"
		cl.phase = "paie"
		cl.face = -1
		cl.co["ta"] = float(tick_n)
		_pause(cl, 1)
		return
	if cl.step == cl.pay_at and cl.co_state == "vide":
		cl.co_state = "paie"
		cl.phase = "paie"
		cl.face = -1  # tourné vers le caissier (à gauche)
		var co: Dictionary = cl.co
		co["ta"] = float(tick_n)  # il est face au caissier : le prix peut être annoncé
		var fin: float = float(co.t0) + checkout_price_at(co) + CO_PRICE + CO_PAY + CO_TAKE
		_pause(cl, maxi(1, int(ceil(fin - float(tick_n)))))
		return
	if cl.path.is_empty() and not _client_stage(cl):
		return
	if cl.path.is_empty():
		cl.state = "parti"
		return
	var above: String = cells.get(Vector2i(cl.x, cl.ry - 1), "")
	if cl.phase == "marche" and cl.step > 0 and (above == "rayon" or above == "frigo") and rng.randf() < cl.pause_p:
		cl.phase = "regarde"  # il s'arrête un instant devant le rayon (et prend un article)
		cl["items"] = int(cl.get("items", 0)) + 1
		_pause(cl, rng.randi_range(2, 4))
		return
	# on ne marche pas sur les autres : la case suivante est-elle prise (par un client ou un robot) ?
	var here := Vector2i(cl.x, cl.ry)
	var nxt: Vector2i = cl.path[0]
	var blocked := _robot_on(nxt)
	var other := _client_on(cl, nxt)
	if not other.is_empty():
		# quelqu'un qui vient en face (on se croise) : on passe ; quelqu'un qui va dans le même sens :
		# on le double (ça passe bien à l'écran) ; sinon (il traverse notre chemin, ou il est arrêté) :
		# le premier arrivé passe, on attend qu'il libère la case
		var crossing: bool = other.wt == here or (not other.path.is_empty() and other.path[0] == here)
		var same_way: bool = other.wt - other.wf == nxt - here
		blocked = blocked or not (crossing or same_way)
	if bool(level.get("bousculade", false)):  # (niveau de test : chacun passe à travers les autres)
		blocked = false
	if blocked and int(cl.get("wait", 0)) < WAIT_MAX:
		cl["wait"] = int(cl.get("wait", 0)) + 1
		cl.phase = "attend"
		_pause(cl, 1)
		return
	cl["wait"] = 0
	cl.phase = "marche"
	cl.step += 1
	_walk(cl, cl.path.pop_front())


## Parcours en lignes droites entre des points (sans le point de départ).
func _route(pts: Array) -> Array:
	var out: Array = []
	for k in range(1, pts.size()):
		var a: Vector2i = pts[k - 1]
		var b: Vector2i = pts[k]
		var d := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
		var c := a
		while c != b:
			c += d
			out.append(c)
	return out


## Attente maximale (en ticks) derrière quelqu'un : au-delà, on passe quand même (jamais de blocage).
const WAIT_MAX := 12


## Un autre client actif sur la case p (ou qui s'y rend) ; {} s'il n'y en a pas.
func _client_on(cl: Dictionary, p: Vector2i) -> Dictionary:
	for o in clients:
		if o.state == "actif" and int(o.id) != int(cl.id) and (Vector2i(o.x, o.ry) == p or o.wt == p):
			return o
	return {}


func _robot_on(p: Vector2i) -> bool:
	for rb in robots:
		if Vector2i(rb.pos, rb.ry) == p and not rb.get("drone", false):  # (le drone vole : on passe dessous)
			return true
	return false


# ---------- API fournie aux programmes ----------

func has_api(name: String) -> bool:
	return API_ARITY.has(name)


func call_api(name: String, args: Array, rb: Dictionary):
	if name == "regarder" and args.is_empty() and not store:  # ancien entrepôt : regarder() = devant
		args = [""]
	if args.size() != API_ARITY[name]:
		return PyOps.err("TypeError : %s() attend %d argument(s), pas %d." % [name, API_ARITY[name], args.size()])
	match name:
		"avancer":
			var to := Vector2i(rb.pos + rb.dir.x, rb.ry + rb.dir.y)
			if not walkable(to.x, to.y):
				return PyOps.err(("avancer() : il y a un obstacle devant toi, le robot s'est cogné ! Vérifie avec regarder(direction) avant d'avancer." if store else "avancer() : il y a un mur devant toi, le robot s'est cogné ! Vérifie avec regarder() avant d'avancer."))
			rb.pos = to.x
			rb.ry = to.y
			return {"value": null, "cost": 1}
		"deplacer":  # le robot laveur n'a pas d'orientation : il se déplace dans une direction absolue
			if typeof(args[0]) != TYPE_STRING or not DIRS.has(args[0]):
				return PyOps.err("ValueError : deplacer(direction) attend nord, sud, est ou ouest.")
			var dv: Vector2i = DIRS[args[0]]
			if not _go_to(rb, Vector2i(rb.pos + dv.x, rb.ry + dv.y)):
				var hint := (" Vérifie avec regarder(%s) avant de te déplacer." % args[0]) if Array(level.get("api", [])).has("regarder") else " Compte bien les cases sur le plan."
				return PyOps.err("deplacer(%s) : il y a un obstacle de ce côté, le robot s'est cogné !%s" % [args[0], hint])
			return {"value": null, "cost": 1}
		"ligne":
			return {"value": rb.ry, "cost": 0}
		"colonne":
			return {"value": rb.pos, "cost": 0}
		"ordre":
			return {"value": not orders.is_empty(), "cost": 0}
		"voir":
			for a in args:
				if typeof(a) != TYPE_INT:
					return PyOps.err("TypeError : voir(i, j) attend deux nombres entiers : la ligne puis la colonne.")
			var champ: Array = level.get("champ", [])
			var c := Vector2i(int(args[1]), int(args[0]))
			if champ.size() == 2 and not Rect2i(Vector2i(int(champ[0][0]), int(champ[0][1])), Vector2i(int(champ[1][0]) - int(champ[0][0]) + 1, int(champ[1][1]) - int(champ[0][1]) + 1)).has_point(c):
				return PyOps.err("voir(%d, %d) : cette case est hors du champ de la caméra (lignes %d à %d, colonnes %d à %d)." % [c.y, c.x, int(champ[0][1]), int(champ[1][1]), int(champ[0][0]), int(champ[1][0])])
			rb.look = c
			rb.look_t = tick_n
			if not etals.is_empty():
				return {"value": "pourri" if rotten.has(c) else "frais", "cost": 1}
			return {"value": "sale" if stains.has(c) else "propre", "cost": 1}
		"envoyer":
			var l = args[0]
			if not (l is PyOps.PyList):
				return PyOps.err("TypeError : envoyer(liste) attend une liste de cases (i, j), pas un %s." % PyOps.type_name(l))
			var got: Array = []
			for it in l.items:
				if typeof(it) != TYPE_ARRAY or it.size() != 2 or typeof(it[0]) != TYPE_INT or typeof(it[1]) != TYPE_INT:
					return PyOps.err("TypeError : envoyer(liste) : chaque élément doit être une case (i, j), par exemple (8, 13) ; on a trouvé %s." % PyOps.py_str(it))
				got.append(Vector2i(int(it[1]), int(it[0])))
			orders = got  # la nouvelle liste remplace la précédente
			rb.sent_t = tick_n
			rb.sent_n = got.size()
			return {"value": null, "cost": 1}
		"scan_termine":
			return {"value": not _robot_client(rb).is_empty(), "cost": 0}
		"liste_prix", "liste_produits", "tarifs":
			if name == "tarifs":
				var td := {}
				for nm in CATALOGUE:
					td[nm] = CATALOGUE[nm]
				return {"value": PyOps.PyDict.new(td), "cost": 0}
			var clp := _robot_client(rb)
			if clp.is_empty():
				return PyOps.err("%s() : aucun client n'a fini de passer ses articles. Vérifie d'abord avec scan_termine()." % name)
			var out: Array = []
			for k in clp.co.articles.size():
				out.append(clp.co.prix_articles[k] if name == "liste_prix" else clp.co.articles[k])
			return {"value": PyOps.PyList.new(out), "cost": 0}
		"reprendre":
			var clr := _robot_client(rb)
			if clr.is_empty():
				return PyOps.err("reprendre(produit) : aucun client n'est en train de payer.")
			var ix: int = clr.co.articles.find(args[0])
			if ix < 0:
				return PyOps.err("reprendre(%s) : ce client n'a pas d'article de ce nom." % PyOps._repr(args[0]))
			if not DECOS.has(args[0]):
				return PyOps.err("reprendre(%s) : ce produit est en vente, il n'y a pas à le reprendre." % PyOps._repr(args[0]))
			clr.co["repris_idx"] = int(clr.co.orig[ix])  # (pour le dessin : l'article que la pince emporte)
			clr.co.articles.remove_at(ix)
			clr.co.prix_articles.remove_at(ix)
			clr.co.orig.remove_at(ix)
			var bac: Array = rb.get("bac", [])
			bac.append(String(args[0]))
			rb["bac"] = bac
			clr.co["repris"] = String(args[0])
			clr.co["repris_t"] = tick_n
			rb["repris"] = String(args[0])
			rb["repris_t"] = tick_n
			return {"value": null, "cost": 1}
		"encaisser":
			if typeof(args[0]) == TYPE_FLOAT and float(args[0]) == floorf(float(args[0])):
				args[0] = int(args[0])  # 7.0 (après une division par 2) : c'est bien 7 pyastres
			if typeof(args[0]) != TYPE_INT:
				return PyOps.err("TypeError : encaisser(somme) attend un nombre entier de pyastres, pas %s." % PyOps.py_str(args[0]))
			var cle := _robot_client(rb)
			if cle.is_empty():
				return PyOps.err("encaisser(somme) : aucun client n'attend de payer. Vérifie d'abord avec scan_termine().")
			var co: Dictionary = cle.co
			var du := _du(co)
			co["dit"] = float(tick_n)
			co["prix"] = int(args[0])
			rb.dit_t = tick_n
			for nm in co.articles:
				if DECOS.has(nm):
					status = "defaite"
					message = "Un client est reparti avec une déco du magasin (%s) : Otto est furieux !" % nm
					return {"value": null, "cost": 1}
			if int(args[0]) < du:
				status = "defaite"
				message = "Tu as demandé %d pyastres au lieu de %d : Otto perd de l'argent !" % [int(args[0]), du]
			elif int(args[0]) > du:
				mecontentement += 2  # trop cher : il paie, mais il se sent volé (et il le dit autour de lui)
				cle.fache_until = tick_n + 10
				events_info.append("Le client a payé %d pyastres au lieu de %d." % [int(args[0]), du])
			return {"value": null, "cost": 1}
		"lire_pile":
			return {"value": PyOps.PyList.new(tri_pile.duplicate()), "cost": 0}
		"sorties":
			var lst: Array = []
			for e in evac_sorties:
				lst.append([e.y, e.x])
			return {"value": PyOps.PyList.new(lst), "cost": 0}
		"voisins":
			var c0 = _evac_case(args[0])
			if c0 == null:
				return PyOps.err("TypeError : voisins(case) attend une case (ligne, colonne), par exemple voisins((3, 5)), pas %s." % PyOps.py_str(args[0]))
			var lst2: Array = []
			for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
				if _evac_sol(c0 + d):
					lst2.append([c0.y + d.y, c0.x + d.x])
			return {"value": PyOps.PyList.new(lst2), "cost": 0}
		"fleche":
			var c1 = _evac_case(args[0])
			if c1 == null:
				return PyOps.err("TypeError : fleche(case, vers) attend d'abord une case (ligne, colonne), pas %s." % PyOps.py_str(args[0]))
			if not _evac_sol(c1):
				return PyOps.err("fleche((%d, %d), …) : cette case n'est pas du sol du magasin (un mur, un rayon, une caisse ou une sortie) : on ne peut pas y peindre de flèche." % [c1.y, c1.x])
			var vise: Vector2i
			if typeof(args[1]) == TYPE_STRING and DIRS.has(args[1]):
				vise = c1 + DIRS[args[1]]
			else:
				var c2 = _evac_case(args[1])
				if c2 == null:
					return PyOps.err("TypeError : fleche(case, vers) : vers est une direction (nord, sud, est, ouest) ou une case voisine (ligne, colonne), pas %s." % PyOps.py_str(args[1]))
				if absi(c2.x - c1.x) + absi(c2.y - c1.y) != 1:
					return PyOps.err("fleche((%d, %d), (%d, %d)) : la flèche ne peut viser qu'une case voisine (juste au nord, au sud, à l'est ou à l'ouest)." % [c1.y, c1.x, c2.y, c2.x])
				vise = c2
			evac_fleches[c1] = vise
			evac_fleche_t[c1] = tick_n
			return {"value": null, "cost": 0}
		"echanger":
			if typeof(args[0]) != TYPE_INT:
				return PyOps.err("TypeError : echanger(j) attend un numéro de place entier, pas %s." % PyOps.py_str(args[0]))
			var j := int(args[0])
			if j < 0 or j >= tri_pile.size() - 1:
				return PyOps.err("echanger(%d) : la pile a %d caisses, numérotées de 0 (en bas) à %d ; on échange la caisse j et la caisse j + 1, donc j va de 0 à %d." % [j, tri_pile.size(), tri_pile.size() - 1, tri_pile.size() - 2])
			rb.ech_avant = tri_pile.duplicate()
			rb.niveau_avant = rb.niveau
			rb.niveau = j
			rb.ech_t = tick_n
			rb.ech_j = j
			var tmp2 = tri_pile[j]
			tri_pile[j] = tri_pile[j + 1]
			tri_pile[j + 1] = tmp2
			tri_echanges += 1
			if _tri_ok():
				if tri_trie_t < 0:
					tri_trie_t = tick_n
					events_info.append("La pile est triée : l'affiche de la promo est en place !")
			else:
				tri_trie_t = -1
			return {"value": null, "cost": 3}
		"reception_ordre":
			if orders.is_empty():
				return PyOps.err("reception_ordre() : la vigie n'a annoncé aucune tache en ce moment. Vérifie d'abord avec ordre().")
			var o: Vector2i = orders.pop_front()
			return {"value": [o.y, o.x], "cost": 0}
		"tourner":
			if typeof(args[0]) != TYPE_STRING or not DIRS.has(args[0]):
				return PyOps.err("ValueError : tourner(direction) attend nord, sud, est ou ouest.")
			rb.dir = DIRS[args[0]]
			if rb.dir.x != 0:
				rb.facing = rb.dir.x  # pour le dessin : le robot garde sa dernière orientation gauche/droite
			return {"value": null, "cost": 1}
		"attendre":
			if typeof(args[0]) != TYPE_INT or args[0] < 0:
				return PyOps.err("ValueError : attendre(n) attend un nombre entier positif ou nul.")
			return {"value": null, "cost": args[0]}
		"regarder":
			var dv: Vector2i = rb.dir
			if String(args[0]) != "":
				if typeof(args[0]) != TYPE_STRING or not DIRS.has(args[0]):
					return PyOps.err("ValueError : regarder(direction) attend nord, sud, est ou ouest.")
				dv = DIRS[args[0]]
			return {"value": _look(rb, dv), "cost": 0}
		"nettoyer":
			var here := Vector2i(rb.pos, rb.ry)
			rb["frotte"] = tick_n  # pour le dessin : bulles de savon
			if stains.has(here):  # un passage de moins ; la tache part au dernier (sur du propre : du temps perdu)
				stain_hp[here] = int(stain_hp.get(here, 1)) - 1
				if int(stain_hp[here]) <= 0:
					stains.erase(here)
					stain_hp.erase(here)
					stain_max.erase(here)
					stain_born.erase(here)
					orders.erase(here)
					stains_cleaned += 1
			return {"value": null, "cost": 1}
		"sol":
			return {"value": "sale" if stains.has(Vector2i(rb.pos, rb.ry)) else "propre", "cost": 0}
		"remplacer":
			var here2 := Vector2i(rb.pos, rb.ry)
			if not etals.has(here2):
				return PyOps.err("remplacer() : il n'y a pas de cageot sous le drone (ligne %d, colonne %d)." % [here2.y, here2.x])
			rb.remplace_t = tick_n
			rb.remplace_c = here2
			rb.remplace_pourri = rotten.has(here2)
			rb.remplace_nom = String(etals[here2])
			fresh_t[here2] = tick_n
			if rotten.has(here2):
				rotten.erase(here2)
				orders.erase(here2)
				remplaces += 1
				rb["pourris_ramasses"] = int(rb.get("pourris_ramasses", 0)) + 1  # (une mouche de plus autour de lui)
				rb["pourris_t"] = tick_n
			return {"value": null, "cost": 3}
		"assommer":
			var front := Vector2i(rb.pos + rb.dir.x, rb.ry + rb.dir.y)
			var someone := false
			for it in intruders:
				if it.state == "actif" and it.x == front.x and it.ry == front.y:
					someone = true
			if not someone:
				return PyOps.err("assommer() : il n'y a personne devant toi ! Regarde d'abord avec regarder().")
			rb.stun = true  # résolu à la fin du tick, sur la situation du début du tick (case devant le robot)
			return {"value": null, "cost": 1}
	return PyOps.err("Fonction inconnue : %s" % name)


# ---------- simulation ----------

## Les salles d'un couloir droit : colonne de départ (case du couloir) et largeur.
func rooms() -> Array:
	var n := clampi(int(level.get("salles", (length + 1) / 3)), 1, maxi(1, (length + 1) / 3))
	var free := length - (n - 1)
	var base := free / n
	var extra := free % n
	var out: Array = []
	var c := 0
	for i in n:
		var w := base + (1 if i < extra else 0)
		out.append({"c0": c, "w": w})
		c += w + 1
	return out


## Grille d'un couloir droit : couloir en y = 0, salles au nord et au sud, fenêtres aux deux bouts.
func _build_straight() -> void:
	for r in rooms():
		for sgn in [-1, 1]:
			cells[Vector2i(r.c0, sgn)] = "seuil"
			for j in r.w:
				cells[Vector2i(r.c0 + j, 2 * sgn)] = "sol"
				cells[Vector2i(r.c0 + j, 3 * sgn)] = "etagere"
	for x in length:
		cells[Vector2i(x, 0)] = "couloir"
	for x in range(-1, length + 1):
		for y in range(-4, 5):
			if not cells.has(Vector2i(x, y)):
				cells[Vector2i(x, y)] = "mur"
	if has_b():  # second couloir, fermé, sous l'entrepôt (niveaux de test)
		for x in range(-1, length + 1):
			for y in [COR_B - 1, COR_B, COR_B + 1]:
				cells[Vector2i(x, y)] = "couloir" if (y == COR_B and x >= 0 and x < length) else "mur"
	for e in [[Vector2i(-1, 0), Vector2i(-1, 0)], [Vector2i(length, 0), Vector2i(1, 0)]]:
		cells[e[0]] = "fenetre"
		windows.append({"pos": e[0], "out": e[1], "state": "ferme", "forced": false})
	# étagères : d'abord celles du nord puis du sud, salle par salle (ordre fixe pour les tirages)
	for r in rooms():
		for j in r.w:
			for sgn in [-1, 1]:
				shelves.append(Vector2i(r.c0 + j, 3 * sgn))


## Grille dessinée en texte : une chaîne par rangée.
## #  mur        .  couloir     ,  sol d'une salle     _  seuil (passage)
## E  étagère    F  fenêtre     P  porte verrouillée (le voleur la crochète, puis elle reste ouverte)
## Magasin : R rayon   G frigo   K caisse   s sol taché   L bande jaune (les clients passent, pas le robot)
##           O entrée (dans le mur : les clients entrent et sortent par là)
## Dans le magasin, « . » est la zone du robot (les taches n'apparaissent que là) et « , » le reste du sol.
## (espace) dehors
func _build_from_plan(rows: Array) -> void:
	var kinds := {"#": "mur", ".": "couloir", ",": "sol", "_": "seuil", "E": "etagere", "F": "fenetre", "P": "porte",
		"R": "rayon", "G": "frigo", "K": "caisse", "L": "limite", "s": "couloir", "O": "entree", "S": "secours"}
	length = 0
	for y in rows.size():
		var row: String = rows[y]
		length = maxi(length, row.length())
		for x in row.length():
			var ch := row[x]
			if kinds.has(ch):
				cells[Vector2i(x, y)] = kinds[ch]
				if ch == "E":
					shelves.append(Vector2i(x, y))
				if ch == "P":
					doors[Vector2i(x, y)] = {"state": "fermee"}
				if ch == "s":  # sol taché dès le départ
					stains[Vector2i(x, y)] = STAIN_KINDS[(x * 7 + y * 3) % STAIN_KINDS.size()]
					stain_hp[Vector2i(x, y)] = 1
					stain_max[Vector2i(x, y)] = 1
	for y in rows.size():
		for x in String(rows[y]).length():
			if String(rows[y])[x] == "F":
				var p := Vector2i(x, y)
				var out := Vector2i.ZERO
				for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					if not cells.has(p + d):
						out = d
				windows.append({"pos": p, "out": out, "state": "ferme", "forced": false})


func _compute_bounds() -> void:
	var first := true
	for c in cells:
		if first:
			bounds = Rect2i(c, Vector2i.ONE)
			first = false
		else:
			bounds = bounds.expand(c).merge(Rect2i(c, Vector2i.ONE))


func window_at(p: Vector2i) -> int:
	for i in windows.size():
		if windows[i].pos == p:
			return i
	return -1


## Parcours en largeur, depuis `start` : distances et prédécesseurs. Ce sont les voleurs qui cherchent
## leur chemin : ils passent par les portes, même verrouillées (ils savent les crocheter).
func _bfs(start: Vector2i) -> Dictionary:
	var dist := {start: 0}
	var prev := {}
	var queue: Array = [start]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not dist.has(n) and (walkable(n.x, n.y) or doors.has(n)):
				dist[n] = dist[c] + 1
				prev[n] = c
				queue.append(n)
	return {"dist": dist, "prev": prev}


## Chemin (sans la case de départ) jusqu'à `goal`, d'après un parcours en largeur.
func _path_from(bfs: Dictionary, goal: Vector2i) -> Array:
	var out: Array = []
	var c := goal
	while bfs.prev.has(c):
		out.push_front(c)
		c = bfs.prev[c]
	return out


## L'objet disponible le plus proche (en nombre de pas) : {shelf, stand} (case devant l'étagère).
func _nearest_item(from: Vector2i) -> Dictionary:
	var bfs := _bfs(from)
	var best := {}
	var best_len := 1 << 30
	var ties := 0
	for item in shelves:
		if taken.has(item) or _reserved.has(item):
			continue
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var stand: Vector2i = item + d
			if not bfs.dist.has(stand):
				continue
			var dl: int = bfs.dist[stand]
			if dl < best_len:
				best_len = dl
				best = {"shelf": item, "stand": stand, "bfs": bfs}
				ties = 1
			elif dl == best_len:
				ties += 1
				if rng.randi_range(1, ties) == 1:  # départage au hasard (déterministe : graine)
					best = {"shelf": item, "stand": stand, "bfs": bfs}
			break  # une seule case devant chaque étagère
	return best


## Chemin de sortie : jusqu'à la fenêtre la plus proche (à égalité : celle par laquelle il est entré),
## puis sur la fenêtre et dehors. Renvoie le numéro de la fenêtre choisie.
func _path_out(it: Dictionary) -> int:
	var bfs := _bfs(Vector2i(it.x, it.ry))
	var best := -1
	var best_len := 1 << 30
	for i in windows.size():
		var inside: Vector2i = windows[i].pos - windows[i].out
		if not bfs.dist.has(inside):
			continue
		var dl: int = bfs.dist[inside]
		if dl < best_len or (dl == best_len and i == it.side):
			best_len = dl
			best = i
	if best < 0:
		best = it.side
	var w: Dictionary = windows[best]
	it.path = _path_from(bfs, w.pos - w.out)
	it.path.append(w.pos)
	it.path.append(w.pos + w.out)
	it.exit_cell = w.pos + w.out
	return best


func _gate_index(it: Dictionary) -> int:
	return it.side


## Cases praticables par les robots (et par les voleurs, à l'intérieur) : couloir, sol des salles et seuils.
func has_b() -> bool:
	return bool(level.get("couloir2", false))


## Un pas du robot vers une case voisine ; faux s'il y a un obstacle (le robot ne bouge pas).
func _go_to(rb: Dictionary, to: Vector2i) -> bool:
	if not walkable(to.x, to.y) and not (rb.get("drone", false) and cells.has(to) and not ["mur", "fenetre", "porte", "trottoir", "entree"].has(cells[to])):
		return false  # (le drone vole : il passe au-dessus des rayons, des caisses et de la chaise de la vigie, pas à travers les murs)
	var dv := to - Vector2i(rb.pos, rb.ry)
	rb.dir = dv
	if dv.x != 0:
		rb.facing = dv.x  # pour le dessin : le robot garde sa dernière orientation gauche/droite
	rb.pos = to.x
	rb.ry = to.y
	return true


func walkable(x: int, ry: int) -> bool:
	var p := Vector2i(x, ry)
	if p == vigie:  # la chaise haute de la vigie
		return false
	if doors.has(p):
		return doors[p].state == "ouverte"  # une porte verrouillée bloque le robot comme un mur
	return WALK.has(cells.get(p, ""))


## Ce que voit un robot : la lampe n'éclaire que la case devant lui (un voleur sur sa propre case
## est dans son dos). Ce qui n'est pas praticable est un mur.
func _look(rb: Dictionary, dv: Vector2i) -> String:
	var cell := Vector2i(rb.pos + dv.x, rb.ry + dv.y)
	for it in intruders:
		if it.state == "actif" and it.x == cell.x and it.ry == cell.y:
			return "voleur"
	if store and not walkable(cell.x, cell.y):
		return "mur"
	for cl in clients:
		if cl.state == "actif" and cl.x == cell.x and cl.ry == cell.y:
			return "client"
	if not walkable(cell.x, cell.y):
		return "mur"
	return "rien"


## Début d'une activité du voleur : une marche vers la case `to` (durée = periode ticks, animée en
## continu par l'affichage) ou une pause sur place (to = case actuelle, durée `duration`).
func _start(it: Dictionary, to: Vector2i, duration: int) -> void:
	it.pwf = it.wf
	it.pwt = it.wt
	it.pws = it.ws
	it.wf = Vector2i(it.x, it.ry)
	it.wt = to
	it.ws = tick_n
	it.until = tick_n + duration
	if to.x != it.x:
		it.face = 1 if to.x > it.x else -1
	elif store and to.y < it.ry and cells.get(to, "") == "entree":
		it.face = 1  # en entrant, il se tourne vers la droite (le mur est à gauche de la porte)


func _walk(it: Dictionary, to: Vector2i) -> void:
	it["last_dir"] = to - Vector2i(it.x, it.ry)  # (pour le dessin : il garde son orientation s'il attend)
	_start(it, to, it.periode)


func _pause(it: Dictionary, duration: int) -> void:
	_start(it, Vector2i(it.x, it.ry), duration)


## Fin de l'activité en cours : arrivée sur la case visée, puis décision de la suite.
## Une fenêtre est une case du mur ; le voleur la force depuis la case juste dehors.
func _finish(it: Dictionary) -> void:
	var arrived: bool = it.wt != Vector2i(it.x, it.ry)
	if arrived:
		it.x = it.wt.x
		it.ry = it.wt.y
		it.pos = it.x
	var here := Vector2i(it.x, it.ry)
	var w: Dictionary = windows[it.side] if it.side < windows.size() else {}
	match it.phase:
		"arrivee":
			if here == w.pos + w.out:
				it.phase = "force"  # il force la fenêtre, depuis l'extérieur
				w.state = "force"
				_pause(it, it.forcer)
			else:
				_walk(it, here - w.out)
		"force":
			w.state = "ferme"
			w.forced = true
			it.phase = "fenetre"
			_walk(it, w.pos)  # sur la fenêtre
		"fenetre":
			it.phase = "entree"
			_walk(it, w.pos - w.out)  # à l'intérieur
		"entree":
			var found := _nearest_item(here)
			if found.is_empty():  # plus rien à voler : il repart
				it.exit_gate = _path_out(it)
				it.phase = "fuite"
				_continue_out(it)
				return
			it.target = found.shelf
			_reserved[found.shelf] = true
			it.path = _path_from(found.bfs, found.stand)
			it.phase = "va"
			_go_on(it)
		"va":
			_go_on(it)
		"crochete":
			var dp: Vector2i = it.path[0]
			doors[dp].state = "ouverte"
			it.phase = "va"
			_go_on(it)
		"vol":
			taken[it.target] = true
			it.loot = true
			it.exit_gate = _path_out(it)
			it.phase = "fuite"
			_continue_out(it)
		"force_sortie":
			windows[it.exit_gate].state = "ferme"
			windows[it.exit_gate].forced = true
			it.phase = "fuite"
			_walk(it, it.path.pop_front())
		"ronde":
			if not walkable(it.x + it.dir, it.ry):
				it.dir = -it.dir
			_walk(it, Vector2i(it.x + it.dir, it.ry))
		"fuite":
			if here == it.exit_cell:
				it.escaped = true  # jugé après les coups de matraque du même tick
			else:
				_continue_out(it)


## Suite du trajet vers l'étagère : vol une fois arrivé ; une porte verrouillée sur le chemin se
## crochète d'abord (le voleur reste devant, dans le couloir, pendant `lock_ticks` ticks).
func _go_on(it: Dictionary) -> void:
	if it.path.is_empty():
		it.phase = "vol"
		_pause(it, STEAL_TICKS)
		return
	var nxt: Vector2i = it.path[0]
	if doors.has(nxt) and doors[nxt].state != "ouverte":
		it.phase = "crochete"
		doors[nxt].state = "crochetage"
		_pause(it, lock_ticks)
		return
	_walk(it, it.path.pop_front())


## Suite de la fuite : si la prochaine case est une fenêtre encore intacte, il la force d'abord ;
## une fenêtre déjà forcée se franchit sans délai.
func _continue_out(it: Dictionary) -> void:
	var nxt: Vector2i = it.path[0]
	var g := window_at(nxt)
	if g >= 0 and not windows[g].forced:
		it.exit_gate = g
		it.phase = "force_sortie"
		windows[g].state = "force"
		_pause(it, it.forcer)
		return
	_walk(it, it.path.pop_front())


## Les chutes prévues pour ce tick tombent (sauf sur une case déjà sale ou sous un robot : la chute
## est alors perdue) et sont signalées au robot de zone.
func _tick_chutes() -> void:
	while not chutes.is_empty() and int(chutes[0][0]) <= tick_n:
		var c: Vector2i = chutes.pop_front()[1]
		var free := not stains.has(c)
		for rb in robots:
			if Vector2i(rb.pos, rb.ry) == c:
				free = false
		if free:
			_add_stain(c, STAIN_KINDS[rng.randi_range(0, STAIN_KINDS.size() - 1)], 1)
			stain_born[c] = tick_n
			if level.get("ordres", false):
				orders.append(c)
				annonce = {"case": c, "tick": tick_n}


## Fin de partie dans le magasin. "objectif" : "propre" (tout nettoyer) ou "tenir" (jusqu'à la fin
## de la durée sans que le mécontentement atteigne le seuil).
func _end_store() -> void:
	if status != "en_cours":  # (déjà perdu pendant ce tick, par exemple à la caisse)
		return
	if mec_max > 0 and mecontentement >= mec_max:
		status = "defaite"
		message = "Trop de clients mécontents : le patron n'est pas content !"
		if tri_cell.x > -999 and tri_trie_t < 0:
			message = "Trop de clients mécontents : l'affiche de la promo est toute mélangée !"
		return
	var maxp := int(level.get("etals", {}).get("max_pourris", 0))
	if maxp > 0 and rotten.size() >= maxp:
		status = "defaite"
		message = "%d cageots pourris en même temps : le coin fruits et légumes sent trop mauvais, Otto le ferme !" % rotten.size()
		return
	var dmax := int(level.get("taches", {}).get("chutes", {}).get("delai_max", 0))
	if dmax > 0:
		for c in stain_born:
			if tick_n - int(stain_born[c]) > dmax:
				status = "defaite"
				message = "Une tache traîne depuis trop longtemps dans la zone (ligne %d, colonne %d) : Otto n'est pas content !" % [c.y, c.x]
				return
	var duree := int(level.get("duree", 0))
	if level.get("objectif", "propre") == "propre":
		if stains.is_empty():
			status = "victoire"
			message = "Le sol est impeccable !"
		elif duree > 0 and tick_n >= duree:
			status = "defaite"
			message = "C'est l'heure de l'ouverture et il reste des taches ! Ne frotte que là où c'est sale." if store else "Le temps est écoulé : il reste des taches."
	elif duree > 0 and tick_n >= closing_tick():
		# fermeture des portes (« fermeture », par défaut l'heure de fin) : on ne fait plus entrer
		# personne, et la journée ne finit que quand le dernier client est sorti (garde-fou : deux
		# fois la durée).
		for cl in clients:
			if cl.state == "attente":
				cl.state = "parti"
		for cl in clients:
			if cl.state != "parti" and tick_n < 2 * duree:
				return
		status = "victoire"
		message = "La journée est finie : les clients sont contents !" if mecontentement == 0 else "La journée est finie : %d client(s) mécontent(s), c'est acceptable." % mecontentement


## Tick de la fermeture des portes : clé « fermeture » (une heure, par exemple 19.5), par défaut la
## fin de la durée (l'heure de fin de « heures »).
func closing_tick() -> int:
	var d := float(level.get("duree", 0))
	if not level.has("fermeture") or d <= 0.0:
		return int(d)
	var h: Array = level.get("heures", [8.0, 20.0])
	return int(ceil(d * (float(level.fermeture) - float(h[0])) / (float(h[1]) - float(h[0]))))


## Les portes sont-elles ouvertes (voyant vert) ? Pendant la journée, entre l'ouverture et la fermeture.
func doors_open() -> bool:
	return store and not clients.is_empty() and tick_n > 0 and (int(level.get("duree", 0)) <= 0 or tick_n < closing_tick())


## Heure affichée (en heures, par exemple 8.25 = 8 h 15) au temps t (en ticks), d'après « heures » : [début, fin]
## répartis sur la durée du niveau.
func heure(t: float) -> float:
	var h: Array = level.get("heures", [8.0, 20.0])
	var d := float(level.get("duree", 0))
	if d <= 0.0:
		return float(h[0])
	return lerpf(float(h[0]), float(h[1]), maxf(t / d, 0.0))  # après la fermeture, l'heure continue


func tick() -> void:
	if status != "en_cours":
		return
	tick_n += 1
	for rb in robots:
		rb.prev = rb.pos
		rb.pry = rb.ry
		rb.stun = false
	for rb in robots:
		if rb.hs:
			continue
		var vm = rb.vm
		vm.step()
		if not vm.error.is_empty():
			# une erreur ne stoppe pas la partie : ce robot-là est simplement hors service
			rb.hs = true
			events.append({"id": rb.id, "nom": rb.nom, "line": vm.error.line, "msg": vm.error.msg})
	if level.get("panne_defaite", false):
		for rb in robots:
			if rb.hs:
				status = "defaite"
				message = "Ton robot est tombé en panne : regarde l'erreur dans les sorties."
				return
	if store:
		if evac:
			_tick_evac()
			return
		_tick_chutes()
		_tick_etals()
		_tick_clients()
		_end_store()
		return
	var all_caught := true
	for it in intruders:
		it.px = it.x
		it.py = it.ry
		it.prev = it.x
		if it.state == "attente" and tick_n >= it.spawn:
			it.state = "actif"
			it.t0 = tick_n
			it.ws = tick_n
			it.pws = tick_n
			var w0: Dictionary = windows[it.side]
			_walk(it, Vector2i(it.x, it.ry) - w0.out)
		elif it.state == "actif" and tick_n >= it.until:
			_finish(it)
		# à mi-chemin de son pas, le voleur compte déjà comme étant dans la case suivante
		if it.state == "actif" and it.wt != Vector2i(it.x, it.ry) and 2 * (tick_n - it.ws) >= int(it.until - it.ws):
			it.x = it.wt.x
			it.ry = it.wt.y
			it.pos = it.x
	# les coups de matraque : sur les cases surveillées au DÉBUT du tick (le voleur qui vient de bouger est touché quand même)
	for rb in robots:
		if rb.hs or not rb.stun:
			continue
		var cell := Vector2i(rb.prev + rb.dir.x, rb.pry + rb.dir.y)
		for it in intruders:
			if it.state == "actif" and it.px == cell.x and it.py == cell.y:
				it.state = "arrete"
				if it.phase == "crochete" and not it.path.is_empty() and doors.has(it.path[0]):
					doors[it.path[0]].state = "fermee"  # assommé en plein crochetage : la porte reste verrouillée
	for it in intruders:
		if it.state != "arrete":
			if it.escaped:
				status = "defaite"
				message = "Un voleur s'est enfui avec un objet."
				return
			all_caught = false
	var duree := int(level.get("duree", 0))  # durée de la mission (ticks) : 0 = pas de limite
	if all_caught:
		if intruders.is_empty() and tick_n < duree:
			return  # pas de voleur : on laisse passer le temps, le robot ne doit pas tomber en panne
		status = "victoire"
		message = "Tous les intrus ont été arrêtés." if not intruders.is_empty() else "Aucun voleur ce coup-ci : rien à signaler."
	elif duree > 0 and tick_n >= duree:
		status = "defaite"
		message = "Le temps est écoulé : le voleur n'a pas été arrêté."
